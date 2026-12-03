"""Run the frozen exhaustive partitions under a single RAM-aware coordinator."""

import argparse
from collections import defaultdict, deque
from contextlib import ExitStack
from dataclasses import dataclass
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
from time import monotonic, sleep

from exhaustive_campaign import PARTITIONS
from exhaustive_primary import EXPERIMENT_RUNTIME, PRIMARY, load

GIB = 1024 ** 3
# The verified batches stay at 4/2/12. Reservations round up their replay
# high-water measurements and include room for the Flutter and Deno wrappers.
BATCH_SIZE = {"walking": 4, "running": 2, "cycling": 12}
RESERVATION_GIB = {"walking": 9.0, "running": 14.0, "cycling": 8.0}
PRIORITY = ("cycling", "running-a", "walking-a", "running-b", "walking-b", "walking-c")
SCRIPT = Path(__file__).with_name("exhaustive_campaign.py")
MIN_FREE_DISK_GIB = 50.0
ADMISSION_SWAP_GROWTH_GIB = 0.25
DRAIN_SWAP_GROWTH_GIB = 0.5
WORKER_CORES = 2


@dataclass(frozen=True)
class Host:
    total_gib: float
    free_gib: float
    swap_gib: float
    disk_gib: float
    cores: int
    load_one: float

    @property
    def host_reserve(self):
        return max(8.0, self.total_gib / 4)


@dataclass
class Worker:
    process: subprocess.Popen
    drain_file: Path
    draining: bool = False


def read_command(*command):
    return subprocess.check_output(command, text=True, env={**os.environ, "LC_ALL": "C"})


def measure(root):
    total, cores = map(int, read_command("sysctl", "-n", "hw.memsize", "hw.logicalcpu").split())
    pressure = read_command("memory_pressure", "-Q")
    free = re.search(r"System-wide memory free percentage: (\d+)%", pressure)
    swap = re.search(r"used\s*=\s*([\d.]+)([KMG])", read_command("sysctl", "-n", "vm.swapusage"))
    if not free or not swap:
        raise ValueError("Could not verify host memory capacity")
    total_gib = total / GIB
    swap_gib = float(swap[1]) * {"K": 1 / 1024 ** 2, "M": 1 / 1024, "G": 1}[swap[2]]
    return Host(total_gib, total_gib * int(free[1]) / 100, swap_gib,
                shutil.disk_usage(root).free / GIB, cores, os.getloadavg()[0])


def process_tree_gib(pids):
    children = defaultdict(list)
    resident = {}
    for line in read_command("ps", "-ax", "-o", "pid=,ppid=,rss=").splitlines():
        pid, parent, kib = map(int, line.split())
        children[parent].append(pid)
        resident[pid] = kib / (1024 ** 2)

    def tree_size(pid):
        return resident.get(pid, 0) + sum(tree_size(child) for child in children[pid])

    return {name: tree_size(pid) for name, pid in pids.items()}


def reserved(resident):
    return sum(max(size, RESERVATION_GIB[PARTITIONS[name][0]]) for name, size in resident.items())


def admission_blocks(host, resident, name, swap_growth, max_workers):
    ram = RESERVATION_GIB[PARTITIONS[name][0]]
    # Effective free RAM from memory_pressure is supplementary. The summed
    # worker reservation has to fit even if every worker reaches its peak.
    # Charge any unallocated worker reserve against available RAM so launches
    # in the same poll do not spend the same observed free memory.
    future_rss = reserved(resident) - sum(resident.values())
    return [
        reason for reason, blocked in (
            ("worker_limit", len(resident) >= max_workers),
            ("cpu", (len(resident) + 1) * WORKER_CORES > max(2, host.cores - 2)
             or host.load_one > 0.9 * host.cores),
            ("reserved_ram", reserved(resident) + ram > host.total_gib - host.host_reserve),
            ("available_ram", host.free_gib < ram + future_rss + host.host_reserve / 2),
            ("swap_growth", swap_growth > ADMISSION_SWAP_GROWTH_GIB),
            ("disk_floor", host.disk_gib < MIN_FREE_DISK_GIB),
        ) if blocked
    ]


def needs_drain(host, resident, swap_growth):
    return (reserved(resident) > host.total_gib - host.host_reserve
            or host.free_gib < host.host_reserve / 2
            or swap_growth >= DRAIN_SWAP_GROWTH_GIB
            or host.disk_gib < MIN_FREE_DISK_GIB)


