from collections import Counter
import gzip
from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from exhaustive_campaign import eligible_batches
from exhaustive_primary import EXPERIMENT_RUNTIME, digest
from exhaustive_reuse import ReuseStore, group_key
from exhaustive_reuse_snapshot import reconcile_counts


class ReuseTest(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.research = self.root / "research"
        self.research.mkdir()
        self.receipts = self.root / "receipts" / "walking"
        self.receipts.mkdir(parents=True)
        self.raw = self.receipts / "physical.jsonl.gz"
        (self.root / "matrix").mkdir()
        (self.root / "matrix/index.json").write_text("{}")
        (self.root / "walking.jsonl").write_text("fixed sensors")
        (self.root / "walking-reference.json").write_text('{"track": {}}')
        self.input_sha = digest(self.root / "walking.jsonl")
        manifest = self.root / "input_manifest.json"
        manifest.write_text(json.dumps({"walking": {
            "input_sha256": self.input_sha, "ids_sha256": sha256(b"track").hexdigest(),
            "reference_sha256": digest(self.root / "walking-reference.json"),
        }}))
        matrix_sha = digest(self.root / "matrix/index.json")
        inputs_sha = digest(manifest)
        (self.research / "exhaustive_execution_plan.json").write_text(json.dumps({
            "experimental_runtime": EXPERIMENT_RUNTIME, "matrix_index_sha256": matrix_sha,
            "input_manifest_sha256": inputs_sha,
        }))
        self.source = {"id": "ex-w-00000", "mode": "walking", "length": "renaudin", "lane": "gnss"}
        self.target = {**self.source, "id": "ex-w-00001", "length": "fallback"}
        self.different = {**self.target, "id": "ex-w-00002", "lane": "environment"}
        self.registry = {cell["id"]: cell for cell in (self.source, self.target, self.different)}
        settings = patch.multiple("exhaustive_reuse", RESEARCH=self.research, PROVEN_MATRIX=matrix_sha,
                                  PROVEN_INPUTS=inputs_sha, PRIMARY={"walking": ("test", 1)},
                                  INSTRUMENTATION={"walking": sha256(b"{}").hexdigest()},
                                  PROOF_ADAPTER_SHA256="fake-adapter")
        settings.start()
        self.addCleanup(settings.stop)
        adapter = patch("exhaustive_reuse.source_hash", return_value="fake-adapter")
        adapter.start()
        self.addCleanup(adapter.stop)
        witnesses = patch("exhaustive_reuse.expected_witnesses", return_value={"fixture_path"})
        witnesses.start()
        self.addCleanup(witnesses.stop)

    def write_donor(self, differences=None):
        row = {"configuration_id": self.source["id"], "id": "track", "client": {"storage": "isar_readback"},
               "worker": {"distance": 10}, "factorial_calls": {"fixture_path": 1}}
        row.update(differences or {})
        raw = (json.dumps(row) + "\n").encode()
        self.raw.write_bytes(gzip.compress(raw))
        (self.receipts / "physical.json").write_text(json.dumps({
            "adapter_sha256": "fake-adapter", "runtime_sha": EXPERIMENT_RUNTIME, "input_sha256": self.input_sha,
            "debug_location": False, "debug_mock_playback": False, "batch": [self.source], "instrumented_sources": {},
            "compressed_output_sha256": digest(self.raw), "host_result_sha256": sha256(raw).hexdigest(),
            "compressed_bytes": self.raw.stat().st_size, "bytes_uncompressed": len(raw), "sample_bytes": len(raw),
        }))

    def test_only_same_group_and_physical_healthy_donor_counts(self):
        self.write_donor()
        store = ReuseStore(self.root, "walking", self.registry)
        self.assertNotEqual(group_key(self.source), group_key(self.different))
        self.assertFalse(store.accept(self.different))
        self.assertTrue(store.accept(self.target))
        approved = store.validated()
        self.assertEqual(list(approved), [self.target["id"]])
        self.assertEqual(approved[self.target["id"]]["donor_configuration_id"], self.source["id"])
        path = self.root / "reuse/walking/ex-w-00001.json"
        path.write_text(path.read_text().replace('"donor_receipt": "physical.json"', '"donor_receipt": "other.json"'))
        with self.assertRaisesRegex(ValueError, "Invalid exact reuse"):
            ReuseStore(self.root, "walking", self.registry).validated()

    def test_donor_without_complete_terminal_evidence_or_matching_roster_is_rejected(self):
        self.write_donor({"worker_failure": "missing evidence"})
        self.assertFalse(ReuseStore(self.root, "walking", self.registry).accept(self.target))
        self.write_donor({"id": "unregistered"})
        with self.assertRaisesRegex(ValueError, "workout order differs"):
            ReuseStore(self.root, "walking", self.registry).accept(self.target)
        self.write_donor()
        self.raw.write_bytes(self.raw.read_bytes() + b"extra")
        with self.assertRaisesRegex(ValueError, "checksum differs"):
            ReuseStore(self.root, "walking", self.registry).accept(self.target)

    def test_same_batch_siblings_wait_for_fresh_physical_donor(self):
        store = ReuseStore(self.root, "walking", self.registry)
        batches = eligible_batches(self.registry.values(), 2, store, set(), lambda: False)
        self.assertEqual(next(batches), [self.source, self.different])
        self.write_donor()
        store.add_batch(self.receipts / "physical.json")
        self.assertEqual(list(batches), [])
        self.assertEqual(set(store.validated()), {self.target["id"]})

    def test_projection_counts_never_credit_alias_as_physical(self):
        snapshot = {"modes": {"walking": {"physically_executed_configurations": 2,
                                           "physical_primary_evaluations": 406}},
                    "logical_replays_completed": 406, "execution_or_replay_failures": 0,
                    "remaining_unexecuted": 203, "planned_replays": 609}
        reconcile_counts(snapshot, {self.target["id"]: Counter()})
        self.assertEqual(snapshot["physical_primary_evaluations"], 203)
        self.assertEqual(snapshot["exact_reused_logical_evaluations"], 203)
        self.assertEqual(snapshot["logical_replays_completed"], 406)


if __name__ == "__main__":
    unittest.main()
