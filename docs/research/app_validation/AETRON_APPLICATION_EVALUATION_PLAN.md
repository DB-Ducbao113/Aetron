# Aetron — Scientific Application Evaluation Plan
Version 1.0 · 2026-12-02

## Phạm vi và nguyên tắc
Đánh giá phiên bản hiện tại của ứng dụng smartphone-only (Walking, Running, Cycling), không đổi đề tài và không so sánh Pre-thesis. Pre-thesis §1.3, §3.7–3.9 chỉ xác định yêu cầu chức năng [1]. Không tạo điểm tổng hợp 100. NC = kết quả nghiên cứu công bố; KT = mốc kỹ thuật; DA = yêu cầu riêng của dự án; N/E = chưa đánh giá hoặc thiếu bằng chứng; N/A = không áp dụng. Không đánh đồng NC, KT và DA.

| Nhóm | Phương pháp | Giai đoạn |
|---|---|---|
| B01 Measurement validity | Dataset replay, ground truth | Ngay |
| B02 Application quality | MARS | Sau |
| B03 Performance | Controlled profiling | Ngay |
| B04 Reliability | Integration test, fault injection | Ngay |
| V01 Field validation | Pilot chức năng | Sau |

Cấu trúc tổng hợp từ [2–4], không phải protocol nguyên bản. Khóa commit, build, production config, dataset version/hash/split, thiết bị/OS, tiêu chí trước khi chạy. Không loại lỗi hoặc đổi thuật toán sau khi thấy kết quả.

## B01 — Measurement validity
Đánh giá output thật của pipeline với reference độc lập [2,3,5–11]. Không xác thực hardware bằng replay.

| Metric | Reference và phép đo | Tiêu chí |
|---|---|---|
| Outdoor distance | Route-total saved meters; reference độc lập; MAPE theo Walk/Run/Cycle | NC Runkeeper Walk 4.43%, Run 3.28% [5]; DA ≤5% (protocol AV-07 hiện hữu dùng <5%, giữ nguyên khi chạy AV-07) |
| Trajectory | Tọa độ tham chiếu đồng bộ; horizontal RMSE, median, P95, coverage | Descriptive; NC sport-watch distance MAPE 3.2–6.1% [8] không phải RMSE |
| Indoor distance | Độ dài tham chiếu; MAPE theo mode/tốc độ | NC 12.18–21.01% ở 8.4 km/h [6]; DA ≤10% |
| Steps | Independent count/event annotations; MAPE, bias | NC 1.51–3.20% ở 4.8 km/h [6]; DA ≤5%, AV-07 <5% [7] |
| Cadence | Reference steps trên matched windows; MAE spm | DA ≤5 spm; không phải chuẩn chung |
| IOD / fallback | Nhãn môi trường, timestamp; macro-F1, confusion, delay, missed transitions, coverage | DA F1 ≥0.90; median/P95 delay |
| Duration/speed/pace | Reference timestamps, distance, pause labels | MAE s, km/h, s/km; pace N/A khi distance=0 |
| Calories | Reference calculation MET [10] với profile | DA sai khác làm tròn ≤0.1 kcal; không xác thực sinh lý [11] |
| Cycling position | Tỷ lệ điểm trong buffer 11 m nếu protocol tương đương | NC Strava 64% [9]; không phải distance threshold |

### Quy trình
1. Inventory dataset, kiểm tra version, license, checksum, input channels, timestamp, independent truth, mode, exposure/split. Chỉ gọi holdout khi chứng minh chưa dùng tune/train. WHU-Smartphone và WHU-Baidu khác nhau [12,13]; HAR-PMD [14], CIOD, step/stride chỉ sử dụng với nhãn phù hợp.
2. Replay GNSS/IMU/step qua production entry point, bảo toàn timestamps, đơn vị, accuracy, thứ tự. Không đưa ground truth vào input hoặc giả tạo sensor thiếu. Start → events → finalization → Isar readback → optional test Supabase readback. Engine-only/partial-input replay không được gọi full-app. Không ghép sensor từ phiên khác rồi gọi thực nghiệm.
3. Chạy mọi phiên đủ điều kiện đã khóa hoặc mẫu chọn trước. Báo n_offered, evaluated, missing, failed, n_ape_eligible, mode, participant/device/route groups.
4. MAPE = 100 × mean(abs(output-ref)/abs(ref)), ref ≠0. MAE = mean(abs(error)); signed bias = mean(error); RMSE = sqrt(mean(error²)); macro-F1 = mean class F1, F1=2PR/(P+R). Zero reference: absolute drift/false steps, không APE. Bland–Altman bias ±1.96 SD với cặp độc lập phù hợp [15]. Báo median/IQR, mean/SD; CI nếu đủ độc lập, cluster bootstrap theo người/route nếu cần. Không coi epochs là independent participants.
5. So sánh với NC chỉ theo bối cảnh nếu protocol khác. Missing = N/E, không zero. Derived speed/pace/cadence không phải các independent validations.

