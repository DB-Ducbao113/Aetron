import unittest

from multisport import phone_index
from score_multisport import epoch_error, gap_metrics, reduce_accuracy


class EpochTests(unittest.TestCase):
    def test_nearest_fix_keeps_first_equal_distance_tie(self):
        earlier = [900_000, 'gps']
        later = [1_100_000, 'gps']
        nearest = [2_001_000, 'gps']
        self.assertEqual(phone_index([earlier, later, [2_100_000, 'gps'], nearest]),
                         {1000: earlier, 2000: nearest})

    def test_epoch_errors_use_common_outputs_and_gap_endpoints(self):
        ref = {
            'ref': {str(t * 1000): [0, 0] for t in range(7)},
            'pairs': {'0': 0, '6000': 6_000_000},
            'raw': {'0': [0, 0, 5, 0], '6000': [0, 0, 5, -1]},
            'fix_seconds': [[0, 0], [6_000_000, 6000]],
        }
        a = {'epochs': [[0, 0, 0, 0, 0], [6_000_000, 0, 0, 1, 6]]}
        b = {'epochs': [[0, None, None, 0, 0], [6_000_000, 0, 0, 2, 9]]}
        errors, gaps = epoch_error(ref, a, b)
        stats = reduce_accuracy(errors)
        self.assertEqual(stats['pre']['position_paired_epochs'], 1)
        self.assertEqual(stats['pre']['speed_mae_mps'], 1)
        self.assertEqual(stats['post']['speed_mae_mps'], 2)
        self.assertIsNone(stats['raw']['speed_mae_mps_on_raw_support'])
        self.assertEqual(gap_metrics(gaps)['post'], {'n': 1, 'mae_m': 9})


if __name__ == '__main__':
    unittest.main()
