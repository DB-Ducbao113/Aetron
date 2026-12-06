"""Predeclared D1/H1/H2 formative source variants over the real Dart bridge.

Uses the existing runtime/template/adapters/scorer. Variants are explicit dirty
source experiments, not frozen engine identities or application accuracy trials.
Only non-location metrics and the exact source patches leave local scratch.
"""
from __future__ import annotations
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

from . import cli, datasets, engine, evaluation, quality_aware as q, reporting

SOURCE = 'lib/features/workout/domain/services/workout_tracking_engine.dart'
H1 = "rawSegmentMeters > 2 * position.accuracy"
VARIANTS = ('D1', 'H1', 'H2')


def score(rows, registry):
    groups = defaultdict(list)
    for r in rows:
        if r['module'] not in ('outdoor', 'stationary') or r['status'] != 'EVALUATED':
            continue
        fixed = registry[(r['dataset_id'], r['session_id'])]
        metric = r['metrics']['distance']
        quality = next(e['quality'] for e in fixed['endpoints'] if e['endpoint'] in ('gps_distance', 'stationary'))
        key = (r['dataset_id'], fixed['partition'], quality)
        groups[key].append(dict(error_m=metric['bias_m'], ape_pct=metric['mape_pct'], group_id=r['group_id'],
                               accepted_n=r['metrics']['gps_observation_admission'].get('accepted_n', 0)))
    result = []
    for key, values in sorted(groups.items()):
        result.append(dict(dataset_id=key[0], partition=key[1], quality=key[2],
                           **q.distance_summary(values), accepted_n=sum(v['accepted_n'] for v in values)))
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--checkout', type=Path, required=True)
    parser.add_argument('--data-root', type=Path, required=True)
    parser.add_argument('--registry', type=Path, required=True)
    parser.add_argument('--baseline-run', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise FileExistsError('Formative evidence must not be overwritten')
    registry_doc = json.loads(args.registry.read_text())
    registry = {(r['dataset_id'], r['session_id']): r for r in registry_doc['recordings']}
    baseline = reporting.read_run(args.baseline_run.parent)
    base_sha = subprocess.check_output(['git', '-C', str(args.checkout), 'rev-parse', 'HEAD'], text=True).strip()
    proposed = (args.checkout / SOURCE).read_text()
    if proposed.count(H1) != 1:
        raise ValueError('Expected exactly the predeclared H1 source predicate')
    sources = {'D1': proposed.replace(H1, 'false'), 'H1': proposed,
               'H2': proposed.replace(H1, 'true')}
    selected_ids = ('caramaschi', 'tu-wien-walking', 'hervanta')
    # Evaluate identical observations; fixed quality/splits never read outputs.
    outcomes = []
    for variant in VARIANTS:
        with tempfile.TemporaryDirectory(prefix='aetron-bounded-'+variant+'-') as folder:
            checkout = Path(folder) / 'runtime'
            subprocess.run(['git', '-C', str(args.checkout), 'worktree', 'add', '--detach', str(checkout), base_sha], check=True, capture_output=True)
            try:
                (checkout / SOURCE).write_text(sources[variant])
                patch = subprocess.check_output(['git', '-C', str(checkout), 'diff', '--', SOURCE], text=True)
                rows = []
                for dataset_id in selected_ids:
                    sessions = []
                    def batch():
                        if not sessions:
                            return
                        outputs = engine._native_batch('full-thesis', [cli._engine_view(s) for s in sessions], checkout)
                        for s, output in zip(sessions, outputs):
                            for module in ('outdoor', 'stationary', 'coverage'):
                                eligible, reason = cli._eligible(s, module)
                                if eligible:
                                    rows.append(cli._report_row(s, module, evaluation.evaluate(s, output, module)))
                                else:
                                    rows.append(cli._status_row(s, module, 'NOT_SUPPORTED', reason))
                        sessions.clear()
                    for session in datasets.iter_sessions(args.data_root, dataset_id):
                        sessions.append(session)
                        if len(sessions) == 12:
                            batch()
                    batch()
                    print(variant, dataset_id, 'complete', flush=True)
                outcomes.append(dict(variant=variant, status='UNFROZEN_FORMATIVE_SOURCE_VARIANT',
                                     parent_commit=base_sha, source_sha256=hashlib.sha256(sources[variant].encode()).hexdigest(),
                                     source_patch=patch, summary=score(rows, registry), results=rows))
            finally:
                subprocess.run(['git', '-C', str(args.checkout), 'worktree', 'remove', '--force', str(checkout)], check=True, capture_output=True)
    doc = dict(protocol=q.PROTOCOL, registry_sha256=reporting.sha256_json(registry_doc),
               baseline_run_sha256=hashlib.sha256(args.baseline_run.read_bytes()).hexdigest(),
               scope='actual domain services; excludes Record streaming preprocessor and native fallback accuracy',
               designation='EXPOSED_DEVELOPMENT', baseline=score(baseline['results'], registry), candidates=outcomes)
    args.output.write_text(json.dumps(doc, indent=2, allow_nan=False)+'\n')


if __name__ == '__main__':
    main()
