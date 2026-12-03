from dataclasses import replace
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock

from exhaustive_parallel import (
    Host, ReceiptIndex, Worker, admission_blocks, capacity_to_release, drain_reasons, drain_worker,
)


class ExhaustiveParallelTest(unittest.TestCase):
    healthy = Host(32, 25, 12.5, 500, 10, 3, 1, 62)

    def test_30_gib_budget_can_admit_a_third_worker(self):
        self.assertEqual(self.healthy.benchmark_budget, 30)
        self.assertEqual(replace(self.healthy, total_gib=24).benchmark_budget, 22)
        self.assertEqual(admission_blocks(
            self.healthy, {"cycling": 3, "walking-a": 5}, "walking-b", 0, 0), [])
        self.assertIn("reserved_ram", admission_blocks(
            self.healthy, {"cycling": 3, "running-a": 12}, "walking-a", 0, 0))
        self.assertEqual(admission_blocks(self.healthy, {"running-a": 12}, "running-b", 0, 0), [])
        self.assertIn("reserved_ram", admission_blocks(self.healthy, {"walking-a": 16.1}, "running-a", 0, 0))

    def test_pending_reservations_cannot_spend_free_ram_twice(self):
        host = replace(self.healthy, free_gib=20)
        self.assertIn("available_ram", admission_blocks(host, {"cycling": 0}, "running-a", 0, 0))
        self.assertEqual(admission_blocks(host, {"cycling": 4}, "running-a", 0, 0), [])
        self.assertIn("cpu", admission_blocks(replace(host, load_one=9.2), {}, "walking-a", 0, 0))
        self.assertIn("cpu", admission_blocks(replace(host, cores=6),
                                              {"walking-a": 4, "cycling": 3}, "walking-b", 0, 0))

    def test_existing_swap_is_distinct_from_new_growth(self):
        self.assertEqual(admission_blocks(self.healthy, {}, "running-a", 0.2, 0.2), [])
        self.assertIn("swap_growth", admission_blocks(self.healthy, {}, "running-a", 0.3, 0))
        self.assertIn("swap_out", admission_blocks(self.healthy, {}, "running-a", 0, 0.3))
        self.assertEqual(drain_reasons(self.healthy, {"running-a": 12}, 0.2, 0.2), [])
        self.assertEqual(drain_reasons(self.healthy, {"running-a": 12}, 0.6, 0), ["swap_growth"])
        self.assertEqual(drain_reasons(self.healthy, {"running-a": 12}, 0, 0.6), ["swap_out"])
        self.assertEqual(drain_reasons(self.healthy, {"running-a": 31}, 0, 0), ["reserved_ram"])
        pressure = replace(self.healthy, pressure_level=2)
        self.assertIn("memory_pressure", admission_blocks(pressure, {}, "running-a", 0, 0))
        self.assertEqual(drain_reasons(pressure, {"running-a": 12}, 0, 0), ["memory_pressure"])

    def test_stop_requests_drain_without_signalling_child(self):
        with tempfile.TemporaryDirectory() as folder:
            process = Mock()
            worker = Worker(process, Path(folder) / "worker.drain")
            drain_worker("walking-a", worker)
            self.assertTrue(worker.drain_file.exists())
            self.assertTrue(worker.draining)
            self.assertEqual(process.mock_calls, [])

    def test_old_running_partition_can_displace_the_minimum_number_of_workers(self):
        current = {"walking-a": 7.4, "walking-c": 6.9, "cycling": 3.5}
        self.assertIn("reserved_ram", admission_blocks(self.healthy, current, "running-a", 0, 0))
        self.assertEqual(capacity_to_release(self.healthy, current, "running-a", 0, 0),
                         ("walking-c", "walking-a"))
        low_free = replace(self.healthy, free_gib=15)
        self.assertEqual(capacity_to_release(low_free, current, "running-a", 0, 0),
                         ("walking-c", "walking-a"))
        current.pop("walking-c")
        self.assertEqual(capacity_to_release(self.healthy, current, "running-a", 0, 0), ("walking-a",))
        current.pop("walking-a")
        self.assertEqual(capacity_to_release(self.healthy, current, "running-a", 0, 0), ())
        emergency = replace(self.healthy, pressure_level=2)
        self.assertEqual(capacity_to_release(emergency, current, "running-a", 0, 0), ())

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
            rosters = {name: set() for name in settled}
            rosters["walking-b"].add("ex-w-23040")
            reduced, physical = ReceiptIndex(root, rosters).refresh()
            self.assertEqual(sum(reduced.values()), 1)
            self.assertEqual(physical["walking-b"], 1)
            (receipts / "duplicate.json").write_text(json.dumps(payload))
            with self.assertRaisesRegex(ValueError, "Duplicate successful receipt"):
                ledger.refresh()


if __name__ == "__main__":
    unittest.main()
