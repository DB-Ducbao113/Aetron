# Aetron Calorie Estimation — 2024 Adult Compendium Model (As-Built at Pin `965f9c1`)

> **Tình trạng đồng bộ tài liệu (2026-12-01):** Tài liệu này được cập nhật để phản ánh **chính xác hành vi production thực tế tại pin mã `965f9c10da79d72a75ccc040bd2b8f1cb9772a81`** (`lib/features/profile/domain/entities/user_profile.dart:47–178` và `backend/supabase/functions/_shared/compendium_met.ts:1–53`), khắc phục sai lệch của bản ghi ngày 17/11/2026 vốn mô tả cơ chế cũ (khớp đúng mốc / bỏ trống mã `12026`).
>
> **Lưu ý tiến độ P6 (`RESEARCH_EXECUTION_STATUS.md` §5.17):** Các bản vá P6 đã được hội đồng phê duyệt phạm vi (`P6-M1` sửa stale kcal ở finalizer và snapshot cân nặng; `P6-M2` chuẩn hóa hiển thị / xóa fallback `distanceKm * 62` và nhãn `Active burn`; `P6-M3` metadata vùng phủ moving/stationary/unknown; `P6-M4` bảo toàn lap) **CHƯA chạy live ở pin `965f9c1`**. Không tuyên bố trước các bản vá này là đã triển khai cho tới khi hoàn tất hợp nhất và kiểm thử đóng P6.

## 1. Nguồn khoa học và ranh giới phạm vi

