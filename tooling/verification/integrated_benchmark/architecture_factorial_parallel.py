"""Dispatch leased factorial batches according to measured macOS resources."""

from collections import Counter, defaultdict, deque
from dataclasses import asdict, dataclass
import fcntl
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
from time import monotonic, sleep

from architecture_factorial import registered
from exhaustive_parallel import (
    ADMISSION_SWAP_GROWTH_GIB, DRAIN_SWAP_GROWTH_GIB, MAX_BENCHMARK_GIB, MIN_FREE_DISK_GIB,
    MONITOR_WINDOW_SECONDS, PARTITIONS, PRIORITY, RESERVATION_GIB, SCRIPT, SYSTEM_RESERVE_GIB,
    ReceiptIndex, Worker, drain_worker, log, measure, read_command, verify_worktrees,
)
from exhaustive_primary import EXPERIMENT_RUNTIME, PRIMARY, ROOT

# Prefer the measured full-size replay batches. When they cannot fit,
# the full-cohort Walking and Cycling probes support smaller dispatches.
BATCH_PROFILES = {"walking": ((4, RESERVATION_GIB["walking"]), (1, 6.0)),
                  "running": ((2, RESERVATION_GIB["running"]),),
                  "cycling": ((12, RESERVATION_GIB["cycling"]), (4, 4.0), (2, 3.0))}
ADMISSION_WINDOW_SECONDS = 20


@dataclass(frozen=True)
class Batch:
    mode: str
    ids: tuple[str, ...]
    peak_gib: float


@dataclass
class RunningBatch:
    task: Batch
    worker: Worker
    checkout: Path
    group_record: Path
    retry_mtimes: dict[Path, int]


def process_usage():
    groups = defaultdict(lambda: [0.0, 0.0])
    cpu = 0.0
    coordinator_rss = 0.0
    for line in read_command("ps", "-ax", "-o", "pid=,pgid=,rss=,pcpu=").splitlines():
        pid, group, kib, percent = line.split()
        rss = int(kib) / 1024 ** 2
        usage = groups[int(group)]
        usage[0] += rss
        usage[1] += float(percent) / 100
        cpu += float(percent) / 100
        if int(pid) == os.getpid():
            coordinator_rss = rss
    return groups, cpu, coordinator_rss


def recent_admission_swapping(samples, now, host):
    window = [sample for sample in samples if sample[0] >= now - ADMISSION_WINDOW_SECONDS]
    return host.swap_gib - min(sample[1] for sample in window), host.swapout_gib - window[0][2]


def resource_blocks(host, reserved, resident, host_cpu, unmet_cpu, swap_growth, swapouts, task):
    return [name for name, blocked in (
        ("reserved_ram", reserved + task.peak_gib > MAX_BENCHMARK_GIB),
        ("available_ram", host.free_gib < reserved - resident + task.peak_gib + SYSTEM_RESERVE_GIB),
        ("cpu", host_cpu + unmet_cpu + 1 > host.cores),
        ("memory_pressure", host.pressure_level > 1),
        ("swap_growth", swap_growth > ADMISSION_SWAP_GROWTH_GIB),
        ("swap_out", swapouts > ADMISSION_SWAP_GROWTH_GIB),
        ("disk_floor", host.disk_gib < MIN_FREE_DISK_GIB),
    ) if blocked]


def choose_batch(pending, peaks, blocks, preferred=None):
    modes = [preferred] if preferred else pending
    for tail_only in (False, True):
        for mode in modes:
            ids = pending[mode]
            if not ids:
                continue
            profiles = BATCH_PROFILES[mode]
            if not tail_only:
                # Reserve the smallest measured profile that covers the full
                # remaining batch, including a naturally short tail.
                n = min(len(ids), profiles[0][0])
                profiles = (next(p for p in reversed(profiles) if p[0] >= n),)
            for size, floor in profiles:
                work = ids[:size]
                peak = max(floor, peaks.get((mode, len(work)), 0.0))
                task = Batch(mode, work, peak)
                if not blocks(task):
                    return task
    return None


def pending_cells(scopes, completed, leased, failed, retried):
    unavailable = completed | leased | (failed & retried)
    return {mode: tuple(uid for uid in order if uid not in unavailable) for mode, order in scopes.items()}


def activity_order(mode, scope):
    if mode == "cycling":
        return tuple(scope["configurations"])
    interactions = (uid for contrast in scope["interactions"] for uid in contrast["cells"])
    return tuple(dict.fromkeys((scope["control"], *interactions, *scope["configurations"])))


def checkout_for(worktrees, busy, mode):
    existing = sorted(worktrees.iterdir(), key=lambda p: (not p.name.startswith(mode), p.name))
    for path in existing:
        if path.resolve() in busy or not path.is_dir() or (path.name not in PRIORITY and not path.name.startswith("dynamic-")):
            continue
        try:
            return verify_worktrees(worktrees, (path.name,))[path.name]
        except (ValueError, subprocess.CalledProcessError):
            continue  # Retain an interrupted checkout in place, including its diagnostics.
    number = 1
    while (path := worktrees / f"dynamic-{number:03d}").exists():
        number += 1
    read_command("git", "-C", str(ROOT), "worktree", "add", "--detach", str(path), EXPERIMENT_RUNTIME)
    return verify_worktrees(worktrees, (path.name,))[path.name]


