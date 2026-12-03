"""Run the frozen exhaustive partitions under a single RAM-aware coordinator."""

import argparse
from collections import defaultdict, deque
from contextlib import ExitStack
from dataclasses import dataclass, replace
import fcntl
from itertools import combinations
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
from time import monotonic, sleep

from architecture_factorial import registered as factorial_registration
from exhaustive_campaign import PARTITIONS
from exhaustive_primary import EXPERIMENT_RUNTIME, PRIMARY, load

GIB = 1024 ** 3
# The verified batches stay at 4/2/12. Reservations round up their replay
# high-water measurements and include room for the Flutter and Deno wrappers.
BATCH_SIZE = {"walking": 4, "running": 2, "cycling": 12}
RUNNING_PROBES = ("ex-r-00027", "ex-r-00054", "ex-r-00109", "ex-r-00110", "ex-r-00135", "ex-r-00162")
RESERVATION_GIB = {"walking": 9.0, "running": 14.0, "cycling": 8.0}
PRIORITY = ("running-a", "running-b", "cycling", "walking-a", "walking-b", "walking-c")
SCRIPT = Path(__file__).with_name("exhaustive_campaign.py")
MIN_FREE_DISK_GIB = 50.0
MAX_BENCHMARK_GIB = 30.0
SYSTEM_RESERVE_GIB = 2.0
MONITOR_WINDOW_SECONDS = 120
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
    pressure_level: int
    swapout_gib: float

    @property
    def benchmark_budget(self):
        return min(MAX_BENCHMARK_GIB, max(0.0, self.total_gib - SYSTEM_RESERVE_GIB))


@dataclass
class Worker:
    process: subprocess.Popen
    drain_file: Path
    draining: bool = False


def read_command(*command):
    return subprocess.check_output(command, text=True, env={**os.environ, "LC_ALL": "C"})


def measure(root):
    total, cores, level = map(int, read_command(
        "sysctl", "-n", "hw.memsize", "hw.logicalcpu", "kern.memorystatus_vm_pressure_level").split())
    pressure = read_command("memory_pressure", "-Q")
    free = re.search(r"System-wide memory free percentage: (\d+)%", pressure)
    swap = re.search(r"used\s*=\s*([\d.]+)([KMG])", read_command("sysctl", "-n", "vm.swapusage"))
    if not free or not swap:
        raise ValueError("Could not verify host memory capacity")
    total_gib = total / GIB
    swap_gib = float(swap[1]) * {"K": 1 / 1024 ** 2, "M": 1 / 1024, "G": 1}[swap[2]]
    vm_stats = read_command("vm_stat")
    page_size = re.search(r"page size of (\d+) bytes", vm_stats)
    swapouts = re.search(r"^Swapouts:\s+(\d+)\.", vm_stats, re.MULTILINE)
    if not page_size or not swapouts:
        raise ValueError("Could not verify host swap-out activity")
    return Host(total_gib, total_gib * int(free[1]) / 100, swap_gib,
                shutil.disk_usage(root).free / GIB, cores, os.getloadavg()[0], level,
                int(page_size[1]) * int(swapouts[1]) / GIB)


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
    return sum(worker_charge(name, size) for name, size in resident.items())


def worker_charge(name, size):
    return max(size, RESERVATION_GIB[PARTITIONS[name][0]])


def admission_blocks(host, resident, name, swap_growth, swapout_growth):
    ram = RESERVATION_GIB[PARTITIONS[name][0]]
    # Effective free RAM from memory_pressure is supplementary. The summed
    # worker reservation has to fit even if every worker reaches its peak.
    # Charge any unallocated worker reserve against available RAM so launches
    # in the same poll do not spend the same observed free memory.
    future_rss = reserved(resident) - sum(resident.values())
    return [
        reason for reason, blocked in (
            ("cpu", (len(resident) + 1) * WORKER_CORES > max(2, host.cores - 2)
             or host.load_one > 0.9 * host.cores),
            ("reserved_ram", reserved(resident) + ram > host.benchmark_budget),
            ("available_ram", host.free_gib < ram + future_rss + SYSTEM_RESERVE_GIB),
            ("memory_pressure", host.pressure_level > 1),
            ("swap_growth", swap_growth > ADMISSION_SWAP_GROWTH_GIB),
            ("swap_out", swapout_growth > ADMISSION_SWAP_GROWTH_GIB),
            ("disk_floor", host.disk_gib < MIN_FREE_DISK_GIB),
        ) if blocked
    ]


def drain_reasons(host, resident, swap_growth, swapout_growth):
    return [reason for reason, blocked in (
        ("reserved_ram", reserved(resident) > host.benchmark_budget),
        ("available_ram", host.free_gib < SYSTEM_RESERVE_GIB),
        ("memory_pressure", host.pressure_level > 1),
        ("swap_growth", swap_growth >= DRAIN_SWAP_GROWTH_GIB),
        ("swap_out", swapout_growth >= DRAIN_SWAP_GROWTH_GIB),
        ("disk_floor", host.disk_gib < MIN_FREE_DISK_GIB),
    ) if blocked]


