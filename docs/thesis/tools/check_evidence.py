#!/usr/bin/env python3
"""Verify thesis tables against sealed outputs using the existing scorer reader."""
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[3]
THESIS = ROOT / 'docs/thesis'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify_complete_seal(directory, required):
    """Require a complete concrete seal without changing the frozen reader."""
    receipts = json.loads((directory / 'artifacts_sha256.json').read_text())
    if not isinstance(receipts, dict) or not receipts or required not in receipts:
        raise ValueError(f'Benchmark seal is empty or omits {required}')
    files = {p.relative_to(directory).as_posix() for p in directory.rglob('*')
             if p.is_file() and p.relative_to(directory).as_posix() != 'artifacts_sha256.json'}
    if files != set(receipts):
        raise ValueError('Benchmark seal does not cover the exact artifact roster')
    for name, expected in receipts.items():
        path = directory / name
        if path.is_symlink() or digest(path) != expected:
            raise ValueError(f'Benchmark seal mismatch: {name}')


def read_sealed_run(directory, reporting):
    verify_complete_seal(directory, 'run.json')
    return reporting.read_run(directory)


def check_rows(name, expected):
    source = (THESIS / 'tables' / name).read_text()
    body = source.split('\\midrule\n', 1)[1].split('\\bottomrule', 1)[0]
    actual = [row.strip() for row in body.splitlines() if row.strip()]
    if actual != expected:
        raise ValueError(f'Table disagrees with evidence: {name}')


