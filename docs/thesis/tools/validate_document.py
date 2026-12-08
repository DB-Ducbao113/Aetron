#!/usr/bin/env python3
"""Check the thesis source graph and optional TeX build diagnostics."""
import argparse
from collections import Counter
import json
from pathlib import Path
import re

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--build', type=Path, help='Directory containing main.log and main.blg')
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
files = sorted(root.rglob('*.tex'))
source = '\n'.join(p.read_text() for p in files)
labels = re.findall(r'\\label\{([^}]+)\}', source)
# listings package declares cross-reference labels in begin-environment options.
# Recognize these alongside ordinary LaTeX labels, retaining duplicate detection.
listing_options = re.findall(r'\\begin\{lstlisting\}\[([^\n]*)\]', source)
for options in listing_options:
    labels.extend(re.findall(r'(?:^|,)\s*label\s*=\s*\{([^}]+)\}', options))
references = re.findall(r'\\(?:ref|eqref|pageref)\{([^}]+)\}', source)
academic_bib = (root / 'references.bib').read_text()
keys = re.findall(r'(?m)^@\w+\{([^,]+)', academic_bib)
citations = {k.strip() for group in re.findall(r'\\cite\w*\{([^}]+)\}', source) for k in group.split(',')}
duplicate_labels = [k for k, count in Counter(labels).items() if count > 1]
duplicate_keys = [k for k, count in Counter(keys).items() if count > 1]
missing_inputs = []
for match in re.finditer(r'\\(?:input|include)\{([^}]+)\}', source):
    path = root / match[1]
    if not path.exists() and not path.with_suffix('.tex').exists():
        missing_inputs.append(match[1])
checks = {
    'duplicate_labels': duplicate_labels,
    'duplicate_bibliography_keys': duplicate_keys,
    'project_self_references_in_academic_bibliography': re.findall(r'https?://github\.com/DB-Ducbao113/Aetron(?:/[^}\s]*)?', academic_bib, re.I),
    'undefined_references': sorted(set(references) - set(labels)),
    'undefined_citations': sorted(citations - set(keys)),
    'missing_inputs': missing_inputs,
}
if args.build:
    log = (args.build / 'main.log').read_text(errors='replace')
    blg = (args.build / 'main.blg').read_text(errors='replace')
    checks['tex_errors'] = re.findall(r'(?m)^! .*', log)
    checks['overfull_boxes'] = re.findall(r'(?m)^Overfull .*', log)
    checks['missing_glyphs'] = re.findall(r'(?m)^Missing character:.*', log)
    checks['unresolved_build_references'] = re.findall(r'(?mi)^.*(?:citation|reference).*undefined.*$', log)
    checks['bibtex_errors'] = re.findall(r'(?mi)^.*(?:I couldn.t open|Repeated entry|I found no|error message).*$', blg)
report = {
    'tex_files': len(files),
    'chapter_files': len(list((root / 'chapters').glob('*.tex'))),
    'appendix_files': len(list((root / 'appendices').glob('*.tex'))),
    'editable_figures': len(list((root / 'figures/tikz').glob('*.tex'))),
    'table_environments': len(re.findall(r'\\begin\{(?:table\*?|longtable)\}', source)),
    'bibliography_keys': len(keys),
    'cited_keys': len(citations),
    'labels': len(labels),
    'checks': checks,
    'passed': not any(checks.values()),
}
print(json.dumps(report, indent=2))
raise SystemExit(0 if report['passed'] else 1)
