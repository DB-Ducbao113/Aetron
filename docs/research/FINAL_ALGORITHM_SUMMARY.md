## 1. Selected Algorithms

Snapshot runtime `ekf` tại [`0d58fc9`](https://github.com/DB-Ducbao113/Aetron/commit/0d58fc96e79688ec0bf278958c30136e7929760e). Các nhãn **Metric**, **Advisory**, **Display** và **Observation** chỉ vai trò của đầu ra. [Quyết định B04.4](B04_4_CORE_ENGINE_DECISION_20261202.md) · [Execution ledger §5.30–5.40](RESEARCH_EXECUTION_STATUS.md#530-implementation-review-p0--running-source-authority-2026-12-02)

| Component | Selected Algorithm | Research Reference |
| --- | --- | --- |
| Sensor Input & Timing | Core Location và Android location, IMU, đồng hồ capture/receipt/active | [WP01 sensor contract](WP01_SENSOR_INPUT_CONTRACT_20261201.md) · [Apple CLLocation](https://developer.apple.com/documentation/corelocation/cllocation) |
| GNSS Preprocessing | P01 · giới hạn động học theo chế độ, median trượt, stay point và tách khoảng mất tín hiệu | [Zheng et al.](https://doi.org/10.1145/1526709.1526816) · [Li et al.](https://doi.org/10.3390/electronics14234694) · [WP02](WP02_RESULTS_20261201.md) |
| GNSS Correction | P02 · NIS gate, điều chỉnh hiệp phương sai R/Q, re-anchor | [Piché](https://doi.org/10.1002/acs.2571) · [WP03](WP03_RESULTS_20261201.md) |
| State Estimation | Heading EKF 4 trạng thái + Joseph-form covariance update | [Kalman](https://doi.org/10.1115/1.3662552) · [Kiểm chứng Joseph](../../test/ekf_joseph_covariance_test.dart) |
| GNSS Distance | **Metric** · cộng cạnh Haversine đủ điều kiện, chặn trôi đứng yên giữa các mốc GNSS thưa | [Ranacher et al.](https://doi.org/10.1080/13658816.2015.1086924) · [Validation](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Route Geometry | **Display** · nội suy từng khoảng bằng Fritsch–Carlson S2 trên các tuyến outdoor đủ điều kiện, sau P01 theo lô | [Fritsch & Carlson](https://doi.org/10.1137/0717021) · [WP06](WP06_RESULTS_20261201.md) |
| Walking | **Metric** · Forest Oak CWT trên gia tốc, native pedometer/plugin khi luồng IMU lỗi | [Straczkiewicz et al.](https://doi.org/10.2196/47646) · [WP07](WP07_RESULTS_20261201.md) |
| Running | **Metric** · CMPedometer/Core Motion trên iOS, native step counter trên Android, fallback pedometer plugin và rebase bộ đếm | [Apple CMPedometer](https://developer.apple.com/documentation/coremotion/cmpedometer) · [Running source authority](RESEARCH_EXECUTION_STATUS.md#530-implementation-review-p0--running-source-authority-2026-12-02) |
| Running Research | **Observation** · Xu Noise-Contrast ghi raw provenance riêng, tách khỏi count, cadence, distance và kcal | [Xu et al.](https://doi.org/10.3390/rs14122926) · [Noise-Contrast](WP08_WP09_NOISE_CONTRAST_RESULTS_20261201.md) |
| Cycling | **Metric** · GNSS cho quãng đường và tốc độ. Tín hiệu bước không tham gia | [WP05](WP05_RESULTS_20261201.md) · [WP14 validation](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Cadence | **Metric** · ưu tiên giá trị Forest Oak hoặc native hợp lệ, dự phòng bằng số bước trong cửa sổ 6 s, cadence trung bình theo thời gian hoạt động | [Apple cadence](https://developer.apple.com/documentation/coremotion/cmpedometerdata/currentcadence) · [Paired cadence replay](../../tooling/step_benchmark/paired_runtime_cadence_test.dart) |
| Step Length | **Metric** · Renaudin Eq. 8 fit lại trên SLEDataset2 cho Walking và RBDS cho Running, fallback chiều cao/default | [Renaudin et al.](https://doi.org/10.3390/s120708507) · [Fukuchi et al.](https://doi.org/10.7717/peerj.3298) · [WP11](WP11_RESULTS_20261201.md) |
| Auto-Pause & Motion | Quy tắc thời gian Record, bằng chứng chuyển động từ GNSS hoặc bước, phân vùng moving/stationary/unknown theo ms | [WP12](WP12_RESULTS_20261201.md) · [Hợp đồng đo](P6_SHARED_MEASUREMENT_CONTRACT.md) |
| Indoor/Outdoor | HMM nhân quả hai trạng thái từ GPS/bước. **Advisory** bổ sung từ DeepIOD C-Mobile trên Android và MagIO đa cảm biến + HMM trên iOS | [Zhu et al.](https://doi.org/10.3390/s19040786) · [DeepIOD](https://doi.org/10.3390/s24165125) · [MagIO](https://doi.org/10.3390/mi9100534) · [WP13](WP13_RESULTS_20261201.md) |
| Distance Fusion | **Metric** · GNSS-first, mỗi cạnh có một nguồn sở hữu, fallback vô hướng từ số bước × độ dài bước cho Walking/Running | [WP14](WP14_TARGETED_CLOSURE_20261201.md) · [Hợp đồng đo](P6_SHARED_MEASUREMENT_CONTRACT.md) |
| Workout Metrics & Energy | **Metric** · distance, count, cadence, speed/pace, splits và gross kcal từ Adult Compendium MET, cân nặng và thời gian đủ điều kiện | [Herrmann et al.](https://doi.org/10.1016/j.jshs.2023.10.010) · [Hợp đồng đo](P6_SHARED_MEASUREMENT_CONTRACT.md) |
| Storage & Reconciliation | Isar checkpoint/final, Polyline6 cache hiển thị, Supabase exact-ID ack và deterministic finalization worker | [Google Polyline](https://developers.google.com/maps/documentation/utilities/polylinealgorithm) · [WP16](WP16_PREPARATORY_RESEARCH.md) · [EC-P6-03](../../tooling/verification/p6_ad/ec_p6_03_postgres_test.ts) |

## 2. Core Engine Architecture

```mermaid
%%{init: {"theme":"base","themeVariables":{"darkMode":false,"background":"#ffffff","primaryColor":"#ffffff","primaryTextColor":"#000000","primaryBorderColor":"#000000","secondaryColor":"#ffffff","tertiaryColor":"#ffffff","lineColor":"#000000","textColor":"#000000","edgeLabelBackground":"#ffffff"},"themeCSS":"svg { background-color: #ffffff; }"}}%%
flowchart TB
    GNSS["GNSS · capture / receipt"] --> P01["P01 · kinematics · median · stay points"]
    P01 --> EKF["Heading EKF · NIS · Joseph"]
    EKF --> DIST["Haversine · stationary gate"]
    DIST --> CYCLE["Cycling · GNSS"]
    DIST --> FUSION["Walking / Running · GNSS-first"]

    IMU["Accelerometer"] --> WALK["Walking · Forest Oak"]
    OS["Native pedometer · plugin"] --> RUN["Running · Core Motion / Android"]
    OS -. Fallback .-> WALK
    WALK --> CAD["Cadence · source / 6 s"]
    RUN --> CAD
    CAD --> STRIDE["Step length · Renaudin / RBDS"]
    STRIDE --> FUSION

    HMM["GPS / steps · causal HMM"] -. Fallback signal .-> FUSION
    ENV["Environmental sensors"] --> IOD["C-Mobile / MagIO-HMM · advisory"]

    FUSION --> TIME["Edge ownership · Auto-Pause · ms coverage"]
    CYCLE --> TIME
    TIME --> MET["Distance · steps · cadence · pace · splits · MET"]

    GNSS --> BATCH["Batch P01 · finalizer"]
    BATCH --> MAP["Fritsch–Carlson S2 · Polyline6 display"]
    MAP --> ISAR["Isar · workout · raw · route"]
    MET --> ISAR
    ISAR --> SUPA["Supabase · exact-ID ack"]
    SUPA --> WORKER["Deterministic worker · reconciliation"]

    classDef default fill:#ffffff,stroke:#000000,color:#000000
    linkStyle default stroke:#000000,color:#000000
```

## 3. Research & Implementation Benchmark

**Bảng A — Scientific Benchmark**

Y là kết quả công bố. Y′ là lần chạy lại hoặc phép kiểm công thức đã ghi rõ phạm vi. Z là kết quả Aetron. Các ô dùng bộ dữ liệu hoặc giao thức khác nhau giữ nguyên nhãn và đơn vị.

| Algorithm | Published Result (Y) | Reproduced Result (Y') | Aetron Result (Z) |
| --- | --- | --- | --- |
| P01 GNSS preprocessing | N/A cho admission của Aetron | N/A | TU Wien Walking, P02 tắt, **10,181 m RMSE** trên 2.694 epoch chung. [WP02/P02](WP02_WP03_FIXED_FACTORS_TARGETED_20261201.md) |
| P02 NIS và Heading EKF + Joseph | N/A cho heading model Aetron. Piché công bố NIS Eq. 7 | Mô phỏng Piché tái tạo một phần, sai khác ở các đuôi phân bố; oracle covariance fixture **2,25 m²** | NIS **20.000/20.000** vector trong sai số tuyệt đối **1e-10**. Joseph trả **2,25 m²** ở cả hai update fixture. [WP03](WP03_RESULTS_20261201.md) · [Joseph](B04_4_CORE_ENGINE_DECISION_20261202.md#replay-trước-và-sau) |
| Fritsch–Carlson S2 | Fig. 4d, AKIMA 3, có đầu vào và đồ thị. RMSE **N/A** | Oracle số và hình dạng Fig. 4d **PASS** ở tolerance **1e-10** | TU Wien RTK masked, RMSE **2,116 m** Walking (2.150 epoch), **4,481 m** Cycling (1.105 epoch, 7/10 tuyến). [WP06](WP06_RESULTS_20261201.md) |
| Forest Oak | WalkRec + PedEval, 167 lượt, **bias −0,4 bước**, giới hạn đồng thuận **−75,2 đến +74,3 bước** | Chạy Python tác giả đã pin trên **509** trace hỗn hợp. Lặp đúng 3 giao thức bài báo **N/A** | **504/509** count khớp Python. Adapter CiTIUS **2,596 bước MAE/đoạn 10 s**, 52 đoạn. ShakeUnlock **FAIL**. [Registry](P0_RESEARCH_REGISTRY_20261130.md) · [WP07](WP07_RESULTS_20261201.md) · [Replay](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Xu Noise-Contrast · Observation | Xu Table 5, 25 lượt free-hand, **98,35%** macro accuracy số bước | Tái dựng offline độc lập **84,85%** trên 25 lượt, chấm theo Table 5 | Noise-Contrast **89,116%** macro accuracy, **22,72 bước MAE/lượt** trên cùng nhãn Table 5. [WP08](WP08_RESULTS_20261201.md) · [Noise-Contrast](WP08_WP09_NOISE_CONTRAST_RESULTS_20261201.md) |
| Running native + plugin | N/A, đặc tả CMPedometer | N/A | Fixture Record mất GPS lưu **8 bước, 168 spm, 9,291 m**. Worker giữ cùng số bước và số mét. iPhone thật **NOT TESTED**. [Validation](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Source cadence + cửa sổ 6 s | N/A | N/A | Oxford Walking, **19,830 spm MAE** trên **2.347/2.347** endpoint. [Paired receipt](post_implementation_benchmark_20261203.json) |
| Step length · Renaudin Eq. 8 | NavCube, 10 người ở tập test, sai số tổng quãng đường **5,7%** universal và **4,2%** personalized | LOSO fit lại Eq. 8, MAE **8,61 cm/bước** SLEDataset2 Walking, **17,80 cm/bước** RBDS Running | ULISS 1.502 stride quy về từng bước, count-window adaptive **10,95 cm MAE** và height ratio **9,54 cm MAE**. End-to-end trên iPhone **NOT TESTED**. [WP11](WP11_RESULTS_20261201.md) |
| Auto-Pause + GNSS-first | N/A cho quy tắc và ownership của Record | N/A | WP12 capture **5/5** và WP14 strict **25/25** trên host, gồm chuyển nguồn và terminal Walking. [Validation](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| IOD advisory | N/A cho hai cấu hình live của Aetron | N/A | C-Mobile **98,88% coverage** (10.283/10.400 mẫu, 13 phiên CIOD). ADVIO iOS replay **85,79% Macro-F1** đầy đủ, **19,95%** khi ẩn GPS và áp suất. [CIOD](POST_IMPLEMENTATION_VALIDATION_20261203.md) · [WP13](WP13_RESULTS_20261201.md) |
| Adult Compendium MET | Bảng MET người lớn 2024, độ chính xác kcal của app **N/A** | **35/35 mã, 38/38 hàng** khớp bảng tham chiếu | **9.000/9.000** điểm parity Dart/Deno cho Walking, Running, Cycling. Calorimetry **NOT TESTED**. [Ma trận WP15](app_validation/APPLICATION_BENCHMARK_AND_GAP_MATRIX_20261202.md) |
| Polyline6 + Isar/Supabase worker | Google Polyline, vector ví dụ precision 5. Worker **N/A** | Encode vector precision 5 khớp từng byte | Cache Walking RTK, **0,066 m** sai số vị trí cực đại trên 724 điểm. EC-P6-03 **2/2** trên host. [Validation](POST_IMPLEMENTATION_VALIDATION_20261203.md) · [Cache replay](../../test/polyline_local_cache_public_benchmark_test.dart) |

**Bảng B — System Improvement**

Baseline `08b8ae8` và snapshot `0d58fc9` dùng cùng input và cách chấm trong từng hàng. Δ dưới đây tính theo đơn vị gốc. [Báo cáo Phase D](POST_IMPLEMENTATION_VALIDATION_20261203.md) · [Receipt JSON](post_implementation_benchmark_20261203.json)

| Metric | Aetron Before | Aetron After | Improvement |
| --- | ---: | ---: | --- |
| Position RMSE · TU Wien Walking, 1.535/1.535 epoch | 2,543 m | 2,543 m | Không đổi |
| Position RMSE · TU Wien Cycling, 2.113/2.177 epoch | 7,467 m | 7,467 m | Không đổi |
| Distance MAPE · TU Wien Walking, 10 tuyến, client và worker | 1,0361% | 1,0693% | **Xấu hơn 0,0332 điểm phần trăm** |
| Distance MAPE · TU Wien Cycling, 10 tuyến, client và worker | 14,4251% | 14,4251% | Không đổi |
| Covariance · lần cập nhật vị trí / vị trí + tốc độ + hướng, fixture Joseph | 111,022302 / 0,0001 m² | 2,25 / 2,25 m² | **PASS** ở sai số tuyệt đối 1e-9 m². [B04.4](B04_4_CORE_ENGINE_DECISION_20261202.md#replay-trước-và-sau) |
| Stationary Drift · Hervanta, Pixel 7 / OnePlus Nord 2 full | 10,353 / 3,047 m | 0 / 0 m | **PASS**. 6/6 lát tĩnh về 0 m. Ba ca di chuyển giữ nguyên |
| Step Counting MAE · CiTIUS Walking, 52 đoạn 10 s | 2,596 bước/đoạn | 2,596 bước/đoạn | Không đổi. 720/833 bước |
| False Steps/min · ShakeUnlock, 290 lượt đứng / 290 lượt ngồi | 11,957 / 9,758 | 11,957 / 9,758 | **FAIL** ở cả hai snapshot |
| Cadence MAE · Oxford Walking, 12 trace | 19,830 spm | 19,830 spm | Không đổi. Coverage **2.347/2.347** |
| Running · fixture C03 chỉ có Xu | 5 bước, 6,067 m | 0 bước, 0 m | Loại số đo từ nguồn quan sát. Giữ 5 quan sát Xu |
| Xu Step MAE · 25 trace free-hand, nhãn workbook | 29,08 bước/lượt | 22,36 bước/lượt | Giảm **6,72 bước/lượt**, chỉ quan sát |
| Xu Step MAE · 5 trace constrained Running | 3,00 bước/lượt | 3,00 bước/lượt | Không đổi, chỉ quan sát |
| Support-to-report latency p50/p95 · CiTIUS, 835 support | 3,905 / 8,903 s | 3,905 / 8,903 s | Không đổi trong replay |
| GNSS preprocessing + EKF · HCMC BENCH-01, hai lượt cô lập | 227,0 µs/fix | 170,7 µs/fix | Giảm **56,3 µs/fix**, thống kê mô tả. Một lượt song song sau tích hợp **FAIL** ở 506,273 µs/fix; lượt full cuối **PASS** ở 172,5 µs/fix |
| Running native · MAE bước/cadence, false steps/min và distance MAPE | NOT TESTED | NOT TESTED | N/A, thiếu ground truth ghép cặp |
| Cycling pedal cadence và iPhone F01–F14 | NOT TESTED | NOT TESTED | N/A |

G06/Z3 và nghiệm thu production vẫn **BLOCKED**. [Execution ledger §5.39–5.40](RESEARCH_EXECUTION_STATUS.md#540-post-implementation-validation--final-host-regression-2026-12-03)
