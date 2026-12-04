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
