import unittest

import numpy as np

from calibrate_environment import metrics, predict


class EnvironmentCalibrationTests(unittest.TestCase):
    def test_abstentions_reduce_total_accuracy_and_macro_f1(self):
        result = metrics(np.array([0, 0, 1, 1]), np.array([0, 2, 1, 2]))
        self.assertEqual(result['accuracy'], .5)
        self.assertAlmostEqual(result['macro_f1'], 2 / 3)
        self.assertEqual(result['coverage'], .5)
        self.assertEqual(result['confusion'], [[1, 0, 1], [0, 1, 1]])

    def test_missing_daylight_is_not_synthesized_from_daytime_profile(self):
        rows = np.array([[80, 3000, np.nan, 0], [80, 3000, 1, 0], [30, np.nan, np.nan, 1]])
        parameters = {'magnetic_outdoor_max': 40, 'magnetic_indoor_min': 70, 'daylight_outdoor_lux': 2000}
        self.assertEqual(predict(rows, parameters).tolist(), [0, 2, 1])
        self.assertEqual(predict(rows, parameters, light_free=True).tolist(), [0, 0, 1])

    def test_class_absence_does_not_create_comparable_macro_score(self):
        self.assertIsNone(metrics(np.array([0, 0]), np.array([0, 0]))['macro_f1'])


if __name__ == '__main__':
    unittest.main()
