#!/bin/sh
set -eu
cd "$(dirname "$0")"

mode="${1:-release}"
case "$mode" in
  document|evidence|release) ;;
  *) echo "Usage: $0 {document|evidence|release}" >&2; exit 2 ;;
esac

if [ "$mode" = evidence ] || [ "$mode" = release ]; then
  python3 tools/check_evidence.py > review/evidence_validation.json
  cat review/evidence_validation.json
fi

if [ "$mode" = document ] || [ "$mode" = release ]; then
  mkdir -p build
  python3 tools/generate_database_design.py --check
  tectonic -X compile main.tex --outdir build --keep-logs --keep-intermediates
  python3 tools/validate_document.py --build build > review/document_validation.json
  cat review/document_validation.json
  cp build/main.pdf main.pdf
fi