def main():
    title = 'A Mobile Fitness Tracking Application for Indoor and Outdoor Activities'
    if title not in (THESIS / 'main.tex').read_text():
        raise ValueError('Approved thesis title is missing')
    selection = (THESIS / 'chapters/ch2_literature_review.tex').read_text()
    if re.search(r'(?m)^Indoor (?:Walking|Running)\s*&', selection):
        raise ValueError('Selection table still splits environmental conditions into engines')
    if 'Native Pedometer Fallback &' not in selection:
        raise ValueError('Consolidated native-pedometer fallback selection is missing')
    bibliography = (THESIS / 'references.bib').read_text()
    evidence_links = re.findall(
        r'https://github\.com/DB-Ducbao113/Aetron/blob/([^/}\s]+)/([^}\s]+)',
        bibliography)
    for revision, name in evidence_links:
        subprocess.run(['git', 'cat-file', '-e', f'{revision}:{name}'],
                       cwd=ROOT, check=True, capture_output=True)
    sources = json.loads((THESIS / 'review/source_snapshot.json').read_text())
    for name, expected in sources['files_sha256'].items():
        if digest(ROOT / name) != expected:
            raise ValueError(f'Inspected source changed: {name}')
    snapshot = json.loads((THESIS / 'review/benchmark_snapshot.json').read_text())
    recorded = json.loads((ROOT / snapshot['summary_artifact']).read_text())
    freeze = json.loads((ROOT / 'docs/research/FINAL_ENGINE_FREEZE.json').read_text())
    if freeze['runtime_commit'] != snapshot['runtime_commit']:
        raise ValueError('Benchmark does not identify the current frozen runtime')
    for name, expected in freeze['source_files_sha256'].items():
        if digest(ROOT / name) != expected:
            raise ValueError(f'Runtime source differs from freeze: {name}')
    for name, expected in freeze['manifest_sha256'].items():
        if digest(ROOT / 'docs/research' / name) != expected:
            raise ValueError(f'Evaluation manifest differs from freeze: {name}')
    arbiter = 'lib/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart'
    if arbiter not in freeze['source_files_sha256']:
        raise ValueError('Unified source arbiter is absent from the corrected freeze')
    if snapshot['runtime_commit'] == snapshot.get('supersedes_runtime_commit'):
        raise ValueError('Correction manuscript still uses the superseded runtime')
    archive = ROOT / sources['scored_archive']
    if digest(archive) != snapshot['archive_sha256']:
        raise ValueError('Archived result identity changed')
    spec = importlib.util.spec_from_file_location(
        'thesis_summary', ROOT / 'tooling/verification/adaptive_tracking/summarize_final_research.py')
    summary_tool = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(summary_tool)
    from system_benchmark import cli
    if cli._scoring_code_hash() != freeze['scoring_source_sha256']:
        raise ValueError('Current replay/scoring source differs from freeze')
    with tempfile.TemporaryDirectory(prefix='aetron-thesis-evidence-') as temporary:
        with tarfile.open(archive) as stream:
            stream.extractall(temporary, filter='data')
        directory = next(Path(temporary).glob('run-*'))
        run = read_sealed_run(directory, summary_tool.reporting)
        if run['engine_commit'] != freeze['runtime_commit']:
            raise ValueError('Sealed run belongs to a different runtime')
        if run['scoring_source_sha256'] != freeze['scoring_source_sha256']:
            raise ValueError('Sealed scoring identity differs from the freeze')
        if digest(directory / 'run.json') != snapshot['run_json_sha256']:
            raise ValueError('Original run.json identity changed')
        summary = summary_tool.summarize_run(run)
    if summary != recorded['candidate']:
        raise ValueError('Descriptive snapshot disagrees with sealed results')
    baseline_archive = ROOT / sources['baseline_archive']
    if digest(baseline_archive) != snapshot['baseline_archive_sha256']:
        raise ValueError('Paired baseline archive identity changed')
    with tempfile.TemporaryDirectory(prefix='aetron-thesis-pre-') as temporary:
        with tarfile.open(baseline_archive) as stream:
            stream.extractall(temporary, filter='data')
        directory = next(Path(temporary).glob('run-*'))
        baseline = read_sealed_run(directory, summary_tool.reporting)
        if baseline['engine_commit'] != snapshot['baseline_runtime_commit']:
            raise ValueError('Paired baseline belongs to a different runtime')
        if digest(directory / 'run.json') != snapshot['baseline_run_json_sha256']:
            raise ValueError('Original baseline run.json identity changed')
    if summary_tool.summarize_run(baseline) != recorded['baseline']:
        raise ValueError('Paired baseline summary disagrees with sealed results')
    comparison = summary_tool.reporting.compare_runs(baseline, run)
    if comparison != recorded['comparison']:
        raise ValueError('Matched comparison disagrees with sealed results/reporting source')
    comparison_archive = ROOT / sources['comparison_archive']
    if digest(comparison_archive) != snapshot['comparison_archive_sha256']:
        raise ValueError('Original comparison archive identity changed')
    with tempfile.TemporaryDirectory(prefix='aetron-thesis-comparison-') as temporary:
        with tarfile.open(comparison_archive) as stream:
            stream.extractall(temporary, filter='data')
        directory = next(Path(temporary).glob('compare-*'))
        verify_complete_seal(directory, 'comparison.json')
        if digest(directory / 'comparison.json') != snapshot['comparison_json_sha256']:
            raise ValueError('Original comparison.json identity changed')
        if json.loads((directory / 'comparison.json').read_text()) != comparison:
            raise ValueError('Original comparison differs from recomputed pair')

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
              'Stationary false GPS distance': 'Stationary false distance (m)',
              'Environment macro F1': 'Environment Macro F1'}
    rows = []
    for row in comparison['table']:
        if row['label'] in labels:
            difference = 0.0 if round(row['difference'], 4) == 0 else row['difference']
            rows.append(f"{labels[row['label']]} & {row['baseline']:.4f}"
                        f" & {row['candidate']:.4f} & {difference:+.4f}"
                        f" & {row['common_physical_groups']} {end}")
    check_rows('comparison_results.tex', rows)
    rows = []
    for dataset, label in [('caramaschi', 'Caramaschi'),
                           ('tu-wien-walking', 'TU Wien Walking'),
                           ('fitrec-raw-prefix', 'FitRec raw'),
                           ('nantes-mixed', 'Nantes'), ('uliss-existing', 'ULISS')]:
        a = recorded['baseline']['datasets'][dataset]['gps_observations']
        b = summary['datasets'][dataset]['gps_observations']
        rows.append(f"{label} & {a['gps_accepted']:,} / {a['gps_rejected']:,}"
                    f" & {b['gps_accepted']:,} / {b['gps_rejected']:,} {end}")
    check_rows('source_support_results.tex', rows)
    print(json.dumps({'passed': True, 'source_files': len(sources['files_sha256']),
                      'sealed_run': summary['run_id'], 'tables_checked': 6,
                      'frozen_runtime_source_files': len(freeze['source_files_sha256']),
                      'internal_evidence_links_checked': len(evidence_links),
                      'runtime_commit': summary['runtime_commit']}, indent=2))


def distance_row(label, values, end):
    return (f"{label} & {values['supported_units']}/{values['attempted_units']}"
            f" & {values['mae_m']:.4f} & {values['rmse_m']:.4f}"
            f" & {values['mape_pct']:.4f} & {values['bias_m']:+.4f} {end}")


if __name__ == '__main__':
    main()
