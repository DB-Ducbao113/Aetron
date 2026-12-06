# Phân công tiếp QA ứng dụng — 2026-12-06

Trạng thái: **phân công đã đối soát; QA IN PROGRESS; PRE-FIELD NOT READY**.
Đây là checkpoint phân công, chưa thực thi thêm test và chưa chấp nhận candidate Anti-Shake.

## Căn cứ và số liệu

Yêu cầu: tiếp tục phân công từ báo cáo 227/277 cặp, QA-010 đã đạt hai nền tảng, QA-011 Android đạt/iOS đang kiểm tra, Android dock đã retest nhưng chờ đối soát; Anti-Shake đang hồi quy và QA-001 chưa đóng.

Đã kiểm tra `git status`, fetch và xác nhận checkout `ekf` khớp `origin/ekf` trước khi làm việc. Đã đọc [Master Research Plan](MASTER_RESEARCH_PLAN.md) và [Research Execution Status](RESEARCH_EXECUTION_STATUS.md). Ba lượt đối soát độc lập, chỉ đọc, bao phủ iOS, Android và Anti-Shake. Không sửa các thay đổi dở ở checkout gốc hoặc worktree QA.

Nguồn kiểm đếm là [cases.json tại 9eb8161b](https://github.com/DB-Ducbao113/Aetron/blob/9eb8161b2b9523202a25330f8ca3c65ea3204c12/docs/qa/pre_field_20261206/cases.json); checkpoint đã xác nhận thuộc `origin/research/adaptive-tracking`. Các báo cáo/provenance khác được đọc tại cùng SHA. Tài liệu điều phối này được công bố trên `ekf` theo AGENTS hiện hành; không tích hợp code hoặc thay kết quả QA từ nhánh adaptive vào `ekf`. Đợt này không chuyển nhánh công việc QA, không merge/push/deploy `main`.

| Môi trường | PASS | FAIL | BLOCKED | Chưa chạy | Applicable |
|---|---:|---:|---:|---:|---:|
| iOS | 106 | 0 | 0 | 20 | 126 |
| Android | 94 | 3 | 1 | 28 | 126 |
| Host | 22 | 2 | 1 | 0 | 25 |
| Tổng lab | 222 | 5 | 2 | 48 | 277 |

227/277 = **81,95% đã chạy**, gồm PASS và FAIL. **50 cặp chưa thực thi xong = 48 chưa chạy + 2 blocked**. Thêm 5 FAIL cần xử lý/retest, tổng cộng **55 cặp còn cần hành động**. Một host NOT_SUPPORTED được loại khỏi denominator. 16 cặp physical (8 iOS + 8 Android) vẫn NOT_TESTED, báo cáo riêng; không giao thực thi physical trong checkpoint này.

## Chủ trì và lịch thực thi

- **QA Lead / người tích hợp:** sở hữu duy nhất `cases.json`, generator và các báo cáo chung; đối soát retest, kiểm tra bằng chứng, cập nhật số liệu và xuất checkpoint. Tiếp nhận bản phân công này để điều hành execution; các lượt agent của checkpoint này chỉ đối soát, chưa chạy thiết bị.
- **QA iOS:** sở hữu 20 cặp I1–I7; ưu tiên QA-011 iOS và tính toàn vẹn dữ liệu.
- **QA Android:** sở hữu 28 cặp A1–A8 và 3 FAIL R1–R2; cùng người phụ trách môi trường gỡ G1.
- **Motion engineer:** đóng gói candidate và bằng chứng M1–M2; **QA độc lập** retest trước mọi đề nghị đóng QA-001. Người viết candidate không tự phê duyệt.
- **Người phụ trách backend/môi trường:** hỗ trợ các cửa sổ outage/delay, token, snapshot, worker và GMS; không tự ghi PASS thay QA.

Thứ tự: (1) kiểm kê build và đối soát retest sẵn có; (2) data safety, recording/GPS và candidate motion; (3) history/stats/maps; (4) layout/localization/performance; (5) hồi quy cấu hình cuối và kết luận gate. Gỡ GMS có thể làm song song trên emulator riêng. Tái sử dụng ca đã PASS nếu không bị thay đổi ảnh hưởng.

Mỗi simulator/emulator chỉ có một người điều khiển. iOS và Android chỉ chạy song song khi tài khoản/fixtures độc lập và không thay shared controls. Gateway outage/delay, worker dispatch, token/account mutation và seed dữ liệu cần cửa sổ độc quyền do QA Lead điều phối. Lưu trạng thái trước; khôi phục và kiểm tra lại sau cửa sổ. Không reset, clear data hoặc restore đè môi trường hiện hữu.

## Danh sách giao việc đầy đủ

Các ID dưới đây là **cặp ID–môi trường**. Không đếm một lần chạy hỗ trợ nhiều tiêu chí thành nhiều PASS nếu thiếu bằng chứng riêng cho từng tiêu chí.

| Batch | Môi trường | Trạng thái tại mốc | Số cặp | Case IDs |
|---|---|---|---:|---|
| I1 | ios | NOT_TESTED | 4 | DATA-06, DATA-07, HIST-08, AUTH-16 |
| I2 | ios | NOT_TESTED | 6 | REC-W05, REC-R05, REC-C05, REC-W07, REC-C07, MAP-05 |
| I3 | ios | NOT_TESTED | 3 | HIST-04, HIST-05, SET-03 |
| I4 | ios | NOT_TESTED | 3 | MAP-02, MAP-06, UI-03 |
| I5 | ios | NOT_TESTED | 2 | UI-04, UI-05 |
| I6 | ios | NOT_TESTED | 1 | ONB-02 |
| I7 | ios | NOT_TESTED | 1 | PERF-04 |
| A1 | android | NOT_TESTED | 4 | AUTH-16, DATA-06, DATA-07, LIFE-05 |
| A2 | android | NOT_TESTED | 4 | PERM-01, REC-W04, REC-W05, REC-R05 |
| A3 | android | NOT_TESTED | 3 | REC-W07, REC-R07, MAP-05 |
| A4 | android | NOT_TESTED | 4 | HIST-04, HIST-05, HIST-06, MAP-04 |
| A5 | android | NOT_TESTED | 5 | STATS-02, STATS-03, STATS-04, STATS-05, STATS-06 |
| A6 | android | NOT_TESTED | 1 | PERF-04 |
| A7 | android | NOT_TESTED | 3 | NAV-05, PROF-06, PERF-02 |
| A8 | android | NOT_TESTED | 4 | SET-04, UI-03, UI-04, UI-05 |
| R1 | android | FAIL | 2 | UI-01, UI-02 |
| R2 | android | FAIL | 1 | STATS-07 |
| G1 | android | BLOCKED | 1 | AUTH-17 |
| M1 | host | FAIL | 2 | ANTI-01, ANTI-02 |
| M2 | host | BLOCKED | 1 | ANTI-04 |

### iOS: điều kiện hoàn thành

- **I1, ưu tiên trước:** DATA-06 chuyển A→B→A qua UI/API, DATA-07 refresh thực rồi save; HIST-08 hoàn tất QA-011 iOS theo phạm vi Android đã kiểm tra: confirm/cancel lặp, response chậm khi chuyển trang, 503 queue/retry, đúng target UUID mất ở local/remote sau relaunch, survivor records/raw rows giữ nguyên. Chạy AUTH-16 cuối trên tài khoản disposable riêng; xác minh auth identity bị xóa và login lại bị từ chối, không chỉ logout/xóa profile. Giữ tài khoản gốc.
- **I2:** rapid controls ba mode giữ một session/save; kiểm tra UUID, Isar và canonical worker. GPS loss/recovery có bằng chứng source/service mất và phục hồi; dừng bộ phát tọa độ đơn thuần không chứng minh mất GPS. Không nối hoặc credit gap không được hỗ trợ.
- **I3:** fixture nhiều ngày và kỳ rỗng cho History; đối chiếu Details với bản lưu; kiểm tra chuyển đổi giá trị live/saved metric–imperial, không chỉ selector/nhãn.
- **I4:** styles/3D và offline map vẫn cho recording/save; UI-03 kiểm tra default/loading/empty/error/retry thực, phối hợp outage/delay với Android.
- **I5:** dùng simulator nhỏ thật và OS large text; chụp đủ điều khiển chính. Widget tests không thay native interaction; ghi và khôi phục cài đặt OS.
- **I6:** back/skip onboarding đến đúng setup một lần trên disposable owner.
- **I7:** dùng volume account riêng, ghi số bản ghi, build/device, load/scroll và thời gian quan sát; không làm bẩn cohort đối chiếu số liệu.

### Android: điều kiện hoàn thành

- **A1, ưu tiên trước:** cùng tiêu chí auth isolation/refresh/deletion như I1; kiểm tra LIFE-05 interrupt khi save rồi relaunch vẫn một UUID, durable local/remote/canonical. Chạy xóa disposable account sau các kiểm tra dữ liệu của tài khoản đó.
- **A2:** denied Location→Settings→quay lại không tự start; Walking save có một bản ghi đúng mode, durable và canonical; rapid controls Walking/Running không tạo duplicate.
- **A3:** loss/recovery Walking/Running có source/route/metric receipts, không credit unsupported gap; map tiêu chí riêng dù dùng chung execution.
- **A4:** nhiều ngày và empty period; số liệu Details khớp đúng record, charts/splits giữ unavailable, full map và Back hoạt động.
- **A5:** tính oracle từ cohort bản lưu trước khi đọc UI; kiểm tra Week/Month/Year, chart interaction và personal records, ghi rounding và unavailable. Cohort một ngày không chứng minh date boundaries.
- **A6:** volume account riêng và số lượng/thời gian/độ mượt quan sát có ghi nhận; phối hợp seed sau numeric-oracle snapshots.
- **A7:** achievement navigation/filters và earned/empty; 20 lần đổi tab, trạng thái cuối dùng được, giữ crash logs.
- **A8:** EN/VI ở core screens; loading/empty/error/retry; viewport nhỏ thật và OS large text. Khôi phục ngôn ngữ/font/viewport sau test.
- **R1 — QA-012:** người dùng đã báo retest đạt nhưng snapshot vẫn FAIL. Đối chiếu build/source và captures mới trước, không tự chạy lại nếu bằng chứng đủ. Build 6120610 có trước dock fix; cần artifact chứa 92da9eef hoặc hậu duệ có provenance. Review screenshot/XML và tap mọi tab trên các màn core ở cả hai theme, bounds nằm trên three-button inset, không dùng cách né bằng giới hạn tọa độ tap. Thiếu bằng chứng thì giữ FAIL và retest đúng build. Nguồn: [QA012_CORRECTION_VERIFICATION](https://github.com/DB-Ducbao113/Aetron/blob/9eb8161b2b9523202a25330f8ca3c65ea3204c12/docs/qa/pre_field_20261206/QA012_CORRECTION_VERIFICATION.md).
- **R2 — QA-007:** STATS-07 Android còn FAIL. Native retest cohort short/zero-distance ở EN/VI, Week/Month/Year, giữ true-empty controls và unavailable-distance semantics. Không bỏ sót khi đối soát riêng navigation.
- **G1:** AOSP thiếu Google Play Services; người phụ trách môi trường chuẩn bị emulator GMS riêng với QA build/TLS xác định, rồi QA kiểm tra chooser mở thực→Cancel→form signed-out dùng được. Error phục hồi trên AOSP chưa chứng minh cancel. Không gọi production để gỡ blocker.

### Anti-Shake: điều kiện bàn giao M1–M2

1. Motion engineer chụp inventory/diff và source fingerprint của **toàn bộ** client, validator, finalizer, worker và harness; ghi rõ dirty-state. Candidate trong worktree QA hiện chưa commit, chưa là bản native frozen/installed. Không gộp kết quả candidate vào pinned ledger hoặc mặc nhiên lấy log cũ cho source mới.
2. Bổ sung tài liệu thiết kế/provenance và protocol cho policy `native_rotation_corroboration_v1`, điều kiện evidence đủ/thiếu, tham số, baseline, controls, tolerances và guards trước vòng đánh giá tiếp. Chưa có đủ tài liệu để chấp nhận các tham số chỉ từ comment. Giữ Native Pedometer làm step authority đã chọn; không tự đặt threshold hoặc mở lại method selection.
3. QA độc lập chạy M1 với stationary no-GPS, startup/warmed stationary GPS và genuine controls; M2 thêm false→genuine recovery. Chạy hồi quy ANTI-03/05/06 đã PASS nếu bị candidate ảnh hưởng; không tính lại thành cặp mới. Bao phủ Walking/Running/treadmill, Cycling isolation, pause/resume, missing/stale/future evidence và không retrocredit. Đo steps/cadence/distance và coverage; thời gian/energy không được báo false-zero nếu không có support.
4. Chạy đúng native adapter→service→Record→finalizer→real canonical worker, đối chiếu UUID/numeric/support, idempotent dispatch và dữ liệu raw còn nguyên. Nếu tracking behavior đổi, chạy lại các System Benchmark endpoints bị ảnh hưởng, ghi PRE/POST và cập nhật runtime/evidence pin; không dùng protected Benchmark 1B để chỉnh candidate.
5. Bằng chứng local sơ bộ cho thấy giảm credited steps nhưng vẫn còn residual; chưa được rerun độc lập hoặc gắn đầy đủ với source mới. Không đóng QA-001 chỉ vì harness assertions xanh hoặc giảm số sai. Bàn giao exact SHA/fingerprint, raw commands/exit codes, metrics/guard results và limitations cho QA Lead; QA-001 **OPEN**, ANTI-04 giữ BLOCKED đến khi có bằng chứng đủ cho rejection/recovery.

Simulator/injection không chứng minh physical anti-shake, genuine gait accuracy, battery hoặc background reliability. Các phép đo phần cứng vẫn NOT_TESTED và release vẫn cần gate/owner authorization riêng.

## Đối soát trước khi sửa sổ

- QA-010 hai nền tảng và QA-011 Android đã có native PASS; không chạy lại toàn bộ nếu chưa có lý do hồi quy. Local-store thrown failure của QA-011 chỉ có host injection; không biến remote 503 queue thành native exception coverage.
- Chi tiết QA-010/011 trong `DEFECT_DETAILS.md` còn câu pending cũ. QA Lead sửa nguồn prose/generator rồi render, tránh cập nhật riêng file generated và bị ghi đè.
- QA-008/009 cần đối soát rebuilt-native/affected endpoint evidence; một ca save PASS không tự đóng causal timing criteria. Đây là rà soát evidence/defect disposition, không tạo thêm applicable pair tùy ý.
- `QA_RUNTIME_FREEZE.json`, `ENVIRONMENT_NOTES.md`, regression summaries và `QA_CONTINUE.md` có thông tin lịch sử. Cập nhật từ artifact/hash và per-case provenance thực tế, không suy installed runtime từ tên file hoặc HEAD.
- Chỉ QA Lead cập nhật canonical `cases.json`, chạy `python3 tooling/verification/application_qa/report.py` trong checkout QA đã đồng bộ, rồi kiểm tra cả tám báo cáo và manifest. Nhánh đích của QA implementation/evidence tiếp tục được xác định bởi instruction áp dụng cho checkout QA; tài liệu phân công này không tự cấp phép chuyển hoặc merge nhánh.

## Bằng chứng và checkpoint bàn giao

Mỗi batch trả: case–platform, build/SHA/fingerprint, input/setup, expected/actual, kết quả, screenshot + full tree/XML hoặc host receipts đúng tầng, raw command/exit code, đường dẫn/hash bằng chứng đã curate, bug IDs và blockers. Chỉ publish synthetic/anonymized evidence; credentials, tokens, signed URLs, DB dumps và personal/restricted data giữ private.

Chốt checkpoint sau mỗi batch nhất quán: kiểm tra phù hợp phần đổi; nếu sửa code, reproducer/red–green, affected regression và independent review; ghi cả FAIL/SKIP/BLOCKED. QA Lead serialize stage/commit/push, fetch và verify ancestry theo instruction của nhánh. Mỗi handoff có SHA/link, remote target, push/ancestry status, kết quả thực và việc còn chặn. Chưa có kết quả mới thì số 227/277 và verdict NOT READY giữ nguyên.

Kiểm tra thực tế tại checkpoint này: script Python chỉ đọc pinned JSON và bảng batch trả **PASS: 20 batches, 55/55 cặp được giao, 0 trùng, 0 thiếu, status khớp từng cặp**; baseline 222 PASS/5 FAIL/2 BLOCKED/48 NOT_TESTED, 227/277 đã chạy, 16 physical tách riêng đều khớp. Bốn liên kết được kiểm tra tồn tại trong repo/Git snapshot. `git diff --check` trả exit 0; kiểm tra staged diff được thực hiện lại trước commit. Không chạy Flutter/native/worker suite trong checkpoint chỉ lập phân công này.

Review độc lập tài liệu và pinned ledger: **APPROVE**, không có finding trọng yếu; không review/chấp nhận candidate Anti-Shake hoặc kết quả thiết bị trong verdict này.

## Checkpoint thực thi iOS đầu tiên

Người dùng đã cho bắt đầu thực thi và ưu tiên iOS. Checkpoint bằng chứng [e55d7aa2](https://github.com/DB-Ducbao113/Aetron/commit/e55d7aa2) đã push lên `origin/research/adaptive-tracking`, fetch và xác minh ancestry exit 0. Báo cáo canonical: [IOS_PRIORITY_EXECUTION.md](https://github.com/DB-Ducbao113/Aetron/blob/e55d7aa2/docs/qa/pre_field_20261206/IOS_PRIORITY_EXECUTION.md). Code/candidate motion dở ở các checkout cũ được giữ nguyên; không merge QA vào `ekf`.

Đối soát độc lập capture thật chốt HIST-04, ONB-02, PERF-04 iOS PASS; UI-05 FAIL với overflow chữ lớn (QA-014). Dated-fixture coverage phát hiện thêm STATS-02/04 iOS FAIL (QA-013), giữ lịch sử PASS một ngày. Sổ hiện **231/277 đã chạy: 223 PASS, 8 FAIL, 2 BLOCKED, 44 chưa chạy**; iOS 110/126 đã chạy, 107 PASS/3 FAIL/16 chưa chạy. Các bảng phân công phía trên giữ snapshot ban đầu tại 9eb8161b.

Kiểm tra: generator exit 0, manifest 1.780/1.780 path/hash hợp lệ, staged diff check exit 0; review độc lập xác nhận phạm vi 3 PASS/3 FAIL và từ chối các claim chưa đủ. Đây là checkpoint bằng chứng, chưa chạy lại Flutter application suite. QA-011 iOS tiếp tục thực thi; QA-013/014 đang sửa và cần review/rebuild/retest; QA-001 OPEN, physical 16 cặp NOT_TESTED, **PRE-FIELD NOT READY**.

### QA-011 iOS đạt và bản sửa UI đã kiểm tra

[59d19a6d](https://github.com/DB-Ducbao113/Aetron/commit/59d19a6d) đã push/verify ancestry trên `origin/research/adaptive-tracking`: QA-011 iOS scoped PASS qua confirm/cancel lặp, phản hồi chậm, 503 queue, relaunch và native retry. Chỉ 3 UUID fixture bị xóa; 142 bản export local (14 trường gồm metrics/audit) và 152 fullrows backend còn lại khớp baseline; 12 fullrows user1/raw counts giữ nguyên. Không gọi export local là full Isar serialization. Review bằng chứng độc lập APPROVE.

QA-013/014 đã sửa và review nguồn độc lập APPROVE; Flutter tiêu chuẩn **1.188 PASS / 6 SKIP / 0 FAIL**, analyzer 0; Simulator Debug **6120612** build thành công, source `6140ec60`, chưa đóng lỗi trước native retest. ONB-02 được chạy lại trên simulator mới với screenshot UDID/hash rõ ràng, thay bộ capture cũ chưa gắn chắc thiết bị. Manifest 1.887/1.887 hợp lệ; sổ **232/277: 224 PASS, 8 FAIL, 2 BLOCKED, 43 chưa chạy**. QA-001 và physical/release gates giữ nguyên; iOS tiếp tục được ưu tiên.

## Đã dừng theo yêu cầu người dùng

Người dùng yêu cầu dừng và rà soát tiến độ; không tự tiếp tục. Checkpoint bàn giao [2bd660f6](https://github.com/DB-Ducbao113/Aetron/commit/2bd660f6) đã push lên `origin/research/adaptive-tracking`, fetch/verify ancestry exit 0. [OWNER_STOP_REVIEW.md](https://github.com/DB-Ducbao113/Aetron/blob/2bd660f6/docs/qa/pre_field_20261206/OWNER_STOP_REVIEW.md) là trạng thái mới nhất và liệt kê đầy đủ việc dở.

Đã chốt ba native retest iOS STATS-02/STATS-04/UI-05 PASS qua review độc lập. Sổ cuối **232/277 đã chạy (83,75%): 227 PASS, 5 FAIL, 2 BLOCKED, 43 chưa chạy**; iOS **111 PASS/126**, còn **15** chưa hoàn tất; Android còn 28 chưa chạy. So mốc227/277 ban đầu tăng5 cặp đã chạy. Manifest1.955/1.955 hợp lệ, generator/staged diff checks exit0; không chạy thêm test hoặc sửa product code sau yêu cầu dừng.

Đã dừng driver/GPS mô phỏng và console/discovery; không còn faultflags. Buổi Walking mới lưu0,183248787km/193s, có History nhưng canonical vẫn queued; DATA-06/HIST-05 còn đối soát, DATA-07 chưa refresh thật, MAP-06 chưa thực thi. Không ghi PASS cho phần dở. Worker restart/dispatch chưa làm; dữ liệu/checkpoint cũ giữ nguyên. QA-001 OPEN; physical16 NOT_TESTED; PRE-FIELD NOT READY. Chỉ tiếp tục khi người dùng yêu cầu lại.
