"""Software verification of the real generated Dart bridge, not dataset scores."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from system_benchmark import engine, evaluation


class NativeRuntimeVerification(unittest.TestCase):
    def test_actual_shared_rules_ledger_and_speed_authority(self):
        def gps(t, speed=3):
            return dict(type='gps', timestamp_ms=t, latitude=0, longitude=0,
                        horizontal_accuracy_m=5, speed_mps=speed)
        def session(name, events):
            return dict(session_id=name, activity='running', events=events)
        base = [gps(i * 1000) for i in range(4)]
        co_timed_before = [e for i in range(4) for e in [
            dict(type='steps', timestamp_ms=i*1000, native_step_count=i*3), gps(i*1000)]]
        co_timed_after = [e for i in range(4) for e in [gps(i*1000),
            dict(type='steps', timestamp_ms=i*1000, native_step_count=i*3)]]
        cases = [session('speed', base), session('before', co_timed_before),
                 session('after', co_timed_after),
                 session('missing', [gps(i*1000, -1) for i in range(4)]),
                 session('pause', [gps(0), gps(1000),
                    dict(type='pause', timestamp_ms=1500), gps(2000),
                    dict(type='resume', timestamp_ms=2500), gps(3000), gps(4000)]),
                 session('outage', [gps(0), gps(1000), gps(10000), gps(11000), gps(12000)]),
                 session('rules', [dict(type='environment', timestamp_ms=i*1000,
                    magnetic_magnitude=50, gps_horizontal_accuracy_m=5,
                    gps_fix_age_seconds=0) for i in range(10)])]
        cases.extend([session('late', [gps(0), gps(1000), gps(2000), gps(1500), gps(3000)]),
                      session('ticker', [gps(t) for t in [500, 1500, 6600, 7600, 8600]])])
        # Direct batch is deliberate: verification of an editable candidate,
        # not revision-attributed scientific scoring before source freeze.
        outputs = engine._native_batch('full-thesis', cases, engine.ROOT)
        for actual, expected in zip(outputs[:5], [9, 9, 9, 0, 6]):
            self.assertAlmostEqual(actual['distance_m'], expected, places=10)
        self.assertAlmostEqual(outputs[5]['distance_m'], 6, places=10)
        self.assertEqual(outputs[3]['samples'][-1]['active_source'], 'unavailable')
        self.assertEqual(outputs[6]['samples'][-1]['environment'], 'outdoor')
        self.assertAlmostEqual(outputs[7]['distance_m'], 9, places=10)
        self.assertAlmostEqual(outputs[8]['distance_m'], 6, places=10)
        diagnostic = evaluation._source_audit({}, outputs[1])
        self.assertGreater(diagnostic['same_timestamp_distance_gain_n'], 0)
        self.assertEqual(diagnostic['confirmed_duplicate_distance_m'], 0)
        self.assertIsNone(diagnostic['suspected_duplicate_distance_m'])


if __name__ == '__main__':
    unittest.main()