def capacity_to_release(host, resident, name, swap_growth, swapout_growth):
    """Find the smallest set that can release capacity for an overdue partition."""
    if not admission_blocks(host, resident, name, swap_growth, swapout_growth):
        return ()
    if set(admission_blocks(host, {}, name, swap_growth, swapout_growth)) - {"available_ram"}:
        return ()
    ordered = sorted(resident, key=PRIORITY.index, reverse=True)
    for count in range(1, len(ordered) + 1):
        for released in combinations(ordered, count):
            remaining = {key: value for key, value in resident.items() if key not in released}
            free = min(host.total_gib, host.free_gib + sum(resident[key] for key in released))
            if not admission_blocks(replace(host, free_gib=free), remaining, name, swap_growth, swapout_growth):
                return released
    return ()


class ReceiptIndex:
    """Track terminal membership. The campaign and scorer verify receipt bytes."""

    def __init__(self, root, rosters=None):
        self.root = root
        self.rosters = rosters
        self._receipts = {}
        self._failures = {}
        self._aliases = {}
        self.reused = {}

    def refresh(self):
        complete = defaultdict(set)
        failed = defaultdict(set)
        reused = defaultdict(set)
        for mode in ("walking", "running", "cycling"):
            aliases = list((self.root / "reuse" / mode).glob("*.json"))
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
            for path in aliases:
                if path not in self._aliases:
                    value = load(path)
                    if value["kind"] != "EXACT_REUSE" or value["target_configuration_id"] != path.stem:
                        raise ValueError(f"Unrecognized exact reuse receipt at {path}")
                    self._aliases[path] = value["donor_configuration_id"]
                if self._aliases[path] not in complete[mode] or path.stem in complete[mode] | failed[mode]:
                    raise ValueError(f"Exact reuse conflicts with physical receipt membership at {path}")
                reused[mode].add(path.stem)
        completed, settled = {}, {}
        for name, (mode, first, last) in PARTITIONS.items():
            identifiers = (f"ex-{mode[0]}-{number:05d}" for number in range(first, last + 1))
            if self.rosters is not None:
                identifiers = self.rosters[name]
            terminal = complete[mode] | failed[mode] | reused[mode]
            matched = {uid for uid in identifiers if uid in terminal}
            settled[name] = len(matched)
            completed[name] = len(matched & complete[mode])
            self.reused[name] = len(matched & reused[mode])
        return settled, completed


def log(message):
    print(message, flush=True)


def verify_worktrees(worktrees, partitions=PRIORITY):
    paths = {}
    for name in partitions:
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


def hold_legacy_locks(primary, stack, partitions):
    for mode in sorted({PARTITIONS[name][0] for name in partitions}):
        handle = stack.enter_context((primary / f"{mode}-campaign.lock").open("a"))
        try:
            fcntl.flock(handle, fcntl.LOCK_SH | fcntl.LOCK_NB)
        except BlockingIOError as error:
            raise ValueError(f"Wait for the legacy {mode} campaign to drain before repartitioning") from error


