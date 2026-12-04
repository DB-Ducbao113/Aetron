"""Validate exact-equivalence receipts against original, physical replay batches."""

from collections import defaultdict
import gzip
from hashlib import sha256
from itertools import zip_longest
import json

from exhaustive_equivalence_audit import PROOF_ADAPTER_SHA256
from exhaustive_primary import EXPERIMENT_RUNTIME, PRIMARY, RESEARCH, digest, load
from exhaustive_run import source_hash
from exhaustive_score import atomic_json, expected_witnesses


RULES = {"walking": ("caramaschi_no_height_length_v1", "length")}
PROOF_CHECKPOINT = "215485e249a594e05b5e29c1c4d7823165a064da"
PROVEN_INPUTS = "d1bffe7f6e4b4464c2660185fd4e74167743995b3ad6efb5fe165bb62b77da3e"
PROVEN_MATRIX = "c38356d7543640f32e561264daebf2b6da6d78bc12975f802867c1a8ab7d6c55"
INSTRUMENTATION = {"walking": "0930b27fa39849656655a01561a62648ebaa90e5e383112ce044a29d5cfdd9a2"}


def group_key(cell):
    rule = RULES.get(cell["mode"])
    return tuple(sorted((k, v) for k, v in cell.items() if k not in {"id", rule[1]})) if rule else None


