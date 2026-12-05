# AETRON — Final Adaptive Tracking: bàn giao để tiếp tục


## Trạng thái đã tiếp tục — 2026-12-06

**Phần host có thể thực thi đã hoàn tất trong phạm vi đã kiểm chứng.** Đọc
[báo cáo paired mới](ADAPTIVE_CORRECTED_SYSTEM_BENCHMARK_20261206.md),
[summary](adaptive_corrected_system_benchmark_20261206.json),
[receipt/seals](adaptive_corrected_paired_receipt_20261206.json) và
[review số liệu](adaptive_closure_review_20261206/06-code-review-numerical-closure.md).
Snapshot cũ phía dưới được giữ để truy vết; các mục benchmark còn thiếu trong
snapshot đó đã được hoàn tất, không còn là lệnh cần chạy lại.

- Runtime giữ nguyên9c7800d2, source fingerprint6ea955c1…; scorer1.2.0 giữ nguyên.
- Candidate: `run-20261205T170834Z-2e356730a37e`.
- Checkpoint74: `run-20261205T172300Z-aebdc2220382`.
- Compare: `compare-20261205T172318Z-e39fb5dcb466`.
- Mỗi run:914 source units/6398 module attempts;1328 EVALUATED,
  5070 NOT_SUPPORTED;0 ENGINE_FAILURE/UNAVAILABLE. Cả hai đã kết thúc và có
  exhaustive checksum seal, không phải hai partial logs cũ.
- MacroF1 theo nhóm/dataset:0→0.336930; accuracy28.9305%;
  Uncertain100→70.2679%. Pooled epoch Uncertain99.8566% vẫn được báo cáo.
  CIOD/HAR-PMD vẫn100% Uncertain;50 false Indoor ADVIO được giữ nguyên.
- Walking MAPE9.5294→11.5311% là regression, không được che hoặc tune sau freeze.
  Cycling giữ12.4983%; Running/fallback/physical latency accuracy NOT_SUPPORTED.
- Ledger:58,390 checked spans;0 known duplicate metres ở230 source units
  có bằng chứng;684 còn unknown. Không suy diễn thành physical ownership proof.
- Software chạy lại:Flutter1122 pass/6 declared skips/0fail;Record29;
  fresh worker11;Deno187;Python33/106/34;analyzer0issues.
  Lần historical external-data27fail do thiếu fixtures vẫn được ghi rõ.
- [APK và unsigned iOS bundle](ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json)
  đã rehash khớp receipt; không đổi runtime hoặc rebuild khác cấu hình.
- Software checkpoint3b85dd07 và candidate/review integration635785cc đã push,
  fetch và xác minh trên origin/research/adaptive-tracking. Checkpoint chứa
  báo cáo paired này được xuất bản sau review; xem Git log/remote cho SHA đó.
- Giữ nguyên dirty root/worktree cũ, main và ekf. Không deploy production.

**Còn lại:** owner signing/provisioning iOS và Physical Field Evaluation trên
Android/iOS với wheel distance, independently counted steps và crossing times,
background/lifecycle, native APIs, mixed-route totals, persistence/sync.
Các kết quả vật lý vẫn **NOT_TESTED**. Calibration cá nhân tùy chọn phải tách
khỏi final evaluation. Hai hạn chế tooling về strict seal-reader/null-distance
diagnostics được review ghi riêng; cả hai run cụ thể đã được kiểm tra seal
đầy đủ, không đổi scorer giữa cặp chạy.

## Snapshot bàn giao trước khi tiếp tục (giữ nguyên bên dưới)

Cập nhật: **2026-12-06 00:02 ICT** (2026-12-05 UTC).
Đây là bản lưu đọc được của tiến độ làm việc; bản compact nội bộ của hội thoại
không phải một file tự động trong repository. Đọc file này trước khi tiếp tục.

## Điểm tiếp tục và phạm vi

- Yêu cầu đang thực hiện: **AETRON — FINAL ADAPTIVE TRACKING CORRECTION**,
  bắt đầu từ `74b190edf61bbd0d5612387dfbf68cede61d1efa`.
- Nhánh xuất bản được chủ dự án chỉ định: `research/adaptive-tracking`.
  Không tích hợp vào `ekf`, không merge/push/deploy production `main`.
  Chỉ dẫn nhánh này được ưu tiên hơn quy trình lịch sử dành cho công việc trên `ekf`.
