# Aetron — Comprehensive pre-installation audit

Ngày: 2026-12-08. Trạng thái: source fixes TESTED; iOS Field RC build3 đã cài và smoke backend thành công; comprehensive QA BLOCKED, production HOLD.

## 1. Revision, phạm vi và mức bằng chứng

Base thực tế `6d0013ec1a354536eff391e007fd0d16659db510`, nhánh `integration/final-system-rc`, worktree có sẵn `/Users/baobungbu/Aetron/.worktrees/final-system-rc`. Fetch origin đã thành công; canonical vẫn là nhánh local này, không tạo lại nhánh cũ. Bản sửa runtime: `9876ad48686b983a7da42343e959054c299bfb93`. Harness-only follow-up: `6fa35cb482cd1d15fb88b2ed4f5b437b9a4e621e`; runtime sources giống `9876ad48`. Commit cuối và artifact được ghi ở §17 sau build.

Đây là báo cáo thực thi sửa lỗi, không phải chứng nhận mọi dòng source không có lỗi. Inventory đọc/hash toàn bộ text được track trong các cây ứng dụng/backend/native/test/tooling; review ngữ nghĩa tập trung vào đường runtime và rủi ro. Các tiêu chí chưa chạy được ghi riêng. **Audit toàn diện và QA toàn hệ thống chưa thể PASS khi còn các khoảng trống thiết bị/UI/hiệu năng và private fixtures.** Không dùng tổng số test xanh để thay thế các tiêu chí chưa kiểm chứng.

OS: `/Users/baobungbu/Vibe Coding/agent-company-os`, commit `5241f586ac091b2e3e9a8c8160cb2bb674c7a525`, 41 skill đã discovery. Routing/spec/checkpoint ở task local bị ignore `tasks/2026-12-08-comprehensive-preinstallation/`; user specification §1–26 là nguồn yêu cầu. Spec validator PASS. Reviewer độc lập `/root/independent_audit`; gate review được kiểm chứng bằng `verify-gate.py --gate code-review`. Không sửa OS.

## 2. Inventory module và dependencies

Inventory baseline: 1.009 text files; 320 Dart files trong lib; graph import từ `lib/main.dart` đạt 295 nodes (gồm target import). Đây là graph static, chưa mô hình hóa đầy đủ generated `part`, conditional/native/asset loading. 48 file không tới qua import không đồng nghĩa 48 dead modules. Census: 58 unawaited calls, 19 Timer references, 32 StreamSubscription references, 190 setState calls, 5 lifecycle observers. Các số này hỗ trợ tìm kiếm, không chứng minh mỗi callback đã được runtime-test.

| Module/cây | Trách nhiệm và dependencies thực tế | Bằng chứng/coverage |
|---|---|---|
| main → app/MyApp/AuthWrapper/bootstrap | Khởi tạo Supabase, secure session, Isar, notifications, native glass; auth → profile → shell | Source, analyzer, simulator startup; sửa session/profile |
| core/providers/constants/storage | Riverpod auth user; flags/source pins; SQLite + secure storage | New isolation/persistence regression |
| core/services | GPS, motion/native steps, notifications, live activity, metadata, acquisition | Native source survey; full suite; device capabilities chưa thực địa |
| activity/shell/onboarding | Chọn activity, navigation, setup | Widget suite và simulator backbone; mọi nhánh onboarding chưa chạy đầy đủ |
| auth | Registration/login/logout/reset/upgrade, OAuth callback | Unit/widget, actual local Auth REST, callback positive/negative; email/OAuth provider thật chưa chạy |
| profile | SQLite/remote profile, avatar, goals, account deletion | Sửa và regression owner race, async avatar, lookup error |
| home/history/analytics | Dashboard, filters, charts, PR/credit/statistics | Full widget/domain tests; exhaustive live UI state matrix chưa hoàn tất |
| settings/legal | Theme/units/notification/privacy/legal | Existing widget tests; hardware permission/accessibility chưa đủ |
| workout/data | LocalDB/Isar schemas, pending sync store, raw/summary/processing remote adapters | Native Isar tests; real PostgREST custody/RLS/revision/nonce |
| workout/domain | Engine, GNSS preprocessing/AEKF/ledger, custody, indoor steps, coverage/finalization/eligibility | Existing scientific/WP12/invariance regressions; không đổi thuật toán |
| workout/presentation | Recording lifecycle, summary/details, shared map/route geometry, insights | Existing tests; simulator E2E đang/đã chạy theo §10 |
| iod/data/domain/presentation | Live classifier và các chế độ nghiên cứu, sensors/models/debug evidence | Full parity tests khi fixture có; optional external replay vẫn skip |
| shared/aetron + kinetic + formatters | Design tokens/components, modals, maps, unit formatting | Full widget/geometry suites; không redesign |
| backend/functions | 46 tracked text artifacts; authenticated endpoints, deterministic/route workers, AI/recovery/shared logic | Deno lint/check, 231 tests, actual HTTP |
| backend/migrations/tests | 40 migrations, 8 SQL regressions, RLS/RPC/triggers/views/credit/queue/cron | Dựng stack mới 58321, 40/40 ledger, 8/8 SQL |
| iOS/Android | Plists/manifests, native step bridge, background, live activity, signing/build | Source/config survey; fresh build outcomes §17; physical acceptance chưa có |
| CI/release | CI SQL/HTTP/contract checks, dispatcher canary, gated packaging/production hold | Contract 10/10, real schema, production hold remains |
| test/integration_test/tooling | 235 text test artifacts baseline, 2 integration harnesses, 264 tooling text files | Full default tests; private/specialist opt-in exclusions §8 |

