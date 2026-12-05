#!/usr/bin/env python3
"""Verify thesis tables against sealed outputs using the existing scorer reader."""
import hashlib
import importlib.util
import json
from pathlib import Path
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[3]
THESIS = ROOT / 'docs/thesis'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_rows(name, expected):
    source = (THESIS / 'tables' / name).read_text()
    body = source.split('\\midrule\n', 1)[1].split('\\bottomrule', 1)[0]
    actual = [row.strip() for row in body.splitlines() if row.strip()]
    if actual != expected:
        raise ValueError(f'Table disagrees with evidence: {name}')


def main():
    sources = json.loads((THESIS / 'review/source_snapshot.json').read_text())
    for name, expected in sources['files_sha256'].items():
        if digest(ROOT / name) != expected:
            raise ValueError(f'Inspected source changed: {name}')
    snapshot = json.loads((THESIS / 'review/benchmark_snapshot.json').read_text())
    recorded = json.loads((ROOT / snapshot['summary_artifact']).read_text())
    archive = ROOT / sources['scored_archive']
    if digest(archive) != snapshot['archive_sha256']:
        raise ValueError('Archived result identity changed')
    spec = importlib.util.spec_from_file_location(
        'thesis_summary', ROOT / 'tooling/verification/adaptive_tracking/summarize_final_research.py')
    summary_tool = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(summary_tool)
    with tempfile.TemporaryDirectory(prefix='aetron-thesis-evidence-') as temporary:
        with tarfile.open(archive) as stream:
            stream.extractall(temporary, filter='data')
        directory = next(Path(temporary).glob('run-*'))
        run = summary_tool.reporting.read_run(directory)
        if digest(directory / 'run.json') != snapshot['run_json_sha256']:
            raise ValueError('Original run.json identity changed')
        summary = summary_tool.summarize_run(run)
    if summary != recorded['candidate']:
        raise ValueError('Descriptive snapshot disagrees with sealed results')
    baseline_archive = ROOT / sources['baseline_archive']
    if digest(baseline_archive) != snapshot['baseline_archive_sha256']:
        raise ValueError('Historical PRE archive identity changed')
    with tempfile.TemporaryDirectory(prefix='aetron-thesis-pre-') as temporary:
        with tarfile.open(baseline_archive) as stream:
            stream.extractall(temporary, filter='data')
        directory = next(Path(temporary).glob('run-*'))
        baseline = summary_tool.reporting.read_run(directory)
        if digest(directory / 'run.json') != snapshot['baseline_run_json_sha256']:
            raise ValueError('Original PRE run.json identity changed')
    if summary_tool.summarize_run(baseline) != recorded['baseline']:
        raise ValueError('Historical PRE summary disagrees with sealed results')
    comparison = summary_tool.reporting.compare_runs(baseline, run)
    if comparison != recorded['comparison']:
        raise ValueError('Matched comparison disagrees with sealed results/reporting source')

    end = chr(92) * 2
    rows = []
    for dataset, label in [('caramaschi', 'Caramaschi Walking'),
                           ('tu-wien-walking', 'TU Wien Walking'),
                           ('tu-wien-cycling', 'TU Wien Cycling, all views')]:
        values = summary['datasets'][dataset]['modules']['outdoor']['distance']
        rows.append(distance_row(label, values, end))
    tiers = summary['datasets']['tu-wien-cycling']['modules']['outdoor']['reference_tiers']
    for tier, label in [('phase', 'Cycling phase-only'), ('phase_code', 'Cycling phase + code')]:
        rows.append(distance_row(label, tiers[tier], end))
    check_rows('distance_results.tex', rows)

    rows, confusion = [], []
    for dataset, label in [('ciod', 'CIOD'), ('har-pmd', 'HAR-PMD'),
                           ('advio', 'ADVIO'), ('shl-running', 'SHL Running')]:
        values = summary['datasets'][dataset]['modules']['environment']
        pooled = values['pooled_reference_epochs']
        rows.append(f"{label} & {pooled['evaluated_recording_n']} & {pooled['reference_n']:,}"
                    f" & {values['group_mean_accuracy']:.4f} & {values['group_mean_macro_f1']:.4f}"
                    f" & {100 * values['group_mean_uncertain_rate']:.2f} {end}")
        counts = [pooled['confusion'][a][b] for a in ('indoor', 'outdoor')
                  for b in ('indoor', 'outdoor', 'uncertain')]
        confusion.append(label + ' & ' + ' & '.join(f'{v:,}' for v in counts) + f' {end}')
    check_rows('environment_results.tex', rows)
    check_rows('confusion_results.tex', confusion)

    formative = json.loads((ROOT / 'docs/research/selected_walking_formative_20261205.json').read_text())
    rows = []
    for result in formative['results']:
        scale = result['reported_accuracy_std_scale']
        validation = result['validation']
        values = [validation['Caramaschi']['distance_absolute_error_m'],
                  validation['TuWienWalk']['distance_absolute_error_m'],
                  validation['TuWienWalk']['position_rmse_m'],
                  result['stationary_diagnostic']['Hervanta']['stationary_false_m']]
        decision = 'Retain original' if scale == 1 else 'Reject regression'
        rows.append(str(scale) + ' & ' + ' & '.join(f'{v:.4f}' for v in values)
                    + f' & {decision} {end}')
    check_rows('formative_results.tex', rows)
    labels = {'Outdoor Walking MAPE': r'Walking MAPE (\%)',
              'Outdoor Cycling MAPE': r'Cycling MAPE (\%)',
              'Walking step-count error': r'Hardware count MAPE (\%)',
              'Stationary false GPS distance': 'Stationary false distance (m)'}
    rows = []
    for row in comparison['table']:
        if row['label'] in labels:
            rows.append(f"{labels[row['label']]} & {row['baseline']:.4f}"
                        f" & {row['candidate']:.4f} & {row['difference']:+.4f}"
                        f" & {row['common_physical_groups']} {end}")
    check_rows('comparison_results.tex', rows)
    print(json.dumps({'passed': True, 'source_files': len(sources['files_sha256']),
                      'sealed_run': summary['run_id'], 'tables_checked': 5,
                      'runtime_commit': summary['runtime_commit']}, indent=2))


def distance_row(label, values, end):
    return (f"{label} & {values['supported_units']}/{values['attempted_units']}"
            f" & {values['mae_m']:.4f} & {values['rmse_m']:.4f}"
            f" & {values['mape_pct']:.4f} & {values['bias_m']:+.4f} {end}")


if __name__ == '__main__':
    main()
