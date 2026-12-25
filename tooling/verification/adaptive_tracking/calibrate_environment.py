#!/usr/bin/env python3
"""Rule calibration on explicitly exposed development data; never a final test."""
import argparse
import csv
import hashlib
import itertools
import json
from pathlib import Path

import numpy as np


def number(value):
    try:
        value = float(value)
        return value if np.isfinite(value) and value >= 0 else np.nan
    except (TypeError, ValueError):
        return np.nan


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def predict(rows, parameters, light_free=False):
    mag, lux, day = rows[:, 0], rows[:, 1], rows[:, 2]
    indoor = np.zeros(len(rows), dtype=bool)
    outdoor = np.zeros(len(rows), dtype=bool)
    if parameters['magnetic_indoor_min'] is not None:
        indoor = np.isfinite(mag) & (mag >= parameters['magnetic_indoor_min'])
    if parameters['magnetic_outdoor_max'] is not None:
        outdoor = np.isfinite(mag) & (mag <= parameters['magnetic_outdoor_max'])
    if not light_free and parameters['daylight_outdoor_lux'] is not None:
        outdoor |= (day == 1) & np.isfinite(lux) & (lux >= parameters['daylight_outdoor_lux'])
    return np.where(indoor == outdoor, 2, np.where(indoor, 0, 1))


def metrics(truth, predicted):
    confusion = np.bincount(truth.astype(int) * 3 + predicted, minlength=6).reshape(2, 3)
    classes = {}
    for label, name in enumerate(['indoor', 'outdoor']):
        tp = int(confusion[label, label])
        offered, decided = int(confusion[label].sum()), int(confusion[:, label].sum())
        classes[name] = dict(
            precision=tp / decided if decided else None,
            recall=tp / offered if offered else None,
            f1=2 * tp / (offered + decided) if offered else None,
        )
    n = len(truth)
    return dict(n=n, confusion=confusion.tolist(),
                accuracy=float((predicted == truth).mean()) if n else None,
                coverage=float((predicted != 2).mean()) if n else None,
                macro_f1=float(np.mean([c['f1'] for c in classes.values()]))
                if all(c['f1'] is not None for c in classes.values()) else None,
                classes=classes)


def load_sources(root):
    sources = {}
    for dataset, relative in [
        ('CIOD', 'ciod/Data_Supporting_IOD_DL_MTSC_JIoT.csv'),
        ('HAR-PMD', 'har_pmd/public_iod_epochs.csv'),
        ('ADVIO', 'advio/public_iod_epochs.csv'),
    ]:
        path = root / relative
        groups = {'fit': set(), 'validation': set()}
        samples = {'fit': [], 'validation': []}
        sid, seen = 0, False
        with path.open(newline='') as stream:
            for row in csv.DictReader(stream):
                if dataset == 'CIOD':
                    if float(row['New_Recording']) == 1 and seen:
                        sid += 1
                    seen = True
                    if sid >= 72:
                        break  # Exclude old test recordings 72..84 entirely.
                    group = f'CIOD-{sid:02}'
                    split = 'fit' if sid < 60 else 'validation'
                    label = number(row['IO'])
                    if label not in (0, 1):
                        continue
                    # CIOD 1=Indoor; internal labels 0=Indoor, 1=Outdoor.
                    value = [number(row['Mag']), number(row['Light']), number(row['Daytime']), 1 - label]
                else:
                    group = row['cluster'] if dataset == 'HAR-PMD' else row['scenario']
                    if dataset == 'HAR-PMD':
                        split = 'validation' if int(group) % 3 == 1 else 'fit'
                    else:
                        split = 'validation' if group in ('metro', 'urban_outdoor') else 'fit'
                    if row['label'] not in ('indoor', 'outdoor'):
                        raise ValueError('Unrecognized environment label')
                    # Old normalized files contain an imposed daytime profile.
                    # It is not an observed channel and is never used here.
                    value = [number(row['mag']), number(row['light']), np.nan, int(row['label'] == 'outdoor')]
                samples[split].append(value)
                groups[split].add(group)
        arrays = {key: np.asarray(value, dtype=float).reshape(-1, 4) for key, value in samples.items()}
        if groups['fit'] & groups['validation'] or any(len(a) == 0 for a in arrays.values()):
            raise ValueError(f'{dataset}: invalid grouped development split')
        sources[dataset] = dict(arrays=arrays, metadata=dict(
            source=relative, sha256=digest(path), role='exposed_development',
            groups={key: sorted(value) for key, value in groups.items()},
            rows={key: len(value) for key, value in arrays.items()},
            signal_coverage={key: {
                feature: float(np.isfinite(value[:, index]).mean())
                for index, feature in enumerate(['magnetic', 'light', 'observed_daytime'])
            } for key, value in arrays.items()},
            physical_transition_latency_available=False,
        ))
    return sources


