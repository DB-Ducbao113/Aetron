#!/bin/bash
set -euo pipefail

usage() {
  echo "Usage: $0 --output NEW_DIRECTORY [--kotlinc PATH] [--java PATH] [--swiftc PATH]" >&2
  exit 2
}

output=""
kotlinc_tool="${KOTLINC:-}"
java_tool="${JAVA:-}"
swift_tool="${SWIFTC:-}"
while [ "$#" -gt 0 ]; do
  [ "$#" -ge 2 ] || usage
  case "$1" in
    --output) output="$2" ;;
    --kotlinc) kotlinc_tool="$2" ;;
    --java) java_tool="$2" ;;
    --swiftc) swift_tool="$2" ;;
    *) usage ;;
  esac
  shift 2
done
[ -n "$output" ] || usage
kotlinc_tool="${kotlinc_tool:-$(command -v kotlinc || true)}"
java_tool="${java_tool:-$(command -v java || true)}"
swift_tool="${swift_tool:-$(command -v swiftc || true)}"
for task_tool in "$kotlinc_tool" "$java_tool" "$swift_tool"; do
  if [ -z "$task_tool" ] || [ ! -x "$task_tool" ]; then
    echo "Required compiler or Java runtime unavailable; provide --kotlinc, --java and --swiftc." >&2
    exit 2
  fi
done
if [ "$(uname -s)" != Darwin ]; then
  echo "The Swift dynamic-library harness requires macOS; no test was run." >&2
  exit 2
fi
if ! mkdir "$output"; then
  echo "Output must be a new directory with an existing parent: $output" >&2
  exit 2
fi
output="$(cd "$output" && pwd -P)"
script_dir="$(cd "$(dirname "$0")" && pwd -P)"
repo_root="$(cd "$script_dir/../.." && pwd -P)"
mkdir "$output/tmp" "$output/modules"
export TMPDIR="$output/tmp"
export CLANG_MODULE_CACHE_PATH="$output/modules"
if [ -z "${SDKROOT:-}" ]; then
  if ! command -v xcrun >/dev/null 2>&1 || ! SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"; then
    echo "macOS SDK unavailable; select Xcode command-line tools." >&2
    exit 2
  fi
fi
export SDKROOT
export JAVA_HOME="$(cd "$(dirname "$java_tool")/.." && pwd -P)"
export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:-} -Djava.io.tmpdir=$output/tmp"

"$kotlinc_tool" "$script_dir"/kotlin/*.kt \
  "$repo_root/android/app/src/main/kotlin/com/aetron/app/StepSensorHandler.kt" \
  -include-runtime -d "$output/android-queue.jar"
"$java_tool" -jar "$output/android-queue.jar"

for task_module in UIKit CoreMotion Flutter; do
  "$swift_tool" -swift-version 5 -emit-module -emit-library -module-name "$task_module" \
    "$script_dir/swift/$task_module.swift" -emit-module-path "$output/$task_module.swiftmodule" \
    -o "$output/lib$task_module.dylib"
done
"$swift_tool" -swift-version 5 -I "$output" -L "$output" -lUIKit -lCoreMotion -lFlutter \
  "$repo_root/ios/Runner/AetronPedometerDriver.swift" \
  "$repo_root/ios/Runner/AetronStepSensorPlugin.swift" "$script_dir/swift/main.swift" \
  -o "$output/queue-probe"
DYLD_LIBRARY_PATH="$output" "$output/queue-probe"