## B02 — Application quality (MARS)
Dùng biểu mẫu nguyên bản [16], Multimedia Appendix 2; không sửa anchors. Bảng tóm tắt:
| Domain | Items | Evidence |
|---|---|---|
| Engagement | 1–5: entertainment, interest, customization, interactivity, target group | Goals, feedback, personalization |
| Functionality | 6–9: performance, ease, navigation, gestural design | Start/pause/end, history, navigation |
| Aesthetics | 10–12: layout, graphics, visual appeal | Typography, maps, charts, themes |
| Information | 13–19: description, goals, quality, quantity, visual info, credibility, evidence | Metric labels, limitations, scientific evidence |
| Subjective | 20–23: recommendation, use, payment, star rating | Report separately |

Hai rater độc lập được hướng dẫn, cùng build/task script (onboarding, profile, workout, pause/end, history, analytics, calendar, offline save), 20–30 phút hoặc đủ trải nghiệm (DA). Chấm độc lập trước thảo luận, lưu item ID, rating, evidence, reason, N/A chỉ khi form cho phép. Không coi benchmark thuật toán là evidence of effectiveness. Domain = mean valid items; objective total = mean(A,B,C,D); subjective riêng. Báo từng rater, mean, disagreements; không suy ICC từ một app. Nếu không có rater phù hợp: exploratory/self-assessment hoặc N/E. uMARS [17] là công cụ khác.

| Domain | NC MARS-G mean ± SD [18] | Aetron |
|---|---|---|
| Engagement | 3.19 ± 0.82 | N/E |
| Functionality | 4.35 ± 0.58 | N/E |
| Aesthetics | 3.65 ± 0.79 | N/E |
| Information | 3.24 ± 0.56 | N/E |
| Overall | 3.60 ± 0.59 | N/E |

312 apps, historical search 2018, published 2021. Khác ngôn ngữ/rater/sample: descriptive comparison only. Không suy percentile, thứ hạng thị trường hoặc GPS accuracy từ MARS. Rating anchors 1 inadequate, 2 poor, 3 acceptable, 4 good, 5 excellent; không có chứng nhận excellent tổng thể.

## B03 — Computational performance
Phương pháp [19–23]; đo trên device trong phòng, profile/release mode, không cần ra ngoài.
| Metric | Cách đo | Reference |
|---|---|---|
| Cold startup | Android TTID ms, iOS launch riêng | KT Android ≥5 s excessive [22] |
| Frames | P50/P95 build/raster, janky frames | KT 16.67 ms at 60 Hz; theo refresh rate |
| CPU | mean/P95 process %, 1s sampling, core normalization | Descriptive |
| Memory | mean/peak RSS or footprint MB, Dart heap riêng | Descriptive |
| Latency | event→state P50/P95; UI riêng | DA active refresh ≤1 s [1] |
| Save/sync | stop→commit, reconnect→remote readback | DA local P95 ≤1s; sync ≤60s controlled network |
| Energy optional | mWh nếu hỗ trợ; energy impact riêng; %/h thô | N/E nếu thiếu công cụ |

W01 cold start ×10; W02 Home/History/Analytics scroll 100 fixture workouts ×5; W03 10-min real-time replay ×3 per mode; W04 save/sync ×10; W05 60-min stress ×1 optional. Pilot DA. Ghi device/OS/build/network/temperature/battery/refresh rate, sensor rate, warm-up trừ cold start; tránh thermal throttling. Export traces/raw metrics, median/P95/max/failure; P95 mẫu nhỏ descriptive. Host/emulator không đại diện device. So sánh app khác chỉ cùng thiết bị/workload/method.

## B04 — System reliability
ISO quality model [4], replay [3], integration test [20]. Oracle theo yêu cầu dự án, không phải physical ground truth.
| ID | Scenario | DA oracle |
|---|---|---|
| R01 | Start/pause/resume/end each mode | Legal states; pause không cộng moving time/distance |
| R02 | GPS gap/stale/out-of-order/duplicate/static/recovery | No NaN/negative/double count; fallback spec; synthetic drift ≤5m/5min |
| R03 | Offline save, restart, Isar UUID readback | 100% committed records intact |
| R04 | Kill after commit; in-progress if supported | No committed loss; checkpoint separately |
| R05 | Timeout, disconnect, reconnect, token expiry | 100% committed synced ≤60s controlled network; 0 duplicate UUID |
| R06 | History/Summary/Details/Analytics/Calendar | All fields/aggregates match oracle; rounding/timezone spec |
| R07 | Worker retry/duplicate/version conflict | Correct canonical version, no double-processing, audit complete |
| R08 | Two test accounts, cross-account API/RLS | 0 unauthorized accesses in tested cases only |
| R09 | Long replay, queue, storage failure | No crash/deadlock; correct error/backlog; never claim save before commit |

Preconditions, fixtures, event sequence, oracle, actual, logs. Timing fault tests ×3; deterministic ≥1. Reuse existing tests; map coverage before adding tests. Real Isar and isolated Supabase project; mock only proves mock path. Process kill/background can be tested indoors. Report n/N and severity, never infer 100% population reliability.

