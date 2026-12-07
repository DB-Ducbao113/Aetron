#!/usr/bin/env bash
# Tracked, gated production packaging path. No publication or installation.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
target="${1:-}"
[[ "$#" == 1 ]]
case "$target" in
  android|ios|mobile) ;;
  *) printf 'Usage: %s android|ios|mobile\n' "$0" >&2; exit 2 ;;
esac
if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
  echo 'Production packaging requires a clean tracked checkout' >&2
  exit 1
fi
if [[ "$target" != ios ]]; then
  test -f android/key.properties || { echo 'Android release signing configuration missing' >&2; exit 1; }
fi
bash tooling/verification/release/mobile_schema_preflight.sh
: "${GOOGLE_WEB_CLIENT_ID:?Set the build OAuth web client ID}"
: "${GOOGLE_IOS_CLIENT_ID:?Set the build OAuth iOS client ID}"
defines=(
  "--dart-define=SUPABASE_URL=${SUPABASE_URL%/}"
  "--dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY"
  "--dart-define=GOOGLE_WEB_CLIENT_ID=$GOOGLE_WEB_CLIENT_ID"
  "--dart-define=GOOGLE_IOS_CLIENT_ID=$GOOGLE_IOS_CLIENT_ID"
  "--dart-define=GIT_COMMIT_SHA=$(git rev-parse HEAD)"
  "--dart-define=FLOWFIT_SOURCE_FINGERPRINT=$(git rev-parse HEAD)"
)
if [[ "$target" != ios ]]; then
  flutter build apk --release "${defines[@]}"
  flutter build appbundle --release "${defines[@]}"
fi
if [[ "$target" != android ]]; then
  flutter build ipa --release "${defines[@]}"
fi
