"""Endpoint-specific quality/coverage views over the existing System Benchmark.

Never reads candidate results when classifying inputs. Raw observations stay in
the existing local store; only non-location source summaries are published.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import hashlib
import json
import math
from pathlib import Path
import statistics as st

from . import datasets, reporting

PROTOCOL = 'QUALITY_AWARE_SYSTEM_BENCHMARK_PROTOCOL.md'
GROUPS = dict(B01='GPS Tracking', B02='Native Pedometer Fallback',
              B03='Environment Classification', B04='Adaptive Source Switching',
              B05='Integrated Workout Tracking', B06='System Reliability')


def number(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


def partition(session):
    if session.get('source_country'):
        # Simultaneous wheel walks can cross participants within a country.
        return 'development-fit' if session['source_country'] == 'UK' else 'development-validation'
    key = str(session.get('participant_id') or session.get('group_id') or session['session_id'])
    value = int(hashlib.sha256(key.encode()).hexdigest(), 16) % 3
    return 'development-validation' if value == 0 else 'development-fit'


def profile(session):
    events = session['events']
    gps = [e for e in events if e['type'] == 'gps']
    steps = [e for e in events if e['type'] == 'steps']
    times = [e.get('timestamp_ms') for e in gps if number(e.get('timestamp_ms'))]
    deltas = [b-a for a, b in zip(times, times[1:])]
    positive = [d / 1000 for d in deltas if d > 0]
    accuracies = [e['horizontal_accuracy_m'] for e in gps
                  if number(e.get('horizontal_accuracy_m')) and e['horizontal_accuracy_m'] > 0]
    coords = sum(number(e.get('latitude')) and number(e.get('longitude')) and
                 abs(e['latitude']) <= 90 and abs(e['longitude']) <= 180 for e in gps)
    speeds = sum(number(e.get('speed_mps')) and e['speed_mps'] >= 0 for e in gps)
    magnetic = sum(number(e.get('magnetic_magnitude')) or
                   isinstance(e.get('magnetometer'), list) and
                   len(e['magnetometer']) == 3 and all(map(number, e['magnetometer'])) for e in events)
    quality = sum(number(e.get('gps_horizontal_accuracy_m')) and
                  number(e.get('gps_fix_age_seconds')) for e in events)
    truth = session['truth']
    captures = [e.get('sensor_capture_timestamp_ms') for e in steps]
    native_invalid = sum(number(c) and (c < 0 or not number(e.get('timestamp_ms')) or c > e['timestamp_ms'])
                         for e, c in zip(steps, captures))
    valid_captures = [c for c in captures if number(c)]
    native_invalid += sum(b < a for a, b in zip(valid_captures, valid_captures[1:]))
    counts = [e['native_step_count'] for e in steps if number(e.get('native_step_count'))]
    magnetic_times = [e['timestamp_ms'] for e in events if number(e.get('timestamp_ms')) and
                      (number(e.get('magnetic_magnitude')) or isinstance(e.get('magnetometer'), list))]
    magnetic_epochs = sorted({int(t // 1000) for t in magnetic_times})
    return dict(gps_n=len(gps), native_observation_n=len(steps), events_n=len(events),
                gps_timed_n=len(times), gps_nonmonotonic_n=sum(d <= 0 for d in deltas),
                gps_median_interval_s=st.median(positive) if positive else None,
                gps_max_gap_s=max(positive) if positive else None,
                gps_gap_over_5s_n=sum(d > 5 for d in positive),
                accuracy_n=len(accuracies), accuracy_median_m=st.median(accuracies) if accuracies else None,
                accuracy_max_m=max(accuracies) if accuracies else None,
                coordinate_n=coords, observed_speed_n=speeds,
                native_capture_timed_n=sum(number(e.get('sensor_capture_timestamp_ms')) for e in steps),
                native_capture_invalid_n=native_invalid,
                native_counter_reset_n=sum(b < a for a, b in zip(counts, counts[1:])),
                native_distance_n=sum(number(e.get('native_distance_m')) for e in steps),
                magnetic_observation_n=magnetic, magnetic_epoch_n=len(magnetic_epochs),
                magnetic_gap_n=sum(b-a > 1 for a, b in zip(magnetic_epochs, magnetic_epochs[1:])),
                environment_quality_age_n=quality,
                environment_timed_n=sum(e['type'] == 'environment' and number(e.get('timestamp_ms')) for e in events),
                independent_distance_reference=number(truth.get('distance_m')),
                independent_step_reference=number(truth.get('steps')),
                environment_label_n=len(truth.get('environment_labels', [])),
                environment_label_counts=dict(Counter(str(r.get('label', r.get('environment', ''))).lower() for r in truth.get('environment_labels', []))),
                independent_transition_n=len(truth.get('transitions', [])),
                mixed_distance_reference=False, fallback_distance_reference=False,
                activity=session['activity'])


def classify(p, endpoint):
    if endpoint == 'gps_distance' or endpoint == 'stationary':
        if not p['independent_distance_reference']:
            return 'Q4', 'NO_INDEPENDENT_DISTANCE_REFERENCE'
        required = [p['gps_n'], p['coordinate_n'], p['accuracy_n'], p['gps_timed_n']]
        if p['activity'] == 'running':
            required.append(p['observed_speed_n'])
        if not all(required):
            return 'Q3', 'MISSING_REQUIRED_GPS_CHANNEL'
        limit = 42 if p['activity'] == 'running' else 50
        if (p['gps_n'] < 2 or min(required) < p['gps_n'] or p['gps_nonmonotonic_n'] or
                p['gps_gap_over_5s_n'] or (p['gps_median_interval_s'] or 0) > 2 or
                p['accuracy_max_m'] > limit):
            return 'Q2', 'DEGRADED_GPS_OBSERVATIONS'
        return 'Q1', 'OBSERVED_GPS_AND_SCOPED_REFERENCE'
    if endpoint == 'step_count':
        if not p['independent_step_reference']:
            return 'Q4', 'NO_INDEPENDENT_STEP_REFERENCE'
        return ('Q1', 'SCOPED_HARDWARE_REFERENCE_DEVICE_TOTAL') if p['native_observation_n'] else ('Q3', 'NATIVE_COUNTER_ABSENT')
    if endpoint == 'environment':
        if not p['environment_label_n']:
            return 'Q4', 'NO_ENVIRONMENT_LABEL'
        temporal = p['magnetic_observation_n'] and (p['environment_timed_n'] or p['gps_timed_n'])
        quality = p['environment_quality_age_n'] or p['accuracy_n']
        if not temporal or not quality:
            return 'Q3', 'MISSING_TEMPORAL_MAGNETIC_OR_GPS_QUALITY'
        if (p['magnetic_epoch_n'] < 10 or p['magnetic_gap_n'] or
                p['gps_gap_over_5s_n'] or p['gps_nonmonotonic_n']):
            return 'Q2', 'SPARSE_OR_INTERRUPTED_TEMPORAL_FEATURES'
        return 'Q1', 'SCOPED_MAGNETIC_AND_GPS_QUALITY_OBSERVATIONS'
    if endpoint in ('switching', 'integrated', 'fallback_distance'):
        return 'Q4', 'NO_MATCHED_INDEPENDENT_' + endpoint.upper() + '_REFERENCE'
    if endpoint == 'native_capture':
        if not p['native_observation_n'] or not p['native_capture_timed_n']:
            return 'Q3', 'NO_NATIVE_CAPTURE_TIMESTAMPS'
        if p['native_capture_invalid_n'] or p['native_counter_reset_n'] or p['native_capture_timed_n'] < p['native_observation_n']:
            return 'Q2', 'PARTIAL_NATIVE_CAPTURE_TIMESTAMPS'
        return 'Q1', 'CAPTURE_TIMESTAMPS_OBSERVED_NOT_ACCURACY'
    return 'Q3' if not p['gps_n'] and not p['native_observation_n'] else 'Q2', 'OBSERVED_INPUT_DIAGNOSTICS_ONLY'


def registry_record(session):
    p = profile(session)
    endpoints = [('B06', 'execution', 'coverage')]
    if session['activity'] != 'stationary' and (p['gps_n'] or session['dataset_id'] == 'caramaschi'):
        endpoints.append(('B01', 'gps_distance', 'outdoor'))
    if p['native_observation_n'] or session['dataset_id'] == 'oxford-wpd':
        endpoints += [('B02', 'step_count', 'steps'), ('B02', 'native_capture', 'coverage'),
                      ('B02', 'fallback_distance', 'indoor')]
    if session['dataset_id'] in ('advio', 'shl-running', 'ciod', 'har-pmd'):
        endpoints.append(('B03', 'environment', 'environment'))
    if p['gps_n'] and p['native_observation_n']:
        endpoints.append(('B04', 'switching', 'switching'))
    if session['dataset_id'] == 'nantes-mixed':
        endpoints.append(('B05', 'integrated', 'indoor'))
    if session['activity'] == 'stationary':
        endpoints.append(('B06', 'stationary', 'stationary'))
    return {**{k: session.get(k) for k in ('dataset_id', 'session_id', 'activity', 'group_id',
                                          'participant_id', 'device_id', 'recording_id', 'reference_tier')},
            'partition': partition(session), 'observations': p,
            'source_country': session.get('source_country'),
            'reference_provenance': session['reference_provenance'],
            'sensor_provenance': session['sensor_provenance'],
            'endpoints': [dict(group=g, endpoint=e, module=m, quality=classify(p, e)[0],
                               reason=classify(p, e)[1]) for g, e, m in endpoints]}


def distance_summary(rows):
    errors = [r['error_m'] for r in rows if number(r.get('error_m'))]
    ape = sorted(r['ape_pct'] for r in rows if number(r.get('ape_pct')))
    return dict(n=len(errors), mae_m=st.mean(map(abs, errors)) if errors else None,
                rmse_m=math.sqrt(st.mean(e*e for e in errors)) if errors else None,
                bias_m=st.mean(errors) if errors else None,
                mape_pct=st.mean(ape) if ape else None, ape_n=len(ape),
                ape_distribution=dict(min=ape[0], median=st.median(ape),
                                      p90=ape[math.ceil(.9*len(ape))-1], max=ape[-1]) if ape else None,
                ape_band_fraction={str(b): sum(a <= b for a in ape)/len(ape) if ape else None for b in (5, 10, 15, 20)},
                ape_band_n={str(b): sum(a <= b for a in ape) for b in (5, 10, 15, 20)})


def confusion_summary(confusion):
    labels = ('indoor', 'outdoor')
    c = {a: {b: confusion.get(a, {}).get(b, 0) for b in (*labels, 'uncertain', 'missing')} for a in labels}
    n = sum(sum(r.values()) for r in c.values())
    decided = sum(c[a][b] for a in labels for b in labels)
    correct = sum(c[a][a] for a in labels)
    classes = {}
    for a in labels:
        tp, support = c[a][a], sum(c[a].values())
        predicted = sum(c[b][a] for b in labels)
        denom = support + predicted
        classes[a] = dict(support=support, precision=tp/predicted if predicted else None,
                          recall=tp/support if support else None, f1=2*tp/denom if denom else None)
    f1 = [v['f1'] for v in classes.values() if v['f1'] is not None]
    return dict(confusion=c, reference_n=n, decision_n=decided,
                accuracy=correct/n if n else None, macro_f1=st.mean(f1) if f1 else None,
                decision_coverage=decided/n if n else None,
                uncertain_rate=sum(c[a]['uncertain'] for a in labels)/n if n else None,
                missing_output_n=sum(c[a]['missing'] for a in labels),
                conditional_accuracy=correct/decided if decided else None, per_class=classes)


def summarize(run, registry):
    lookup = {(r['dataset_id'], r['session_id'], r['module']): r for r in run['results']}
    expected = {(r['dataset_id'], r['session_id']) for r in registry['recordings']}
    actual = {(r['dataset_id'], r['session_id']) for r in run['results']}
    if expected != actual:
        raise ValueError('Quality registry and execution rosters differ')
    strata = defaultdict(list)
    details = []
    for r in registry['recordings']:
        for e in r['endpoints']:
            source = lookup.get((r['dataset_id'], r['session_id'], e['module']))
            if source is None:
                raise ValueError('Missing benchmark module in run')
            # Quality Q4 accuracy cells cannot inherit an execution-success label.
            status = 'NOT_SUPPORTED' if e['quality'] == 'Q4' else source['status']
            if e['endpoint'] == 'native_capture' and e['quality'] == 'Q3':
                status = 'UNAVAILABLE'
            metrics = source.get('metrics', {})
            distance = metrics.get('distance' if e['endpoint'] != 'step_count' else 'steps', {})
            errors = distance.get('errors', [])
            row = dict(dataset_id=r['dataset_id'], session_id=r['session_id'],
                       group_id=r['group_id'], activity=r['activity'], partition=r['partition'], **e,
                       reference_labels=r['observations']['environment_label_counts'],
                       status=status, error_m=errors[0] if errors and status == 'EVALUATED' else None,
                       execution_status=lookup[(r['dataset_id'], r['session_id'], 'coverage')]['status'],
                       original_module_status=source['status'],
                       ape_pct=distance.get('mape_pct') if status == 'EVALUATED' else None,
                       gps_admission=metrics.get('gps_observation_admission'),
                       environment=metrics.get('environment') if e['endpoint'] == 'environment' else None,
                       diagnostics=source.get('diagnostics', {}) if e['endpoint'] in ('execution', 'stationary') else None)
            details.append(row)
            strata[(e['group'], e['endpoint'], r['dataset_id'], r['activity'], e['quality'])].append(row)
    tables = []
    for key, rows in sorted(strata.items()):
        g, endpoint, dataset, activity, quality = key
        evaluated = [r for r in rows if r['status'] == 'EVALUATED']
        item = dict(group=g, endpoint=endpoint, dataset_id=dataset, activity=activity, quality=quality,
                    applicable_n=len(rows), reference_sufficient_n=sum(r['quality'] != 'Q4' and endpoint not in ('execution', 'native_capture') for r in rows),
                    executed_n=sum(lookup[(r['dataset_id'], r['session_id'], 'coverage')]['status'] == 'EVALUATED' for r in rows),
                    evaluated_eligible_n=len(evaluated), valid_output_n=len(evaluated),
                    not_supported_n=sum(r['status'] == 'NOT_SUPPORTED' for r in rows),
                    not_tested_n=sum(r['status'] == 'NOT_TESTED' for r in rows),
                    unavailable_n=sum(r['status'] == 'UNAVAILABLE' for r in rows),
                    failed_n=sum(r['original_module_status'] in ('FAILED', 'ENGINE_FAILURE') or r['execution_status'] in ('FAILED', 'ENGINE_FAILURE') for r in rows),
                    evaluation_coverage=len(evaluated)/len(rows),
                    target_attainment='NOT_DECLARED', target_met_n=None, target_not_met_n=None,
                    physical_group_n=len({r['group_id'] for r in rows}))
        if endpoint in ('gps_distance', 'step_count', 'stationary'):
            item['recording_view_errors'] = distance_summary(evaluated)
            groups = defaultdict(list)
            for r in evaluated:
                groups[r['group_id']].append(r)
            grouped = [dict(error_m=st.mean(x['error_m'] for x in v if number(x['error_m'])),
                            ape_pct=st.mean(x['ape_pct'] for x in v if number(x['ape_pct'])) if any(number(x['ape_pct']) for x in v) else None)
                       for v in groups.values() if any(number(x['error_m']) for x in v)]
            item['physical_group_errors'] = distance_summary(grouped)
            if grouped:
                item['physical_group_errors']['mae_m'] = st.mean(st.mean(abs(x['error_m']) for x in v if number(x['error_m'])) for v in groups.values())
                item['physical_group_errors']['rmse_m'] = math.sqrt(st.mean(st.mean(x['error_m']**2 for x in v if number(x['error_m'])) for v in groups.values()))
            item['grouping_scope'] = 'legacy per-track IDs; simultaneous cross-participant walks unverified' if dataset == 'caramaschi' else 'existing adapter physical group, correlated device/reference views clustered'
            item['error_unit'] = 'steps' if endpoint == 'step_count' else 'm'
            admission = [r['gps_admission'] for r in rows if r.get('gps_admission')]
            item['gps_observation_admission'] = {k: sum(x.get(k, 0) for x in admission) for k in ('accepted_n', 'rejected_n', 'total_n')}
            item['output_coverage'] = dict(valid=len(evaluated), eligible=len(rows)-item['not_supported_n'],
                                           unit='whole-recording/reference-device output; not time coverage')
        if endpoint == 'environment':
            c = {a: Counter() for a in ('indoor', 'outdoor')}
            for row in rows:
                for a, predictions in (row['environment'] or {}).get('confusion', {}).items():
                    c[a].update(predictions)
                for a in c:
                    observed = sum((row['environment'] or {}).get('confusion', {}).get(a, {}).values())
                    c[a]['missing'] += max(0, row['reference_labels'].get(a, 0)-observed)
            item['pooled_epochs'] = confusion_summary(c)
            envs = [r['environment'] for r in rows if r['environment']]
            item['output_coverage'] = dict(valid=sum(x.get('observed_n', 0) for x in envs), eligible=sum(sum(r['reference_labels'].values()) for r in rows), unit='labeled epochs with matched output including abstentions')
            item['unmatched_output_n'] = item['output_coverage']['eligible']-item['output_coverage']['valid']
            item['legacy_confusion_note'] = 'Original scorer can encode unmatched outputs as uncertain; output coverage separately counts actual matched emissions. Explicit missing column identifies absent confusion rows only.'
        if endpoint == 'step_count':
            for name in ('recording_view_errors', 'physical_group_errors'):
                for metric in ('mae', 'rmse', 'bias'):
                    item[name][metric+'_steps'] = item[name].pop(metric+'_m')
        tables.append(item)
    for row in details:
        if row['endpoint'] == 'step_count':
            row['error_steps'] = row.pop('error_m')
    return dict(protocol=PROTOCOL, designation='EXPOSED_DEVELOPMENT', engine_commit=run['engine_commit'],
                run_id=run['run_id'], registry_sha256=reporting.sha256_json(registry),
                input_dataset_manifest_hash=run.get('dataset_manifest_hash'),
                original_full_scope=dict(source_units=len(actual), module_attempts=len(run['results']), status_counts=dict(Counter(r['status'] for r in run['results']))),
                tables=tables, recording_endpoints=details)


def markdown(doc):
    def fmt(x):
        return f'{x:.4f}' if number(x) else str(x) if x is not None else 'NOT_SUPPORTED'
    lines = ['# Quality-Aware System Benchmark results', '',
             '**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**', '',
             f"Runtime `{doc['engine_commit']}`; run `{doc['run_id']}`. EXPOSED_DEVELOPMENT.",
             f"Fixed registry `{doc['registry_sha256']}`. Existing full-scope results retained: {doc['original_full_scope']}.", '',
             'Execution, references, output and accuracy are separate axes. Failures can overlap unsupported endpoints. Targets are NOT_DECLARED where no justified threshold exists. Group errors average absolute/squared errors within groups before equal-group aggregation. Caramaschi groups are legacy track IDs, not established independent physical walks.', '',
             '| Group / endpoint | Dataset / activity | Quality | Applicable | Sufficient reference | Successful replay | Evaluated / valid | Unsupported / not tested / failure | MAE / RMSE / MAPE / bias |',
             '|---|---|---|---:|---:|---:|---|---|---|']
    for t in doc['tables']:
        e = t.get('physical_group_errors', {})
        unit = 'steps' if t['endpoint'] == 'step_count' else 'm'
        values = '/'.join(fmt(e.get(k)) for k in ('mae_'+unit, 'rmse_'+unit, 'mape_pct', 'bias_'+unit)) if e else 'descriptive / NOT_SUPPORTED'
        lines.append(f"| {t['group']} {t['endpoint']} | {t['dataset_id']} / {t['activity']} | {t['quality']} | {t['applicable_n']} | {t['reference_sufficient_n']} | {t['executed_n']} | {t['evaluated_eligible_n']} / {t['valid_output_n']} | {t['not_supported_n']} / {t['not_tested_n']} / {t['failed_n']} | {values} |")
    lines += ['', '## Recording-view APE distributions', '', '| Dataset / quality | Eligible positive reference outputs | ≤5% | ≤10% | ≤15% | ≤20% | Min / median / p90 / max APE % |', '|---|---:|---|---|---|---|---|']
    for t in doc['tables']:
        if t['endpoint'] != 'gps_distance':
            continue
        e = t['recording_view_errors']
        bands = [f"{e['ape_band_n'][str(b)]} ({fmt(100*e['ape_band_fraction'][str(b)]) if e['ape_n'] else 'N/A'}%)" for b in (5, 10, 15, 20)]
        dist = '/'.join(fmt((e['ape_distribution'] or {}).get(k)) for k in ('min', 'median', 'p90', 'max'))
        lines.append(f"| {t['dataset_id']} / {t['quality']} | {e['ape_n']} | " + ' | '.join(bands) + f' | {dist} |')
    lines += ['', '## Environment: pooled labeled epochs (not independent trials)', '', '| Dataset / quality | Accuracy | Macro F1 | Decision coverage | Conditional accuracy | Uncertain | Matched outputs / reference opportunities |', '|---|---|---|---|---|---|---|']
    for t in doc['tables']:
        if t['endpoint'] == 'environment':
            e = t['pooled_epochs']
            values = [fmt(e[k]) for k in ('accuracy', 'macro_f1', 'decision_coverage', 'conditional_accuracy', 'uncertain_rate')]
            c = t['output_coverage']
            lines.append(f"| {t['dataset_id']} / {t['quality']} | " + ' | '.join(values) + f" | {c['valid']} / {c['eligible']} |")
    lines += ['', 'Confusion matrices, class precision/recall, recording endpoints, grouping, GPS admission and all unavailable values remain in the companion JSON. Admission is not time/distance coverage. No independent Running/fallback/mixed-route accuracy or physical latency is manufactured. Physical Field Evaluation is NOT_TESTED.', '']
    return '\n'.join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    reg = sub.add_parser('registry')
    reg.add_argument('--data-root', type=Path, required=True)
    reg.add_argument('--output', type=Path, required=True)
    rep = sub.add_parser('report')
    rep.add_argument('--registry', type=Path, required=True)
    rep.add_argument('--run', type=Path, required=True)
    rep.add_argument('--output', type=Path, required=True)
    rep.add_argument('--markdown', type=Path)
    args = parser.parse_args()
    if args.output.exists():
        raise FileExistsError('Use a new output path; never overwrite sealed evidence')
    if getattr(args, 'markdown', None) and args.markdown.exists():
        raise FileExistsError('Use a new Markdown report path')
    if args.command == 'registry':
        recordings = []
        for dataset_id in datasets.DATASET_IDS:
            countries = {}
            if dataset_id == 'caramaschi':
                from zipfile import ZipFile
                with ZipFile(args.data_root / 'caramaschi_dryad_2024/Data.zip') as archive:
                    countries = {r['testName']: r['country'] for r in datasets.dryad.rows(archive, 'data/metadata_tracks.csv')}
            records = []
            for s in datasets.iter_sessions(args.data_root, dataset_id):
                s['source_country'] = countries.get(s['session_id'])
                records.append(registry_record(s))
            recordings.extend(records)
            print(dataset_id, len(records), flush=True)
        doc = dict(protocol=PROTOCOL, designation='EXPOSED_DEVELOPMENT', recordings=recordings)
    else:
        doc = summarize(reporting.read_run(args.run.parent), json.loads(args.registry.read_text()))
        doc['input_run_sha256'] = hashlib.sha256(args.run.read_bytes()).hexdigest()
        doc['protocol_sha256'] = hashlib.sha256((datasets.ROOT / 'docs/research' / PROTOCOL).read_bytes()).hexdigest()
        doc['reporting_source_sha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(doc, indent=2, allow_nan=False)+'\n')
    if getattr(args, 'markdown', None):
        args.markdown.write_text(markdown(doc))


if __name__ == '__main__':
    main()
