"""Quality is determined from observations, never from candidate errors."""
import unittest

from system_benchmark import quality_aware as q


class QualityAwareTest(unittest.TestCase):
    def session(self):
        return dict(dataset_id='example', session_id='one', activity='walking',
                    group_id='route', participant_id='person', channels={},
                    reference_provenance='independent fixture', sensor_provenance='software fixture',
                    truth={'distance_m': 10}, events=[
                        dict(type='gps', timestamp_ms=t, latitude=0, longitude=0,
                             horizontal_accuracy_m=3, speed_mps=1)
                        for t in (0, 1000, 2000)])

    def test_quality_ignores_engine_error(self):
        session = self.session()
        before = q.profile(session)
        session['output'] = {'error': 100000}
        self.assertEqual(before, q.profile(session))
        self.assertEqual('Q1', q.classify(before, 'gps_distance')[0])

    def test_gap_and_missing_accuracy_have_distinct_categories(self):
        session = self.session()
        session['events'][-1]['timestamp_ms'] = 12000
        self.assertEqual('Q2', q.classify(q.profile(session), 'gps_distance')[0])
        for event in session['events']:
            event['horizontal_accuracy_m'] = None
        self.assertEqual('Q3', q.classify(q.profile(session), 'gps_distance')[0])
        session['truth']['distance_m'] = None
        self.assertEqual('Q4', q.classify(q.profile(session), 'gps_distance')[0])

    def test_strong_reference_does_not_complete_missing_running_speed(self):
        session = self.session()
        session['activity'] = 'running'
        for event in session['events']:
            event['speed_mps'] = None
        self.assertEqual('Q3', q.classify(q.profile(session), 'gps_distance')[0])

    def test_stationary_has_no_mape_and_counts_band_denominator(self):
        rows = [dict(error_m=-2, ape_pct=20), dict(error_m=0, ape_pct=None)]
        result = q.distance_summary(rows)
        self.assertEqual(1, result['ape_n'])
        self.assertEqual({'5': 0, '10': 0, '15': 0, '20': 1}, result['ape_band_n'])
        self.assertEqual(-1, result['bias_m'])

    def test_conditional_accuracy_reports_decision_coverage(self):
        result = q.confusion_summary({'indoor': {'indoor': 1, 'uncertain': 3},
                                      'outdoor': {'outdoor': 1, 'indoor': 1}})
        self.assertAlmostEqual(0.5, result['decision_coverage'])
        self.assertAlmostEqual(2/3, result['conditional_accuracy'])
        self.assertAlmostEqual(1/3, result['accuracy'])

    def test_grouping_keeps_correlated_views_together(self):
        session = self.session()
        a = q.partition(session)
        session['session_id'] = 'another-view'
        self.assertEqual(a, q.partition(session))

    def test_single_gps_capture_cannot_be_complete(self):
        s = self.session()
        s['events'] = s['events'][:1]
        self.assertEqual('Q2', q.classify(q.profile(s), 'gps_distance')[0])

    def test_future_native_capture_is_not_complete(self):
        s = self.session()
        s['events'] = [dict(type='steps', timestamp_ms=100,
                            sensor_capture_timestamp_ms=100000, native_step_count=1)]
        self.assertEqual('Q2', q.classify(q.profile(s), 'native_capture')[0])

    def test_summarize_retains_within_group_error_and_engine_failures(self):
        recordings, results = [], []
        for ident, error in [('one', -10), ('two', 10)]:
            s = self.session()
            s['session_id'] = ident
            recordings.append(q.registry_record(s))
            for module in ('outdoor', 'coverage'):
                results.append(dict(dataset_id='example', session_id=ident, module=module,
                                    status='EVALUATED', metrics={'distance': {'errors': [error], 'mape_pct': 100}}))
        report = q.summarize(dict(engine_commit='x', run_id='y', results=results), dict(recordings=recordings))
        table = next(t for t in report['tables'] if t['group'] == 'B01')
        self.assertEqual(10, table['physical_group_errors']['mae_m'])
        self.assertEqual(10, table['physical_group_errors']['rmse_m'])
        results[0]['status'] = 'ENGINE_FAILURE'
        report = q.summarize(dict(engine_commit='x', run_id='y', results=results), dict(recordings=recordings))
        self.assertEqual(1, next(t for t in report['tables'] if t['group'] == 'B01')['failed_n'])

    def test_environment_missing_output_preserves_reference_denominator(self):
        s = self.session()
        s['dataset_id'] = 'advio'
        s['truth']['environment_labels'] = [dict(timestamp_ms=t, label='outdoor') for t in (0, 1000, 2000, 3000)]
        s['events'].append(dict(type='environment', timestamp_ms=0, magnetic_magnitude=10,
                                gps_horizontal_accuracy_m=3, gps_fix_age_seconds=0))
        registry = dict(recordings=[q.registry_record(s)])
        rows = [dict(dataset_id='advio', session_id='one', module=m, status='EVALUATED', metrics={}) for m in ('coverage', 'outdoor', 'environment')]
        rows[-1]['metrics'] = {'environment': {'confusion': {'outdoor': {'outdoor': 1}}, 'observed_n': 1, 'support': 4}}
        report = q.summarize(dict(engine_commit='x', run_id='y', results=rows), registry)
        table = next(t for t in report['tables'] if t['group'] == 'B03')
        self.assertEqual(4, table['output_coverage']['eligible'])
        self.assertEqual(3, table['pooled_epochs']['missing_output_n'])
        self.assertEqual(0.25, table['pooled_epochs']['decision_coverage'])


if __name__ == '__main__':
    unittest.main()