class ReuseStore:
    def __init__(self, root, mode, registry, *, input_verified=False):
        self.root = root
        self.mode = mode
        self.registry = registry
        self.rule = RULES[mode][0]
        self.directory = root / "reuse" / mode
        self.directory.mkdir(parents=True, exist_ok=True)
        self.physical = {}
        self.batches = {}
        self.donors = defaultdict(list)
        self.checked = {}
        self.adapter = source_hash()
        plan = load(RESEARCH / "exhaustive_execution_plan.json")
        self.matrix_sha = plan["matrix_index_sha256"]
        if (self.adapter != PROOF_ADAPTER_SHA256 or plan["experimental_runtime"] != EXPERIMENT_RUNTIME
                or self.matrix_sha != PROVEN_MATRIX or plan["input_manifest_sha256"] != PROVEN_INPUTS
                or digest(root / "matrix/index.json") != self.matrix_sha
                or digest(root / "input_manifest.json") != plan["input_manifest_sha256"]):
            raise ValueError("Exact reuse requires the frozen registry, inputs and adapter")
        manifest = load(root / "input_manifest.json")[mode]
        self.input_sha = manifest["input_sha256"]
        if not input_verified and digest(root / f"{mode}.jsonl") != self.input_sha:
            raise ValueError("Exact reuse sensor input differs from freeze")
        reference = root / f"{mode}-reference.json"
        if digest(reference) != manifest["reference_sha256"]:
            raise ValueError("Exact reuse reference differs from freeze")
        self.workouts = tuple(load(reference))
        if (len(self.workouts) != PRIMARY[mode][1]
                or sha256("\n".join(self.workouts).encode()).hexdigest() != manifest["ids_sha256"]):
            raise ValueError("Exact reuse needs the full frozen workout roster")
        for receipt in sorted((root / "receipts" / mode).glob("*.json")):
            self.add_batch(receipt)

    def add_batch(self, path):
        if path in self.batches:
            return
        receipt = load(path)
        sources = json.dumps(receipt["instrumented_sources"], sort_keys=True, separators=(",", ":")).encode()
        if (receipt["runtime_sha"] != EXPERIMENT_RUNTIME or receipt["adapter_sha256"] != self.adapter
                or sha256(sources).hexdigest() != INSTRUMENTATION[self.mode]
                or receipt["input_sha256"] != self.input_sha or receipt["debug_location"] is not False
                or receipt["debug_mock_playback"] is not False):
            raise ValueError(f"Unrecognized physical receipt: {path}")
        ids = [cell["id"] for cell in receipt["batch"]]
        if not ids or len(ids) != len(set(ids)) or self.physical.keys() & set(ids):
            raise ValueError(f"Duplicate or empty physical receipt: {path}")
        for cell in receipt["batch"]:
            uid = cell["id"]
            if self.registry.get(uid) != cell or (self.directory / f"{uid}.json").exists():
                raise ValueError(f"Unregistered or doubly executed configuration: {uid}")
            self.physical[uid] = path
            self.donors[group_key(cell)].append(uid)
        self.batches[path] = receipt

    def inspect_batch(self, path, wanted=()):
        receipt = self.batches[path]
        archive = path.with_suffix(".jsonl.gz")
        if (digest(archive) != receipt["compressed_output_sha256"]
                or archive.stat().st_size != receipt["compressed_bytes"]):
            raise ValueError(f"Physical donor archive checksum differs: {path}")
        roster = ((cell["id"], wid) for cell in receipt["batch"] for wid in self.workouts)
        healthy = {cell["id"] for cell in receipt["batch"]}
        witnesses = defaultdict(set)
        raw_hash, raw_bytes, longest = sha256(), 0, 0
        rows = defaultdict(list)
        with gzip.open(archive, "rb") as source:
            for expected, line in zip_longest(roster, source):
                if expected is None or line is None:
                    raise ValueError(f"Physical donor workout count differs: {path}")
                raw_hash.update(line)
                raw_bytes += len(line)
                longest = max(longest, len(line))
                row = json.loads(line)
                uid = row["configuration_id"]
                if (uid, row["id"]) != expected:
                    raise ValueError(f"Physical donor workout order differs: {path}")
                calls = row.get("factorial_calls", {})
                if any(type(value) is not int or value < 0 for value in calls.values()):
                    raise ValueError(f"Invalid donor activation counter: {uid}")
                witnesses[uid].update(key for key, count in calls.items() if count)
                if (row.get("failure") or row.get("worker_failure") or not row.get("worker")
                        or (row.get("client") or {}).get("storage") != "isar_readback"
                        or calls.get("step_length_renaudin") or calls.get("step_length_renaudin_available")):
                    healthy.discard(uid)
                if uid in wanted:
                    rows[uid].append(row)
        if (raw_hash.hexdigest() != receipt["host_result_sha256"]
                or raw_bytes != receipt["bytes_uncompressed"] or longest != receipt["sample_bytes"]):
            raise ValueError(f"Uncompressed donor archive checksum differs: {path}")
        self.checked[path] = {uid for uid in healthy if expected_witnesses(self.registry[uid]) <= witnesses[uid]}
        return rows

    def record(self, donor, target):
        path = self.physical[donor]
        return {
            "kind": "EXACT_REUSE", "rule": self.rule, "proof_checkpoint": PROOF_CHECKPOINT,
            "target_configuration_id": target,
            "donor_configuration_id": donor, "donor_receipt": path.name, "donor_receipt_sha256": digest(path),
            "donor_archive_sha256": self.batches[path]["compressed_output_sha256"],
            "workouts": len(self.workouts), "input_sha256": self.input_sha, "matrix_index_sha256": self.matrix_sha,
            "adapter_sha256": self.adapter, "runtime_sha": EXPERIMENT_RUNTIME,
        }

    def validated(self, owned=None):
        accepted = {}
        for path in sorted(self.directory.glob("*.json")):
            uid = path.stem
            if owned is not None and uid not in owned:
                continue
            value = load(path)
            donor = value["donor_configuration_id"]
            if (uid not in self.registry or uid in self.physical or donor not in self.physical
                    or (self.root / "failures" / self.mode / path.name).exists()
                    or group_key(self.registry[uid]) != group_key(self.registry[donor])
                    or value != self.record(donor, uid) or not self.healthy(donor)):
                raise ValueError(f"Invalid exact reuse receipt: {path}")
            accepted[uid] = value
        return accepted

    def healthy(self, uid):
        path = self.physical[uid]
        if path not in self.checked:
            self.inspect_batch(path)
        return uid in self.checked[path]

    def accept(self, cell):
        target = cell["id"]
        path = self.directory / f"{target}.json"
        if (self.registry.get(target) != cell or target in self.physical or path.exists()
                or (self.root / "failures" / self.mode / path.name).exists()):
            raise ValueError(f"Exact reuse target is not pending: {target}")
        for donor in self.donors[group_key(cell)]:
            if self.healthy(donor):
                atomic_json(path, self.record(donor, target))
                return True
        return False
