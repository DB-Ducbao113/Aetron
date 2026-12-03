"""Resume a deterministic exhaustive replay worker on a dedicated worktree."""

import argparse
from collections import deque
from contextlib import contextmanager, nullcontext
import fcntl
import json
import os
from pathlib import Path
import resource
import shutil
import subprocess
from time import monotonic

from architecture_factorial import registered as factorial_registration
from exhaustive_primary import EXPERIMENT_RUNTIME, RESEARCH, digest, load
from exhaustive_reuse import RULES, ReuseStore, group_key
from exhaustive_run import partition, registry, save_batch, source_hash

PARTITIONS = {
    "walking-a": ("walking", 0, 23039),
    "walking-b": ("walking", 23040, 46079),
    "walking-c": ("walking", 46080, 69119),
    "running-a": ("running", 0, 17279),
    "running-b": ("running", 17280, 34559),
    "cycling": ("cycling", 0, 1439),
}


@contextmanager
def campaign_lock(path, wait, *, shared=False):
    with path.open("a") as handle:
        mode = fcntl.LOCK_SH if shared else fcntl.LOCK_EX
        try:
            fcntl.flock(handle, mode if wait else mode | fcntl.LOCK_NB)
        except BlockingIOError as error:
            raise ValueError(f"Another campaign owns {path.stem}") from error
        yield


def partition_cells(registered, name):
    if name is None:
        return registered
    mode, first, last = PARTITIONS[name]
    expected = [f"ex-{mode[0]}-{index:05d}" for index in range(first, last + 1)]
    if any(uid not in registered for uid in expected):
        raise ValueError(f"Registered IDs do not cover {name}")
    return {uid: registered[uid] for uid in expected}


def check_inherited_lease(path, fd):
    if not os.path.samestat(path.stat(), os.fstat(fd)):
        raise ValueError("Batch worker did not inherit its activity lease")
    # The coordinator and worker share the open file description. Acquiring
    # the same exclusive lock also rejects a separately opened descriptor.
    fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)


def canonical_state(root, mode, registered, manifest, implementation, owned=None):
    done = set()
    for receipt in sorted((root / "receipts" / mode).glob("*.json")):
        value = load(receipt)
        cells = value["batch"]
        if owned is not None and not any(cell["id"] in owned for cell in cells):
            continue
        if value["adapter_sha256"] != implementation or value["runtime_sha"] != EXPERIMENT_RUNTIME:
            raise ValueError(f"Run directory contains another adapter revision: {receipt}")
        if value["input_sha256"] != manifest["input_sha256"]:
            raise ValueError(f"Run directory contains another sensor cohort: {receipt}")
        if digest(receipt.with_suffix(".jsonl.gz")) != value["compressed_output_sha256"]:
            raise ValueError(f"Replay digest mismatch: {receipt}")
        for cell in cells:
            uid = cell["id"]
            if registered.get(uid) != cell or uid in done:
                raise ValueError(f"Invalid or duplicate completed configuration: {uid}")
            done.add(uid)
    return done


def recorded_failures(directory, registered, owned, implementation, frozen):
    failed = set()
    for path in directory.glob("*.json"):
        if path.stem not in registered:
            raise ValueError(f"Unregistered failed cell: {path}")
        if path.stem not in owned:
            continue
        record = load(path)
        if (record["adapter_sha256"] != implementation or record["input_sha256"] != frozen["input_sha256"]
                or record["configuration_id"] != path.stem):
            raise ValueError(f"Unrecognized failure receipt: {path}")
        failed.add(path.stem)
    return failed


