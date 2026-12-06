"""Score saved application emissions against independent field-v1 references.

Unlike `run --field`, this never executes a host tracking engine. Application
JSON must identify recording/session, runtime SHA, source fingerprint, actual
export/video origin, evidence ID and exact whole-recording start_ms/end_ms.
Its `output` uses the existing evaluator snapshot schema. Optional label JSON
has recording_id, observer_id, evidence_id, independent_from_app=true,
clock_alignment and real timestamp_ms/label observations. All claims still
require review against the original private evidence. No physical data included.
"""
from __future__ import annotations
import argparse
from copy import deepcopy
import hashlib
import json
import math
from pathlib import Path
import re

from . import evaluation, field_evaluation as field, quality_aware


def evaluate(reference, application, labels=None):
    session = field.validate_field(reference)
    if session['activity'] == 'cycling' and not session['truth'].get('outdoor_reference_verified'):
        raise ValueError('Cycling requires an independently verified outdoor course')
    for key in ('recording_id', 'session_id'):
        if application.get(key) != session[key]:
            raise ValueError('Application/reference identity mismatch: '+key)
    for key, size in (('runtime_commit', 40), ('source_fingerprint', 64)):
        if not isinstance(application.get(key), str) or not re.fullmatch('[0-9a-f]{'+str(size)+'}', application[key]):
            raise ValueError('Missing full application identity: '+key)
    if application.get('origin') not in ('actual_saved_app_export', 'synchronized_screen_video'):
        raise ValueError('Actual application emissions are required')
    field._text(application.get('evidence_id'), 'application.evidence_id')
    start = field._integer(application.get('start_ms'), 'application.start_ms')
    end = field._integer(application.get('end_ms'), 'application.end_ms')
    if start != 0 or end != session['recording_duration_ms']:
        raise ValueError('Application totals must cover the exact referenced recording')
    output = deepcopy(application.get('output'))
    if not isinstance(output, dict) or not isinstance(output.get('samples'), list):
        raise ValueError('Application output snapshots are required')
    previous = -1
    for row in output['samples']:
        if not isinstance(row, dict):
            raise ValueError('Application snapshots must be objects')
        at = field._time(row.get('timestamp_ms'), 'application snapshot', session['recording_duration_ms'])
        if at < previous:
            raise ValueError('Application snapshots must be chronological')
        previous = at
    field._check_tree(output, 'application output')
    if (not output['samples'] or output['samples'][0]['timestamp_ms'] != 0 or
            output['samples'][-1]['timestamp_ms'] != end):
        raise ValueError('Actual start and terminal application snapshots are required')
    if 'duration_ms' in output and field._integer(output['duration_ms'], 'application duration_ms') != end:
        raise ValueError('Application duration contradicts referenced recording')
    terminal = output['samples'][-1]
    for key in ('distance_m', 'step_count'):
        if output.get(key) is not None:
            value = field._number(output[key], 'application.'+key)
            final = field._number(terminal.get(key), 'terminal.'+key)
            if not math.isclose(value, final, rel_tol=0, abs_tol=1e-6 if key == 'distance_m' else 0):
                raise ValueError('Application scalar and terminal total disagree: '+key)
    if labels is not None:
        if labels.get('recording_id') != session['recording_id'] or labels.get('independent_from_app') is not True:
            raise ValueError('Independent label recording custody is required')
        for key in ('observer_id', 'evidence_id', 'clock_alignment'):
            field._text(labels.get(key), 'labels.'+key)
        if labels['clock_alignment'].strip().lower() in ('unknown', 'none', 'unaligned', 'unsynchronized'):
            raise ValueError('Observed clock alignment is required')
        rows = labels.get('labels')
        if not isinstance(rows, list):
            raise ValueError('Independent labels must be a list')
        for row in rows:
            field._time(row.get('timestamp_ms'), 'observer label', session['recording_duration_ms'])
            if row.get('label') not in ('indoor', 'outdoor'):
                raise ValueError('Observer labels must name physical Indoor/Outdoor')
        session['truth']['environment_labels'] = deepcopy(rows)
    distance = evaluation.evaluate(session, output, 'outdoor')
    transitions = evaluation.evaluate(session, output, 'switching')
    environment = evaluation.evaluate(session, output, 'environment')
    if session['activity'] == 'cycling':
        unsupported = dict(status='NOT_SUPPORTED', reason='CYCLING_OUTDOOR_GPS_ONLY')
        distance['metrics']['steps'] = dict(unsupported)
        environment['metrics']['environment'] = dict(unsupported)
        transitions['metrics']['switching'] = dict(unsupported)
        transitions['metrics']['environment_transitions'] = dict(unsupported)
    return dict(recording_id=session['recording_id'], runtime_commit=application['runtime_commit'],
                source_fingerprint=application['source_fingerprint'],
                identity_basis='declared_export_identity_requires_build_and_evidence_review',
                evidence_kind='supplied_actual_application_emissions_no_host_replay',
                distance_scope='whole_recording_integrated_workout',
                distance=distance['metrics']['distance'], steps=distance['metrics']['steps'],
                environment=environment['metrics']['environment'],
                environment_decision_summary=quality_aware.confusion_summary(environment['metrics']['environment'].get('confusion', {})),
                environment_transitions=transitions['metrics']['environment_transitions'],
                source_transitions=transitions['metrics']['switching'],
                ownership_diagnostics=distance['diagnostics'], performance_target='NOT_DECLARED')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reference', type=Path, required=True)
    parser.add_argument('--application', type=Path, required=True)
    parser.add_argument('--labels', type=Path)
    parser.add_argument('--report', type=Path, required=True)
    args = parser.parse_args()
    if args.report.exists():
        raise FileExistsError('Never overwrite a field report')
    def read(path):
        return json.loads(path.read_text(), object_pairs_hook=field._no_duplicate_keys, parse_constant=field._no_nonfinite_constant)
    doc = evaluate(read(args.reference), read(args.application), read(args.labels) if args.labels else None)
    doc['input_sha256'] = {name: hashlib.sha256(path.read_bytes()).hexdigest() for name, path in
                           (('reference', args.reference), ('application', args.application), ('labels', args.labels)) if path is not None}
    args.report.write_text(json.dumps(doc, indent=2, allow_nan=False)+'\n')


if __name__ == '__main__':
    main()
