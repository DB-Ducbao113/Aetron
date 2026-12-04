# Frozen P6 transport/provenance bridge

Fixture approval source `2403771ff3315c2aba9a106f2fc12ea1d34cd2e2` §B. Baseline runtime matches `7185a35b2db60b82feeb4494b21a4fd1f07218cf`. Integrate only test and reporting artifacts. This synthetic run reaches the actual Dart raw upload HTTP builder, actual finalizer/claim serializer and exported TypeScript worker precheck and calculation. HTTP is intercepted by `MockClient`. The replay table is a first-write `ON CONFLICT DO NOTHING` model grounded by the previously executed real PostgreSQL migrations. No second SQL benchmark. No genuine user or device data. Hosted PostgREST, auth and worker handler are outside this replay.

Frozen before execution:

| Input | SHA-256 |
|---|---|
| `raw_upload_provenance_test.dart` | `c3768f45cfabeaf4a81669192d5ec65772c8a7641060a53aeb7520b86d83ca4b` |
| `worker_transport_provenance_test.ts` | `073d21202030808ffe0d0f29fad75af0feb87614b99a4bc456e80803de1a113e` |

The first run used Dart fixture `8e8df77fea32e2879f6b1a58c66e8a95b7153ad99e0264ca47fc37d14f0cf054`. The rerun adds comments and local analyzer directives for the offline fixture outside `test/`. The inputs, expectations and executable logic are identical.

Use four equimeridian pre/post anchor observations at `0, 2, 4, 6 s`, at latitudes `10, 10.00002, 10.00004, 10.00006`. Add two observations at capture 3 s, one with the ordinary source and one with the combined recovery/future-at-receipt source. Use the original publication of that tag on `965f9c1` as engineering provenance. First POST includes the chosen center row and fixed pre/post anchors. Second POST retries the exact sample identity or supplies distinct coordinates. Capture and receipt clock values are not inferred by the test. Finalizer inputs include all declared capture observations, official 7 m, active elapsed 8 s, and stored moving 6 s. Report original posted observation count, distinct stored rows, retained tags, readiness and raw audit/selected result separately.

| Case | Submitted center rows | Data oracle and baseline worker check |
|---|---|---|
| PB-01 | Ordinary then flagged, same position | Six HTTP observations, five stored keys, ordinary retained. No deferral. Archived tag loss permits one 6.67 m segment in the old audit. |
| PB-02 | Flagged then ordinary, same position | Six observations, five keys, combined tag retained. Old recovery marker splits into two 2.22 m segments and reports two recovery breaks. |
| PB-03 | Ordinary then flagged at 10.000031°, a distinct position | Six observations and six keys, both tags retained. One parsed-instant conflict and two recovery breaks under baseline processing. Two 2.22 m segments. |
| PB-04 | Ordinary then flagged, same position. Omit the distinct 4 s row from the POST. | Six claimed observations, five unique claimed keys, four stored rows. `awaiting_raw_gps_upload`. Follow the actual handler branch and skip metric computation. |

Three complete rows preserve 0.007 km saved distance exactly. Arc lengths derive from `6,371,000 m × latitude change (rad)` on this fixture. PostgreSQL raw GPS target is `(workout_id, timestamp, latitude, longitude)`. The mock asserts the exact path, conflict target, `Prefer: resolution=ignore-duplicates`, POST list, UTC timestamps and transmitted tags. The Dart trace is the sole input to Deno. Archive trace and worker output locally. Check the release P6 pin separately from this run and leave integrated outcome gated where absent.

```sh
flutter pub get --offline
run="$(mktemp -d /tmp/aetron-p6-provenance-run.XXXXXX)"
export AETRON_P6_TRANSPORT_TRACE="$run/dart-trace.json"
flutter test --no-pub --concurrency=1 --reporter expanded \
  tooling/verification/p6_transport/raw_upload_provenance_test.dart \
  > "$run/flutter.log" 2>&1
deno test --cached-only --allow-env=AETRON_P6_TRANSPORT_TRACE \
  --allow-read="$AETRON_P6_TRANSPORT_TRACE" \
  tooling/verification/p6_transport/worker_transport_provenance_test.ts \
  > "$run/deno.log" 2>&1
```
