# Independent P6 fixture registration

Baseline `7185a35b2db60b82feeb4494b21a4fd1f07218cf`. All fixtures are synthetic and exercise local host APIs. Approval is in [the scientific ledger §5.17](../../../docs/research/RESEARCH_EXECUTION_STATUS.md#517-scientific-supervisor-verdict--p6-contracts-g04-and-bounded-implementation-2026-12-01). The executable fixture files are the frozen membership and expected outcomes. Evidence records SHA-256 over the fixture bytes, avoids position/timing claims about iPhone operation, and retains baseline red assertions as executable tests outside the normal shipping suite.

## S2 · Dart coordinator over real temporary Isar with controlled transport

Fixture `raw_gps_ack_test.dart`, SHA-256 `1e2e69c365246224c22b6b06923fa749e32f6cc21f9a0634be798172ecf2471b` frozen before the corrected run. The initial pre-run digest `b761eaa970500c9278ddde050c3f064cb74fa946fa1ebdb556b1d743122c5dbf` used Dart `==` for an Isar-local and UTC `DateTime` in S2-02. That precondition did not identify the fixture row. It was changed to `isAtSameMomentAs` before rerun, preserving signatures, event order and all acceptance assertions. Instantiate the shipping coordinator and `LocalDB` with the packaged Isar library and a temporary documents directory. Transport holds the first upload using Completers at the exact in-flight boundary. The independent acknowledgment oracle is the set of persisted members of each successfully submitted snapshot. The synthetic cloud key is the actual SQL conflict target `(workout_id, timestamp, latitude, longitude)`.

| Case | Frozen event order | Independent expected custody |
|---|---|---|
| S2-01 | Persist A@20, B@10; successful flush in that order | A and B both acknowledged on one success. |
| S2-02 | Persist A@20; hold its write; persist B@5; acknowledge A; restart coordinator and force drain from Isar | Initially only A acknowledged. Finalization drain succeeds once the remote has both A and B. |
| S2-03 | Persist A@20; hold its write; persist B@20 at other coordinates; persist same key as A under a separate workout; acknowledge A | A alone acknowledged. Conflicting coordinate and other workout remain pending. |
| S2-04 | Persist A@10, B@20; simulated failure after first committed remote member; retry whole batch | No local acknowledgments after failed call. Exactly two unique keys and two acknowledged rows after retry. |

```sh
flutter pub get --offline
P6_ISAR_NATIVE_LIB="$HOME/.pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib" \
  flutter test --no-pub --concurrency=1 --reporter expanded tooling/verification/p6/raw_gps_ack_test.dart
```

## SQL-01 · Raw archive identities and metadata collision

Fixture `raw_identity.sql`, SHA-256 `d75a545227bb97513844d3622e900088461a2dd67f49aef64bcf740a3e8ef706`. Apply actual raw table and idempotency migrations to a synthetic PostgreSQL schema. Use the cached Supabase PostgreSQL 17.11.0.004 arm64 image with network disabled and no ports. The fixture supplies an empty workout owner table and a deterministic `auth.uid()` stub in a new database. The expected six retained rows in insertion order are `first-source`, `conflict`, `late`, `other-owner`, ordinary source, and combined recovery/future marker. Verify timezone spellings for the same instant collapse, repeated identical point keys preserve the first metadata, changed coordinates at the same instant and equal keys from distinct workouts coexist, and owner 11 sees five rows through the shipped SELECT policy. Both marker/plain insert orders are covered. Scope is local PostgreSQL storage only.

## D2 · Worker audit vs saved distance

Fixture `worker_audit_test.ts`, SHA-256 `f753890fe84f7e3cc15e3de817255b9c0de8b83235a0e359e19736290af7d799`. Invoke the actual exported worker calculation with the six approved EC-14A future/paused cases. Adapt source tags and membership from `wp14_closure_evidence_20261201.json` (`6a45371cfeaf6868cd7362f519d0191878c43f4b437d2829e2b0c6b6dbb1f749`) and positions from `wp14_future_ingress_fixture_20261201.json` (`7a0a2f5d9f79a59dade7e68cfa32bf6343b1af38d82d461fcc62031d2150fdf0`). Use synthetic v1 claims carrying frozen terminal scalars. This checks the worker boundary after Record, not a fresh Record execution. Exact expected raw archive count is 5 recovery, 4 paused, with terminal scalars conserved. No eligibility claim follows from matching those scalars. Report the recovery/gap/audit semantics actually seen by the baseline.

One isolated D2-01 challenge directly exercises the plain future marker at 3 s between valid legs. The independent meridian arc formula gives two nonbridging adjacent 2.22 m segments on `[0,2]` and `[4,6]`. Flagged fix remains in raw count 5. A feasible v1 saved client total of 0.007 km is held exactly in both cases. This is a deterministic guard test, with no new dataset or runtime policy.

```sh
deno test --cached-only tooling/verification/p6/worker_audit_test.ts
```

## M1 · Terminal gross-energy and independent arithmetic

Fixture `terminal_energy_test.dart`, SHA-256 `22b3edb4102e34388dda30ae2870d347ccaf909ec50f6227407884edd1da3aca`. Synthetic 70 kg profile, elapsed active duration 3,600 s, tested movement duration 1,800 s, known stale state kcal 17, and all three recorded-GPS modes. Profile/terminal-calculator reference comes from published Compendium codes 17190 (3 mph, 3.8 MET), 12070 (7 mph, 11 MET) and 01050 (17 mph, 12 MET) and gross arithmetic of `MET × 70 kg × 0.5 h`. Expected rounded kcal 133, 385, 420. Use exact 1.609344 km/mi to derive the input distance and the independent elapsed-speed reference. These are engineering arithmetic controls on the finalizer entry point with a synthetic raw fix to select the existing distance policy. No observed calorie burn or recorded journey is represented.

```sh
flutter test --no-pub --concurrency=1 --reporter expanded tooling/verification/p6/terminal_energy_test.dart
```

## M3 · Independent interval arithmetic

Fixture `motion_coverage_test.dart`, SHA-256 `48d0855c2ad76a15f08144264c85764706c03ab08cccdc8c88aa286ffbaecc8a`. The test-only endpoint-set oracle gives 2,600 ms moving, 500 ms known stationary and 900 ms unknown, with 4,000 ms elapsed active and 1,000 ms manual pause. Delayed, duplicated, overlapping and reordered inputs are clipped to owned active intervals at microsecond precision. The shipping `WorkoutMotionAccounting` public component supplies only the moving integer-second projection, expected 2. A separately declared 999 ms supported interval and an unsupported period both expose scalar 0; this deliberately demonstrates why legacy zeros cannot identify support. The private oracle assumes supplied stationary intervals have already been corroborated and establishes no stationary sensor policy or persisted schema behavior.

```sh
flutter test --no-pub --concurrency=1 --reporter expanded tooling/verification/p6/motion_coverage_test.dart
```

## Local SQL command

```sh
instance=aetron-p6-independent-7185a35
docker run -d --rm --network none --pull never --name "$instance" \
  -e POSTGRES_PASSWORD=p6-fixture-local public.ecr.aws/supabase/postgres:17.11.0.004
docker exec -u postgres "$instance" pg_isready
# Continue after the instance reports that it is accepting connections.
docker exec -u postgres "$instance" createdb --template=template0 p6verify
tar -cf - tooling/verification/p6/raw_identity.sql \
  backend/supabase/migrations/202604130001_raw_tracking_tables.sql \
  backend/supabase/migrations/202607040002_raw_tracking_idempotency.sql \
  | docker exec -i "$instance" tar -xf - -C /tmp
docker exec -u postgres "$instance" psql -X -v ON_ERROR_STOP=1 \
  -d p6verify -f /tmp/tooling/verification/p6/raw_identity.sql
docker stop "$instance"
```

## Cross-runtime lookup oracle

`metric_lookup_controls.json` (SHA-256 `3dc66c5d42695512358f7990cb1af375bde234740e4c53e4495564342d49bbc3`) pins eight checks for both language adapters. The expected code values are from the official 2024 Compendium tables. The exact 1.609344 multiplier derives kilometer input values. The ±0.000001 km/h controls isolate strictness of the approved Cycling 20 mph comparator. These are input probes. Both tests decode the invalid string tags explicitly. Successful lookup is separate from metric availability. The [cross-runtime review](../../../docs/research/P6_INDEPENDENT_BASELINE_VERIFICATION_20261201.md#cross-runtime-checks-and-remaining-semantic-differences) discusses the remaining source and storage differences.

```sh
flutter test --no-pub --concurrency=1 --reporter expanded tooling/verification/p6/metric_lookup_test.dart
deno test --cached-only tooling/verification/p6/metric_lookup_test.ts
```

Verified at baseline source identity, 8/8 per language. Test SHA-256s: Dart `f54cf6821f95aa50157a4a1ffcbff141dff0deae497f787aaf91593b44647c22`, TypeScript `5fdcfb5f3436d9c79a4b96ecafaa9cbe1fd7d758fa4e621e80e504a53951e063`.
