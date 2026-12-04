"""Synthetic adapter contracts for the P0-derived GNSS input formats."""

import math
import unittest

from prepare_pedroam_reference import location_epochs, reference_spans
from prepare_tu_wien_bike_reference import phone_rows, reference_rows


class GnssInputContracts(unittest.TestCase):
    def test_pedroam_chooses_closest_valid_fix_and_splits_truth_at_gaps(self):
        def fix(stamp, lat, accuracy="2"):
            return dict(time=str(stamp), latitude=lat, longitude="106.7",
                        altitude="12", speed="0", horizontalAccuracy=accuracy,
                        bearing="-1", bearingAccuracy="-1")

        selected = location_epochs([
            fix(1_200_000_000, "11"),
            fix(980_000_000, "10.8"),
            fix(1_020_000_000, "12"),
            fix(1_000_000_000, "13", "-1"),
            fix(2_000_000_000, "NaN"),
        ])
        self.assertEqual(selected, {1: (20_000_000, (10.8, 106.7, 12, 0, 2, -1, -1),
                                       980_000_000)})

        def truth(second, valid):
            return dict(observation_utc_seconds=str(second), gt_valid=valid,
                        gt_latitude="11", gt_longitude="107")

        spans = list(reference_spans([
            truth(1, "true"), truth(2, "false"), truth(3, "true"), truth(5, "true"),
        ]))
        self.assertEqual([[row[0] for row in span] for span in spans], [[1], [3], [5]])

    def test_tu_wien_keeps_source_stamp_and_converts_reference_frame_and_clock(self):
        phone = b"""Fix,FLP,48,16,200,0,2,90,2005,,3
Fix,GPS,48,16,200,8,2,90,1000,,3
Fix,FLP,48,16,200,,2,,1020,,
Fix,FLP,48,16,200,0,2,90,1980,,3
Fix,FLP,91,16,200,0,2,90,1000,,3
"""
        fixes = phone_rows(phone, "FLP")
        self.assertEqual([(row[0], row[4], row[-1]) for row in fixes],
                         [(1000, -1, 1020), (2000, 0, 2005)])
        reference = (
            "Date/Time\tWGS84 Cartesian X [m]\tWGS84 Cartesian Y [m]\t"
            "WGS84 Cartesian Z [m]\tPoint Role\n"
            "01.01.2026 01:00:00\t6378137\t0\t0\tFixed RTK\n"
        ).encode()
        (stamp, lat, lon, role), = reference_rows(reference)
        self.assertEqual(stamp, 1767225600000)
        self.assertTrue(math.isclose(lat, 0, abs_tol=1e-12))
        self.assertTrue(math.isclose(lon, 0, abs_tol=1e-12))
        self.assertEqual(role, "GNSSPhaseMeasuredRTK")


if __name__ == "__main__":
    unittest.main()
