# Tiêu chí rà soát thuật toán Aetron

Yêu cầu người dùng xác nhận ngày 30/11/2026. Rà từng phần xử lý trong mỗi tầng, theo chuỗi **X → Y → mã Aetron → Z**.

Bảng HTML tập trung vào thuật toán chính đang dùng trong năm tầng GPS. Tầng 5 có một hàng tính km và một hàng tính kcal. Kiểm kê nghiên cứu chứa các phép đối chứng và chi tiết của từng tầng để tra cứu khi cần.

| Mục | Thông tin cần lưu |
|---|---|
| **X · Nguồn** | Bài nghiên cứu, DOI hoặc đặc tả chính thức. Ghi đúng mục, phương trình, bảng hoặc phiên bản mã tác giả được dùng. |
| **Y · Benchmark nghiên cứu** | Ghi số tác giả công bố cùng bộ dữ liệu, dữ liệu chuẩn, đơn vị và giao thức. Với bài lý thuyết hoặc đặc tả, ghi ví dụ kiểm tra của nguồn. Với quy tắc Aetron, ghi rõ phạm vi thiếu Y tương ứng. |
| **Mã Aetron theo X** | Ghi điểm gọi thực tế, đầu vào, đầu ra, trạng thái sử dụng và phần trùng hoặc chuyển thể so với X. Dẫn tệp triển khai và cấu hình có liên quan. |
| **Z · Benchmark Aetron** | Ghi kết quả khi gọi mã tương ứng, tập dữ liệu, điều kiện thử, thước đo, đối chứng và lệnh hoặc đường dẫn mã để chạy lại nếu có. Xác định phép thử ở mức công thức, thành phần, toàn luồng hoặc thiết bị thật. |

Một tầng có nhiều thuật toán hoặc quy tắc thì mỗi phần có hàng riêng. Khi bài công bố Y, bản chạy lại giao thức của bài và mã tích hợp Aetron cho ba kết quả khác nhau, ghi cả ba với nhãn rõ ràng. Đối chiếu trực tiếp cần cùng thuật toán, dữ liệu, tiền xử lý, mốc đối chứng và chỉ số. Khi Z đo cả pipeline, ghi phạm vi ngay cạnh số. Bằng chứng thiếu, thử nghiệm thất bại và phiên bản lịch sử được ghi tại hàng liên quan.

Các phép thử thực địa cầm điện thoại đứng lắc, đi rất chậm và đứng lắc rồi đi tiếp sẽ được bổ sung khi có dữ liệu GPS và gia tốc đồng bộ. Ở phạm vi buổi có GPS, kiểm tra việc giữ cùng cặp km và kcal lúc ghi, lúc kết thúc và trên cloud bằng test tích hợp. Đánh giá độ chính xác km và kcal dùng dữ liệu đối chứng của từng chỉ số.

Áp dụng chính sách nghiên cứu của repo khi chọn hoặc thay thuật toán mặc định. Trước khi đổi, đối chiếu mã hiện tại và thuật toán gốc trên cùng dữ liệu giữ riêng. Với GNSS, so thêm Fixed Alpha bằng chỉ số vị trí và quãng đường phù hợp. Với Auto-Pause, dùng nhãn dừng/đi và đo F1, dừng nhầm, độ trễ.

[Bảng HTML năm tầng GPS](AETRON_ALGORITHM_EVIDENCE_20261130.html) · [Kiểm kê mã và dữ liệu đối chứng](AETRON_ALGORITHM_INVENTORY_20261130.md)
