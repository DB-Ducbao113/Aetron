#!/bin/sh
# Run from the repository root. Output and field input must be private paths
# outside the checkout; the optional field export is never copied into Git.
set -eu
if [ "$#" -ne 2 ]; then echo 'Usage: tooling/route_rendering_v2/run.sh FIELD_EXPORT_OR_- PRIVATE_OUTPUT_DIR' >&2; exit 2; fi
umask 077
root=$(pwd -P)
mkdir -p "$2"
output=$(cd "$2" && pwd -P)
case "$output/" in "$root/"*) echo 'Output must be outside checkout' >&2; exit 2;; esac
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT HUP INT TERM
src=lib/features/workout/presentation/utils/route_display_sanitizer.dart
git show 759781f9:"$src" > "$scratch/original.dart"
git show e96b190a:"$src" > "$scratch/v2.dart"
cp "$src" "$scratch/candidate.dart"
cp tooling/route_rendering_v2/benchmark.dart.in "$scratch/benchmark.dart"
dart --packages="$root/.dart_tool/package_config.json" "$scratch/benchmark.dart" "$1" "$output/geometry.json"
python3 tooling/route_rendering_v2/analyze.py "$output/geometry.json" "$output"