Chi tiết inventory/hash/import edges: private evidence `source-inventory.json`. Danh mục submodule lib thực tế:

| Path | Tracked files |
|---|---:|
| `lib/app/app.dart` | 1 |
| `lib/app/bootstrap.dart` | 1 |
| `lib/core/constants` | 3 |
| `lib/core/legal` | 1 |
| `lib/core/localization` | 1 |
| `lib/core/providers` | 3 |
| `lib/core/services` | 23 |
| `lib/core/storage` | 2 |
| `lib/core/utils` | 1 |
| `lib/dev/main_motion_trial.dart` | 1 |
| `lib/dev/motion_trial_replay.dart` | 1 |
| `lib/features/activity/presentation` | 1 |
| `lib/features/analytics/presentation` | 9 |
| `lib/features/auth/presentation` | 11 |
| `lib/features/history/presentation` | 8 |
| `lib/features/home/domain` | 1 |
| `lib/features/home/presentation` | 7 |
| `lib/features/iod/data` | 11 |
| `lib/features/iod/domain` | 19 |
| `lib/features/iod/presentation` | 4 |
| `lib/features/legal/presentation` | 4 |
| `lib/features/onboarding/presentation` | 1 |
| `lib/features/profile/data` | 6 |
| `lib/features/profile/domain` | 6 |
| `lib/features/profile/presentation` | 22 |
| `lib/features/settings/presentation` | 7 |
| `lib/features/shell/presentation` | 3 |
| `lib/features/workout/data` | 18 |
| `lib/features/workout/domain` | 61 |
| `lib/features/workout/presentation` | 48 |
| `lib/features/workout/providers` | 2 |
| `lib/main.dart` | 1 |
| `lib/shared/aetron` | 12 |
| `lib/shared/formatters` | 1 |
| `lib/shared/kinetic` | 24 |

Các implementation nghiên cứu (legacy IOD models, alternative stop/step estimators, dev motion entrypoint) và generated parts được phân loại là candidate cần xác minh caller; giữ lại để không phá benchmark/thesis. Không xóa dựa trên import graph. Direct dependency census không thấy Dart import cho cupertino_icons/fl_chart/table_calendar/connectivity_plus/wakelock_plus; chưa tháo package vì cần kiểm tra plugin/transitive/build contracts trước, không suy diễn đó là lỗi runtime. Không thêm dependency/framework/schema.

## 3. Các lỗi được xác nhận và sửa

Chỉ các lỗi có reproduction dưới đây được tính là confirmed. Tất cả test transport/storage dùng dữ liệu tổng hợp; không xóa tài khoản hoặc DB thật.

