import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from exhaustive_campaign import PARTITIONS, campaign_lock, canonical_state, partition_cells
from exhaustive_matrix import EXPECTED, enumerate_mode
from exhaustive_primary import EXPERIMENT_RUNTIME, RESEARCH, digest


class ExhaustiveCampaignTest(unittest.TestCase):
    def test_partitions_cover_frozen_registry_in_order(self):
        audit = json.loads((RESEARCH / "global_system_compatibility_matrix.json").read_text())["modes"]
        for mode, count in EXPECTED.items():
            registered = {cell["id"]: cell for cell in enumerate_mode(mode, audit[mode])}
            owned = [uid for name, (activity, _, _) in PARTITIONS.items() if mode == activity
                     for uid in partition_cells(registered, name)]
            with self.subTest(mode=mode):
                self.assertEqual(len(owned), count)
                self.assertEqual(owned, list(registered))

    def test_missing_id_fails_partition_allocation(self):
        with self.assertRaisesRegex(ValueError, "Registered IDs do not cover cycling"):
            partition_cells({}, "cycling")

    def test_parallel_shared_locks_exclude_legacy_mode_owner(self):
        with TemporaryDirectory() as directory:
            mode = Path(directory) / "walking-campaign.lock"
            owned = Path(directory) / "walking-b-partition.lock"
            with campaign_lock(mode, wait=False, shared=True), campaign_lock(owned, wait=False):
                with campaign_lock(mode, wait=False, shared=True):
                    with self.assertRaisesRegex(ValueError, "Another campaign owns"):
                        with campaign_lock(mode, wait=False):
                            self.fail("Legacy mode locked a parallel campaign")
                    with self.assertRaisesRegex(ValueError, "Another campaign owns"):
                        with campaign_lock(owned, wait=False):
                            self.fail("Second worker locked the same partition")
            with campaign_lock(mode, wait=False):
                with self.assertRaisesRegex(ValueError, "Another campaign owns"):
                    with campaign_lock(mode, wait=False, shared=True):
                        self.fail("Partition worker locked an active legacy mode")

    def test_cross_partition_receipts_are_reused_and_duplicates_are_rejected(self):
        before = {"id": "ex-w-23039"}
        boundary = {"id": "ex-w-23040"}
        owned = {boundary["id"]: boundary}
        registered = {before["id"]: before, **owned}
        manifest = {"input_sha256": "frozen-input"}
        with TemporaryDirectory() as directory:
            root = Path(directory)
            receipts = root / "receipts" / "walking"
            receipts.mkdir(parents=True)

            def write_receipt(name, batch):
                receipt = receipts / f"{name}.json"
                payload = receipt.with_suffix(".jsonl.gz")
                payload.write_bytes(b"fixed fixture bytes")
                receipt.write_text(json.dumps({**manifest, "runtime_sha": EXPERIMENT_RUNTIME,
                                               "adapter_sha256": "adapter", "batch": batch,
                                               "compressed_output_sha256": digest(payload)}))

            write_receipt("old-mixed-range", [before, boundary])
            done = canonical_state(root, "walking", registered, manifest, "adapter", owned)
            self.assertEqual(done & owned.keys(), owned.keys())

            write_receipt("new-duplicate", [boundary])
            with self.assertRaisesRegex(ValueError, "duplicate completed configuration: ex-w-23040"):
                canonical_state(root, "walking", registered, manifest, "adapter", owned)