class ReceiptIndex:
    """Track terminal membership. The campaign and scorer verify receipt bytes."""

    def __init__(self, root):
        self.root = root
        self._receipts = {}
        self._failures = {}

    def refresh(self):
        complete = defaultdict(set)
        failed = defaultdict(set)
        for mode in ("walking", "running", "cycling"):
            for path in sorted((self.root / "receipts" / mode).glob("*.json")):
                if path not in self._receipts:
                    self._receipts[path] = [cell["id"] for cell in load(path)["batch"]]
                for uid in self._receipts[path]:
                    if uid in complete[mode]:
                        raise ValueError(f"Duplicate successful receipt for {uid}")
                    complete[mode].add(uid)
            for path in (self.root / "failures" / mode).glob("*.json"):
                if path not in self._failures:
                    failure = load(path)
                    if failure["status"] != "FAILED_EXECUTION":
                        raise ValueError(f"Unrecognized failure receipt at {path}")
                    self._failures[path] = failure["configuration_id"]
                failed[mode].add(self._failures[path])
        completed, settled = {}, {}
        for name, (mode, first, last) in PARTITIONS.items():
            identifiers = (f"ex-{mode[0]}-{number:05d}" for number in range(first, last + 1))
            matched = {uid for uid in identifiers if uid in complete[mode] or uid in failed[mode]}
            settled[name] = len(matched)
            completed[name] = len(matched & complete[mode])
        return settled, completed


def log(message):
    print(message, flush=True)


def verify_worktrees(worktrees):
    paths = {}
    for name in PRIORITY:
        path = (worktrees / name).resolve()
        if path in paths.values():
            raise ValueError(f"Shared replay worktree: {path}")
        top = Path(read_command("git", "-C", str(path), "rev-parse", "--show-toplevel").strip()).resolve()
        if (path != top
                or read_command("git", "-C", str(path), "rev-parse", "HEAD").strip() != EXPERIMENT_RUNTIME
                or read_command("git", "-C", str(path), "status", "--porcelain").strip()
                or subprocess.run(["git", "-C", str(path), "symbolic-ref", "-q", "HEAD"],
                                  stdout=subprocess.DEVNULL, check=False).returncode != 1):
            raise ValueError(f"Use a clean detached experimental worktree for {name}: {path}")
        paths[name] = path
    return paths


def hold_legacy_locks(primary, stack):
    for mode in BATCH_SIZE:
        handle = stack.enter_context((primary / f"{mode}-campaign.lock").open("a"))
        try:
            fcntl.flock(handle, fcntl.LOCK_SH | fcntl.LOCK_NB)
        except BlockingIOError as error:
            raise ValueError(f"Wait for the legacy {mode} campaign to drain before repartitioning") from error


def start_worker(name, primary, worktree, state, quantum_minutes, lock_fd):
    mode = PARTITIONS[name][0]
    drain = state / f"{name}.drain"
    drain.unlink(missing_ok=True)
    with (state / f"{name}.log").open("ab") as worker_log:
        process = subprocess.Popen(
            [sys.executable, str(SCRIPT), str(primary), str(worktree), mode,
             "--partition", name, "--batch-size", str(BATCH_SIZE[mode]),
             "--hours", str(quantum_minutes / 60), "--drain-file", str(drain)],
            stdout=worker_log, stderr=subprocess.STDOUT, start_new_session=True,
            # Keep the capacity lease until admitted workers exit, even if the
            # coordinator crashes and another instance tries to take its place.
            pass_fds=(lock_fd,),
        )
    log(f"Admitted {name} as PID {process.pid} with {RESERVATION_GIB[mode]} GiB reserved")
    return Worker(process, drain)


def drain_worker(name, worker):
    if not worker.draining:
        worker.drain_file.touch()
        worker.draining = True
        log(f"Requested {name} to stop after its in-flight batch")


def write_state(path, host, resident, accounted, waiting, blocked, swap_growth, max_workers, throughput):
    info = {"host": vars(host), "swap_growth_gib": swap_growth,
            "reserved_gib": reserved(resident), "actual_process_tree_gib": resident,
            "terminal_configuration_counts": accounted, "queued_partitions": list(waiting),
            "process_failures": blocked,
            "throughput": throughput,
            "admission_blocks": {name: admission_blocks(host, resident, name, swap_growth, max_workers)
                                 for name in waiting}}
    pending = path.with_suffix(".tmp")
    pending.write_text(json.dumps(info, indent=2) + "\n")
    pending.replace(path)