| ID | Mức | File:line (source đã sửa) | Reproduce → expected/actual trước sửa | Root cause → correction | Regression/kết quả |
|---|---|---|---|---|---|
| D01 | P0 | user_profile_remote_datasource.dart:160 | Gọi delete A, giữ Storage request, switch B rồi release; expected không xóa B, actual RPC chạy theo B | RPC xóa auth.uid() dùng session thay đổi sau await; kiểm tra owner trước/sau wait, pin JWT của A kể cả trong token-await race; signout chỉ khi current owner khớp | account_deletion_isolation: owner mismatch/storage wait/token wait/signout, PASS |
| D02 | P1 | user_profile_remote_datasource.dart:160 | RPC trả PGRST202; expected fail giữ dữ liệu, actual fallback DELETE core tables rồi success trong khi auth identity còn | Bỏ fallback không atomic; chỉ canonical transaction RPC thành công mới cho phép local cleanup | Missing-RPC test RED→GREEN; không còn table DELETE |
| D03 | P1 | secure_local_storage.dart:76 | Secure write throw; expected không có token plaintext, actual SharedPreferences chứa session | Bỏ plaintext fallback, migration chỉ thành công sau secure write, giữ legacy chưa migrate để recover | Secure-storage failure/migration/read tests RED→GREEN |
| D04 | P1 | secure_local_storage.dart:27 | Secure write/delete lỗi hoặc A write chậm sau logout/B; actual restart phục hồi A | SDK nuốt persistence exception; thêm nonsecret per-key invalidation tombstone + FIFO read/write/delete; barrier sau error vẫn chạy, migration private không deadlock | Failed replacement/logout + delayed A→logout/B RED→GREEN |
| D05 | P2 | avatar_providers.dart:149,232 | Invalidate provider trong updateAvatarUrl hoặc lỗi remote; actual dead Ref/state hoặc success giả, cache bị đổi | Check mounted/current owner sau async; hiển thị lỗi; restore display khi removal fail; cache sau remote acknowledgement | Disposal/error/duplicate-action tests RED→GREEN; picker/camera phần cứng chưa chạy |
| D06 | P1 | user_profile_repository_impl.dart:109; auth_wrapper.dart:298 | Cache rỗng + fetch SocketException; expected retry/error, actual false→onboarding | Chỉ remote null thành công mới là missing profile; propagate network/auth failure; retry dùng read và finally reset spinner | Profile lookup error vs genuine absence PASS |
| D07 | P2 | app_translations.dart:17 | Khởi tạo rồi dispose trước SharedPreferences resolve; actual setStateNotifier after dispose | Check mounted trước publish | Dedicated language disposal test RED→GREEN |
| D08 | P2 | backend/supabase/config.toml:152; prepare_http_qa.py | Actual Auth generate_link với Field callback; expected field scheme, actual site_url web | Allow đúng `io.supabase.flutter://callback` và `com.aetron.app.fieldrc://callback`; generator dùng source config | Auth HTTP positive callbacks + untrusted URL negative control PASS; không gửi email |

Source paths đầy đủ nằm dưới `lib/features/profile/{data,presentation}` cho D01/02/05/06, `lib/core/storage` cho D03/04, `lib/core/localization` cho D07. Giới hạn: mọi persistence đều hỏng đồng thời không thể đảm bảo durable state; OS secure-store/hardware failure thực tế chưa fault-inject trên iPhone. Không tuyên bố toàn bộ login/logout hay account-deletion UX đã được thiết bị chấp thuận.

## 4. Review độc lập và before/after

CHECK-01 tự tái hiện wrong-owner RPC và partial-success fallback. CHECK-02 yêu cầu callback đúng scheme. CHECK-03 REQUEST CHANGES vì delayed write còn phục hồi session; maker thêm FIFO và 2 regression. CHECK-04 rerun độc lập 21/21 PASS và APPROVE phạm vi diff. CHECK-05 review harness-only bootstrap fix; không đổi assertion ghi/sync/credit. Không có approval ngụy tạo cho toàn hệ thống.

RED logs: `account-delete-red.log` (4 fail trước fix), `secure-storage-red.log` (5 fail,1 pass), `secure-resurrection-red.log` (2 fail), `secure-serialization-red.log` (2 fail), `profile-async-red.log` (3 fail,1 pass), `language-disposal-red.log` (1 fail), `recovery-redirect-red.log` (real Auth callback fail). GREEN: `focused-final.log`, `independent-final.log`, `recovery-redirect-green.log`, `backend-http-final.log`.

Hai lỗi compile trong test mới và một xung đột Flutter native-assets khi hai agent test đồng thời được xử lý trước chạy RED hợp lệ; không tính chúng là product defects. Sau đó mọi Flutter command được tuần tự hóa giữa maker/checker.

## 5. Danh sách file thay đổi

- `backend/supabase/config.toml`
- `backend/tests/backend_http_e2e.py`
- `backend/tests/prepare_http_qa.py`
- `lib/core/localization/app_translations.dart`
- `lib/core/storage/secure_local_storage.dart`
- `lib/features/auth/presentation/screens/auth_wrapper.dart`
- `lib/features/profile/data/datasources/remote/user_profile_remote_datasource.dart`
- `lib/features/profile/data/repositories/user_profile_repository_impl.dart`
- `lib/features/profile/presentation/providers/avatar_providers.dart`
- `test/account_deletion_isolation_test.dart`
- `test/profile_async_integrity_test.dart`
- `test/secure_local_storage_test.dart`

Harness follow-up: `integration_test/prefield_workout_test.dart` chờ AuthWrapper trước signout trên simulator tái sử dụng. Report này là artifact bổ sung; không thay đổi runtime.

## 6. Kiểm thử đã chạy trên candidate

