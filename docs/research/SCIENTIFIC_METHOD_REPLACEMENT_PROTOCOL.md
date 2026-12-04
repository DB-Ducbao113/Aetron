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

## WP-05.02/.05 · Đo độ dài cung trên cùng tập cạnh

- Ứng viên khoảng cách WGS 84 dùng công thức inverse Vincenty §4 Eqs. (13)–(19), Eqs. (3), (4), (6), (10), (11), và tiêu chí hội tụ `10⁻¹² rad` của thử nghiệm §5. Chạy đúng năm dòng Table II trên ellipsoid Bessel và International của tác giả. Báo sai biệt với cột D tính tới đơn vị bảng 0,1 mm. Azimuth, nghiệm gần đối cực và công thức direct nằm ngoài phần tái lập này. Karney là đối chứng ellipsoid mạnh hơn ở vùng gần đối cực. Spherical arcs là control dễ kiểm tra. [Vincenty §4–5 và Table II](https://www.ngs.noaa.gov/PUBS_LIB/inverse.pdf) · [Karney DOI 10.1007/s00190-012-0578-z](https://doi.org/10.1007/s00190-012-0578-z)
- Đánh giá stage trên các track Walking và Cycling từ hai TU Wien roots như WP-06. Ghép cả hai đầu của cạnh giữa hai dòng GNSS liên tiếp, theo đúng timestamp, với truth phase RTK. Giữ các cạnh có thời gian tăng. Cạnh không ghép được báo thiếu hỗ trợ, không nối qua điểm thiếu. Sử dụng cùng các cạnh ở mỗi arm. Đo signed bias, MAE của cạnh và MAE tổng theo track trên phần được hỗ trợ. Giữ riêng độ lệch giữa Vincenty và control hình học cầu của client. Không suy luận từ tổng track trên hỗ trợ này tới full-workout coverage.
- Cạnh có thể gồm dừng hoặc gap thực tế. Ghi số cạnh có khoảng cách thời gian lớn hơn 5 s như mô tả đường baseline, giữ chúng trong phép đo và không suy ra ngưỡng khoa học. Cách tính cung xử lý hình học. Cần các nhãn dừng/di chuyển và coverage truth để kiểm chứng quyết định giữ cạnh và bộ lọc legacy. [NGA WGS 84](https://earth-info.nga.mil/index.php?dir=wgs84&action=wgs84)

## WP-02 và WP-03/04 · Quan sát vị trí và ước lượng trạng thái

- Giữ [MovingPandas v0.23.0](https://github.com/movingpandas/movingpandas/tree/cd2ecb87f269ebcdeb392ef4af6948dc8e224b38) với công thức mặc định `3 × Q.95` và ví dụ IQR cột speed với α=3. Kiểm fixture nguồn trước, sau đó so từng timestamp giữ lại với mã tác giả trên cùng đầu vào WGS 84. Nhánh IQR dùng speed của thiết bị như một adapter khai báo. Cả hai tính thống kê từ toàn bộ trace. Không tối ưu ngưỡng.
- Dùng hai TU Wien roots như WP-06. Giữ riêng raw, kept và rejected trên khớp RTK. Báo sai số vị trí và coverage, không coi sai số tuyệt đối là nhãn outlier. Trên tập fix được Aetron admit, so tọa độ quan sát trực tiếp với kết quả GpsSmoothingService cấu hình theo môn và với accepted GNSS có hold. Harness không đưa PDR/Record finalization/sync vào phép đo.

## WP-16 · So sánh raw audit trong đúng khoảng RTK

Dùng 10 trace mỗi môn như WP-05. Chia theo mỗi chuỗi fix liền nhau có RTK ở đúng timestamp, đủ ít nhất hai fix và đồng hồ tăng. Phương pháp đối chứng chỉ tính cung cầu trên cùng các cạnh hỗ trợ và không đặt ngưỡng phân môn. So sánh với `computeCanonicalMetrics` legacy raw lane, cung RTK làm truth geometry. Không cung cấp client claim vì đang kiểm nhánh raw audit. Đếm raw segment reasons, sai số theo tổng từng track trên phần hỗ trợ. Phép kiểm không có truth dừng hoặc outlier, không đổi reconciliation hay Verified. WP-16 không thể lấy hình học để xác nhận motion ở khoảng mất fix.

## WP-13.07 · Kiểm tiếp quanh civil twilight

Giữ hai phương trình NOAA và Aetron cũ. Kiểm bản ngày NOAA trên các cell có kết quả trước refraction. Với 6 địa điểm/ngày đã đăng ký từ dịch vụ USNO, lấy Begin và End Civil Twilight theo minute UTC của USNO. Tạo đúng hai epoch −1 và +1 phút quanh mỗi lần chuyển, gọi geometric almanac USNO `hc` làm đối chiếu độc lập và giữ mọi phản hồi thiếu. Không đổi boundary −6°. Điểm phone TU Wien chỉ làm sensitivity vì không có nhãn night độc lập. Bảng các tọa độ kiểm ephemeris là địa danh công khai.

Với model CIOD đóng băng, kiểm sensitivity theo profile original và profile light-free mô phỏng. Dùng cùng 13 phiên 72–84 và 800 sample mỗi phiên theo harness CIOD hiện hành. Cho từng profile, chạy baseline giữ bit CSV và hai arm cố định bit về day/night. So state và xác suất model trên epoch original đã quyết định. Đây là counterfactual input test. CIOD ở đây không có tọa độ/timeline thật cho NOAA và light-free mô phỏng không thay cho iOS thực.