def schedule(primary, worktrees, state, stop_file, quantum_minutes, max_workers, poll_seconds, lease):
    queue = deque(PRIORITY)
    index = ReceiptIndex(primary)
    active = {}
    blocked = {}
    target = {name: last - first + 1 for name, (_, first, last) in PARTITIONS.items()}
    stopping = False
    started = monotonic()
    _, baseline = index.refresh()
    swap_window = deque([(started, measure(primary).swap_gib)])
    quiet_until = 0.0

    def stop(_signal, _frame):
        nonlocal stopping
        stopping = True

    for sig in (signal.SIGINT, signal.SIGTERM):
        signal.signal(sig, stop)
    try:
        while active or queue:
            stopping = stopping or stop_file.exists()
            finished = {name: worker.process.poll() for name, worker in active.items()
                        if worker.process.poll() is not None}
            accounted, completed = index.refresh()
            for name, code in finished.items():
                del active[name]
                log(f"Worker {name} exited with status {code}, {accounted[name]}/{target[name]} configurations accounted for")
                if code:
                    blocked[name] = code
                elif not stopping and accounted[name] < target[name]:
                    queue.append(name)
            queue = deque(name for name in queue if accounted[name] < target[name])
            if stopping:
                queue.clear()
                for name, worker in active.items():
                    drain_worker(name, worker)

            host = measure(primary)
            now = monotonic()
            swap_window.append((now, host.swap_gib))
            while swap_window[0][0] < now - 120:
                swap_window.popleft()
            # Charge growth in the recent window, including slow paging. Swap
            # inherited from prior workloads does not itself block admission.
            swap_growth = host.swap_gib - min(sample for _, sample in swap_window)
            resident = process_tree_gib({name: worker.process.pid for name, worker in active.items()})
            if not stopping and needs_drain(host, resident, swap_growth):
                quiet_until = monotonic() + 60
                if active and not any(w.draining for w in active.values()):
                    name = max(active, key=PRIORITY.index)
                    drain_worker(name, active[name])
            if not stopping and monotonic() >= quiet_until and not any(w.draining for w in active.values()):
                for name in tuple(queue):
                    if not admission_blocks(host, resident, name, swap_growth, max_workers):
                        queue.remove(name)
                        active[name] = start_worker(name, primary, worktrees[name], state,
                                                    quantum_minutes, lease.fileno())
                        resident[name] = 0.0
            elapsed = max(now - started, 1)
            sessions = {name: (completed[name] - baseline[name]) * PRIMARY[PARTITIONS[name][0]][1]
                        for name in completed}
            throughput = {"elapsed_seconds": elapsed, "replay_sessions_since_start": sessions,
                          "replay_sessions_per_minute": sum(sessions.values()) * 60 / elapsed}
            write_state(state / "scheduler-status.json", host, resident, accounted, queue, blocked,
                        swap_growth, max_workers, throughput)
            if active or queue:
                sleep(poll_seconds)
    finally:
        for name, worker in active.items():
            drain_worker(name, worker)
        while any(w.process.poll() is None for w in active.values()):
            sleep(min(poll_seconds, 5))
    return bool(blocked)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("primary", type=Path)
    parser.add_argument("worktrees", type=Path, help="Parent directory of the six named detached worktrees")
    parser.add_argument("--max-workers", type=int, default=2)
    parser.add_argument("--quantum-minutes", type=float, default=60)
    parser.add_argument("--poll-seconds", type=int, default=15)
    args = parser.parse_args()
    if not 1 <= args.max_workers <= len(PRIORITY) or args.quantum_minutes <= 0 or not 2 <= args.poll_seconds <= 60:
        parser.error("Invalid worker or timing limits")
    if sys.platform != "darwin":
        parser.error("This replay supervisor requires macOS memory measurements and native Isar")
    primary = args.primary.resolve()
    state = primary / "parallel"
    state.mkdir(exist_ok=True)
    with ExitStack() as stack:
        lease = stack.enter_context((primary / "parallel-coordinator.lock").open("a"))
        try:
            fcntl.flock(lease, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError as error:
            raise ValueError("A resource coordinator or one of its workers is still active") from error
        if set(PRIORITY) != set(PARTITIONS):
            raise ValueError("Coordinator priorities do not match the frozen partitions")
        hold_legacy_locks(primary, stack)
        worktrees = verify_worktrees(args.worktrees)
        return schedule(primary, worktrees, state, state / "stop", args.quantum_minutes,
                        args.max_workers, args.poll_seconds, lease)


if __name__ == "__main__":
    sys.exit(main())