| Kiểm tra | Kết quả thực tế | Giới hạn |
|---|---|---|
| flutter analyze --no-pub | 0 issues | Không thay cho runtime/device |
| Full flutter test --no-pub --reporter json | Baseline 1.458 pass /3 fail /25 skip → final trước device input 1.479 pass /3 fail /25 skip; sau bản sao Field DB thật:1.480 pass /2 fail /25 skip | Test loader/setUpAll/tearDownAll loại khỏi count; hai failure còn lại là historical/original inputs; không đổi assertion |
| New focused regressions | 21/21 maker và independent | Synthetic transport/storage |
| Deno lint / check | PASS; 34 lint inputs; entrypoint/shared type check | Không chứng minh runtime hạ tầng |
| Full Deno tests | 231/231 PASS | No live LLM/email |
| Fresh Supabase migrations | 40/40 PASS, stack mới 58321/DB58322 | Isolated, không linked/production |
| PostgreSQL regression | 8/8 PASS trên stack cũ và mới | Transaction fixtures |
| Authenticated local HTTP | PASS toàn harness trên stack mới | Actual Auth/PostgREST + localhost Deno workers; không gọi provider email/LLM |
| Dedicated authenticated REST | 26 scenarios PASS; 1.682 observations,1.675 exact persisted identities,0 duplicate insertion | Temporary REST+clone DB; diagnostic JSON formatting differences1.002 không phải persisted-identity loss |
| Real automatic dispatcher | 3/3 PASS: initial,late-evidence,route | cron→pg_net→Edge Runtime→signed worker; revision/nonce check; source copies verified |
| Raw contract | Node10/10; full serializer and actual schema checks | Legacy five-field mismatch negative control được giữ |
| Scientific/WP12/geometry/persistence/credit | Included default full suite PASS cho các executed cases | Skips và private originals không tự biến thành PASS |
| Pub advisory check | OSV224 hosted versions,0 reported advisory | Không cover CocoaPods/Maven, unpublished vulnerabilities |
| Current text secrets scan | 542 paths scanned;0 matched privileged-key/JWT/private-key literal | Pattern scan, không chứng nhận lịch sử Git/private archives |