## V01 — Minimal functional field validation (later)
One participant, primary device, 4 short 5–10-minute sessions: outdoor walking with transition/lock-screen/offline/pause; outdoor running; outdoor cycling; indoor walking/running (split if modes cannot change). No phone manipulation while cycling/running. Record incoming sensor events, GPS gaps, states, timestamps, UUID, local/cloud readback, screenshots, all failures. No wheel, ruler or RTK required; no absolute distance accuracy claim without independent criterion. Pilot DA, not full INTERLIVE validation [7].

## Scorecard / execution order
B01 MAPE/MAE/RMSE/F1 + coverage; B04 pass/total + failures; B03 startup/frame/CPU/RAM/latency; V01 functional pass/fail; B02 four domain means + overall /5. No fabricated values. Record commit, config, fixture hashes, raw CSV/JSON, logs, commands. Consent and anonymization as applicable.
Order: audit → B01 → B04 → B03 → V01/B02 → Chapter 4 threats to validity.
Limitations: replay bypasses physical sensor acquisition; pilot does not establish absolute accuracy; no calorimetry; small device/rater scope; no ISO certification.

## Repository integration (2026-12-02)
Existing branch research/application-level-validation already contains [benchmark and gap matrix](APPLICATION_BENCHMARK_AND_GAP_MATRIX_20261202.md), [AV-07 protocol](APP_EMP_20261202_02_REVISED_PROTOCOL.md), [dataset receipts](dataset_provisioning_receipts_20261202.json) and [evaluation harness](../../../tooling/verification/app_validation/README.md). Reuse rather than duplicate. Frozen runtime 6579d87ca5a98b16307905926d09b44c44c75d19. Existing AV-07 is awaiting scientific supervisor approval, no new empirical scoring; this plan does not override that gate. Exposed cohorts are not independent holdout. Existing negative results remain visible. See B01 execution audit for current readiness.

## References and locators
1. Aetron Pre-thesis Report (2026), §1.3, §3.7–3.9, §4.6 (scope only).
2. GPS.Rec2.0 (2023), [Development, Accuracy, and Usability Study](https://doi.org/10.2196/42258), Methods: three substudies.
3. Frajberg et al. (2019), [A Testing Framework for Multi-Sensor Mobile Applications](https://re.public.polimi.it/handle/11311/1107561), abstract: capture/store/replay, quality metrics.
4. [ISO/IEC 25010:2023](https://www.iso.org/standard/78176.html), product quality model.
5. Adamakis (2017), [Runkeeper validation](https://doi.org/10.7309/jmtm.6.2.4), Results/Figure 2.
6. Adamakis (2021), [Criterion Validity of iOS and Android Applications to Measure Steps and Distance in Adults](https://doi.org/10.3390/technologies9030055), Results/Figures 1–2.
7. Johnston et al. (2021), [INTERLIVE step count](https://doi.org/10.1136/bjsports-2020-103147), checklist: criterion/index/conditions/processing/analysis/population.
8. Gilgen-Ammann et al. (2020), [Sport watch distance validation](https://doi.org/10.2196/17118), Results/Discussion.
9. Porter et al. (2022), [Strava cycling validity](https://pmc.ncbi.nlm.nih.gov/articles/PMC9903956/), Results/Table 1.
10. Herrmann et al. (2024), [Adult Compendium](https://doi.org/10.1016/j.jshs.2023.10.010), MET activity codes.
11. [INTERLIVE energy expenditure (2022)](https://pubmed.ncbi.nlm.nih.gov/35260991/), validation framework.
12. [WHU-Smartphone Dataset](https://github.com/CJQP/WHU-Smartphone-Dataset), README/schema.
13. [WHU-Baidu Dataset](https://github.com/curlyVero/WHU-Baidu-Dataset), README/schema.
14. [HAR-PMD](https://doi.org/10.5281/zenodo.7939223), dataset metadata.
15. Bland & Altman (1986), [Agreement](https://pubmed.ncbi.nlm.nih.gov/2868172/), limits of agreement.
16. Stoyanov et al. (2015), [MARS](https://doi.org/10.2196/mhealth.3422), Methods/Table 2/Multimedia Appendix 2.
17. Stoyanov et al. (2016), [uMARS](https://doi.org/10.2196/mhealth.5849), user version.
18. Paganini et al. (2021), [Quality of Physical Activity Apps](https://doi.org/10.2196/22587), Methods/Results MARS-G.
19. [A large-scale empirical study on mobile performance (2024)](https://doi.org/10.1007/s10664-023-10391-y), §4/Discussion.
20. Flutter [integration profiling](https://docs.flutter.dev/cookbook/testing/integration/profiling), traceAction/profile mode; [DevTools](https://docs.flutter.dev/tools/devtools/performance).
21. Android [Macrobenchmark metrics](https://developer.android.com/topic/performance/benchmarking/macrobenchmark-metrics), StartupTimingMetric/FrameTimingMetric.
22. Android [startup time](https://developer.android.com/topic/performance/vitals/launch-time), excessive cold launch.
23. Apple [Performance and metrics](https://developer.apple.com/documentation/xcode/performance-and-metrics), Instruments/launch/CPU/memory/energy.