def start_batch(task, primary, checkout, state, activity, lease, retry, exact_reuse):
    drain = state / f"factorial-{checkout.name}.drain"
    drain.unlink(missing_ok=True)
    mode_fd = activity.fileno()
    args = [sys.executable, str(SCRIPT), str(primary), str(checkout), task.mode, "--architecture-factorial",
            "--batch-size", str(len(task.ids)), "--drain-file", str(drain),
            "--campaign-fd", str(mode_fd)]
    for uid in task.ids:
        args.extend(("--assigned-cell", uid))
    retry_paths = [primary / "failures" / task.mode / f"{uid}.json" for uid in retry]
    retry_mtimes = {path: path.stat().st_mtime_ns for path in retry_paths}
    if retry:
        args.append("--retry-failures")
    if exact_reuse:
        args.append("--exact-reuse")
    with (state / f"factorial-{checkout.name}.log").open("ab") as output:
        process = subprocess.Popen(args, stdout=output, stderr=subprocess.STDOUT, start_new_session=True,
                                   pass_fds=(lease.fileno(), mode_fd))
    record = state / f"factorial-group-{process.pid}.pid"
    record.touch()
    log(f"Admitted {task.mode} batch {', '.join(task.ids)} as PID {process.pid}, peak {task.peak_gib:.2f} GiB")
    return RunningBatch(task, Worker(process, drain), checkout, record, retry_mtimes)


def shed_one(active, group_usage, reasons):
    if reasons and active and not any(batch.worker.draining for batch in active.values()):
        victim = max(active, key=lambda pid: group_usage[pid][0])
        log(f"Reducing concurrency for {', '.join(reasons)}")
        drain_worker(str(victim), active[victim].worker)


