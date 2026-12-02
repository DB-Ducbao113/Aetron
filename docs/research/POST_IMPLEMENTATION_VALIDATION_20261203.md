# Ki?m th? Core Engine sau t?ch h?p

Ng?y 2026-12-03. Nh?nh `ekf`, ?i?m b?t ??u `14759a191e90296418417bce7a553039a9119595`. Baseline tr??c c?i ti?n l? `08b8ae876cadff499b6887a70a4e5d9c91b7dd5d` theo quy?t ??nh B04.4. M? runtime ???c ki?m th? sau b?n s?a v?ng ??i `df3d64c7aa6599b77622a93800f5b7f76cc6669f`. Toolchain Windows d?ng Flutter 3.47.1, Dart 3.13.1 v? Deno 2.9.7. [Master Research Plan](MASTER_RESEARCH_PLAN.md#b044-tolerance-v?-adoption) ? [Quy?t ??nh B04.4](B04_4_CORE_ENGINE_DECISION_20261202.md)

**PASS** x?c nh?n m?t ph?p ki?m trong ph?m vi ghi b?n c?nh. **FAIL** ??nh d?u ng??ng ho?c tr??ng h?p ??i ch?ng th?t b?i. **SKIP** ghi nh?n ph?p ki?m do runner b? qua. **BLOCKED** ghi nh?n thi?u d? li?u, thi?t b? ho?c d?ch v? c?n thi?t ?? k?t lu?n. **NOT TESTED** ghi nh?n ?i?u ki?n ch?a ???c ch?y.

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
