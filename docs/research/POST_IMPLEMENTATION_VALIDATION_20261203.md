# Ki?m th? Core Engine sau t?ch h?p

Ng?y 2026-12-03. Nh?nh `ekf`, ?i?m b?t ??u `14759a191e90296418417bce7a553039a9119595`. Baseline tr??c c?i ti?n l? `08b8ae876cadff499b6887a70a4e5d9c91b7dd5d` theo quy?t ??nh B04.4. M? runtime ???c ki?m th? sau b?n s?a v?ng ??i `df3d64c7aa6599b77622a93800f5b7f76cc6669f`. Toolchain Windows d?ng Flutter 3.47.1, Dart 3.13.1 v? Deno 2.9.7. [Master Research Plan](MASTER_RESEARCH_PLAN.md#b044-tolerance-v?-adoption) ? [Quy?t ??nh B04.4](B04_4_CORE_ENGINE_DECISION_20261202.md)

**PASS** x?c nh?n m?t ph?p ki?m trong ph?m vi ghi b?n c?nh. **FAIL** ??nh d?u ng??ng ho?c tr??ng h?p ??i ch?ng th?t b?i. **SKIP** ghi nh?n ph?p ki?m do runner b? qua. **BLOCKED** ghi nh?n thi?u d? li?u, thi?t b? ho?c d?ch v? c?n thi?t ?? k?t lu?n. **NOT TESTED** ghi nh?n ?i?u ki?n ch?a ???c ch?y.

## Phase A ? Validation tr?n host

| Ph?p ki?m | K?t qu? |
| --- | --- |
| Flutter suite chu?n sau s?a | **PASS** 976 PASS, 31 SKIP, 0 FAIL. Ch?y `--exclude-tags external-data --concurrency=2`. BENCH-01 trong l??t n?y ?o 172,5 ?s/fix, ??t ng??ng d??i 500 ?s/fix. |
| Flutter analyze v? Deno | **PASS** Flutter analyze 0 v?n ??. Deno **148/148**. |
| V?ng ??i v? l?u phi?n | **PASS** 32/32 trong ba l??t sau s?a v?i c?ng nh?m h?i quy. Ki?m ch?ng l?i kh?i ??ng ??n mu?n, tr? k?t qu? permission sau stop, gi?i ph?ng li?n ti?p, 40 chu k? m?/??ng listener v? retry l?u c?ng phi?n. |
| PostgreSQL v? migration | **PASS** 35/35 migration v?i d?ch v? cron/net/vault m? ph?ng v? 6/6 b? SQL. **PASS** EC-P6-03 **2/2** v?i Record v? Worker th?t ? host. **BLOCKED** chu?i migration nguy?n b?n d?ng ? migration th? 14 v? thi?u `pg_cron`, Ubuntu/WSL tr? `HCS_E_SERVICE_NOT_AVAILABLE`. Hai l??t c? ph?m vi tri?n khai kh?c nhau. [Runner](../../tooling/verification/post_implementation/postgres_migration_replay.ts) |
| D? li?u thi?u | **BLOCKED** hai export GNSS l?ch s?, checkpoint/vector DeepIOD v? CAP-ALSTM, PedEval c?n r?ng bu?c quy?n v? custody, v? c?c c? s? d? li?u Isar t? iPhone. **SKIP** khi runner opt-in thi?u input CIOD/ADVIO/HAR-PMD cho ph?p ki?m comparator, ho?c th? m?c audit iPhone. Hai l??t Java Oxford ban ??u skip ?? ???c ch?y l?i. |

C?c l??t Flutter tr??c s?a ghi nh?n **FAIL** ? BENCH-01 v?i 506,273 ?s/fix so v?i ng??ng d??i 500 ?s/fix khi ch?y c?ng c?c benchmark. L??t c? l?p qua ng??ng v?i 170,7 ?s/fix. M?t l??t full v? c?c l??t t?p trung sau ?? t?i l?p l?i ??n sau khi test durability ho?n th?nh. Reporter GitHub truy ra `MissingPluginException(getAll)` do Record ??c tu? ch?n Live Activity tr?n Windows. Regression t?ch ri?ng ghi nh?n m?t l??t ??c tr?n ???ng ch?y c?, v? 0 sau khi ki?m tra h? tr? n?n t?ng tr??c khi g?i. Hai s?a ch?a k?m theo tu?n t? ho? teardown sensor v? ch? d?ng BLE do phi?n IOD ?? kh?i ??ng. C?c assertion v? s? li?u, storage v? ng??ng ti?p t?c ?p d?ng. [Durability](../../test/recording_durability_test.dart) ? [V?ng ??i](../../test/step_tracking_lifecycle_validation_test.dart) ? [IOD](../../test/iod_gps_cache_order_regression_test.dart)

L??t qu?t to?n b? th? `external-data` tr? **12 PASS / 7 SKIP / 28 FAIL** theo reporter. Trong 28 l?i, 27 do fixture thi?u n?u trong b?ng. Ca HAPT c?n l?i d?ng sai th? m?c cha v? **PASS** khi ch?y l?i t? ??ng root. Nh?m b? sung HAPT v? IOD ??t 7/7 v?i CIOD trong controller Record. Ph?p ki?m C-Mobile tr?n c?ng 13 phi?n CIOD x?t 10.283/10.400 m?u (98,88% coverage), g?m 117 m?u abstain. Hai ca Java Oxford ?? ???c ch?y l?i b?ng JBR 21.0.10 v? source t?c gi? `dfd079a` v?i c?ng 12 trace Oxford. Nh?m Oxford/Brajdic **PASS 7/7**. C?c l??t c? input bao g?m TU Wien, Brajdic?Harle, Oxford, ShakeUnlock, Xu constrained/unconstrained, ULISS, STAGA v?i thi?t l?p ?? kho? v? cache Polyline. C?c k?t qu? public l? ??i chi?u d? li?u t?ng d?ng. [Oxford Java](https://github.com/Oxford-step-counter/Java-Step-Counter/tree/dfd079a2678c8d29adbba08de840367f4d4fcd41) ? [Brajdic?Harle](https://doi.org/10.17863/CAM.12982) ? [ULISS V2.1](https://doi.org/10.57745/ZCBIIB) ? [STAGA](https://osf.io/34sft/)

## Phase B ? C?c ???ng ch?y thu?t to?n ?? x?c minh

| T?ng | Ph?p ki?m v? ph?m vi |
| --- | --- |
| GNSS preprocessing, Joseph EKF v? ??ng y?n | **PASS** ki?m tra hi?p ph??ng sai Joseph, th?i gian fix, admission/re-anchor v? quy?n g?n ch?ng trong Record. Replay Hervanta cho 0 m ? c? s?u l?t t?nh sau s?a. ??i chi?u ???ng ??ng ? Phase D. [Joseph](../../test/ekf_joseph_covariance_test.dart) ? [Record](../../test/wp12_record_causal_replay_test.dart) |
| Walking v? cadence | **PASS** ???ng Forest Oak ? adapter ? Record, ??c cadence, flush cu?i bu?i, pause/resume v? th? t? capture. **FAIL** ??i ch?ng l?c ?i?n tho?i ? Phase D v?n ph?t sinh b??c. [Step tracking](../../test/step_tracking_lifecycle_validation_test.dart) ? [Walking replay](../../tooling/verification/post_implementation/walking_runtime_replay_test.dart) |
| Running | **PASS** h?p ??ng MethodChannel v? nh?nh native ? plugin khi l?i, ki?m tra count/cadence khi m?t GNSS v? separation c?a Xu. Trong fixture Record, 8 b??c native ? 168 spm t?o 9,291 m fallback. Hai g?i quan s?t Xu c?ng 8 b??c nghi?n c?u v? t?o 0 m. Worker gi? ch?nh x?c s? b??c v? kho?ng c?ch c?a Record. [Record](../../test/wp12_record_causal_replay_test.dart) ? [PostgreSQL/Worker](../../tooling/verification/p6_ad/ec_p6_03_postgres_test.ts) |
| Step length, IOD v? Auto-Pause | **PASS** step-length branch c?a Walking v? Running, ki?m tra th?i gian Active v? c?c bi?n pause/resume. B? ki?m th? IOD x?c nh?n l?i khuy?n c? th? c?p nh?t nh?n m?i tr??ng, GPS m?i ???c ?u ti?n v? IOD t? n? kh?ng ??i ngu?n ?o. WP11 cadence control 4/4, WP12 capture control 5/5. [IOD](../../test/iod_workout_integration_test.dart) ? [Stop detection](../../test/stop_detection_sdd01_test.dart) |
| GNSS-first, MET, Isar v? Supabase | **PASS** ownership c?nh GPS v? fallback, Moving/Stationary/Unknown, kcal cu?i phi?n, v? Cycling gi? 0 b??c. Isar ki?m tra acknowledgement ??ng ID, retry v? x?c nh?n route server. PostgreSQL/Worker gi? provenance exact-key ? c? hai th? t? ghi. Kcal ? ??y ???c ki?m ch?ng b?ng h?p ??ng t?nh to?n MET. [Metrics contract](../../test/p6_m1_m3_m4_metrics_contract_test.dart) ? [Persistence](../../test/wp16_g04_persistence_sync_test.dart) |

WP14 strict ??t **25/25**, g?m 23 k?ch b?n Record, ki?m tra ??nh danh fixture v? ca Running native c?ng quan s?t Xu. C?c replay b? sung WP14 future ingress **8/8**, WP14 StepTrackingService **4/4**, WP05 ownership c?nh k? ti?p **5/5**, WP11 cadence **4/4** v? WP12 capture **5/5**. C?c ca trong b?ng d?ng lu?ng ?o v? persist th?t c?a app v?i s? ki?n ??u v?o ???c ph?t l?i. [WP14 fixture](wp14_contract_fixture_20261201.json) ? [WP12 fixture](wp12_shared_replay_fixture_20261201.json)

## Phase C ? Ch? ?? v? ?i?u ki?n

| ?i?u ki?n | Walking | Running | Cycling |
| --- | --- | --- | --- |
| Ngo?i tr?i | **PASS** replay 10 tuy?n GNSS/RTK v? c?c ca Record. | **PASS** Record v?i timeline GNSS. **BLOCKED** sai s? tr?n ???ng ch?y c? m?c ??c l?p. | **PASS** replay 10 tuy?n GNSS/RTK v? c?c ca Record. |
| Trong nh? v? m?t GPS | **PASS** ngu?n b??c, chuy?n ngu?n v? recovery qua Record replay. | **PASS** native/plugin trong c?c fixture, g?m l?u fallback v? ??i chi?u worker. | **PASS** m?t GPS v?n gi? c?ch t?nh kho?ng c?ch theo GNSS v? lo?i t?n hi?u b??c. |
| ??ng y?n, chuy?n ??ng ch?m v? l?c | **PASS** ?i?u ki?n ??ng y?n v? chuy?n ??ng ch?m theo fixture. **FAIL** ShakeUnlock c? false steps. | **PASS** ??ng y?n, GPS outage v? quan s?t Xu kh?ng t?o s? ?o. **BLOCKED** t? l? d??ng gi? c?a native v?i l?c v? ?? ch?nh x?c ch?y ch?m tr?n ?i?n tho?i. | **PASS** ??ng y?n/GPS h?t trong replay v? t?n hi?u b??c kh?ng c?ng kho?ng c?ch. **BLOCKED** qu?ng ???ng khi ??p r?t ch?m c? ground truth ??ng b?. |
| Pause/resume v? l?u phi?n | **PASS** anchor, terminal flush v? th? t? l?u. | **PASS** anchor, t?ch ngu?n ?o v? ti?p t?c sau pause. | **PASS** anchor, b? qua b??c v? ???ng GNSS. |
| Kh?a m?n h?nh, ghi n?n, c?nh b?o quy?n l?n ??u, ?? tr? sensor v? heap/pin | **NOT TESTED** tr?n iPhone th?t. | **NOT TESTED** tr?n iPhone th?t. | **NOT TESTED** tr?n iPhone th?t. |

Host Windows ch?a th?y thi?t b? Apple v? thi?u Xcode. P8 F01?F14 **NOT TESTED**. Ki?m th? thi?t b?, b?ng ch?ng benchmark iOS ??c l?p G06/Z3 v? nghi?m thu production **BLOCKED**. [H??ng d?n P8](app_validation/P8_MINIMAL_PHYSICAL_FIELD_GUIDE_20261202.md) ? [C?c ng??ng](P0_ACCEPTANCE_TOLERANCES_20261201.md)

## Phase D ? ??i chi?u tr??c v? sau

Hai checkout d?ng c?ng input, ground truth, admission, vai tr? tham chi?u v? th?ng k?. Walking l?y 10 tuy?n phase RTK. Cycling l?y 10 tuy?n phase/code RTK. RMSE g?p theo s? epoch c? v? tr?, c?n MAPE cho c?c tuy?n tr?ng s? b?ng nhau. Runner g?i `WorkoutTrackingEngine`, `GpsSmoothingService`, `WorkoutSessionFinalizer` v? Worker t?i ch?. Sau khi thu ph?n ??i chi?u, checkpoint `10e2980` x? l? v?ng ??i gi?i ph?ng sensor, IOD idle v? g?i Live Activity theo n?n t?ng. Replay Walking ??a gia t?c v?o `ResearchWalkingStepSensorAdapter` v? d?ng cadence th?c c?a Forest Oak. [Runner GNSS](../../tooling/benchmark/gps_saved_distance_replay_test.dart) ? [Runner cadence](../../tooling/step_benchmark/paired_runtime_cadence_test.dart) ? [K?t qu? m?y ??c ???c](post_implementation_benchmark_20261203.json)

| Ch? s? v? ??n v? | `08b8ae8` | Sau t?ch h?p | Coverage v? c?ch ch?m |
| --- | ---: | ---: | --- |
| GNSS Walking ? RMSE v? tr? | 2,543 m | 2,543 m | 1.535/1.535 epoch, 10/10 tuy?n |
| GNSS Walking ? MAPE qu?ng ???ng client v? Worker | 1,0361% | 1,0693% | 10/10 tuy?n |
| GNSS Cycling ? RMSE v? tr? | 7,467 m | 7,467 m | 2.113/2.177 epoch (97,06%), 10/10 tuy?n |
| GNSS Cycling ? MAPE qu?ng ???ng client v? Worker | 14,4251% | 14,4251% | 10/10 tuy?n |
| Hervanta ? t?ng kho?ng c?ch ? s?u l?t t?nh | 13,400 m | 0 m | C? s?u l?t ???c ch?m, t?ng c? c? c?c l?t 60 gi?y n?m trong capture d?i |
| Walking ? MAE s? b??c | 2,596 b??c/?o?n | 2,596 b??c/?o?n | 52/52 ?o?n CiTIUS ?i b? 10 s c? nh?n, 720 d? ?o?n tr?n 833 b??c th?t |
| Walking ? false steps khi ??ng l?c | 11,957/ph?t | 11,957/ph?t | 1.208 false steps ? 97/290 l??t |
| Walking ? false steps khi ng?i l?c | 9,758/ph?t | 9,758/ph?t | 1.149 false steps ? 90/290 l??t |
| Walking ? cadence MAE | 19,830 spm | 19,830 spm | 2.347/2.347 endpoint Oxford, 12 b?n ghi, c?a s? truth 6 s |
| Walking ? ?? tr? t? cu?i support t?i c?ng b?, p50/p95 | 3,905 / 8,903 s | 3,905 / 8,903 s | 835 support CiTIUS, th?i gian t? timestamp c?m bi?n trong replay |
| GNSS ? th?i gian x? l? tr?n host, ph?p ?o c? l?p HCMC | 227,0 ?s/fix | 170,7 ?s/fix | BENCH-01, c?ng app code ti?n x? l? + EKF. M?t l?n m?i checkout, ??c nh? s? li?u m? t? |
| Xu ? MAE quan s?t s? b??c, 5 Running c? nh?n | 3,00 | 3,00 | 5/5 trace c? nh?n |
| Xu ? MAE quan s?t s? b??c, 25 free-hand h?n h?p | 29,08 | 22,36 | 25/25 trace c? nh?n |

B?n s?a ??ng y?n ??a Google Pixel 7 full t? **10,353 m** xu?ng **0 m**, OnePlus Nord 2 full t? **3,047 m** xu?ng **0 m**. Ba replay Hervanta ?ang di chuy?n cho c?ng k?t qu? ? hai checkout. M?t c?nh Walking d?i 0,449 m b? lo?i tr?n tuy?n `Pixel_7_Pro/dataset_31`, l?m MAPE Walking t?ng **0,0332 ?i?m ph?n tr?m**. ??y l? ??nh ??i ?? quan s?t tr?n d? li?u c?ng khai t?ng d?ng. [Provenance B04.4](B04_4_CORE_ENGINE_DECISION_20261202.md)

Ca `C03-running-xu` d?ng c?ng chu?i g?i trong Record. Baseline t?nh 5 b??c v? 6,067 m t? Xu. B?n hi?n t?i l?u 0 b??c v? 0 m, ??ng th?i gi? 5 quan s?t Xu. Ca ?i k?m c? 8 b??c native v? cadence 168 spm x?c nh?n fallback v?n cung c?p s? ?o h?p l? khi m?t GPS. C?c gi? tr? n?y m? t? h?p ??ng ch?n ngu?n tr?n fixture.

Hai l??t ??u c?a runner Walking d?ng v? gi?i h?n 30 s v? l?i ??c kho? k?t th?c nh?n. Sau khi t?ng gi?i h?n ch?y v? ??c ??ng `until_us` t? fixture, c? hai checkout ch?m ?? 52 ?o?n. Hai receipt Walking tr?ng SHA-256.

??i ch?ng ?m ShakeUnlock **FAIL** v?i k?t qu? gi?ng nhau ? c? hai checkout. D? li?u Xu ch? ??nh l??ng quan s?t nghi?n c?u. Sai s? distance/step/cadence v? false steps/min c?a Running Core Motion, cadence b?n ??p Cycling, ?? tr? callback v? coverage tr?n iPhone th?t v?n **BLOCKED** do thi?u ngu?n tham chi?u gh?p c?p. C?c ph?p ?o th?i gian host d?ng ??ng h? kh?c v?i replay support v? kh?ng ??t ng??ng nghi?m thu thi?t b?.

### T?i l?p c?c ph?n ?? ch?y

- T? checkout s?ch, ch?y `flutter analyze --no-pub`, `flutter test --no-pub --exclude-tags external-data`, sau ?? `flutter test --no-pub --tags external-data` v?i ???ng d?n t?i d? li?u trong manifest. Ch?y Deno t? `backend/` v?i `deno test --allow-env --allow-read=../test/helpers/benchmark supabase/functions`.
- D?ng `deno run --allow-read tooling/verification/post_implementation/postgres_migration_replay.ts` t? root ?? ?p nguy?n b?n migration tr?n PostgreSQL nh?ng. Th?m `--platform-stubs` ?? ki?m tra t?t c? SQL v?i d?ch v? n?n m? ph?ng.
- B?t `AETRON_WP14_CONTRACT=true` v? `AETRON_WP14_STRICT=true` cho `test/wp12_record_causal_replay_test.dart`. ??t `AETRON_P0_WORKER_INPUT` t?i t?p JSON t?i ch? ?? ch?y ti?p `tooling/verification/p6_ad/ec_p6_03_postgres_test.ts` qua Deno.
- Trong c? hai checkout, d?ng `GPS_REPLAY_DATA`, `GPS_REPLAY_ACTIVITY` v? `GPS_REPLAY_RESULT` cho runner GNSS. Ch? Cycling d?ng `GPS_REPLAY_INCLUDE_CODE_RTK=true`. ??a s?u l?t static v? ba l?t ??ng qua `HERVANTA_GPS_FIXES_JSON` r?i ch?y ca Hervanta trong `tooling/benchmark/gnss_p01_p02_active_replay_test.dart`.
- Trong c? hai checkout, d?ng c?ng runner Walking v? `AETRON_WALKING_PAIRED_INPUT`/ `AETRON_WALKING_PAIRED_OUTPUT`. Cadence d?ng `AETRON_CADENCE_RUNTIME_ONLY=true` v? `AETRON_OXFORD_DATA` v?i 12 b?n ghi Oxford validation. Hai runner ch? ch?m ngu?n ?ang ch?y. [WP04 manifest](WP04_RUN_MANIFEST_20261201.md) ? [Ngu?n d? li?u v? vai tr?](P0_RESEARCH_REGISTRY_20261130.md)