- Checkout làm việc: `/private/tmp/aetron-final-completion-20261205` (detached HEAD).
- Checkpoint trước bản bàn giao này: **`acc0b7f1de3fba7149db75b7728c636095608954`**.
  Đã push và fetch xác nhận bằng `origin/research/adaptive-tracking`.
- Runtime đã đóng băng: **`9c7800d2e77475b801787752f089a97a8a2af6f7`**.
  Tooling/freeze checkpoint: `bf44895d3991a21e3eaf4b30370b651694e4ad94`.
- Root `/Users/baobungbu/Aetron` có thay đổi không thuộc công việc này.
  Không reset, checkout đè, stage toàn bộ hoặc sửa các thay đổi đó.
- Tái sử dụng kho dữ liệu khoảng 26 GiB tại
  `/Users/baobungbu/Aetron/tooling/data`; không tải lại, không mở rộng screening.

## Đã hoàn thành và kiểm chứng

1. **Rule-Based Environment Classification**: cấu hình mặc định thực sự đi
   vào Record và benchmark, không cần override provider. Dùng phương sai mẫu
   của 10 trung bình từ trường 1 Hz và chất lượng/tuổi GPS có quan sát thật.
   Thiếu hoặc xung đột bằng chứng vẫn Uncertain; GPS yếu không tự thành Indoor.
   Calibration phát triển giới hạn trên ADVIO hiện có: V=5.586760182306787 µT²,
   G=10 m. FIT 912 epoch: accuracy 67.6535%, Macro F1 0.820509;
   venue validation 707 epoch: accuracy 36.7751%, Macro F1 0.572957,
   Uncertain 56.1528%. Giữ nguyên 50 false Indoor ở outdoor validation.
   Đây là dữ liệu phát triển đã tiếp xúc, một rig iPhone, không phải độc lập
   whole-application validation hoặc số liệu frozen benchmark mới.
2. **Adaptive Source Switching**: một `AdaptiveSourceArbiter` cho Walking/Running;
   bỏ phụ thuộc cũ `fallbackSuggested`; GPS hết hiệu lực sau 5 giây và cần
   hai capture mới để phục hồi sau mất nguồn. Environment, source ownership
   và availability được giữ riêng. Cycling GPS-only.
3. **Native Pedometer Fallback**: chung native acquisition, capture interval,
   counter validation và exclusive ledger; native distance hợp lệ hoặc step
   estimate, không cộng cả hai. Walking Pratama; Running tái dùng estimator
   phát triển RBDS có sẵn theo height/cadence, có giới hạn miền hỗ trợ và
   provenance minh bạch. Personal calibration là tùy chọn, không bắt buộc.
   Thiếu native distance hoặc đầu vào estimator hợp lệ thì unavailable.
4. **Primary GPS Tracking** giữ Caramaschi 1D, Biernacki speed-IIR và Lißner/Huber;
   không chọn lại theo bảng điểm. Running chỉ có một authority speed-distance.
   Đã sửa lỗi admission khi reanchor và lỗi timing recovery giữa hai ticker.
5. **Exclusive Distance Accounting / Unified Workout Engine**: actual Record
   qua finalization, Isar và deterministic worker giữ canonical distance;
   regression kiểm tra transitions, repeated transitions, pause/resume,
   delayed/reset native counters, GPS loss/recovery, Cycling isolation.
6. Nantes hai gain cùng timestamp tổng 2.1321646359 m là các đoạn GPS đóng
   khoảng thời gian hợp lệ, không phải cộng lặp. Caramaschi 8_4/3_8 đã truy
   vết mất dữ liệu, admission, gaps và filter; không bịa chord để bù ground truth.
7. Benchmark hiện có được sửa ở adapter/clock/credit custody; thêm pinned
   checkpoint-74 bridge. Không tạo hạ tầng benchmark mới. Version **1.2.0**.
   Metadata ghi credit span/ID; co-timed gain đơn thuần không bị gọi là duplicate.
8. Independent review đã APPROVE runtime/startup và tooling trong phạm vi
   đã kiểm tra. Chưa review numerical results của frozen rerun chưa hoàn tất.

## Software Verification và build hiện tại

