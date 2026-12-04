# Aetron · Scientific Method Replacement

Phạm vi bắt đầu ở [09d5093](https://github.com/DB-Ducbao113/Aetron/blob/09d5093778e0349b12dc60974f79116d5681ade8/docs/research/SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md), gồm 37 nhóm còn mở. Đọc kết quả cùng [protocol](SCIENTIFIC_METHOD_REPLACEMENT_PROTOCOL.md). Các mục dưới đây ghi cấp bằng chứng riêng cho tái lập thử nghiệm tác giả, fidelity, benchmark stage trên dữ liệu độc lập với tác giả và kiểm chứng tích hợp. Mã nghiên cứu trong bộ test chạy độc lập với đường mặc định.

## WP-06 · Trajectory Reconstruction · 06.02

Stage nhận knot tọa độ có timestamp đã qua batch admission và phân vùng. Đầu ra là tọa độ nội suy trong khoảng trống hợp lệ để hiển thị sau finalization. Kinematic Hermite nhận thêm speed/course, giới hạn tốc độ 22 m/s và làm phẳng thành phần nhỏ. Đối chứng linear và spline vô hướng chỉ cần thời điểm và tọa độ. Fritsch–Butland Eq. (5) với DPCHIM dùng đạo hàm harmonic có trọng số theo độ rộng hai đoạn và quy tắc dấu/biên của tác giả. DCHFEV đánh giá đa thức Hermite. Ứng viên này thay phép chọn slope mà không thêm tham số chuyển động. [DPCHIM dòng 155–252](https://netlib.org/slatec/pchip/dpchim.f) · [DCHFEV dòng 119–133](https://netlib.org/slatec/pchip/dchfev.f) · [DOI 10.1137/0905021](https://doi.org/10.1137/0905021)

**Fidelity.** Dart tái triển khai độc lập, khớp 9/9 đạo hàm DPCHQ3, đúng một lần đổi dấu và khớp chính xác hai đạo hàm zero. Sai số tương đối lớn nhất `9.69736160095915e−10`, so với `1e−7` của fixture. DCHFEV qua 15 điểm xác định từ ba khoảng DEVCHK với cubic gốc DFDTRU, sai số tương đối có floor lớn nhất `1.2079594916020289e−15`, và kiểm tra hai knot dùng secant. Không có benchmark smartphone tương đương trong các tài liệu tác giả cho phương pháp này. [DPCHQ3 dòng 95–176](https://netlib.org/slatec/chk/dpchq3.f) · [DEVCHK dòng 88–157](https://netlib.org/slatec/chk/devchk.f) · [DFDTRU dòng 29–34](https://netlib.org/slatec/chk/dfdtru.f)

**Benchmark stage.** TU Wien Walking có 10/10 track hỗ trợ ghép và Cycling có 7/10. Toàn bộ điểm báo là tập masked chung với phase RTK. Running thiếu corpus route RTK tương đương trong harness. Dữ liệu khác với fixture tác giả và đã tiếp xúc ở Aetron.

| Arm | Walking MAE / RMSE, m · n=2.150 | Cycling MAE / RMSE, m · n=1.105 |
| --- | ---: | ---: |
| Linear chord | 1,88054 / 2,10765 | 3,55323 / 4,44811 |
| Fritsch–Carlson S2 | 1,88774 / 2,11626 | 3,56788 / 4,48092 |
| Fritsch–Butland DPCHIM/DCHFEV | 1,88952 / 2,11828 | 3,56877 / 4,48310 |
| Kinematic Hermite hiện hành | 1,89334 / 2,12462 | 3,57234 / 4,48796 |

Mean error thấp nhất ở linear trên cả hai tập masked này. Nghiên cứu McCool et al. §3–4 dùng linear cho smartphone travel-diary và đánh giá ảnh hưởng độ dài/mật độ missing. Kết quả theo gap của travel diary không quyết định cấu hình workout. Liu–Onnela dùng stochastic flight/pause imputation và sparse Gaussian process cho mobility thưa, khác đầu ra và protocol low-latency của WP-06. Tuyến tính và DPCHIM đủ điều kiện làm đối chứng ở lần xác minh độc lập tiếp theo. Chưa có căn cứ để thay runtime, trong đó còn cần phản ánh turn, gap tự nhiên, đoạn dừng và khả năng giữ điểm. [McCool et al. DOI 10.1007/s11116-022-10328-2](https://doi.org/10.1007/s11116-022-10328-2) · [Liu–Onnela, toàn văn](https://pmc.ncbi.nlm.nih.gov/articles/PMC8324229/)

Chạy `flutter test --no-pub --reporter expanded test/fritsch_carlson_paper_benchmark_test.dart` với `TU_WIEN_DATA` và `TU_WIEN_CYCLING_DATA` từ protocol cũ. 5/5 pass, gồm 3 kiểm tra fidelity/numerics và 2 stage replay. Các nguồn đã đối chiếu: DPCHIM SHA-256 `16edce6853d53d2bf1197cf7cb9e4f0a7de2269f4b49d00b9f7e0fd229a46d36`, DCHFEV `a652ca717b3dd643204e60bbcf001740be826dda4599d7b63e5ccb2078e0d5c5`, DPCHQ3 `2cb0b5a30398ee253c96dedeeeec2ad4396b196d7d7c1984f882a83660b2f0b4`. [Dart tham chiếu](../../test/helpers/benchmark/fritsch_butland_reference.dart) · [Harness](../../test/fritsch_carlson_paper_benchmark_test.dart)

## WP-05 · Position-to-distance · 05.02, 05.05

Đầu vào live là cặp fix có thời điểm, cờ được chấp nhận, native speed và dấu vết đứng yên. Đầu ra là mét cạnh được credit, hoặc điểm phân đoạn khi support đứt. Đường batch legacy còn phải giải thích restDuration và chỉ báo audit. Đường WP-05 không dùng vị trí nội suy để credit metric. Vincenty và Karney xử lý phép tính khoảng cách từ hai tọa độ và có thể tái sử dụng ở nhiều chế độ. Chúng không quyết định cạnh có nên được tính. Mô hình cầu là control đơn giản. Một lựa chọn khác là Salvi Appendix 2, có wheel Walking và phương pháp chọn fix riêng nhưng 30 trial gốc không có trong replay. Chưa có căn cứ áp 6MWT Walking lên Running hoặc Cycling. Caramaschi Table 2 so sánh tổng cung, bộ lọc và QSS trên smartphone ~1 Hz với trundle wheel ở điều kiện 6MWT. Dữ liệu Dryad về sau thiếu ánh xạ gốc theo trial và stratum. Bài sửa speed Running DOI 10.3390/s23052678 §§4–6 dùng low-pass, tham số điều chỉnh và thiếu artifact để giữ đúng phi tuyến của nguồn. Không coi đây là ngưỡng xét cạnh cho ba môn. [Salvi Appendix 2 và Table 4](https://doi.org/10.2196/13756) · [Caramaschi Table 2, Appendix A1 và Fig. 8](https://doi.org/10.3390/s24082632) · [Dữ liệu Dryad](https://doi.org/10.5061/dryad.n2z34tn5q) · [GNSS speed correction](https://doi.org/10.3390/s23052678)

**Tái lập số học tác giả.** Triển khai độc lập inverse Vincenty §4–5 khớp 5/5 dòng khoảng cách Table II sau làm tròn như cột D. Tác giả báo độ lệch với Rainsford −0,4 / −0,4 / −0,7 / −0,2 / +0,8 mm. Kết quả là −0,403751 / −0,386988 / −0,702520 / −0,196826 / +0,786155 mm. Dùng Bessel cho dòng (a), International cho (b)–(e), và ngưỡng hội tụ từ §5. Thử trường hợp cặp trùng và gần đối cực trả trạng thái không giải được theo miền phương pháp. Đây là tái lập phép đo số học Table II. Không có thử nghiệm tương đương trên smartphone trong bài báo Vincenty. [Vincenty §4–5, Table II, DOI 10.1179/sre.1975.23.176.88](https://www.ngs.noaa.gov/PUBS_LIB/inverse.pdf#page=6)

**Benchmark stage.** Dùng GeographicLib của Karney để tính cung RTK WGS 84. Ghép tuyệt đối cả hai đầu của cạnh liền trên cùng phone stream. Không nối qua cạnh thiếu đầu tham chiếu. Góc quay dọc địa hình và quãng đường chỉ có ở phần hỗ trợ. Sai khác giữa hai công thức nhỏ so với sai số đầu vào. [Karney DOI 10.1007/s00190-012-0578-z](https://doi.org/10.1007/s00190-012-0578-z)

| Môn | Track hỗ trợ / tổng | Cạnh ghép / tổng | MAE cạnh Vincenty / cầu, m | MAE tổng track trên hỗ trợ chung Vincenty / cầu, m |
| --- | ---: | ---: | ---: | ---: |
| Walking | 10/10 | 2.626/3.386 | 0,16153 / 0,16149 | 9,171 / 9,120 |
| Cycling | 7/10 | 1.290/6.057 | 0,27221 / 0,27204 | 9,708 / 9,675 |

Hai tập có 0 cạnh ghép với gap >5 s. Sai khác cung giữa hai arm trung bình 0,978 mm Walking và 1,223 mm Cycling. **05.02 còn mở** vì tập này không kiểm được bỏ cạnh quá thưa và còn thiếu stop truth. **05.05 còn mở** vì phép đo cung không giải quyết lọc legacy, stationary và restDuration. Running thiếu RTK đồng bộ cho bài này. Giữ phép cầu làm đối chứng và Vincenty làm kiểm hình học, không thay authority. Chạy `python3 test/helpers/benchmark/vincenty_distance_replay.py` cho Table II, thêm `--walking` và `--cycling` là hai roots của WP-06 để chạy stage với Python GeographicLib. [Harness](../../test/helpers/benchmark/vincenty_distance_replay.py)

## WP-02 · GPS preprocessing · 02.01/.02/.04/.06/.07

Live nhận Position theo capture time, accuracy, native speed/course có thể thiếu. Trả quyết định với fix ngay cho route, gap và distance. Batch biết các fix về sau và có thể đánh dấu outlier/stay trước dựng hình. Cả hai phải giữ quy định timestamp và custody. So sánh quan sát thẳng với hai phương pháp giản đơn của Graser/MovingPandas và thuật toán stay ở WP-12. [Graser DOI 10.1553/giscience2019_01_s54](https://doi.org/10.1553/giscience2019_01_s54) · [MovingPandas v0.23.0 mã dòng 59–109 và 134–172](https://github.com/movingpandas/movingpandas/blob/cd2ecb87f269ebcdeb392ef4af6948dc8e224b38/movingpandas/trajectory_cleaner.py#L59-L172)

**Fidelity.** Python độc lập tái triển khai OutlierCleaner và speed-column IqrCleaner của bản ghim. OutlierCleaner dùng mặc định `3 × Q.95` của tốc độ giữa fix, tính quyết định từ fix giữ gần nhất và trả trace gốc nếu kết quả không hợp lệ. IQR dùng quartile và α=3 như ví dụ nguồn. Tính quantile trên toàn trace là bước của phương pháp nguồn. Các arm chạy batch, không fit thông số từ benchmark. Suite tác giả chạy 5/5. Port khớp ba vector có đáp án nguồn, thêm đối chiếu cấu hình mặc định và giữ đúng danh sách timestamp của cả hai cleaner trên 20/20 file. Phép đo này là fidelity của thư viện nguồn, chưa có benchmark workout tác giả tương đương. [Test tác giả](https://github.com/movingpandas/movingpandas/blob/cd2ecb87f269ebcdeb392ef4af6948dc8e224b38/movingpandas/tests/test_trajectory_cleaner.py) · [Harness](../../test/helpers/benchmark/movingpandas_component_replay.py)

| Môn / arm | Fix giữ / tổng | RTK phase giữ / tổng | RMSE các fix giữ, m | RMSE raw các fix bỏ có RTK, m |
| --- | ---: | ---: | ---: | ---: |
| Walking raw | 3.396/3.396 | 2.694/2.694 | 2,11321 | — |
| Walking OutlierCleaner | 3.396/3.396 | 2.694/2.694 | 2,11321 | — |
| Walking IQR native-speed | 3.272/3.396 | 2.620/2.694 | 2,11829 | 1,92495 |
| Cycling raw | 6.067/6.067 | 1.315/1.315 | 4,55542 | — |
| Cycling OutlierCleaner | 6.059/6.067 | 1.315/1.315 | 4,55542 | — |
| Cycling IQR native-speed | 5.840/6.067 | 1.237/1.315 | 4,68184 | 1,49402 |

IQR bỏ các điểm có sai số vị trí thấp hơn trên RTK. Sai số trên cùng một fix giữ lại giống raw vì cleaner chỉ lọc. OutlierCleaner không thay tập fix ghép RTK, kể cả khi bỏ tám fix Cycling thiếu RTK. Cả hai cần toàn bộ trace để tính quantile. Từ chối áp trực tiếp cho 02.01/.02/.04 live và chưa đủ lợi ích để thay 02.06 batch. Stay-point 02.07 xem kết quả McCool/Spang ở WP-12. Đối chứng TRDM của Chen dựa spline và residual của toàn trace, có lựa chọn λ/threshold riêng và test vehicle/pedestrian. Chưa kiểm được tương đương cửa sổ nhân quả hoặc scope Running/Cycling. [Chen §§2–3, DOI 10.3390/s16122036](https://doi.org/10.3390/s16122036)

Chạy `python3 test/helpers/benchmark/movingpandas_component_replay.py --walking PATH --cycling PATH` với tác giả v0.23.0, Python 3.11, pandas 3.1.2, GeoPandas 1.2.1 và pyproj 3.7.2. Suite tác giả `pytest movingpandas/tests/test_trajectory_cleaner.py`. Stage dùng dữ liệu Aetron đã tiếp xúc, không có Running RTK.

## WP-03/04 · GNSS correction và state estimation

WP-03 nhận measurement, timing và mô hình dự báo cùng hệ tọa độ. Xuất admission/weight và thông tin covariance. WP-04 nhận fix đã được xử lý và xuất trạng thái vị trí/vận tốc hiển thị. Các trường accuracy, course và speed native có tính khả dụng khác nhau giữa iOS và Android. Khoảng trống và reset là giao kèo giữa stage. Một phương pháp giữ đủ được covariance thực mới có thể thay bundle Q/R/NIS, heading, recovery. Phép solve ổn định trên SPD không chính danh hóa covariance tạo ra bởi hồ sơ thiếu nguồn.

- **Quan sát trực tiếp và accepted GNSS.** Control đặc tả vị trí Android/iOS dùng tọa độ được API trả tại đúng timestamp sau admission. Khi không có fix, control không suy đoán vị trí. P01, UX hold và route lifecycle có hợp đồng riêng. [Android Location](https://developer.android.com/reference/android/location/Location) · [Apple CLLocation](https://developer.apple.com/documentation/corelocation/cllocation)
- **Suzuki FGO.** Có mã chạy và nguồn nghiên cứu cho raw pseudorange, Doppler và carrier phase. Hai bước của bài 2023 sử dụng velocity/clock rồi position; mã kết quả 2024 dùng Android GNSS/IMU trên xe và MATLAB/GTSAM. Record hiện nhận tọa độ/radius chứ không có observables và correction streams đồng nhất Android/iOS. Thay nguồn đo hoặc kéo sang bản batch sẽ đổi hợp đồng. [Suzuki 2023 §§2–4](https://doi.org/10.3390/s23031205) · [Mã tác giả và challenge nguồn](https://github.com/taroz/gsdc2023)
- **Incremental FGO có so EKF.** DOI 10.3390/s26227157 cung cấp Supplement File S1 và các bảng common-epoch, noise và ablation. Đầu vào differential carrier phase, base observations và phone trên xe. Table S2 chứa lựa chọn trên Pixel development. Chưa phù hợp dữ liệu đã capture của Record. Hai phương pháp GNSS gốc được sàng lọc theo input, chưa chạy paper benchmark. [Bài báo & supplementary](https://www.mdpi.com/1424-8220/26/22/7157)
- **NIS theo Piché và solve không thêm jitter.** §2.2 Eq. (7) là phép kiểm consistency nếu prior prediction và covariance có căn cứ. Không đề xuất ngưỡng đổi hướng, phóng đại Q/R, heading deadband hay buộc nhận fix critical thứ tư. Cholesky giải hệ SPD với đúng S là ứng viên thay đường nghịch đảo về mặt số học, chỉ thử sau khi kiểm chứng S positive definite qua nhánh metadata, loss/recovery và singularity thật. [Piché, Eq. (7)](https://doi.org/10.1002/acs.2571) · [LAPACK DPOSV](https://www.netlib.org/lapack/double/dposv.f)

**Đánh giá stage trên tập RTK chung.** Dùng harness Dart gọi P01/admission của repo và service theo môn. So cùng đúng những fix Aetron admit. Walking hold và Cycling CV có sai số cao hơn direct observation trên cohort này. Tập nhỏ, nhiều điểm bị loại và thiếu Running phase RTK, chưa xác lập thay cấu hình.

| Môn | Offer phase RTK | Cùng được admit | Identity RMSE, m | Cấu hình hiện hành RMSE, m | GNSS với hold RMSE, m | Raw các fix bị loại RMSE, m |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Walking | 2.694 | 2.044 | 2,11534 | 2,39655 | 2,39655 | 2,10650 |
| Cycling | 1.315 | 396 | 6,28932 | 6,40371 | 6,30444 | 3,55659 |

Không có thử nghiệm bài báo cho control no-filter. Áp dụng phép copy đúng capture time và giữ evidence coverage. Chạy `flutter test --no-pub --dart-define=FLOWFIT_DEBUG_LOCATION=false test/gnss_simple_observation_stage_test.dart` với hai biến TU Wien, hai mode pass. Đây là component replay, không tích hợp candidate vào Record. [Harness](../../test/gnss_simple_observation_stage_test.dart)
