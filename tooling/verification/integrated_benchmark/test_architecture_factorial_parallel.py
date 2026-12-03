from dataclasses import replace
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock

from architecture_factorial_parallel import (
    Batch, RunningBatch, choose_batch, pending_cells, recent_admission_swapping, resource_blocks, shed_one,
)
from exhaustive_campaign import campaign_lock
from exhaustive_parallel import Host, Worker


class DynamicFactorialTest(unittest.TestCase):
    host = Host(48, 38, 0, 500, 12, 2, 1, 0)

    def test_dispatch_fills_capacity_beyond_three_workers_without_repeating_cells(self):
        all_ids = tuple(f"ex-c-{i:05d}" for i in range(100))
        scopes = {"cycling": all_ids}
        leased = set()
        reserved = 0.0
        launches = []
        while True:
            pending = pending_cells(scopes, set(), leased, set(), set())
            task = choose_batch(pending, {}, lambda job: resource_blocks(
                self.host, reserved, 0, 2, len(launches), 0, 0, job))
            if task is None:
                break
            self.assertTrue(leased.isdisjoint(task.ids))
            leased.update(task.ids)
            reserved += task.peak_gib
            launches.append(task)
        self.assertGreater(len(launches), 3)
        self.assertLessEqual(reserved, 30)

    def test_memory_and_cpu_can_block_and_recovery_can_resume(self):
        job = Batch("walking", ("pending",), 6)
        self.assertEqual(resource_blocks(self.host, 24, 18, 6, 1, 0, 0, job), [])
        self.assertIn("reserved_ram", resource_blocks(self.host, 25, 18, 6, 1, 0, 0, job))
        self.assertIn("cpu", resource_blocks(self.host, 24, 18, 11, 1, 0, 0, job))
        critical = replace(self.host, pressure_level=4)
        self.assertIn("memory_pressure", resource_blocks(critical, 0, 0, 0, 0, 0, 0, job))
        self.assertEqual(resource_blocks(self.host, 0, 0, 0, 0, 0, 0, job), [])

    def test_batch_lease_release_redistributes_only_unfinished_ids(self):
        scopes = {"walking": ("done", "interrupted", "leased", "failed", "failed-twice")}
        pending = pending_cells(scopes, {"done"}, {"leased"}, {"failed", "failed-twice"}, {"failed-twice"})
        self.assertEqual(pending["walking"], ("interrupted", "failed"))
        self.assertEqual(pending_cells(scopes, {"done", "interrupted"}, {"leased"}, set(), set())["walking"],
                         ("failed", "failed-twice"))

    def test_earlier_swapout_burst_does_not_block_recovered_host(self):
        host = replace(self.host, swapout_gib=0.31)
        samples = [(0, 0, 0, 0), (16, 0, 0.31, 0), (22, 0, 0.31, 0)]
        growth, swapouts = recent_admission_swapping(samples, 22, host)
        self.assertEqual((growth, swapouts), (0, 0))
        self.assertEqual(resource_blocks(host, 9, 5, 4, 0, growth, swapouts, Batch("running", ("next",), 14)), [])

    def test_over_budget_drains_one_worker_without_signalling_its_process(self):
        with TemporaryDirectory() as folder:
            root = Path(folder)
            active = {pid: RunningBatch(Batch("cycling", (str(pid),), 8),
                                        Worker(Mock(), root / f"{pid}.drain"), root, root / f"{pid}.pid", {})
                      for pid in (10, 11)}
            for _ in range(2):
                shed_one(active, {10: [14, 1], 11: [17, 1]}, ["actual_ram"])
            self.assertFalse(active[10].worker.drain_file.exists())
            self.assertTrue(active[11].worker.drain_file.exists())
            self.assertEqual(active[11].worker.process.mock_calls, [])

    def test_inherited_activity_lease_excludes_independent_campaign_worker(self):
        with TemporaryDirectory() as folder, (Path(folder) / "walking-campaign.lock").open("a") as lease:
            from fcntl import LOCK_EX, LOCK_NB, flock
            flock(lease, LOCK_EX | LOCK_NB)
            check = "import sys; from pathlib import Path; from exhaustive_campaign import check_inherited_lease; "
            check += "check_inherited_lease(Path(sys.argv[1]), int(sys.argv[2]))"
            subprocess.run([sys.executable, "-c", check, lease.name, str(lease.fileno())],
                           cwd=Path(__file__).parent, pass_fds=(lease.fileno(),), check=True)
            with self.assertRaisesRegex(ValueError, "owns walking-campaign"):
                with campaign_lock(Path(lease.name), wait=False, shared=True):
                    self.fail("Concurrent independently assigned worker acquired the activity lease")


if __name__ == "__main__":
    unittest.main()
