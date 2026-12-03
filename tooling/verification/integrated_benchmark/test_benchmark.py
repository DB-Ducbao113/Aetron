import math
import unittest

from dataset import normalized, stream_audit
from score import common_rows, measurements


class DatasetTests(unittest.TestCase):
    def test_runtime_input_excludes_wheel_and_app_outputs(self):
        data = {
            "positions": [
                {"ms": "-1", "latitude": "1", "longitude": "2"},
                {"ms": "0", "latitude": "1", "longitude": "2", "confInterval": "9"},
            ],
            "motion": [{"ms": "0", "accelWithGX": "0", "accelWithGY": "2", "accelWithGZ": "9",
                        "rotRateAlpha": "180", "rotRateBeta": "0", "rotRateGamma": "0"}],
            "steps": [{"ms": "10", "steps": "2", "endDate": "8", "distance": "999"}],
            "reference_cont_distance": [{"ms": "0", "distance": "999"}],
        }
        events = normalized(data, 10000)
        self.assertEqual([row[:2] for row in events], [[0, "gps"], [0, "imu"], [10000, "steps"]])
        self.assertEqual(events[0], [0, "gps", 1, 2, 9, None, None, None])
        self.assertEqual(events[1], [0, "imu", [0, 2, 9], None, [0, 0, math.pi]])
        self.assertEqual(events[2], [10000, "steps", 2, 8000])

    def test_timing_audit_retains_missing_duplicate_and_reverse_counts(self):
        result = stream_audit([-2000, None, 8000, 1000, 8000, 20000], 12000, 5000)
        self.assertEqual(result["negative_time"], 1)
        self.assertEqual(result["missing_time"], 1)
        self.assertEqual(result["after_end"], 1)
        self.assertEqual(result["duplicate_time"], 1)
        self.assertEqual(result["reversals"], 1)
        self.assertEqual(result["gap_s_including_edges"], 0.007)


class ScoreTests(unittest.TestCase):
    def test_errors_and_limits_preserve_sign_and_reference_scale(self):
        result = measurements([(100, 80), (200, 210)])
        self.assertEqual(result["bias_m"], -5)
        self.assertEqual(result["mae_m"], 15)
        self.assertEqual(result["rmse_m"], math.sqrt(250))
        self.assertEqual(result["mape_pct"], 12.5)
        self.assertAlmostEqual(result["loa_m"][1], -5 + 1.96 * math.sqrt(450))
        self.assertIsNone(measurements([(100, 100)])["loa_m"])

    def test_common_support_keeps_zero_and_omits_failed_saves(self):
        empty = {"pre": {}, "post": {"client": {"distance_m": 20}}}
        zero = {"pre": {"client": {"distance_m": 0}}, "post": {"client": {"distance_m": 20}}}
        self.assertEqual(common_rows([empty, zero], ("pre_client", "post_client")), [zero])


if __name__ == "__main__":
    unittest.main()