- Standard Flutter: **1122 pass, 6 existing declared skips, 0 fail**.
- Actual Record: **29 pass**; 11 canonical fixtures được xuất từ runtime.
- Analyzer: **0 issues**; Deno worker/shared: **187 pass**.
- Adaptive Python: **33 pass**; benchmark Python: **106 pass**.
- Lần chạy Flutter rộng gồm historical external-data: **1123 pass, 25 skip,
  27 fail** vì thiếu fixture/model/private CSV/device backup. Không tuyên bố
  lần chạy đó pass; không ẩn failure hoặc dựng fixture giả.
- Android profile APK và iOS unsigned profile app đã build tại runtime 9c7800d2.
  iOS còn cần tài khoản/provisioning của owner để ký và cài lên máy.
- APK: `/private/tmp/aetron-corrected-final-build-20261205/build/app/outputs/flutter-apk/app-profile.apk`.
- iOS: `/private/tmp/aetron-corrected-final-build-20261205/build/ios/iphoneos/Runner.app`.
- Danh tính build, hash, flags và command nằm trong receipt liên kết bên dưới.
  Chưa cài/chạy vật lý, chưa deploy backend.

## Việc còn lại — bắt đầu ở đây

**Hai lượt frozen benchmark của correction chưa hoàn tất.** Khi kiểm tra lại
lúc bàn giao, session cũ 36667/75759 không còn tồn tại; không có sealed run mới.
Log dừng ở 245 source units (candidate) và 180 (checkpoint 74). Đây chỉ là
partial progress, không được dùng làm kết quả hoàn chỉnh. Không gọi chúng là
đang chạy hoặc đã pass. Log được giữ nguyên:

- `/private/tmp/aetron-correction-full-benchmark.log`
- `/private/tmp/aetron-correction-74-benchmark.log`

Có một tiến trình `full-thesis` khác dùng checkout
`/private/tmp/aetron-thesis-lock-20261205` tại thời điểm kiểm tra. Tiến trình đó
không phải cặp correction nói trên. Kiểm tra lại process/checkout/runtime
trước khi chạy; không kill, nhận vơ kết quả hoặc ghi đè log của công việc khác.

Thứ tự hoàn tất:

1. Kiểm tra git status, fetch origin và tiến trình hiện tại. Nếu remote đã tiến
   thêm, xem diff trước khi tích hợp; không force-push hoặc reset thay đổi khác.
2. Kiểm tra freeze và source/scorer identity. Không đổi thuật toán/parameters
   để cải thiện frozen scores. Nếu phải sửa lỗi thật, tạo checkpoint/freeze mới.
3. Chạy lại cả candidate và checkpoint 74 với cùng tooling 1.2.0, toàn bộ
   12 dataset groups, 914 source units / 6398 module attempts mỗi engine.
   Không dùng giới hạn unit hoặc bỏ recordings khó. Không có cơ chế resume
   đã xác minh cho hai partial logs này; giữ chúng làm bằng chứng gián đoạn.
4. Chờ run kết thúc, kiểm tra seals, partition, ENGINE_FAILURE và eligibility;
   exit 0 tự nó chưa đủ. So sánh bằng CLI hiện có rồi tạo descriptive summary.
5. Xuất report MD/JSON, các supported metrics, source coverage/ownership và
   failure cases. Unsupported vẫn **NOT_SUPPORTED**, không điền 0.
   Transition latency cần independent crossing timestamps; native/fallback
   distance accuracy không được suy diễn từ sensor channels thiếu.
6. Giữ historical PRE proxy comparison và cũ checkpoint-74 results nguyên vẹn;
   không so trực tiếp scores từ scorer versions khác nhau. PRE proxy không
   phải bản Pre-Thesis submission gốc đã xác thực. Bridge 74 thiếu Record
   ledger lịch sử nên comparison phải nêu rõ giới hạn host replay.
7. Archive derived sealed reports/comparison, không chứa raw/private GPS.
   Nhờ reviewer hiện có `/root/independent_audit` kiểm tra final numerical/seal
   closure trong phạm vi independent review đã được owner yêu cầu.
8. Cập nhật report, method evidence map, execution status, master plan và final
   handoff với số liệu hoàn chỉnh. Commit/push checkpoint được kiểm chứng lên
   `research/adaptive-tracking`, fetch và xác minh remote chứa SHA.
