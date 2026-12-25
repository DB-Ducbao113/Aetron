#!/usr/bin/env bash
# Fail closed before any supported production mobile packaging command.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
if [[ -f tooling/verification/release/combined_release_hold.txt ]]; then
  cat tooling/verification/release/combined_release_hold.txt >&2
  exit 1
fi
: "${SUPABASE_PROJECT_REF:?Set the target hosted project ref}"
: "${SUPABASE_URL:?Set the exact mobile build API URL}"
: "${SUPABASE_ANON_KEY:?Set the target public API key}"
: "${AETRON_RELEASE_AUTH_JWT:?Set a current authenticated QA account access token}"
[[ "$SUPABASE_PROJECT_REF" =~ ^[a-z0-9]{20}$ ]]
[[ "${SUPABASE_URL%/}" == "https://$SUPABASE_PROJECT_REF.supabase.co" ]]
tmp="$(mktemp -d)"
trap 'rm -f "$tmp/serializer.json" "$tmp/schema.json"; rmdir "$tmp"' EXIT
export AETRON_RAW_SERIALIZER_KEYS="$tmp/serializer.json"
flutter test test/raw_tracking_release_contract_test.dart
test -s "$AETRON_RAW_SERIALIZER_KEYS"
# Management API is read-only here. Target is bound to the URL used by the build.
supabase db query --linked --project-ref "$SUPABASE_PROJECT_REF" --output json \
  --file tooling/verification/raw_tracking_contract/schema.sql > "$tmp/schema.json"
node tooling/verification/raw_tracking_contract/check.mjs "$tmp/schema.json" "$AETRON_RAW_SERIALIZER_KEYS"
python3 tooling/verification/raw_tracking_contract/rest_schema_probe.py "$AETRON_RAW_SERIALIZER_KEYS"
printf 'Production mobile schema preflight PASS for commit %s\n' "$(git rev-parse HEAD)"