def start_worker(name, primary, worktree, state, quantum_minutes, lock_fd, exact_reuse=False,
                 architecture_factorial=False):
    mode = PARTITIONS[name][0]
    drain = state / f"{name}.drain"
    drain.unlink(missing_ok=True)
    args = ["--architecture-factorial"] if architecture_factorial else []
    if exact_reuse:
        args.append("--exact-reuse")
        if name == "running-a" and not architecture_factorial:
            for probe in RUNNING_PROBES:
                args.extend(("--priority-cell", probe))
    with (state / f"{name}.log").open("ab") as worker_log:
        process = subprocess.Popen(
            [sys.executable, str(SCRIPT), str(primary), str(worktree), mode,
             "--partition", name, "--batch-size", str(BATCH_SIZE[mode]),
             "--hours", str(quantum_minutes / 60), "--drain-file", str(drain), *args],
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


def write_state(path, host, resident, accounted, waiting, blocked, swap_growth, swapout_growth,
                reasons, draining, reserved_next, throughput, physical, reused):
    info = {"host": vars(host), "swap_growth_gib": swap_growth, "swapout_growth_gib": swapout_growth,
            "memory_budget_gib": host.benchmark_budget, "system_memory_reserve_gib": SYSTEM_RESERVE_GIB,
            "reserved_gib": reserved(resident), "actual_process_tree_gib": resident,
            "actual_aggregate_rss_gib": sum(resident.values()),
            "terminal_configuration_counts": accounted, "queued_partitions": list(waiting),
            "physical_configuration_counts": physical, "exact_reused_configuration_counts": reused,
            "process_failures": blocked, "draining_partitions": draining, "drain_reasons": reasons,
            "reserved_next_partition": reserved_next,
            "throughput": throughput,
            "admission_blocks": {name: admission_blocks(host, resident, name, swap_growth, swapout_growth)
                                 for name in waiting}}
    pending = path.with_suffix(".tmp")
    pending.write_text(json.dumps(info, indent=2) + "\n")
    pending.replace(path)


def schedule(primary, worktrees, state, stop_file, quantum_minutes, poll_seconds, lease, exact_reuse=False,
             rosters=None):
    queue = deque(worktrees)
    index = ReceiptIndex(primary, rosters)
    active = {}
    blocked = {}
    target = ({name: len(ids) for name, ids in rosters.items()} if rosters is not None else
              {name: last - first + 1 for name, (_, first, last) in PARTITIONS.items()})
    status_name = "architecture-factorial-status.json" if rosters is not None else "scheduler-status.json"
    stopping = False
    started = monotonic()
    queued_since = dict.fromkeys(queue, started)
    _, baseline = index.refresh()
    samples = deque()
    quiet_until = 0.0
    reserved_next = None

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
                    queued_since[name] = monotonic()
            queue = deque(name for name in queue if accounted[name] < target[name])
            if stopping:
                queue.clear()
                for name, worker in active.items():
                    drain_worker(name, worker)
            if reserved_next not in queue:
                reserved_next = None

            host = measure(primary)
            now = monotonic()
            sessions = {name: (completed[name] - baseline[name]) * PRIMARY[PARTITIONS[name][0]][1]
                        for name in completed}
            total_sessions = sum(sessions.values())
            samples.append((now, host.swap_gib, host.swapout_gib, total_sessions))
            while samples[0][0] < now - MONITOR_WINDOW_SECONDS:
                samples.popleft()
            oldest_time, _, oldest_swapout, oldest_total = samples[0]
            swap_growth = host.swap_gib - min(sample[1] for sample in samples)
            swapout_growth = host.swapout_gib - oldest_swapout
            resident = process_tree_gib({name: worker.process.pid for name, worker in active.items()})
            reasons = drain_reasons(host, resident, swap_growth, swapout_growth)
            if not stopping and reasons:
                quiet_until = monotonic() + 60
                if active and not any(w.draining for w in active.values()):
                    name = max(active, key=lambda key: (worker_charge(key, resident[key]), PRIORITY.index(key)))
                    log(f"Reducing concurrency for {', '.join(reasons)}")
                    drain_worker(name, active[name])
            if not stopping and monotonic() >= quiet_until and not any(w.draining for w in active.values()):
                if reserved_next and not active and admission_blocks(host, {}, reserved_next,
                                                                      swap_growth, swapout_growth):
                    queued_since[reserved_next] = now
                    reserved_next = None
                head = queue[0] if queue else None
                if head and now - queued_since[head] >= quantum_minutes * 60:
                    release = capacity_to_release(host, resident, head, swap_growth, swapout_growth)
                    if release:
                        reserved_next = head
                        log(f"Reserving next admission for {head}, which waited a full scheduling turn")
                        for name in release:
                            drain_worker(name, active[name])
                may_admit = (reserved_next,) if reserved_next else tuple(queue)
                if any(w.draining for w in active.values()):
                    may_admit = ()
                for name in may_admit:
                    if not admission_blocks(host, resident, name, swap_growth, swapout_growth):
                        queue.remove(name)
                        active[name] = start_worker(name, primary, worktrees[name], state,
                                                    quantum_minutes, lease.fileno(), exact_reuse,
                                                    architecture_factorial=rosters is not None)
                        resident[name] = 0.0
                        if name == reserved_next:
                            reserved_next = None
            elapsed = max(now - started, 1)
            throughput = {"elapsed_seconds": elapsed, "replay_sessions_since_start": sessions,
                          "replay_sessions_per_minute": total_sessions * 60 / elapsed,
                          "recent_replay_sessions_per_minute": (total_sessions - oldest_total) * 60
                          / max(now - oldest_time, 1)}
            write_state(state / status_name, host, resident, accounted, queue, blocked,
                        swap_growth, swapout_growth, reasons,
                        [name for name, worker in active.items() if worker.draining], reserved_next, throughput,
                        completed, index.reused)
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
    parser.add_argument("--quantum-minutes", type=float, default=60)
    parser.add_argument("--poll-seconds", type=int, default=5)
    parser.add_argument("--mode", choices=tuple(BATCH_SIZE), help="Admit only partitions for this activity")
    parser.add_argument("--architecture-factorial", action="store_true", help="Admit only the frozen factorial cells")
    parser.add_argument("--exact-reuse", action="store_true", help="Admit workers with proven exact reuse")
    args = parser.parse_args()
    if args.quantum_minutes <= 0 or not 2 <= args.poll_seconds <= 60:
        parser.error("Invalid timing limits")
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
        partitions = tuple(name for name in PRIORITY if args.mode in (None, PARTITIONS[name][0]))
        hold_legacy_locks(primary, stack, partitions)
        worktrees = verify_worktrees(args.worktrees, partitions)
        rosters = None
        if args.architecture_factorial:
            scopes = factorial_registration(primary)
            rosters = {name: frozenset(uid for uid in scopes[mode]["configurations"]
                                       if first <= int(uid.rsplit("-", 1)[1]) <= last)
                       for name, (mode, first, last) in PARTITIONS.items()}
        return schedule(primary, worktrees, state, state / "stop", args.quantum_minutes,
                        args.poll_seconds, lease, args.exact_reuse, rosters=rosters)


if __name__ == "__main__":
    sys.exit(main())
