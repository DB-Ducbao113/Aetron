"""Constructed software cases only; no physical measurements."""
import unittest
from copy import deepcopy
from test_field_evaluation import field
from system_benchmark import observed_field as observed


class ObservedFieldTest(unittest.TestCase):
    def application(self):
        return dict(recording_id='record-1', session_id='trial-1', runtime_commit='a'*40,
                    source_fingerprint='b'*64, origin='synchronized_screen_video',
                    evidence_id='software-fixture-only', start_ms=0, end_ms=12000,
                    output=dict(distance_m=98, step_count=120, samples=[
                        dict(timestamp_ms=t, environment=e, distance_m=d, step_count=120 if t == 12000 else 0, active_source='gps')
                        for t, e, d in [(0, 'indoor', 0), (5000, 'outdoor', 40), (10000, 'indoor', 80), (12000, 'indoor', 98)]]))

    def test_scores_actual_supplied_outputs_without_replaying_engine(self):
        app = self.application()
        before = deepcopy(app)
        report = observed.evaluate(field(), app)
        self.assertEqual(before, app)
        self.assertEqual(-2.25, report['distance']['bias_m'])
        self.assertEqual([1.0], report['environment_transitions']['directions']['indoor_to_outdoor']['latencies_s'])
        self.assertEqual('NOT_SUPPORTED', report['source_transitions']['status'])

    def test_rejects_mismatched_record_and_partial_total(self):
        for key, value in [('recording_id', 'other'), ('end_ms', 9000), ('start_ms', False)]:
            app = self.application()
            app[key] = value
            with self.assertRaises(ValueError):
                observed.evaluate(field(), app)

    def test_labels_require_independent_custody_and_real_alignment(self):
        labels = dict(recording_id='record-1', observer_id='observer', evidence_id='fixture',
                      independent_from_app=True, clock_alignment='observed common start',
                      labels=[dict(timestamp_ms=0, label='indoor'), dict(timestamp_ms=5000, label='outdoor')])
        report = observed.evaluate(field(), self.application(), labels)
        self.assertEqual(1, report['environment']['accuracy'])
        labels['independent_from_app'] = False
        with self.assertRaises(ValueError):
            observed.evaluate(field(), self.application(), labels)

    def test_rejects_partial_emissions_and_conflicting_terminal_total(self):
        for kind in ('partial', 'duration', 'distance', 'steps'):
            app = self.application()
            if kind == 'partial':
                app['output']['samples'] = app['output']['samples'][:2]
            elif kind == 'duration':
                app['output']['duration_ms'] = 5000
            elif kind == 'distance':
                app['output']['samples'][-1]['distance_m'] = 500
            else:
                app['output']['samples'][-1]['step_count'] = 500
            with self.subTest(kind=kind), self.assertRaises(ValueError):
                observed.evaluate(field(), app)

    def test_cycling_requires_independently_observed_outdoor_course(self):
        reference = field()
        reference['activity'] = 'cycling'
        with self.assertRaises(ValueError):
            observed.evaluate(reference, self.application())

    def test_outdoor_cycling_does_not_score_pedestrian_or_environment_endpoints(self):
        reference = field()
        reference['activity'] = 'cycling'
        reference['references'].pop('transitions')
        reference['references']['scene'] = dict(measurement_method='observer_whole_recording',
            environment='outdoor', observer_id='observer', evidence_id='fixture', independent_from_app=True)
        report = observed.evaluate(reference, self.application())
        for key in ('environment', 'steps', 'source_transitions', 'environment_transitions'):
            self.assertEqual('NOT_SUPPORTED', report[key]['status'])
        self.assertEqual('EVALUATED', report['distance']['status'])


if __name__ == '__main__':
    unittest.main()
