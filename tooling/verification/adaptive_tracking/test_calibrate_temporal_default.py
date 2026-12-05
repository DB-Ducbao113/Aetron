import csv
import io
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from calibrate_temporal_default import epochs, metrics, predict


class TemporalDefaultVerification(unittest.TestCase):
    def test_sample_variance_and_original_fix_age(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / 'source.zip'
            with ZipFile(path, 'w') as z:
                z.writestr('advio-01/iphone/magnetometer.csv',
                           ''.join(f'{i+.2},{40 if i%2 == 0 else 60},0,0\n' for i in range(11)))
                z.writestr('advio-01/iphone/platform-locations.csv',
                           '0.5,0,0,5\n10.5,0,0,25\n')
            rows = list(epochs(path, '01'))
            self.assertIsNone(rows[8]['variance'])
            self.assertAlmostEqual(rows[9]['variance'], 1000 / 9)
            self.assertIsNone(rows[9]['accuracy'])
            self.assertEqual(rows[9]['fix_age'], 9.5)
            self.assertEqual(rows[10]['accuracy'], 25)
            self.assertEqual(rows[10]['fix_age'], .5)

    def test_joint_rules_and_uncertain_are_counted_as_misses(self):
        rows = [dict(truth=0, variance=100, accuracy=25, fix_age=0),
                dict(truth=1, variance=1, accuracy=5, fix_age=0),
                dict(truth=1, variance=100, accuracy=5, fix_age=0),
                dict(truth=0, variance=None, accuracy=25, fix_age=0)]
        result = metrics(rows, 10, 10)
        self.assertEqual(result['confusion'], [[1, 0, 1], [0, 1, 1]])
        self.assertEqual(result['accuracy'], .5)
        self.assertAlmostEqual(result['macro_f1'], 2 / 3)
        self.assertEqual(predict(dict(variance=100, accuracy=None, fix_age=None), 10, 10), 2)


if __name__ == '__main__':
    unittest.main()
