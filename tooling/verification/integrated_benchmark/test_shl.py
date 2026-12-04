import io
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from shl_archive import Segments
from shl_prepare import episodes, locations, motion_events
from shl_score import classification, observe, reference_at, terminal_motion, transitions
from collections import Counter


class ShlTest(unittest.TestCase):
    def test_archive_parts_allow_cross_boundary_reads(self):
        with TemporaryDirectory() as directory:
            path = Path(directory)
            (path / "test.001").write_bytes(b"abc")
            (path / "test.002").write_bytes(b"def")
            with io.BufferedReader(Segments([("test.001", 3), ("test.002", 3)], path)) as archive:
                archive.seek(2)
                self.assertEqual(archive.read(3), b"cde")
                self.assertEqual(archive.tell(), 5)
                archive.seek(-2, 2)
                self.assertEqual(archive.read(), b"ef")

    def test_episodes_merge_within_record_and_retain_unknown_labels(self):
        labels = [(100_000, 200_000, 6), (210_000, 230_000, 0), (290_000, 300_000, 6)]
        self.assertEqual(episodes(labels, 80_000, 310_000), [[80_000, 310_000]])
        self.assertIsNone(reference_at(labels, 205_000))
        self.assertEqual(reference_at(labels, 210_000), 0)

    def test_archive_units_and_missing_values(self):
        values = [b"1000.0000", b"1", b"2", b"3", b"4", b"5", b"6", b"NaN", b"NaN", b"NaN"]
        values += [b"0"] * 7 + [b"7", b"8", b"9", b"1013", b"0", b"0"]
        source = io.BytesIO(b" ".join(values) + b"\n")
        self.assertEqual(list(motion_events(source, [[1000, 1010]])),
                         [(0, 1000, [[1, 2, 3], [7, 8, 9], [4, 5, 6], None, 1013])])
        self.assertEqual(locations([b"1000 0 0 5 51 1 NaN", b"1001 0 0 NaN 51 1 3"], [[1000, 1010]]),
                         [[(1000, [5, 51, 1, None])]])

    def test_missing_predictions_reduce_coverage_and_recall(self):
        count = Counter()
        for reference, found in [(True, True), (True, None), (False, None), (False, True), (None, False)]:
            observe(count, reference, found)
        result = classification(count)
        self.assertEqual(result["coverage"], 0.5)
        self.assertEqual(result["recall"], 0.5)
        self.assertEqual(result["decided_recall"], 1.0)
        self.assertIsNone(terminal_motion({"moving": [], "stationary": []}, 1_000_000))

    def test_boundary_proxy_requires_stable_label_context(self):
        data = {t * 1_000_000: (t >= 10, t >= 12) for t in range(40)}
        counts, delays = transitions(data)
        self.assertEqual((counts["eligible"], counts["detected"], delays), (1, 1, [2]))
        data[9_000_000] = (None, False)
        self.assertEqual(transitions(data), (Counter(), []))


if __name__ == "__main__":
    unittest.main()
