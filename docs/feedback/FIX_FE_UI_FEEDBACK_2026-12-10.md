# Aetron `fix_fe` — UI feedback (2026-12-10)

**Phạm vi:** Feedback từ 2 ảnh người dùng cung cấp ngày 10/12/2026, đối chiếu mã nguồn tại `fix_fe` commit `aa1b941e86a900e8cd58e861861c508c64991503`. Đây là yêu cầu chỉnh sửa **cho vòng xử lý tiếp theo**, không phải xác nhận đã sửa hoặc đã QA PASS.

## FE-UI-01 — Logo mất độ nổi bật trên nền xanh của thẻ chia sẻ

**Minh chứng:** Ảnh 1 — phần đầu thẻ chia sẻ Aetron, nền xanh đậm, logo và ngày `07.12.2026`.

**Hiện trạng:** Trên thẻ chia sẻ nền xanh, một số phần của biểu tượng và chữ AETRON bị hòa vào tông nền, khiến logo thiếu độ phân biệt và khó nhận diện theo phản hồi trực quan của người dùng. Cần kiểm tra cả biểu tượng A, wordmark và gạch chân, không chỉ dòng chữ ngày tháng.

**Vị trí liên quan để rà soát:**

- `lib/features/workout/presentation/widgets/share/share_card_themes.dart` — palette `aetronBlue`, nền gradient xanh và màu chữ/điểm nhấn.
- `lib/features/workout/presentation/widgets/share/share_card_poster_sections.dart` — `SharePosterTopRow`, truyền màu của palette cho `AetronBrandLockup`.
- `lib/shared/aetron/logo/aetron_logo_widgets.dart` — các thành phần logo nhận màu từ bên ngoài.

**Kỳ vọng:** Điều chỉnh cách phối màu/biến thể logo theo nền để **toàn bộ biểu tượng, tên AETRON và phần nhấn của logo đều rõ ràng**, giữ bản sắc thương hiệu. Kiểm tra cả preview và ảnh xuất; không để phần màu của logo trùng hoặc quá gần màu nền ở bất kỳ vị trí nào của gradient.

**Tiêu chí nghiệm thu:** Ở theme `Aetron Blue`, logo dễ nhận ra ở kích thước thẻ thực tế, không có nét bị hòa vào nền; ngày tháng vẫn đọc rõ. Các theme chia sẻ khác không bị giảm tương phản sau điều chỉnh.

## FE-UI-02 — Trạng thái xác nhận mật khẩu và bảng tiêu chí chưa tối ưu

**Minh chứng:** Ảnh 2 — form đăng ký với ô **Mật khẩu**, bảng `Bảo mật tối ưu · 6/6` và ô **Xác nhận mật khẩu**.

### A. Phản hồi khớp / không khớp phải xuất hiện ngay khi nhập

**Hiện trạng:** Người dùng không thấy thông báo trực tiếp cho biết hai mật khẩu đã khớp hay chưa. Mã nguồn hiện có `_validateConfirmPassword` để trả lỗi khi xác thực form, nhưng phần hiển thị chưa có trạng thái khớp thành công theo thời gian thực.

**Kỳ vọng:**

- Khi ô xác nhận còn trống: giữ trạng thái trung tính, không báo sai sớm.
- Khi đã nhập xác nhận nhưng khác mật khẩu chính: hiện thông báo rõ `Mật khẩu không khớp` ngay dưới ô xác nhận.
- Khi hai giá trị giống nhau và mật khẩu chính hợp lệ: hiện `Mật khẩu đã khớp` hoặc `Mật khẩu xác nhận chính xác`.
- Khi người dùng sửa **bất kỳ** ô mật khẩu nào, trạng thái phải cập nhật ngay; khi mật khẩu chính bị thay đổi làm mất sự khớp, thông báo thành công trước đó phải được thu hồi.
- Dùng chữ và dấu hiệu trực quan, không chỉ màu xanh/đỏ. Có bản dịch tương ứng VI/EN. Kiểm tra lại khi submit để bảo đảm tính đúng đắn.

### B. Chỉ báo những tiêu chí bảo mật *còn thiếu*, tự thu gọn khi đủ

**Hiện trạng:** Bảng độ mạnh đang liệt kê tất cả tiêu chí, kể cả những tiêu chí đã đạt. Ở `6/6`, toàn bộ chip hoàn thành vẫn chiếm diện tích lớn dưới ô mật khẩu.

**Kỳ vọng:**

- Khi mật khẩu chưa hợp lệ, ưu tiên hiển thị **các tiêu chí chưa đạt**: tối thiểu 8 ký tự, chữ hoa, chữ thường, chữ số, ký tự đặc biệt và quy tắc không chứa tên đăng nhập (khi áp dụng). Tiêu chí đã đạt không cần tiếp tục chiếm chỗ trong danh sách.
- Có thể dùng dòng ngắn như `Còn thiếu: chữ hoa, ký tự đặc biệt` hoặc các chip riêng cho các mục còn thiếu. Cập nhật tức thời theo dữ liệu người dùng nhập.
- Khi đã đạt toàn bộ tiêu chí, hiện ngắn gọn `Mật khẩu đạt yêu cầu` / `Bảo mật tối ưu`, sau đó thu gọn hoặc ẩn bảng chi tiết để form thoáng hơn. Việc thu gọn không được làm người dùng mất dấu trạng thái hợp lệ hay gây nhảy bố cục khó chịu.
- Nếu người dùng sửa mật khẩu và làm một tiêu chí không còn đạt, bảng những mục còn thiếu phải hiện lại. Trạng thái **đủ điều kiện bảo mật** và **hai mật khẩu khớp nhau** phải được đánh giá riêng.
- Hỗ trợ VI/EN và trình đọc màn hình; ưu tiên chuyển động nhẹ, tôn trọng `Reduce Motion`.

**Vị trí liên quan để rà soát:**

- `lib/features/auth/presentation/widgets/register_form_card.dart` — trường mật khẩu/xác nhận, `_buildPasswordFeedback` và `_validateConfirmPassword`.
- `lib/features/auth/presentation/widgets/password_security_meter.dart` — danh sách tiêu chí và trạng thái `6/6`.
- `lib/features/auth/presentation/helpers/password_validator.dart` — nguồn xác định các điều kiện hợp lệ.
- `lib/features/auth/presentation/screens/register_screen.dart` — các controller của form đăng ký.

**Tiêu chí nghiệm thu:** Nhập mật khẩu còn thiếu điều kiện chỉ thấy phần thiếu; đủ điều kiện thì bảng chi tiết thu gọn; sửa thành không hợp lệ thì bảng mở lại. Nhập xác nhận sai/đúng đều có thông báo trực tiếp; sửa một trong hai trường thì trạng thái cập nhật chính xác. Không làm thay đổi quy tắc bảo mật đang được kiểm tra.

## Giới hạn báo cáo

- Chỉ ghi nhận feedback; **không thay đổi mã nguồn, giao diện, logic kiểm tra mật khẩu, test hoặc asset** trong lần này.
- Bằng chứng hình ảnh do người dùng cung cấp trong cuộc trò chuyện; không thêm ảnh hoặc dữ liệu mật khẩu vào repository.
- Chưa có lần chạy kiểm thử hoặc bản build xác nhận các cải tiến nêu trên.