- **Nguồn bảng mã chính thức:** [2024 Adult Compendium of Physical Activities](https://pacompendium.com/adult-compendium/) (`pacompendium.com`), các nhóm **Bicycling (`01`)**, **Running (`12`)**, **Walking (`17`)**.
- **Nguồn học thuật:** Herrmann, S. D.; Willis, E. A.; Ainsworth, B. E.; Barreira, T. V.; Hastert, M.; Kracht, C. L.; Schuna, J. M., Jr.; Cai, Z.; Quan, M.; Tudor-Locke, C.; Whitt-Glover, M. C.; Jacobs, D. R., Jr. (2024), *2024 Adult Compendium of Physical Activities: A Third Update of the Energy Costs of Human Activities*, *Journal of Sport and Health Science*, **13**(1), 6–12, DOI [10.1016/j.jshs.2023.10.010](https://doi.org/10.1016/j.jshs.2023.10.010) (BibTeX key: `herrmann2024compendium`).
- **Phạm vi dân số và giới hạn sinh lý:** Bảng 2024 bao gồm 1.114 hoạt động (912 đo thực nghiệm, 202 ước lượng) dành cho người lớn khỏe mạnh **19–59 tuổi**. Mọi giá trị đầu ra đều là **ước lượng tiêu hao năng lượng thô trung bình quần thể (*population-average gross energy estimate*)**, **không phải phép đo calorimetry cá nhân** và không thay thế cảm biến nhịp tim, công suất đạp, độ dốc hay lực cản gió.

## 2. Công thức production thực tế tại pin `965f9c1`

Áp dụng đồng nhất trên Flutter (`user_profile.dart:50–73, 124–178`) và Deno (`compendium_met.ts:4–53`) cho ba môn theo quãng đường (**Walking**, **Running**, **Cycling**):

```text
gross_workout_kcal_estimate = published_standard_MET * weight_kg * active_seconds / 3600.0
active_seconds              = movingDurationSec ?? durationSec        (client Dart)
speed_mph                   = speed_km_per_hour / 1.609344            (khi speed > 0 và hữu hạn)
```

### 2.1 Quy ước năng lượng `1.00` vs. `1.05 kcal/kg/h` và tính chất Gross

- **Quy ước đang dùng (`1.00 kcal/kg/h`):** Aetron sử dụng phép xấp xỉ chuẩn `1 MET = 1.00 kcal · kg⁻¹ · h⁻¹` (`MET × weight_kg × hours`), giữ nguyên giá trị tiêu hao **thô (gross)** đã bao gồm `1.0 MET` chuyển hóa cơ bản/ngồi nghỉ (không trừ resting để thành *net active calories*).
- **Chênh lệch quy ước oxy (`1.05 kcal/kg/h`):** Trang `pacompendium.com` cũng nêu công thức quy đổi theo tiêu thụ oxy chuẩn ($3.5\text{ mL O}_2\cdot\text{kg}^{-1}\cdot\text{min}^{-1}$ tại $5\text{ kcal/L O}_2$), tương đương $\text{MET} \times 3.5 \times m_{\text{kg}} / 200\text{ kcal/min} = 1.05 \times \text{MET} \times m_{\text{kg}}\text{ kcal/h}$ (cao hơn **5,0%** so với quy ước `1.00 kcal/kg/h`). Aetron cố ý giữ `1.00 kcal/kg/h` làm quy ước xấp xỉ được công bố rõ.

### 2.2 Chính sách không dịch chuyển (`Zero-Displacement Policy`)

- Với Walking, Running, Cycling: nếu `distanceKm <= 0`, `!distanceKm.isFinite`, `weightKg <= 0`, `!weightKg.isFinite`, hoặc `activeSeconds <= 0`, hàm trả về **`0.0 kcal`**, ngay cả khi đồng hồ elapsed đang chạy.
- Đây là **chính sách ước lượng sản phẩm của Aetron** để không ghi nhận calorie tập luyện khi đứng yên, **không phải khẳng định sinh lý** rằng cơ thể tiêu hao 0 kcal khi nghỉ.

### 2.3 Phân tách rõ nguồn gốc: Herrmann et al. (2024) vs. Quyết định kỹ thuật Aetron

| Tầng | Nguồn gốc | Nội dung cụ thể tại `965f9c1` |
|---|---|---|
| **1. Bảng mã & giá trị MET (`L2`)** | **Herrmann et al. (2024)** (`10.1016/j.jshs.2023.10.010`, `pacompendium.com`) | Đúng **35 mã 5 chữ số** (9 Walking, 19 Running gồm `12026 = 3.3 MET`, 7 Cycling) và giá trị MET chuẩn tương ứng. Không áp dụng hệ số giới tính `0.95` hay bonus `+0.05` cho ba môn này. |
| **2. Quy đổi năng lượng** | **Quy ước Compendium (`1.00 kcal/kg/h` gross)** | `MET × weight_kg × active_seconds / 3600.0` (khác 5,0% so với quy ước oxy `1.05 kcal/kg/h`; là gross, không phải net active). |
| **3. Chính sách tra bảng & kỹ thuật Aetron (`L3`/Engineering)** | **Kỹ thuật Aetron (không có DOI bài báo)** | (a) **Phân hoạch dải tốc độ liên tục theo trung điểm (contiguous midpoint nearest-band lookup)** cho mọi `speedKmh > 0` hữu hạn — đơn điệu không giảm, không có khe trống, không bẫy so sánh dấu phẩy động; (b) **Kẹp biên dưới & biên trên** (`12026` phủ `0 < mph < 3.85`; `17231` phủ `>= 4.95 mph`; `12135` phủ `>= 13.5 mph`; `01050` phủ `16.0 <= mph <= 20.0`); (c) **Fallback mã general/self-selected** (`17255`, `12145`, `01014`) chỉ kích hoạt khi `speedKmh <= 0` hoặc `NaN`/`Infinity`; (d) Dùng **một tốc độ trung bình cả phiên** thay vì tích phân theo từng đoạn; (e) Chính sách `distanceKm <= 0 -> 0 kcal`; (f) Làm tròn nguyên (`.round()` / `Math.round()`) và cân nặng mặc định `60.0 kg` khi hồ sơ chưa tải kịp trên client. |

## 3. Bảng đầy đủ 35 mã (38 dòng kiểm thử) tại pin `965f9c1`

Tất cả **35 mã** (9 Walking + 19 Running + 7 Cycling) khớp **100%** giữa `user_profile.dart:124–178` và `compendium_met.ts:4–53` (kiểm chứng trên 38 dòng đại diện trong `test/helpers/benchmark/compendium_2024_rows.json`). Đầu vào API là `km/h`, chuyển sang `mph = speedKmh / 1.609344`.

### 3.1 Walking — Heading `17` (9 mã)

| Mã 2024 | Mô tả & mốc nguồn Compendium 2024 | MET chuẩn | Quy tắc ánh xạ thực tế (`965f9c1`, mph) | Ghi chú biên / kẹp |
|---|---|---:|---|---|
| `17255` | Walking, self-selected speed, firm surface | 4.0 | `mph <= 0` hoặc không hữu hạn | Chỉ dùng khi tốc độ không dương / lỗi số |
| `17151` | Walking, `< 2.0 mph`, level, strolling, very slow | 2.3 | `0 < mph < 2.0` | Khớp đúng biên nguồn |
| `17152` | Walking, `2.0–2.4 mph`, level, slow, firm | 2.8 | `2.0 <= mph < 2.45` | Trung điểm `(2.4 + 2.5)/2 = 2.45` |
| `17170` | Walking, `2.5 mph`, firm, level | 3.0 | `2.45 <= mph < 2.65` | Trung điểm `(2.5 + 2.8)/2 = 2.65` |
| `17190` | Walking, `2.8–3.4 mph`, level, moderate, firm | 3.8 | `2.65 <= mph < 3.45` | Trung điểm `(3.4 + 3.5)/2 = 3.45` |
| `17200` | Walking, `3.5–3.9 mph`, level, brisk, exercise | 4.8 | `3.45 <= mph < 3.95` | Trung điểm `(3.9 + 4.0)/2 = 3.95` |
| `17220` | Walking, `4.0–4.4 mph`, level, very brisk | 5.5 | `3.95 <= mph < 4.45` | Trung điểm `(4.4 + 4.5)/2 = 4.45` |
| `17230` | Walking, `4.5–4.9 mph`, level, very, very brisk | 7.0 | `4.45 <= mph < 4.95` | Trung điểm `(4.9 + 5.0)/2 = 4.95` |
| `17231` | Walking, `5.0–5.5 mph`, level, firm | 8.5 | `mph >= 4.95` | **Kẹp biên trên** (`> 5.5 mph` giữ `8.5 MET`) |

### 3.2 Running — Heading `12` (19 mã, bao gồm `12026`)

| Mã 2024 | Mô tả & mốc nguồn Compendium 2024 | MET chuẩn | Quy tắc ánh xạ thực tế (`965f9c1`, mph) | Ghi chú biên / kẹp |
|---|---|---:|---|---|
| `12145` | Running, self-selected pace | 10.5 | `mph <= 0` hoặc không hữu hạn | Chỉ dùng khi tốc độ không dương / lỗi số |
| `12026` | Jogging, `2.6–3.7 mph` | 3.3 | `0 < mph < 3.85` (`(3.7 + 4.0)/2`) | **Kẹp biên dưới** xuống `0+ mph`; giá trị `3.3 MET` đúng bảng Compendium 2024 |
| `12028` | Running, `4.0–4.2 mph` | 6.5 | `3.85 <= mph < 4.25` | Trung điểm `(4.2 + 4.3)/2 = 4.25` |
| `12029` | Running, `4.3–4.8 mph` | 7.8 | `4.25 <= mph < 4.9` | Trung điểm `(4.8 + 5.0)/2 = 4.9` |
| `12030` | Running, `5.0–5.2 mph` | 8.5 | `4.9 <= mph < 5.35` | Trung điểm `(5.2 + 5.5)/2 = 5.35` |
| `12045` | Running, `5.5–5.8 mph` | 9.0 | `5.35 <= mph < 5.9` | Trung điểm `(5.8 + 6.0)/2 = 5.9` |
| `12050` | Running, `6.0–6.3 mph` | 9.3 | `5.9 <= mph < 6.5` | Trung điểm `(6.3 + 6.7)/2 = 6.5` |
| `12060` | Running, `6.7 mph` | 10.5 | `6.5 <= mph < 6.85` | Trung điểm `(6.7 + 7.0)/2 = 6.85` |
| `12070` | Running, `7.0 mph` | 11.0 | `6.85 <= mph < 7.25` | Trung điểm `(7.0 + 7.5)/2 = 7.25` |
| `12080` | Running, `7.5 mph` | 11.8 | `7.25 <= mph < 7.75` | Trung điểm `(7.5 + 8.0)/2 = 7.75` |
| `12090` | Running, `8.0 mph` | 12.0 | `7.75 <= mph < 8.3` | Trung điểm `(8.0 + 8.6)/2 = 8.3` |
| `12100` | Running, `8.6 mph` | 12.5 | `8.3 <= mph < 8.8` | Trung điểm `(8.6 + 9.0)/2 = 8.8` |
| `12110` | Running, `9.0 mph` | 13.0 | `8.8 <= mph < 9.15` | Trung điểm `(9.0 + 9.3)/2 = 9.15` |
| `12115` | Running, `9.3–9.6 mph` | 14.8 | `9.15 <= mph < 9.8` | Trung điểm `(9.6 + 10.0)/2 = 9.8` |
| `12120` | Running, `10.0 mph` | 14.8 | `9.8 <= mph < 10.5` | Trung điểm `(10.0 + 11.0)/2 = 10.5` |
| `12130` | Running, `11.0 mph` | 16.8 | `10.5 <= mph < 11.5` | Trung điểm `(11.0 + 12.0)/2 = 11.5` |
| `12132` | Running, `12.0 mph` | 18.5 | `11.5 <= mph < 12.5` | Trung điểm `(12.0 + 13.0)/2 = 12.5` |
| `12134` | Running, `13.0 mph` | 19.8 | `12.5 <= mph < 13.5` | Trung điểm `(13.0 + 14.0)/2 = 13.5` |
| `12135` | Running, `14.0 mph` | 23.0 | `mph >= 13.5` | **Kẹp biên trên** (`> 14.0 mph` giữ `23.0 MET`) |

### 3.3 Cycling — Heading `01` (7 mã)

| Mã 2024 | Mô tả & mốc nguồn Compendium 2024 | MET chuẩn | Quy tắc ánh xạ thực tế (`965f9c1`, mph) | Ghi chú biên / kẹp |
|---|---|---:|---|---|
| `01014` | Bicycling, general | 7.0 | `mph <= 0` hoặc không hữu hạn | Chỉ dùng khi tốc độ không dương / lỗi số |
| `01010` | Bicycling, `< 10 mph`, leisure | 4.0 | `0 < mph < 10.0` | Khớp đúng biên nguồn |
| `01020` | Bicycling, `10–11.9 mph`, leisure, slow | 6.8 | `10.0 <= mph < 12.0` | Khép khe `[11.9, 12.0)` |
| `01030` | Bicycling, `12–13.9 mph`, moderate | 8.0 | `12.0 <= mph < 14.0` | Khép khe `[13.9, 14.0)` |
| `01040` | Bicycling, `14–15.9 mph`, fast / vigorous | 10.0 | `14.0 <= mph < 16.0` | Khép khe `[15.9, 16.0)` |
| `01050` | Bicycling, `16–19 mph` racing/not drafting (hoặc `> 19 mph` drafting) | 12.0 | `16.0 <= mph <= 20.0` | Biên trên **đóng** tại `20.0 mph`; khép khe `(19.0, 20.0]` |
| `01060` | Bicycling, `> 20 mph`, racing, not drafting | 16.8 | `mph > 20.0` | Giả định không drafting (app không có cảm biến gió/drafting) |

## 4. Cô lập nhánh Legacy ngoài phạm vi (Non-Distance Activities)

- Trong `user_profile.dart:75–86, 101–116`, các hoạt động không dựa trên quãng đường (`yoga = 3.0`, `strength/gym/weight = 5.0`, `swim = 8.0`, fallback `4.5`, cùng nhánh chuỗi dự phòng) vẫn nhân thêm **hệ số giới tính `genderFactor = 0.95` cho nữ**.
- **Quy chế cô lập (Quarantine):** Toàn bộ nhánh này là **mã legacy chưa được kiểm định** đối chiếu theo từng mã 2024 Adult Compendium và **nằm ngoài phạm vi Walking/Running/Cycling** của nghiên cứu. Tuyệt đối không mô tả gym/yoga hoặc hệ số `0.95` là chuẩn Compendium 2024 (xem mục sửa luận văn `TH-05` trong `THESIS_RECONCILIATION_REGISTER_P9.md`).

## 5. Giới hạn thực tế tại pin `965f9c1` & Kế hoạch đồng bộ P6 (Chưa hợp nhất)

Tại pin `965f9c1`, các sai lệch downstream sau đã được kiểm toán trong `WP15_PREPARATORY_RESEARCH.md` và được phê duyệt kế hoạch sửa có giới hạn tại `RESEARCH_EXECUTION_STATUS.md` §5.17 (**chưa có trong mã live `965f9c1`**):

1. **Stale kcal & cân nặng mặc định (`P6-M1`, chờ triển khai):** Trên nhánh `recorded_gps_distance`, `workout_session_finalizer.dart:206` đang giữ `state.caloriesBurned` cũ (trễ tới 4 s theo chu kỳ `_calorieTimer` 5 s) thay vì giá trị vừa tính tại `stopWorkout`; client cũng dùng mặc định `60.0 kg` chưa gắn cờ provenance khi hồ sơ chưa hydrate.
2. **Hiển thị & nhãn UI (`P6-M2`, chờ triển khai):** Màn hình Summary đang gắn nhãn `Active burn` / `Calo hoạt động` cho giá trị gross kcal; màn hình Details có fallback legacy `(displayDistanceKm * 62).round()` khi `!usesRecordedGpsDistance && caloriesKcal <= 0`.
3. **Ngữ nghĩa thời gian chuyển động (`P6-M3`, chờ triển khai):** Tại `965f9c1`, khi `movingDurationSec` bằng `0` hoặc thiếu hỗ trợ (partial/unknown coverage), UI Summary/Details có nhánh thay thế bằng `durationSec` hoặc gán phần bù `durationSec - movingSec` là `Rest Time`. Hợp đồng P6-M3 sẽ tách rõ moving / confirmed stationary / unknown coverage mà không bịa đặt số đo cho bản ghi cũ.
4. **Hàm kiểm chứng hiện có tại `965f9c1`:** `test/workout_data_consistency_test.dart`, `test/stationary_calories_and_gps_gaps_regression_test.dart`, và `backend/supabase/functions/deterministic-finalize-worker/index_test.ts` (35 mã / 38 dòng đối chiếu Dart–Deno).
