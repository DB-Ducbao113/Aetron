# EC-P6-01 exact millisecond consumer fixtures

Run in a disposable checkout of `0991a8cbbc7175ea598e04c773e14585e4874247`. Copy the two checked-in test files at this path from the independent evidence branch into that checkout. The inputs and expectations are in `consumer_test.dart`. No production code is needed from the evidence branch. Use Flutter 3.47.1, Dart 3.13.1, Deno 2.9.7 and the native Isar library for the host.

```sh
flutter pub get --offline
trace_dir=$(mktemp -d /tmp/aetron-p6-ms.XXXXXX)
export P6_ISAR_NATIVE_LIB="$HOME/.pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib"
export P6_MS_TRACE="$trace_dir/client.json"
export P6_MS_WORKER_READBACK="$trace_dir/worker.json"
flutter test --no-pub --concurrency=1 --reporter expanded \
  --exclude-tags worker-readback tooling/verification/p6_ms/consumer_test.dart
deno test --cached-only --allow-env=P6_MS_TRACE,P6_MS_WORKER_READBACK \
  --allow-read="$P6_MS_TRACE" --allow-write="$P6_MS_WORKER_READBACK" \
  tooling/verification/p6_ms/worker_consumer_test.ts
flutter test --no-pub --concurrency=1 --reporter expanded \
  --tags worker-readback tooling/verification/p6_ms/consumer_test.dart
```

Commands run in sequence even when an assertion reports a failure. The first writes 13 synthetic rows after the storage/DTO control. The second writes the real worker results in the shape consumed by the Dart remote decoder. The last test decodes those results and observes the actual telemetry widgets. There is no HTTP dispatch or native location access. The fixture supplies authored support to the real finalizer. The separate EC-P6-02 suite exercises the real Record provider with controlled streams.