def schedule_factorial(primary, worktrees, state, stack, lease, args):
    registry = registered(primary)
    orders = {mode: activity_order(mode, scope) for mode, scope in registry.items()
              if args.mode in (None, mode)}
    selected_ids = set().union(*orders.values())
    activity_leases = {}
    for mode in orders:
        activity = stack.enter_context((primary / f"{mode}-campaign.lock").open("a"))
        fcntl.flock(activity, fcntl.LOCK_EX | fcntl.LOCK_NB)
        activity_leases[mode] = activity
    groups, _, _ = process_usage()
    for record in state.glob("factorial-group-*.pid"):
        pid = int(record.stem.rsplit("-", 1)[1])
        if pid in groups:
            raise ValueError(f"Previous factorial replay process group {pid} is still active")
        record.unlink()
    worktrees = worktrees.resolve()
    worktrees.mkdir(parents=True, exist_ok=True)
    rosters = {name: {uid for uid in registry[mode]["configurations"] if first <= int(uid.rsplit("-", 1)[1]) <= last}
               for name, (mode, first, last) in PARTITIONS.items()}
    index = ReceiptIndex(primary, rosters)
    _, baseline = index.refresh()
    active, peaks, blocked = {}, {}, {}
    retried, crashes = set(), Counter()
    samples = deque()
    started = monotonic()
    last_admission = dict.fromkeys(orders, started)
    stopping = False

    def stop(_signal, _frame):
        nonlocal stopping
        stopping = True

    for sig in (signal.SIGINT, signal.SIGTERM):
        signal.signal(sig, stop)
    try:
        while True:
            stopping = stopping or (state / "stop").exists()
            host = measure(primary)
            exited = {pid: batch.worker.process.poll() for pid, batch in active.items()}
            groups, cpu, coordinator_rss = process_usage()
            # Keep owning a batch through the end of its entire process group.
            # Refresh receipts after polling exits, before offering IDs again.
            accounted, physical = index.refresh()
            for pid, batch in list(active.items()):
                task = batch.task
                if exited[pid] is None or pid in groups:
                    memory = groups[pid][0]
                    key = (task.mode, len(task.ids))
                    peaks[key] = max(peaks.get(key, 0.0), memory * 1.10)
                    continue
                del active[pid]
                batch.group_record.unlink()
                retried.update(path.stem for path, timestamp in batch.retry_mtimes.items()
                               if not batch.worker.draining or not path.exists() or path.stat().st_mtime_ns != timestamp)
                missing = set(task.ids) - index.successful_ids - index.failed_ids
                if exited[pid] or (missing and not batch.worker.draining):
                    crashes.update(missing or task.ids)
                    if any(crashes[uid] > 1 for uid in missing or task.ids):
                        blocked[task.mode] = {"exit_code": exited[pid], "ids": task.ids}
                    log(f"Batch {task.ids} exited with {exited[pid]}, unsettled IDs {sorted(missing)}")

            now = monotonic()
            sessions = {name: (physical[name] - baseline[name]) * PRIMARY[PARTITIONS[name][0]][1] for name in physical}
            total = sum(sessions.values())
            samples.append((now, host.swap_gib, host.swapout_gib, total))
            while samples[0][0] < now - MONITOR_WINDOW_SECONDS:
                samples.popleft()
            since, _, previous_swapouts, previous_total = samples[0]
            swap_growth = host.swap_gib - min(sample[1] for sample in samples)
            swapouts = host.swapout_gib - previous_swapouts
            admission_growth, admission_swapouts = recent_admission_swapping(samples, now, host)
            resident = coordinator_rss + sum(groups[pid][0] for pid in active)
            reserved = coordinator_rss + sum(
                max(groups[pid][0], batch.task.peak_gib, peaks[(batch.task.mode, len(batch.task.ids))])
                for pid, batch in active.items())
            unmet_cpu = sum(max(0.0, 1.0 - groups[pid][1]) for pid in active)
            reasons = [reason for reason, hit in (
                ("actual_ram", resident > MAX_BENCHMARK_GIB),
                ("critical_memory_pressure", host.pressure_level >= 4 or host.free_gib < SYSTEM_RESERVE_GIB),
                ("swap_growth", swap_growth >= DRAIN_SWAP_GROWTH_GIB),
                ("swap_out", swapouts >= DRAIN_SWAP_GROWTH_GIB),
                ("disk_floor", host.disk_gib < MIN_FREE_DISK_GIB),
            ) if hit]
            if stopping:
                for pid, batch in active.items():
                    drain_worker(str(pid), batch.worker)
            else:
                shed_one(active, groups, reasons)

            leased = {uid for batch in active.values() for uid in batch.task.ids}
            pending = pending_cells({m: orders[m] for m in sorted(orders, key=last_admission.get) if m not in blocked},
                                    index.successful_ids, leased, index.failed_ids, retried)
            preferred = next((mode for mode, ids in pending.items()
                              if ids and now - last_admission[mode] >= args.quantum_minutes * 60), None)
            host_cpu = max(cpu, host.load_one)

            def blocks(task):
                return resource_blocks(host, reserved, resident, host_cpu, unmet_cpu,
                                       admission_growth, admission_swapouts, task)

            while not stopping and not reasons and not any(batch.worker.draining for batch in active.values()):
                task = choose_batch(pending, peaks, blocks, preferred if active else None)
                if not task or (state / "stop").exists():
                    break
                mode = task.mode
                checkout = checkout_for(worktrees, {batch.checkout for batch in active.values()}, mode)
                if (stopping or (state / "stop").exists()
                        or int(read_command("sysctl", "-n", "kern.memorystatus_vm_pressure_level")) > 1):
                    break
                retry = set(task.ids) & index.failed_ids
                batch = start_batch(task, primary, checkout, state, activity_leases[mode], lease, retry, args.exact_reuse)
                active[batch.worker.process.pid] = batch
                reserved += task.peak_gib
                unmet_cpu += 1
                pending[mode] = pending.pop(mode)[len(task.ids):]
                last_admission[mode] = now
                preferred = None

            status = {"host": asdict(host), "memory_budget_gib": MAX_BENCHMARK_GIB,
                      "actual_aggregate_rss_gib": resident, "reserved_gib": reserved, "host_cpu_cores": host_cpu,
                      "swap_growth_gib": swap_growth, "swapout_growth_gib": swapouts,
                      "admission_swap_growth_gib": admission_growth, "admission_swapout_growth_gib": admission_swapouts,
                      "terminal_configuration_counts": accounted, "physical_configuration_counts": physical,
                      "exact_reused_configuration_counts": index.reused, "process_failures": blocked,
                      "failed_configurations": sorted(index.failed_ids & selected_ids),
                      "queued_by_mode": {mode: len(ids) for mode, ids in pending.items()},
                      "active_batches": {pid: {**asdict(batch.task), "resident_gib": groups[pid][0],
                                                "draining": batch.worker.draining} for pid, batch in active.items()},
                      "drain_reasons": reasons, "reserved_next_mode": preferred,
                      "throughput": {"replay_sessions_since_start": sessions,
                                     "replay_sessions_per_minute": total * 60 / max(now - started, 1),
                                     "recent_replay_sessions_per_minute": (total - previous_total) * 60 / max(now - since, 1)}}
            temporary = state / "architecture-factorial-status.tmp"
            temporary.write_text(json.dumps(status, indent=2) + "\n")
            temporary.replace(state / "architecture-factorial-status.json")
            if not active and (stopping or not any(pending.values())):
                return bool(blocked or status["failed_configurations"])
            sleep(args.poll_seconds)
    finally:
        for pid, batch in active.items():
            drain_worker(str(pid), batch.worker)
        while active:
            groups, _, _ = process_usage()
            for pid, batch in list(active.items()):
                if batch.worker.process.poll() is not None and pid not in groups:
                    batch.group_record.unlink(missing_ok=True)
                    del active[pid]
            if active:
                sleep(min(args.poll_seconds, 5))