Lệnh tái chạy dùng đúng worktree và build defines riêng tư. Source/runtime package versions giữ nguyên. Các semantics RPC và auth.uid được đối chiếu [Supabase Dart RPC](https://supabase.com/docs/reference/dart/rpc) và [RLS](https://supabase.com/docs/guides/database/postgres/row-level-security); behavior header/token-await được kiểm tra thêm trong source package version đang cài. Production preflight được kiểm tra như hold gate; không deploy hoặc gọi linked mutation.

## 7. Ba failure ban đầu và provenance dữ liệu thiết bị mới

- `inspect_backups_test.dart`: cần `exports/research_7_sessions/ios_device_backup_20261105`.
- `inspect_live_iphone_test.dart`: cần `/tmp/iphone_live_check/Documents/default.isar`.
- `isar_device_verification_test.dart`: cần `/tmp/iphone_post_launch/Documents/default.isar`.

Ban đầu cả ba fail ở kiểm tra existence. Sau in-place install/launch, đã tải thực tế Field RC `Documents/field-benchmark/default.isar` vào `/tmp/iphone_post_launch/Documents/default.isar`; `isar_device_verification_test.dart` PASS trên bản sao temp và checksum download không đổi. Đây là DB Field hiện tại, không giả làm production/historical DB. Hai test inspect original/historical vẫn FAIL đúng vì thiếu input. Chúng chỉ mở/mutation bản sao temp khi input tồn tại. Không dựng DB synthetic dưới các tên này để giả làm device evidence; không đụng original private backup. Native Isar synthetic custody/recovery tests khác vẫn chạy thật và PASS. Những failure này chưa chứng minh lỗi ứng dụng, nhưng cũng chưa được giải quyết về bằng chứng. QA toàn bộ vẫn không all-green.

## 8. Review từng skip

Không đổi skip/assertion nhằm làm xanh suite. Hai Xu opt-in synthetic cases được liệt kê riêng đã chạy bổ sung 2/2 PASS với AETRON_XU_STREAMING_G04=true; không retune production; default suite vẫn ghi25 skip.

| Test | Lý do/giới hạn đã kiểm tra |
|---|---|
| `walking_oak_replay_test.dart` — Replay matched ShakeUnlock and CiTIUS through the actual Walking detector and adapter | Missing opt-in matched ShakeUnlock/CiTIUS replay path. |
| `oxford_reference_step_detector_test.dart` — matches the original Oxford Java implementation on every author trace | Set AETRON_OXFORD_TRACES and AETRON_OXFORD_JAVA_CSV |
| `oxford_reference_step_detector_test.dart` — real walking adapter on all 12 Oxford phone-validation recordings | Set AETRON_OXFORD_TRACES |
| `polyline_local_cache_public_benchmark_test.dart` — local cache codec on public GPS replay output | Missing saved public replay path. |
| `iod_cross_platform_public_benchmark_test.dart` — Public IOD replay on ciod | See the public IOD replay protocol. |
| `iod_cross_platform_public_benchmark_test.dart` — Public IOD replay on har_pmd | See the public IOD replay protocol. |
| `iod_cross_platform_public_benchmark_test.dart` — Public IOD replay on advio | See the public IOD replay protocol. |
| `iphone_snapshot_reconciliation_test.dart` — Inspect copied iPhone Isar and reconcile stale cloud sessions | Requires AETRON_PHONE_AUDIT_DIR |
| `uliss_pdr_outage_benchmark_test.dart` — ULISS masked GNSS gaps use handheld acceleration and independent foot trajectory | Set AETRON_ULISS_DATA and AETRON_ULISS_PVT after preparing NAV-PVT. |
| `brajdic_harle_paper_benchmark_test.dart` — Brajdic–Harle published traces and parameters versus Aetron step counting | Set AETRON_BRAJDIC_DATA to the extracted Cambridge author dataset |
| `brajdic_harle_paper_benchmark_test.dart` — same Brajdic–Harle WPD parameters on independent Oxford traces | Missing Oxford labels/traces hoặc labeled shake dataset theo skip expression. |
| `brajdic_harle_paper_benchmark_test.dart` — Brajdic–Harle on labeled stationary phone shaking | Missing Oxford labels/traces hoặc labeled shake dataset theo skip expression. |
| `staga_published_stop_benchmark_test.dart` — Published and causal stop detection on held-out STAGA | Set AETRON_STAGA_CSV to the STAGA CSV |
| `xu_published_step_benchmark_test.dart` — Xu Sections 2–3 on all 25 constrained author traces | Set AETRON_XU_DATA to the corresponding author checkout |
| `xu_published_step_benchmark_test.dart` — Xu Sections 2–3 on all 25 unconstrained author traces | Set AETRON_XU_UNCONSTRAINED_DATA to the corresponding author checkout |
| `iphone_raw_sync_audit_test.dart` — Compare physical recording GPS sample identities | Requires AETRON_PHONE_AUDIT_DIR |
| `xu_streaming_g04_contract_test.dart` — paired seed-42 stationary control reports counts and demands zero fixed emissions | Opt-in AETRON_XU_STREAMING_G04 chưa bật trong default suite; supplemental result ghi riêng. |
| `xu_streaming_g04_contract_test.dart` — duplicate, reset, gap and terminal frontier preserve capture order | Opt-in AETRON_XU_STREAMING_G04 chưa bật trong default suite; supplemental result ghi riêng. |
| `widget_test.dart` — App widget can be constructed | Unconditional legacy smoke placeholder; không có acceptance evidence, giữ nguyên để không che thay đổi coverage. |
| `renaudin_uliss_benchmark_test.dart` — Renaudin cadence and Aetron indoor step length against ULISS stride labels | Set AETRON_ULISS_DATA to the extracted author archive |
| `iod_workout_integration_test.dart` — CIOD source labels replay through live classifier and workout hint policy | Set AETRON_CIOD_CSV for original source replay |
| `oxford_hapt_held_out_benchmark_test.dart` — Oxford step variants on HAPT held-out stationary activities | Missing opt-in HAPT root. |
| `iod_ciod_live_input_benchmark_test.dart` — CIOD original labels: legacy DeepIOD adaptations and live input gate | Set AETRON_CIOD_CSV to the original CIOD CSV for opt-in research replay |
| `fritsch_carlson_paper_benchmark_test.dart` — TU Wien walking shared masked epochs versus Fritsch–Carlson | Set the TU Wien walking data path |
| `fritsch_carlson_paper_benchmark_test.dart` — TU Wien cycling shared masked epochs versus Fritsch–Carlson | Set the TU Wien cycling data path |

## 9. Scientific integrity và measurement invariance

Diff baseline→runtime candidate không thay đổi `lib/features/workout/domain`, `lib/core/services`, native iOS/Android, backend scientific shared functions hoặc migrations. Không đổi AEKF covariance/noise/quality thresholds, trajectory smoothing, source arbitration, custody, ledger hoặc unit equations. Default scientific/parity/historical fixtures đã chạy cùng suite. Isar schema/LocalDB/pubspec.lock/FieldInfo/pbxproj cũng byte-unchanged so với previous iOS `cef10eba`. Source invariance mạnh hơn suy diễn từ giao diện, nhưng không phải đo độ chính xác thực địa mới. Giữ hạn chế Cycling/indoor distance/calories; mocked sensor integration không nhận authoritative Valid credit.

Runtime trace được đối chiếu: RecordScreen→WorkoutSessionNotifier→sensor controller/location+steps/motion→engine/AEKF/accepted-edge ledger→frozen finalization→drained local writes→Isar final session→raw queue exact acknowledgements→processing queue→revision/nonce-guarded workers→canonical eligibility/credit→summary/history. Summary save không đồng nghĩa raw-sync success. Stop owner được pin và kiểm tra; pause operation được await trước shutdown; auxiliary history/live activity không phải durability acknowledgement. Không sửa đường này khi không có reproduction lỗi.

## 10. UI/UX và application flows

Simulator: iPhone17 Pro/iOS26.5, existing disposable QA device. Build khởi tạo Supabase/Isar/notifications/native glass thành công. Lượt đầu kẹt ở mandatory password upgrade vì simulator khôi phục session cũ và tài khoản fixture chưa có upgrade/profile; đó là tiền điều kiện test, không bypass security gate. Seed tài khoản tổng hợp mới với profile và trạng thái registration hợp lệ; sửa harness chờ AuthWrapper rồi normal signout. Không xóa storage hoặc đổi tài khoản thật. Lượt cuối trên `6fa35cb4` PASS 1/1 sau 68s: Walking start/pause/resume/stop, actual Isar/raw identity HTTP, History/Details và automatic worker result; controlled mocked GPS không nhận Valid credit. Hai lượt đầu thiếu điều kiện session, lượt thứ ba fixture username25 vượt max24; đã tạo fixture17 ký tự và giữ nguyên validation. Screenshot recording thực tế được lưu private; capture sau khi test kết thúc không chứng minh summary. Kết quả cuối/screenshot được ghi thêm ở §17.

Các feature auth/profile/goals/home/history/analytics/settings/notifications/AI/legal được inventory và có existing test coverage; chưa có bằng chứng chạy mọi feature ở mọi trạng thái empty/loading/error/retry trên nhiều màn hình. Chưa đủ VoiceOver/TalkBack, Dynamic Type, keyboard/safe-area exhaustive, map zoom/pan live trên điện thoại. Không thay design language. Physical screenshot không thu được vì screenshotr service unavailable; không dùng screenshot cũ làm final-source evidence.

## 11. Native và dữ liệu trước cài

Devicectl xác nhận `com.aetron.app` và `com.aetron.app.fieldrc` cùng cài trên iPhone15 Pro Max. Ban đầu passcodeRequired=true; sau user mở khóa, query mới xác nhận false. Trước update/launch, Field Documents listing0 entries; copy sang thư mục private thành công nhưng trống, không gọi đó là backup Isar có dữ liệu. Production app container/Isar không bị xóa, mở/migrate thử hoặc ghi. Original private GPS recovery archive không bị dùng làm fixture.

Field plist giữ location Always/WhenInUse, Motion, background location, Local Network cho backend LAN, live activity và URL scheme riêng. Product plist/manifest và scientific native code unchanged. Fresh signed build phải xác minh main/extension đều field prefix, signing profile expiry, capabilities và checksum trước update. Simulator debug không chứng minh native hardware/battery/OS-kill custody.

## 12. Security/privacy

D01–D04 là lỗi đã xác nhận và sửa. Actual account A/B isolation: workout/GPS/read/write/identity RPC RLS; missing auth; mixed invalid batch atomic rejection; claim nonce; stale worker publication; forged trusted RPC; late-evidence credit suspension đều được test trong isolated REST. API eligibility/metrics authority không chuyển sang client. Actual Auth untrusted redirect vẫn bị từ chối. Không weaken RLS/HMAC/password rules.

Không secret hoặc trace riêng được đưa vào report. Dart defines chứa disposable key/password lưu0600 trong ignored/private evidence. Current text scan không phát hiện key đặc quyền nhưng không xóa vấn đề lịch sử được ghi ở REPOSITORY_CONSOLIDATION.md: unpublished history có private field metadata, chưa được phép public. Không push. TLS/pinning/MITM trên thiết bị, revoked-token UI, avatar hardware/secure store failures thực trên iPhone chưa kiểm tra đầy đủ.

## 13. Hiệu năng/reliability

Đã thử Xcode Instruments Time Profiler trên đúng iPhone/Profile process, cửa sổ dự kiến15s idle/1 lần. Công cụ exit13: `Timed out waiting for device to boot` dù app được devicectl launch và hydrate thành công. Không thu được trace CPU hữu dụng, không có số đo hiệu năng vật lý để kết luận. Plan/log được giữ; không đổi setting hoặc security để ép profiling thành công.

Final Flutter host run50,509s (lượt trước khi có device fixture67,4s); đây là throughput kiểm thử host, không phải hiệu năng điện thoại. Route long-geometry synthetic benchmark PASS trong suite. Chưa có số đo profile/release CPU/memory/battery, long workout/large DB trên iPhone; không suy luận từ simulator debug. Không tối ưu hoặc thêm framework dựa trên phỏng đoán.

## 14. Repository cleanup và bảo tồn

Giữ4 nhánh local `main`, `integration/final-system-rc`, `research/final-refinement`, `report/thesis`;3 worktrees đều có mục đích. Không tạo worker worktree/feature branch; chỉ1 checker read-only cần cho maker≠checker. Không có clean redundant worktree đủ lý do để xóa. Không drop stash, force-push, prune history hoặc merge main. Loại plaintext fallback/deletion fallback lỗi, bỏ import thừa; không xóa scientific code chỉ vì không tới từ main.

Research root giữ uncommitted scientific changes và test; main `067b3591`, research `b30d0fa2`, thesis `c6ab9143` và archive refs giữ nguyên. Historical docs/evidence và private recovery giữ nguyên. Đã xóa đúng2 stopped stateless Auth rollback containers do tác vụ này tạo, sau khi Auth REST mới PASS; không mount/DB data trong các container đó. Không sửa DB production. Dữ liệu QA tổng hợp và logs giữ riêng ngoài Git. Clean integration state sẽ được xác nhận sau commit report.

## 15. Traceability và các gate còn mở

Spec/user §1–26 được index trong task artifact; không coi section-level indexing là proof mọi subclause đã executed. Core source fixes đã reproduced/reviewed/tested. Backend actual isolated acceptance đã chạy. Gate QA comprehensive còn BLOCKED do private fixtures, physical recording/lifecycle/trials, exhaustive UI/accessibility, performance và các optional source datasets. Không mark PASS hoặc giảm tiêu chí để phát hành. Artifact build/inspection và physical launch/network branch đã hoàn tất theo user §26; không coi đó là comprehensive QA PASS.

## 16. Evidence và cách chạy lại

Evidence private working `/tmp/aetron-comprehensive-20261208`; bản lưu bền trong ignored `build/field-rc/preinstallation-20261208/evidence` đã lưu sau build. Không publish toàn bộ logs/defines/DB copies.

```sh
flutter analyze --no-pub
flutter test --no-pub --reporter json
flutter test --no-pub test/secure_local_storage_test.dart test/account_deletion_isolation_test.dart test/profile_async_integrity_test.dart
cd backend
deno lint supabase/functions
deno test --allow-all supabase/functions
python3 tests/backend_http_e2e.py .aetron-e2e-comprehensive-20261208
python3 tests/field_dispatch_http_qa.py --output /a/new/private/receipt.json
```

Không chạy lại dispatcher khi còn queued/running jobs; script fail-closed. SQL dùng psql ON_ERROR_STOP trên local Docker mới; REST clone runner/evidence có commands cụ thể và từ chối tên DB ngoài test. Không dùng production linked project.

## 17. Final source/build/device outcome

Final clean **code** commit: `6fa35cb482cd1d15fb88b2ed4f5b437b9a4e621e`. Runtime correction commit9876ad48;6fa35cb4 chỉ sửa integration harness. Full default suite sau device fixture thực: **1.480 PASS /2 FAIL /25 SKIP**. Hai Xu opt-in bổ sung2/2 PASS. iOS simulator Walking E2E1/1 và Android emulator Walking E2E1/1 PASS; cả hai giữ actual Isar/HTTP/automatic dispatcher nhưng GPS điều khiển và không nhận Valid credit.

Source archive SHA256: `32548bee46a5f631f49b3193dd17b5327092a3187dff03bed1b2bb6564656456`. Exact revision và fingerprint đã tìm thấy trong AOT App.framework binary. Main app/Live Activity codesign deep/strict PASS; main `com.aetron.app.fieldrc`, extension `com.aetron.app.fieldrc.WorkoutLiveActivity`; version1.0.1/build3. Provisioned target đúng iPhone15 Pro Max. Main provisioning expires `2026-12-15T04:52:44Z` (15/12/2026 11:52:44 giờ Việt Nam); extension expires `2026-12-15T04:52:40Z`.

- iOS IPA mới: `build/field-rc/preinstallation-20261208/aetron-field-rc-6fa35cb4-ios.ipa`, 19,418,180 bytes.
- IPA SHA256: `a9f5e12915cfa9b104a9d814bc8bd7d4638e087261369c1b7213befe68a2e79d`.
- Signed app: `build/field-rc/preinstallation-20261208/ios-derived/Build/Products/Profile-iphoneos/Runner.app`.
- App.framework SHA256: `231e3f313825670a77e2ff037eb68dbef3f0a59258eb20fab0cef4463499602f`.
- Android debug arm64 Field APK: `build/field-rc/preinstallation-20261208/aetron-field-rc-6fa35cb4-arm64.apk`, 110,230,243 bytes.
- APK SHA256: `74fb8ab66eb3accf4d2d0d7034563823549f64105a8703e4f1e75590f8881b76`; AAPT xác minh package/labelField riêng. Lượt Android build đầu thiếu environment flag không được chọn làm artifact; build lại với `AETRON_FIELD_TEST_BUILD=true` và identity verification mới được lưu. Không cài artifact sai identity.

In-place iOS installation thành công; installed inventory giữ production `com.aetron.app`1.0.1(2) và Field RC1.0.1(3). Actual launch thành công, process/Isar/native controls hiện diện. Actual backend LAN `http://192.168.1.185:57321` được kiểm tra bằng callback token chuẩn với QA riêng: device `getUser`, profile/history/goals HTTP200 và downloaded Field SQLite chứa đúng owner vừa hydrate. Docker NAT source IP không được dùng riêng để quy kết thiết bị. Đây không phải test nhập mật khẩu bằng tay hay physical workout.

Tài khoản trên phone cuối là **QA riêng cho thiết bị**, khác simulator/emulator và không có workout mô phỏng ở backend. Credentials local0600: `backend/.aetron-e2e-final-rc-20261208/preinstallation-phone-account.json`. Profile70kg/175cm là dữ liệu tổng hợp, phải cập nhật chính xác trước đánh giá stride/calories hoặc đăng nhập Field account của chủ máy. Không bắt đầu buổi hoạt động vật lý; không ghi GPS thật giả làm accuracy evidence.

Screenshot actual simulator đã xem: `candidate-final-ui.png` và `candidate-recording.png` (recording; đã mở xem). `candidate-summary.png` thực tế là màn hình Home sau khi harness đóng app, không dùng làm evidence Summary. Capture Android sau test có thể là ứng dụng trước đó được resume; không dùng làm evidence final-source UI. Trạng thái lỗi fixture trước sửa ở `simulator-candidate.png` và `candidate-latest.png`, không gọi đó là product UI defects. Physical screenshot đã thử bằng idevicescreenshot nhưng screenshot service không khả dụng; không bịa ảnh iPhone. Exhaustive visual/accessibility acceptance vẫn mở.

Commit chứa báo cáo cuối là documentation-only; lấy SHA bằng `git log -1 --format=%H -- docs/integration/COMPREHENSIVE_PRE_INSTALLATION_AUDIT.md` hoặc manifest artifact sau commit. So sánh source chứng minh reporting commit không đổi runtime6fa35cb4; không dùng build cũ thay thế build mới.

## 18. Hướng dẫn cài đặt và rollback

Chỉ dùng signed Field RC app được xác minh ở §17. In-place update `com.aetron.app.fieldrc`; không uninstall hoặc clear storage. Original `com.aetron.app` tiếp tục giữ riêng. Phone đã được unlock và callback/hydration smoke PASS. Khi bắt đầu controlled trial, kiểm tra LAN/backend57321 còn reachable, cấp Location Precise/Motion/Local Network phù hợp rồi login tài khoản local có onboarding/password hợp lệ. Field account cũ được ghi trong handoff chưa hoàn tất profile/upgrade; hoàn tất qua UI hoặc dùng tài khoản phone-only ở §17, không gọi nó là physical verified.

Rollback là update lại artifact Field RC tương thích schema, giữ storage; không restore private production DB lên sandbox Field. Không deploy migrations/workers/mobile production.

## 19. Unresolved limitations

Hai private original/historical iPhone inputs còn fail; actual-current Field DB schema test đã PASS; default skips25; đã có physical launch/callback/network/profile-cache evidence nhưng chưa có đủ physical recording/sensor/lifecycle/accuracy evidence; chưa exhaustive mọi UI state/features/accessibility; chưa profile device performance/native background/kill trials; history privacy chưa được cleared cho publication. Những giới hạn này không biến thành xác nhận ứng dụng lỗi, cũng không được gọi là PASS. Không tuyên bố toàn source bug-free.

## 20. GO/NO-GO tách biệt

- Installation readiness: **GO cho in-place Field RC; đã thực hiện thành công**, identity/signing/provisioning/storage/schema và original app coexistence được kiểm tra. Không là whole-system acceptance.
- Controlled field-testing readiness: **GO có giới hạn cho owner-controlled diagnostic acquisition/smoke**, sau khi người dùng cấp Location Precise/Motion/background phù hợp và dùng profile đúng; **NO-GO cho scientific/accuracy acceptance** khi chưa có physical recording/trial evidence. Không tự bắt đầu hoạt động hoặc tune vào final trial.
- Production release readiness: NO-GO / HOLD. Không deploy, publish hoặc merge main; cần explicit owner approval và đủ acceptance evidence.

Screenshot được xác nhận cho runtime Recording (simulator, GPS tổng hợp): [candidate-final-ui.png](../../build/field-rc/preinstallation-20261208/evidence/candidate-final-ui.png). Không phải ảnh điện thoại vật lý.
