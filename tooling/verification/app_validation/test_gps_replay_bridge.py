"""Synthetic tests: no empirical dataset or runtime scoring."""
import copy
import unittest
from gps_replay_bridge import rows_from_replay


class BridgeTest(unittest.TestCase):
    def setUp(self):
        self.raw = {'activity': 'cycling', 'reference_roles': ['GNSSPhaseMeasuredRTK'],
                    'skipped_sessions': ['missing'], 'sessions': [
                        {'session': 'a', 'reference_distance_m': 1000,
                         'local_saved_distance_m': 1020}]}
        self.worker = copy.deepcopy(self.raw)
        self.worker['sessions'][0]['distance_m'] = {'local_saved': 1020, 'worker_final': 1021}

    def test_actual_shape_and_missing_channels(self):
        row, = rows_from_replay(self.raw, self.worker)
        self.assertEqual(row, {'route_id': 'a', 'reference_distance_m': 1000.,
                               'aetron_recorded_distance_m': 1020., 'worker_distance_m': 1021.})

    def test_no_worker(self):
        self.assertNotIn('worker_distance_m', rows_from_replay(self.raw)[0])

    def test_duplicate(self):
        self.raw['sessions'] *= 2
        with self.assertRaises(ValueError):
            rows_from_replay(self.raw)

    def test_membership(self):
        self.worker['sessions'][0]['session'] = 'b'
        with self.assertRaises(ValueError):
            rows_from_replay(self.raw, self.worker)

    def test_reference_roles(self):
        self.worker['reference_roles'] = ['other']
        with self.assertRaises(ValueError):
            rows_from_replay(self.raw, self.worker)

    def test_worker_custody(self):
        self.worker['sessions'][0]['distance_m']['local_saved'] = 999
        with self.assertRaises(ValueError):
            rows_from_replay(self.raw, self.worker)

    def test_zero_reference_retained(self):
        self.raw['sessions'][0]['reference_distance_m'] = 0
        self.assertEqual(rows_from_replay(self.raw)[0]['reference_distance_m'], 0)

    def test_invalid_numbers(self):
        for value in (float('nan'), float('inf'), -1, True, '10'):
            with self.subTest(value=value), self.assertRaises(ValueError):
                self.raw['sessions'][0]['local_saved_distance_m'] = value
                rows_from_replay(self.raw)


if __name__ == '__main__':
    unittest.main()
