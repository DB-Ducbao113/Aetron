# Aetron · Kiểm chứng phương pháp thay thế

Pin phạm vi là [09d5093 và báo cáo khắc phục](https://github.com/DB-Ducbao113/Aetron/blob/09d5093778e0349b12dc60974f79116d5681ade8/docs/research/SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md). Các thí nghiệm dưới đây dùng mã nghiên cứu độc lập và dữ liệu công khai đã được phép dùng. Đầu ra từng stage không được trao quyền sở hữu số đo Record. Các cổng thiết bị, G06/Z3, G08 và Release của dự án tiếp tục áp dụng.

## Trình tự kiểm chứng

1. Ghi hợp đồng đầu vào và đầu ra, tính nhân quả, độ trễ, sensor availability và owner của stage. Trích nguồn chính xác cho ứng viên hoặc ghi rõ vì sao sai miền.
2. Chốt thành phần nguồn, biến thể, dữ liệu, khóa ghép và phép đo trước khi chấm. Đối chiếu triển khai độc lập với dữ liệu gốc hoặc fixture tác giả. Chỉ gọi là tái lập benchmark bài báo khi điều kiện và cohort trùng khớp. Thiếu benchmark phù hợp thì dùng phương trình, mã gốc và giá trị kiểm tra có căn cứ.
3. Chạy trên dữ liệu độc lập với phát triển của tác giả. Đánh dấu riêng dữ liệu Aetron đã dùng trước đây và dữ liệu Aetron chưa từng tiếp xúc. Không dùng cohort bảo vệ G06/Z3.
4. Chỉ cân nhắc tích hợp sau khi qua fidelity và có đủ bằng chứng trên đúng sensor, mode, clock và quyền sở hữu. Benchmark toàn hệ thống kiểm tra đường tích hợp và thay đổi số đo. Kết quả chạy host không thay bằng chứng cảm biến thực.

## WP-06.02 · Nội suy vị trí giữa hai lần đo

- So sánh cùng hỗ trợ giữa tuyến tính, Fritsch–Carlson S2, kinematic Hermite hiện hành và ứng viên vô hướng Fritsch–Butland theo triển khai DPCHIM/DCHFEV của F. N. Fritsch. Ứng viên dùng thời điểm và tọa độ của các knot trong từng partition, bỏ các slope từ speed/course. Hai knot dùng secant theo DPCHIM. Mỗi tọa độ có đạo hàm riêng. [Bài báo Eq. (5)](https://doi.org/10.1137/0905021) · [DPCHIM dòng 155–252](https://netlib.org/slatec/pchip/dpchim.f) · [DCHFEV dòng 119–133](https://netlib.org/slatec/pchip/dchfev.f)
- Fidelity dùng toàn bộ 9 knot và đạo hàm của DPCHQ3 dòng 95–105, 111–122, 137–176, giữ chính xác zero và cận tương đối theo routine. Kiểm tra DCHFEV riêng trên cubic của DFDTRU ở ba miền tọa độ của DEVCHK và trên các điểm chia tư cố định, ngoài ra kiểm tra knots và hai điểm. Các điểm chia tư là test toán học xác định của Aetron. [DPCHQ3](https://netlib.org/slatec/chk/dpchq3.f) · [DEVCHK](https://netlib.org/slatec/chk/devchk.f) · [DFDTRU](https://netlib.org/slatec/chk/dfdtru.f)
- Stage replay tái sử dụng test Aetron `test/fritsch_carlson_paper_benchmark_test.dart`. Giữ mỗi dòng thứ năm làm knot, giữ P01 batch, partition và epoch ghép phase RTK của harness. Chỉ chấm epoch chung mà các nhánh đều xuất vị trí. Báo MAE/RMSE theo mét, số epoch và số trace có hỗ trợ Walking/Cycling. RTK không vào thuật toán. Dữ liệu vốn đã dùng trong nghiên cứu Aetron. [Protocol dữ liệu Aetron](P0_BASELINE_REPLAY_20261130.md#reproduction-commands)
- Nếu có kết quả tốt trên replay, vẫn cần đối chiếu độc lập đoạn cong, qua kinh tuyến, bất liên tục, điểm dừng, độ dài gap và môi trường điện thoại thực. Đơn điệu theo hai tọa độ không tự xác lập hình học liên tục của đường đi, cũng không xác lập quãng đường official.
