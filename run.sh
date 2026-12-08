#!/bin/zsh
export PATH="$HOME/development/bin:$HOME/development/flutter/bin:$PATH"

echo "=================================================="
echo " 🚀 Launching Aetron (Supabase & Native Google Sign-In)"
echo " Tips:"
echo "   - Normal Debug : ./run.sh"
echo "   - 120fps Smooth: ./run.sh --profile"
echo "   - Clean Build  : ./run.sh --clean --profile"
echo "=================================================="

CLEAN_BUILD=false
BUILD_IOS_ONLY=false
ARGS=()

for arg in "$@"; do
  if [ "$arg" = "--release" ]; then
    echo "Release blocked: use the approved release preflight; do not bypass the hold." >&2
    exit 1
  elif [ "$arg" = "--clean" ]; then
    CLEAN_BUILD=true
  elif [ "$arg" = "--build-ios-only" ]; then
    BUILD_IOS_ONLY=true
  else
    ARGS+=("$arg")
  fi
done

# Local configuration is supplied by the caller.
: "${SUPABASE_URL:?Set the isolated backend URL}"
: "${SUPABASE_ANON_KEY:?Set the matching anonymous API key}"
if [ "$BUILD_IOS_ONLY" = true ]; then
  case " ${ARGS[*]} " in
    *" --debug "*|*" --profile "*) ;;
    *) echo "Specify --profile or --debug for a non-production iOS build." >&2; exit 1 ;;
  esac
fi

if [ "$CLEAN_BUILD" = true ]; then
  echo "🧹 Cleaning previous build cache & artifacts..."
  flutter clean
  flutter pub get
fi

GIT_COMMIT_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
GIT_DIRTY=$(git diff-index --quiet HEAD -- 2>/dev/null && echo "" || echo "-dirty")
GIT_PROVENANCE="${GIT_COMMIT_SHA}${GIT_DIRTY}"

if [ "$BUILD_IOS_ONLY" = true ]; then
  FLUTTER_COMMAND=(build ios)
else
  FLUTTER_COMMAND=(run)
fi

flutter "${FLUTTER_COMMAND[@]}" \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  --dart-define=GOOGLE_WEB_CLIENT_ID="$GOOGLE_WEB_CLIENT_ID" \
  --dart-define=GOOGLE_IOS_CLIENT_ID="$GOOGLE_IOS_CLIENT_ID" \
  --dart-define=GIT_COMMIT_SHA="$GIT_PROVENANCE" \
  --dart-define=FLOWFIT_SOURCE_FINGERPRINT="$GIT_PROVENANCE" \
  "${ARGS[@]}"
