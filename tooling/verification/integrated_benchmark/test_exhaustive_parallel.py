import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock

from exhaustive_parallel import Host, ReceiptIndex, Worker, admission_blocks, drain_worker, needs_drain


class ExhaustiveParallelTest(unittest.TestCase):
    healthy = Host(32, 25, 12.5, 500, 10, 3)

    def test_measured_headroom_can_schedule_cycling_and_running_but_not_walking_too(self):
        self.assertEqual(admission_blocks(self.healthy, {"cycling": 3}, "running-a", 0, 6), [])
        self.assertIn("reserved_ram", admission_blocks(
            self.healthy, {"cycling": 3, "running-a": 12}, "walking-a", 0, 6))
        self.assertEqual(admission_blocks(self.healthy, {"running-a": 12}, "walking-a", 0, 2), [])
        self.assertIn("reserved_ram", admission_blocks(self.healthy, {"walking-a": 10.1}, "running-a", 0, 2))

    def test_pending_reservations_cannot_spend_free_ram_twice(self):
        host = Host(32, 20, 12.5, 500, 10, 3)
        self.assertIn("available_ram", admission_blocks(host, {"cycling": 0}, "running-a", 0, 6))
        self.assertIn("available_ram", admission_blocks(host, {"cycling": 4}, "running-a", 0, 6))
        self.assertEqual(admission_blocks(host, {"cycling": 6}, "running-a", 0, 6), [])
        self.assertIn("worker_limit", admission_blocks(
            self.healthy, {"walking-a": 4, "cycling": 3}, "walking-b", 0, 2))

    def test_existing_swap_is_distinct_from_new_growth(self):
        self.assertEqual(admission_blocks(self.healthy, {}, "running-a", 0.2, 2), [])
        self.assertIn("swap_growth", admission_blocks(self.healthy, {}, "running-a", 0.3, 2))
        self.assertFalse(needs_drain(self.healthy, {"running-a": 12}, 0.2))
        self.assertTrue(needs_drain(self.healthy, {"running-a": 12}, 0.6))
        self.assertTrue(needs_drain(self.healthy, {"running-a": 26}, 0))

    def test_stop_requests_drain_without_signalling_child(self):
        with tempfile.TemporaryDirectory() as folder:
            process = Mock()
            worker = Worker(process, Path(folder) / "worker.drain")
            drain_worker("walking-a", worker)
            self.assertTrue(worker.drain_file.exists())
            self.assertTrue(worker.draining)
            self.assertEqual(process.mock_calls, [])

    def test_legacy_receipt_crossing_a_partition_counts_once_for_each_id(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            receipts = root / "receipts/walking"
            failures = root / "failures/walking"
            receipts.mkdir(parents=True)
            failures.mkdir(parents=True)
            payload = {"batch": [{"id": "ex-w-23039"}, {"id": "ex-w-23040"}]}
            (receipts / "legacy.json").write_text(json.dumps(payload))
            (failures / "ex-w-46080.json").write_text(json.dumps(
                {"status": "FAILED_EXECUTION", "configuration_id": "ex-w-46080"}))
            ledger = ReceiptIndex(root)
            settled, completed = ledger.refresh()
            self.assertEqual([settled[name] for name in ("walking-a", "walking-b", "walking-c")], [1, 1, 1])
            self.assertEqual([completed[name] for name in ("walking-a", "walking-b", "walking-c")], [1, 1, 0])
            (receipts / "duplicate.json").write_text(json.dumps(payload))
            with self.assertRaisesRegex(ValueError, "Duplicate successful receipt"):
                ledger.refresh()


if __name__ == "__main__":
    unittest.main()