def eligible_batches(cells, size, reuse, failed, draining):
    pending = deque(cells)
    while pending and not draining():
        batch, deferred, groups = [], [], set()
        while pending and len(batch) < size and not draining():
            cell = pending.popleft()
            key = group_key(cell)
            if cell["id"] not in failed and reuse.accept(cell):
                print(f"REUSED {cell['id']}", flush=True)
            elif key in groups:
                deferred.append(cell)
            else:
                batch.append(cell)
                groups.add(key)
        pending.extendleft(reversed(deferred))
        if batch:
            yield batch


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("primary", type=Path)
    parser.add_argument("checkout", type=Path)
    parser.add_argument("mode", choices=("walking", "running", "cycling"))
    parser.add_argument("--batch-size", type=int, default=4)
    parser.add_argument("--hours", type=float, help="Optional elapsed time budget")
    parser.add_argument("--minimum-free-gib", type=float, default=50)
    parser.add_argument("--wait-lock", action="store_true")
    parser.add_argument("--partition", choices=tuple(PARTITIONS))
    parser.add_argument("--architecture-factorial", action="store_true", help="Use the frozen reduced activity roster")
    parser.add_argument("--assigned-cell", action="append", default=[], help=argparse.SUPPRESS)
    parser.add_argument("--campaign-fd", type=int, help=argparse.SUPPRESS)
    parser.add_argument("--drain-file", type=Path, help="Finish the current batch and release the worktree")
    parser.add_argument("--limit-batches", type=int, help="Maximum number of batches to start")
    parser.add_argument("--retry-failures", action="store_true", help="Retry failed cells from earlier runs once")
    parser.add_argument("--exact-reuse", action="store_true", help="Use verified frozen-cohort donor receipts")
    parser.add_argument("--priority-cell", action="append", default=[], help="Pending registered proof probe")
    args = parser.parse_args()
    if (args.batch_size < 1 or args.minimum_free_gib < 0 or (args.hours is not None and args.hours <= 0)
            or (args.limit_batches is not None and args.limit_batches < 1)):
        parser.error("Invalid resource budget")
    if args.partition and PARTITIONS[args.partition][0] != args.mode:
        parser.error("Partition does not belong to the requested mode")
    assigned = args.assigned_cell
    if bool(assigned) != (args.campaign_fd is not None) or (assigned and (
            not args.architecture_factorial or args.partition or len(set(assigned)) != len(assigned))):
        parser.error("Dynamic assignment requires unique factorial cells and a coordinator lease")
    files, ceiling = resource.getrlimit(resource.RLIMIT_NOFILE)
    preferred = 8192 if ceiling == resource.RLIM_INFINITY else min(8192, ceiling)
    if files < preferred:
        resource.setrlimit(resource.RLIMIT_NOFILE, (preferred, ceiling))
    print(f"Open-file soft limit: {resource.getrlimit(resource.RLIMIT_NOFILE)[0]}", flush=True)
    root, checkout = args.primary.resolve(), args.checkout.resolve()
    mode = args.mode
    manifest = load(RESEARCH / "exhaustive_primary_input_manifest.json")
    if (manifest != load(root / "input_manifest.json")
            or digest(root / f"{mode}.jsonl") != manifest[mode]["input_sha256"]
            or digest(root / "matrix/index.json") != load(RESEARCH / "exhaustive_execution_plan.json")["matrix_index_sha256"]):
        raise ValueError("Immutable cohort or matrix differs from registration")
    frozen = manifest[mode]
    implementation = source_hash()
    fail_dir = root / "failures" / mode
    fail_dir.mkdir(parents=True, exist_ok=True)
    campaign = root / f"{mode}-campaign.lock"
    scope_lock = root / f"{args.partition}-partition.lock" if args.partition else root / f"{mode}-legacy.lock"
    if assigned:
        check_inherited_lease(campaign, args.campaign_fd)
    with (nullcontext() if assigned else campaign_lock(campaign, args.wait_lock, shared=args.partition is not None),
          nullcontext() if assigned else campaign_lock(scope_lock, args.wait_lock)):
        all_cells = {row["id"]: row for row in registry(root, mode)}
        owned = partition_cells(all_cells, args.partition)
        priority = []
        if args.architecture_factorial:
            scope = factorial_registration(root)[mode]
            selected = set(scope["configurations"])
            if not selected <= all_cells.keys():
                raise ValueError("Factorial IDs must belong to the historical registry")
            owned = {uid: cell for uid, cell in owned.items() if uid in selected}
            if mode != "cycling":
                priority = [uid for uid in (scope["control"], *(uid for entry in scope["interactions"]
                            for uid in entry["cells"])) if uid in owned]
        if assigned:
            if not set(assigned) <= owned.keys():
                parser.error("Assigned IDs must belong to the frozen factorial activity")
            owned = {uid: owned[uid] for uid in assigned}
            priority = []
        if not set(args.priority_cell) <= owned.keys():
            parser.error("Priority probes must belong to the active partition")
        done = canonical_state(root, mode, all_cells, frozen, implementation, owned)
        failed = recorded_failures(fail_dir, all_cells, owned, implementation, frozen)
        reuse = None
        if mode in RULES and (args.exact_reuse or (root / "reuse" / mode).is_dir()):
            reuse = ReuseStore(root, mode, all_cells, input_verified=True)
            done.update(reuse.validated(owned))
        if mode not in RULES and any((root / "reuse" / mode).glob("*.json")):
            raise ValueError(f"No approved exact reuse rule for {mode}")
        deadline = monotonic() + args.hours * 3600 if args.hours else float("inf")

        def draining():
            return args.drain_file is not None and args.drain_file.exists()

        def execute(batch):
            if draining():
                return
            if source_hash() != implementation:
                raise ValueError("Batch runner changed during campaign")
            try:
                save_batch(root, checkout, mode, batch, frozen)
            except subprocess.CalledProcessError as exc:
                if len(batch) > 1:
                    if draining():
                        return
                    center = len(batch) // 2
                    execute(batch[:center])
                    execute(batch[center:])
                else:
                    uid = batch[0]["id"]
                    attempts = sorted((root / "scratch").glob(f"{uid}_{uid}-*"))
                    record = {"configuration_id": uid, "status": "FAILED_EXECUTION",
                              "runtime_error_code": exc.returncode, "adapter_sha256": implementation,
                              "input_sha256": frozen["input_sha256"],
                              "log_sha256": {x.name: digest(x) for p in attempts[-1:]
                                             for x in p.glob("*.log")}}
                    temp = fail_dir / f".{uid}.json"
                    temp.write_text(json.dumps(record, indent=2) + "\n")
                    archive_failure(uid)
                    os.replace(temp, fail_dir / f"{uid}.json")
            else:
                name = batch[0]["id"] + "_" + batch[-1]["id"]
                receipt = root / "receipts" / mode / f"{name}.json"
                if receipt.exists():
                    for cell in batch:
                        archive_failure(cell["id"])
                    if reuse:
                        reuse.add_batch(receipt)

        def archive_failure(uid):
            current = fail_dir / f"{uid}.json"
            if current.exists():
                history = fail_dir / "history"
                history.mkdir(exist_ok=True)
                os.replace(current, history / f"{uid}-{digest(current)}.json")

        # Clean up an old failure marker if a crash followed the success receipt.
        for uid in done & failed:
            archive_failure(uid)
        pending = owned.keys() - (done if args.retry_failures else done | failed)
        ordered = dict.fromkeys((*args.priority_cell, *priority, *owned))
        remaining = (owned[uid] for uid in ordered if uid in pending)
        batches = (eligible_batches(remaining, args.batch_size, reuse, failed, draining)
                   if args.exact_reuse and reuse else partition(remaining, args.batch_size))
        index = 0
        while True:
            if draining():
                print(f"DRAINED {args.partition or mode} at batch boundary", flush=True)
                return
            if args.limit_batches is not None and index >= args.limit_batches:
                print(f"STOP batch limit for {args.partition or mode}", flush=True)
                return
            if monotonic() >= deadline:
                print("STOP elapsed resource budget; resume with the same command", flush=True)
                return
            free = shutil.disk_usage(root).free / (1024 ** 3)
            if free < args.minimum_free_gib:
                print(f"STOP {free:.1f} GiB free; resume after freeing disk", flush=True)
                return
            batch = next(batches, None)
            if batch is None:
                break
            execute(batch)
            index += 1
            if draining():
                print(f"DRAINED {args.partition or mode} at batch boundary", flush=True)
                return
        status = "DRAINED at batch boundary" if draining() else "roster accounted for"
        print(f"{args.partition or mode} {status}", flush=True)


if __name__ == "__main__":
    main()