def score(sources, parameters, split):
    report = {}
    for name, source in sources.items():
        rows = source['arrays'][split]
        report[name] = {
            profile: metrics(rows[:, 3], predict(rows, parameters, light_free=profile == 'light_free'))
            for profile in ('observed_channels', 'light_free')
        }
    values = [m['macro_f1'] for dataset in report.values() for m in dataset.values()]
    if any(value is None for value in values):
        raise ValueError('A comparable split must offer both reference classes')
    return float(np.mean(values)), report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-root', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    sources = load_sources(args.data_root)
    for name, source in sources.items():
        print(name, source['metadata']['rows'], flush=True)
    # Balanced per-source quantiles; CIOD row count cannot set all search bounds.
    cutoffs = sorted({round(float(value), 6) for source in sources.values()
                      for value in np.nanquantile(source['arrays']['fit'][:, 0], [.1, .25, .5, .75, .9])
                      if np.isfinite(value) and value > 0})
    baseline = dict(magnetic_outdoor_max=None, magnetic_indoor_min=None, daylight_outdoor_lux=2000)
    _, baseline_report = score(sources, baseline, 'validation')
    outcomes = []
    for outdoor, indoor, light in itertools.product(cutoffs, cutoffs, [500, 1000, 2000, 5000]):
        if outdoor > indoor:
            continue
        parameters = dict(magnetic_outdoor_max=outdoor, magnetic_indoor_min=indoor, daylight_outdoor_lux=light)
        value, _ = score(sources, parameters, 'validation')
        outcomes.append(dict(parameters=parameters, validation_macro_f1=value))
        if len(outcomes) % 100 == 0:
            print('scored', len(outcomes), flush=True)
    outcomes.sort(key=lambda item: (-item['validation_macro_f1'], abs(item['parameters']['daylight_outdoor_lux'] - 2000),
                                    item['parameters']['magnetic_indoor_min'] - item['parameters']['magnetic_outdoor_max']))
    selected = outcomes[0]['parameters']
    fit_score, fit = score(sources, selected, 'fit')
    validation_score, validation = score(sources, selected, 'validation')
    neighbors = []
    for key in selected:
        axis = [500, 1000, 2000, 5000] if key == 'daylight_outdoor_lux' else cutoffs
        position = axis.index(selected[key])
        for index in (position - 1, position + 1):
            if 0 <= index < len(axis):
                neighbor = {**selected, key: axis[index]}
                match = next((item for item in outcomes if item['parameters'] == neighbor), None)
                if match is not None:
                    neighbors.append({**match, 'changed_parameter': key,
                                      'macro_f1_delta': match['validation_macro_f1'] - validation_score})
    report = dict(
        schema_version=1, scope='multi_dataset_development_calibration_not_independent_test',
        numpy_version=np.__version__, original_light_threshold_lux=2000,
        original_magnetic_thresholds=None, magnetic_threshold_origin='Aetron development quantiles, not MagIO author defaults',
        sources={name: source['metadata'] for name, source in sources.items()},
        grid=dict(magnetic_quantiles=[.1, .25, .5, .75, .9], magnetic_cutoffs=cutoffs,
                  daylight_cutoffs=[500, 1000, 2000, 5000], configurations=len(outcomes)),
        selection='equal dataset/profile mean Macro F1 on grouped development validation; abstentions count as misses',
        baseline=dict(parameters=baseline, scope='scoped daylight-positive rule, not full IODetector', validation=baseline_report),
        selected=dict(parameters=selected, fit_macro_f1=fit_score, validation_macro_f1=validation_score, fit=fit, validation=validation),
        sensitivity_top_candidates=outcomes[:12],
        sensitivity_neighbors=neighbors,
        adoption_status='observational_development_candidate; cross-dataset weakness retained; not approved to override measurement authority',
        limitations=['exposed development sources only', 'not causal acquisition/Record replay',
                     'no physical doorway timing or native source-switch truth',
                     'dataset magnetometer/device bias can limit transfer',
                     'daytime is missing for HAR-PMD and ADVIO', 'no Running/Cycling-specific classification accuracy claim'],
    )
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, allow_nan=False) + '\n')
    print('selected', selected, 'validation Macro F1', validation_score, flush=True)


if __name__ == '__main__':
    main()
