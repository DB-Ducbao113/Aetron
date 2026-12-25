"""Bounded, exposed ADVIO development fit of the existing temporal rule.

Re-extract original magnetic epochs and CoreLocation fix ages, retaining the
publisher's route context labels. No doorway truth or native steps are inferred.
The five FIT quantiles and venue split were registered in
ADAPTIVE_TEMPORAL_CLASSIFIER.md. This is development evidence, not a holdout.
"""
import argparse
from collections import defaultdict, deque
import csv
import hashlib
import io
import json
import math
from pathlib import Path
from statistics import fmean, variance
import sys
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'test/helpers/iod'))
from prepare_public_iod_epochs import ADVIO_ROUTES, check_archive


def epochs(path, route):
    """Mean raw magnitudes in µT; epoch closes at second+1, never in future."""
    def sensor(archive, name):
        with archive.open(f'advio-{route}/iphone/{name}.csv') as stream:
            return [tuple(map(float, row)) for row in
                    csv.reader(io.TextIOWrapper(stream)) if row]
    with ZipFile(path) as archive:
        mag = defaultdict(list)
        for t, x, y, z in sensor(archive, 'magnetometer'):
            mag[int(t)].append(math.hypot(x, y, z))
        fixes = [r for r in sensor(archive, 'platform-locations') if r[3] > 0]
    cursor, latest, previous = 0, None, None
    window = deque(maxlen=10)
    for second in sorted(mag):
        end = second + 1
        while cursor < len(fixes) and fixes[cursor][0] <= end:
            latest = fixes[cursor]
            cursor += 1
        if previous is not None and second != previous + 1:
            window.clear()
        previous = second
        mean = fmean(mag[second])
        window.append(mean)
        age = None if latest is None else end - latest[0]
        accuracy = latest[3] if latest is not None and age < 5 else None
        yield dict(second=second, magnetic=mean,
                   variance=variance(window) if len(window) == 10 else None,
                   accuracy=accuracy, fix_age=age)


def predict(row, v, g):
    if row['variance'] is None:
        return 2
    good = row['accuracy'] is not None and row['accuracy'] <= g
    poor = ((row['accuracy'] is not None and row['accuracy'] > g) or
            (row['accuracy'] is None and row['fix_age'] is not None and row['fix_age'] >= 5))
    if row['variance'] <= v and good:
        return 1
    if row['variance'] > v and poor:
        return 0
    return 2


def metrics(rows, v, g):
    matrix = [[0, 0, 0], [0, 0, 0]]
    for row in rows:
        matrix[row['truth']][predict(row, v, g)] += 1
    n = len(rows)
    f1 = []
    classes = {}
    for i, name in enumerate(('indoor', 'outdoor')):
        offered = sum(matrix[i])
        decided = sum(r[i] for r in matrix)
        tp = matrix[i][i]
        f = 2 * tp / (offered + decided) if offered + decided else 0
        f1.append(f)
        classes[name] = dict(precision=tp / decided if decided else None,
                             recall=tp / offered if offered else None, f1=f)
    return dict(rows=n, confusion=matrix, classes=classes,
                accuracy=sum(matrix[i][i] for i in range(2)) / n,
                uncertain_rate=sum(r[2] for r in matrix) / n,
                macro_f1=fmean(f1))


def quantiles(values):
    ordered = sorted(values)
    return sorted({ordered[round((len(ordered) - 1) * p)]
                   for p in (.1, .25, .5, .75, .9)})


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--data-root', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    args = p.parse_args()
    rows, sources = {'fit': [], 'validation': []}, []
    for route, (venue, label, checksum) in ADVIO_ROUTES.items():
        path = args.data_root / 'advio' / f'advio-{route}.zip'
        check_archive(path, checksum)
        split = 'validation' if venue in ('metro', 'urban_outdoor') else 'fit'
        samples = list(epochs(path, route))
        rows[split].extend(dict(r, truth=int(label == 'outdoor'), route=route) for r in samples)
        sources.append(dict(route=route, venue=venue, role=split, rows=len(samples),
                            md5=checksum, sha256=hashlib.sha256(path.read_bytes()).hexdigest()))
    vs = quantiles([r['variance'] for r in rows['fit'] if r['variance'] is not None])
    gs = quantiles([r['accuracy'] for r in rows['fit'] if r['accuracy'] is not None])
    candidates = []
    for v in vs:
        for g in gs:
            result = metrics(rows['fit'], v, g)
            candidates.append((result['macro_f1'], -result['uncertain_rate'], -v, -g, v, g))
    _, _, _, _, v, g = max(candidates)
    report = dict(scope='exposed_development_not_independent_evaluation',
                  source='https://github.com/AaltoVision/ADVIO#iphone',
                  feature='sample variance of ten contiguous 1Hz magnetic magnitude means, µT²',
                  labels='publisher route context, no independently timed boundaries',
                  split='venue-disjoint; metro and urban_outdoor validation', sources=sources,
                  selection='maximum FIT Macro F1; Uncertain is a miss; ties fewer abstentions then lower V/G',
                  candidate_variances=vs, candidate_accuracy_m=gs, candidate_count=len(candidates),
                  parameters=dict(magnetic_variance_threshold_ut2=v, gps_accuracy_threshold_m=g),
                  fit=metrics(rows['fit'], v, g), validation=metrics(rows['validation'], v, g),
                  per_route={route: metrics([r for rs in rows.values() for r in rs if r['route'] == route], v, g)
                             for route in ADVIO_ROUTES},
                  limitations=['single iPhone rig with uncalibrated magnetic readings',
                               'route context does not establish doorway transition latency',
                               'transfer to other devices and running requires Field Evaluation',
                               'CIOD has no physical epoch times; HAR-PMD has no GNSS quality; neither fits joint rule',
                               'SHL scene-compatible windows retained for evaluation, not this fit'])
    if args.output.exists():
        raise FileExistsError(args.output)
    args.output.write_text(json.dumps(report, indent=2, allow_nan=False) + '\n')
    print(json.dumps({k: report[k] for k in ('parameters', 'candidate_count', 'fit', 'validation')}, indent=2))


if __name__ == '__main__':
    main()
