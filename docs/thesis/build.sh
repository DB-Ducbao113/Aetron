#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p build
python3 tools/check_evidence.py > review/evidence_validation.json
cat review/evidence_validation.json
tectonic -X compile main.tex --outdir build --keep-logs --keep-intermediates
python3 tools/validate_document.py --build build > review/document_validation.json
cat review/document_validation.json
cp build/main.pdf main.pdf