9. Physical Field Evaluation vẫn **NOT_TESTED**: measuring wheel, manual step
   count, independent crossings, native API, background/lifecycle, mixed-route
   total, persistence/sync. Calibration tùy chọn phải tách evaluation sessions.

### Lệnh để tiếp tục (chỉ chạy sau khi kiểm tra tiến trình và freeze)

```sh
cd /private/tmp/aetron-final-completion-20261205
git status --short
git fetch origin
git log -5 --oneline origin/research/adaptive-tracking

python3 -u aetron-benchmark \
  --data-root /Users/baobungbu/Aetron/tooling/data \
  --checkout /private/tmp/aetron-final-completion-20261205 \
  run --engine full-thesis

python3 -u aetron-benchmark \
  --data-root /Users/baobungbu/Aetron/tooling/data \
  --checkout /private/tmp/aetron-final-completion-20261205 \
  run --engine full-thesis-74b190e
```

Mỗi command hoàn tất sẽ in run ID và results path. Dùng ID thực tế, không lấy
ID từ historical run hoặc partial log. So sánh và summary bằng công cụ có sẵn:

```sh
python3 aetron-benchmark --data-root /Users/baobungbu/Aetron/tooling/data \
  compare --baseline <completed-74-run-id> --candidate <completed-candidate-run-id>

python3 tooling/verification/adaptive_tracking/summarize_final_research.py \
  <completed-baseline-directory> <completed-candidate-directory> \
  docs/research/adaptive_corrected_system_benchmark_20261206.json
```

Results root: `/Users/baobungbu/Aetron/tooling/data/system_benchmark/results`.
Summary tool từ chối overwrite; giữ lịch sử thay vì ghi đè sealed evidence.

## Nguồn cần đọc (theo thứ tự)

1. [Correction implementation và rationale](ADAPTIVE_TRACKING_CORRECTION_20261205.md).
2. [Final research report](AETRON_FINAL_RESEARCH_REPORT.md): các bảng numerical
   checkpoint 74/PRE là **historical**, chưa phải correction rerun mới.
3. [Paper → method → parameters → code → verification → benchmark map](FINAL_METHOD_EVIDENCE_MAP_20261205.md).
4. [Architecture](FINAL_TRACKING_ARCHITECTURE.md),
   [selected methods](FINAL_SELECTED_ALGORITHMS.md),
   [parameter registry](ALGORITHM_PARAMETER_REGISTRY.md).
5. [Software verification](FINAL_SOFTWARE_VERIFICATION.md) và
   [actual command/log receipt](adaptive_correction_final_software_20261205.json).
6. [Default classifier independent review](ADAPTIVE_DEFAULT_CLASSIFIER_INDEPENDENT_REVIEW_20261205.md),
   [runtime follow-up review](ADAPTIVE_STARTUP_FOLLOWUP_INDEPENDENT_REVIEW_20261205.md),
   [benchmark tooling review](ADAPTIVE_BENCHMARK_INDEPENDENT_REVIEW_20261205.md).
7. [Freeze](FINAL_ENGINE_FREEZE.json),
   [benchmark policy](AETRON_SYSTEM_BENCHMARK.md),
   [distance-loss audit](ADAPTIVE_DISTANCE_LOSS_AUDIT_20261205.md).
8. [Current build receipt](ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json),
   [build preparation](FINAL_FIELD_BUILD_PREPARATION_20261205.md),
   [Field Evaluation protocol](ADAPTIVE_FIELD_EVALUATION.md).

Freeze identity: source fingerprint
`6ea955c114024ef9bb8ad93e0b70bad212eea645ffd4a0fb37e44442ff1e76a6`;
scorer hash `263aea9fb5081589f0ffb986c773c0f4f63588080a8bb6b40377f64358aac046`;
engine config hash `9a3e56be844ace19469139aa276823d1b6be395dbf952ea8ce0521c9526fce65`.

**Không khởi động lại algorithm screening, 16 work packages, Benchmark 1A/1B,
ML classifier, hoặc acquisition campaign.** Phần kỹ thuật đang thiếu chủ yếu
là hoàn tất frozen rerun, paired reporting và evidence closure; không phải
viết lại engine. Physical evidence và iOS signing được ghi riêng, không chặn
các supported host evaluations.
