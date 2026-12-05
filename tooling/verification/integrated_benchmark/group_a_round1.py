"""Fixed-cohort Group A diagnostics; immutable frozen development inputs only."""
import argparse
from collections import Counter
from contextlib import ExitStack
from hashlib import sha256 as digest
import json
from pathlib import Path
from unittest.mock import patch

from dataset import sha256
from final_replay import ApplicationReplay, application_local_directory
from replay import CORE, HERE, RECORD, TEST, dart_import, edit, replace, run

RESEARCH = HERE.parents[2] / 'docs/research'
DATASETS = {'Caramaschi', 'TuWienWalk', 'PedROAM', 'TuWienBike', 'Hervanta', 'ULISS'}
WITNESS = CORE + 'final_replay_witness.dart'


def prepare(source, output):
    expected = json.loads((RESEARCH / 'benchmark_1a_coordinated_final_20261205.json').read_text())
    manifest = json.loads((source / 'input_manifest.json').read_text())
    for filename, key in [('sensor-input.jsonl', 'input_sha256'), ('reference.json', 'reference_sha256')]:
        if sha256(source / filename) != expected['manifest'][key] or manifest[key] != expected['manifest'][key]:
            raise ValueError('Frozen development archive hash mismatch: ' + filename)
    reference = json.loads((source / 'reference.json').read_text())
    chosen = {key: value for key, value in reference.items() if value['dataset'] in DATASETS}
    output.mkdir(parents=True, exist_ok=True)
    with (source / 'sensor-input.jsonl').open() as incoming, (output / 'sensor-input.jsonl').open('w') as target:
        for line in incoming:
            if json.loads(line)['id'] in chosen:
                target.write(line)
    (output / 'reference.json').write_text(json.dumps(chosen, allow_nan=False))
    details = {'parent_input_sha256': manifest['input_sha256'], 'input_sha256': sha256(output / 'sensor-input.jsonl'),
               'reference_sha256': sha256(output / 'reference.json'), 'ids': sorted(chosen),
               'windows': dict(Counter(value['dataset'] for value in chosen.values()))}
    (output / 'input_manifest.json').write_text(json.dumps(details, indent=2) + '\n')
    print({'sessions': len(chosen), 'windows': details['windows']}, flush=True)


class GroupATrace(ApplicationReplay):
    def __init__(self, pin, candidate=False):
        super().__init__(pin)
        self.candidate = candidate

    def install(self, stack, checkout, test, env):
        test = super().install(stack, checkout, test, env)
        edit(stack, checkout, WITNESS, lambda source: source + '''
DateTime? groupAOrigin;
final List<Map<String, Object?>> groupALedger = [];
''')
        def observe(source):
            if self.candidate:
                source = replace(source,
                    '      routePoints: state.routePoints,\n      currentLatLng: state.currentLatLng,\n      distanceAnchorPoint: _distanceAnchorPoint,',
                    '      // Admission geometry must share the live anchor\'s capture support.\n'
                    '      // UI snapshots can lag several fixes; a gap chord is not a prior leg.\n'
                    '      routePoints: _gpsPipeline.routeSegments.isEmpty\n'
                    '          ? state.routePoints\n'
                    '          : _gpsPipeline.routeSegments.last,\n'
                    '      currentLatLng: state.currentLatLng,\n'
                    '      distanceAnchorPoint: _distanceAnchorPoint,')
                self.receipt['application_defaults'] = False
                self.receipt['candidate'] = 'GroupA consistent live/active-segment anchor input; other defaults unchanged'
            source = dart_import(WITNESS.removeprefix('lib/')) + '\n' + source
            source = replace(source, '    _recordGpsDecision(\n      position: position,', '''
    groupALedger.add({
      'event': 'decision',
      'capture_us': position.timestamp.difference(groupAOrigin!).inMicroseconds,
      'legacy': legacyDecision.type.name, 'legacy_reason': legacyDecision.reason.name,
      'type': decision.type.name, 'reason': decision.reason.name,
      'processed_accepted': processedSample?.isAccepted,
      'processed_flags': processedSample?.qualityFlags.map((f) => f.name).toList(),
      'raw_m': decision.rawSegmentMeters, 'route_m': decision.routeSegmentMeters,
      'gap_s': _rawSignalContinuity.pendingGapDurationSec,
      'route_snapshot_points': state.routePoints.length,
      'live_points': _gpsPipeline.routePoints.length,
      'active_segment_points': _gpsPipeline.routeSegments.isEmpty ? 0 : _gpsPipeline.routeSegments.last.length,
      'reported_speed_ms': position.speed,
    });
    _recordGpsDecision(
      position: position,''')
            return replace(source, '    final distanceDelta = shouldAddDistance ? segmentMeters : 0.0;', '''
    final distanceDelta = shouldAddDistance ? segmentMeters : 0.0;
    groupALedger.add({
      'event': 'edge',
      'capture_us': position.timestamp.difference(groupAOrigin!).inMicroseconds,
      'dt_s': timeDeltaSec, 'raw_m': rawSegmentMeters, 'route_m': routeSegmentMeters,
      'candidate_m': segmentMeters, 'credited_m': distanceDelta,
      'native_stationary': nativeStationary, 'interim_stationary': isStationaryByGps,
      'zero_freeze': freezeMetrics, 'break': shouldBreakRouteForDisplay, 'gap_s': gpsGapDurationSec,
      'step_recovery': recoveringFromSteps,
    });''')
        edit(stack, checkout, RECORD + 'record_providers.dart', observe)
        test = replace(test, '    notifier.startWorkout(activity);', '''
    groupALedger.clear(); groupAOrigin = start;
    notifier.startWorkout(activity);''')
        test = replace(test, "      'gps_algorithm': audit['gps_algorithm'],", "      'group_a_ledger': List.of(groupALedger),\n      'gps_algorithm': audit['gps_algorithm'],")
        self.receipt['group_a_trace'] = {'record_source_sha256': sha256(checkout / (RECORD + 'record_providers.dart')),
                                        'harness_sha256': digest(test.encode()).hexdigest(),
                                        'scope': 'Observation-only decision/edge ledger; no scientific policy override'}
        return test


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    prep = commands.add_parser('prepare')
    prep.add_argument('source', type=Path); prep.add_argument('output', type=Path)
    trace = commands.add_parser('trace')
    trace.add_argument('input', type=Path); trace.add_argument('checkout', type=Path); trace.add_argument('pin')
    trace.add_argument('--live-anchor-candidate', action='store_true')
    args = parser.parse_args()
    if args.command == 'prepare':
        prepare(args.source, args.output); return
    root = args.input.resolve()
    manifest = json.loads((root / 'input_manifest.json').read_text())
    if sha256(root / 'sensor-input.jsonl') != manifest['input_sha256']:
        raise ValueError('Diagnostic input mutated')
    isar = Path.home() / '.pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib'
    with patch('replay.local_directory', application_local_directory):
        run(args.checkout.resolve(), 'post', 'flutter', 'deno', root / 'sensor-input.jsonl', root,
            isar, experiment=GroupATrace(args.pin, args.live_anchor_candidate))


if __name__ == '__main__':
    main()
