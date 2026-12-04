# WP-06 · Lựa chọn phương pháp nội suy quỹ đạo

> **Hồ sơ benchmark lịch sử.** Trạng thái nghiệm thu hiện hành nằm trong [bảng khắc phục chính thức](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md#trạng-thái-nghiệm-thu-chính-thức-sau-khi-mở-lại). Quyết định giữ cấu hình ở vòng trước không đóng finding. Quyết định triển khai tiếp theo đã đưa S2 vào finalizer Cycling. [Kiểm chứng 06.02](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md#kiểm-chứng-triển-khai-0602)

**Quyết định cho 06.02 là giữ cấu hình theo từng môn.** Walking và Running giữ Fritsch–Carlson S2. Cycling giữ Kinematic Hermite hiện hành. Linear đủ đơn giản để làm đối chứng hai nút và có lợi thế ở nhiều khoảng che ngắn. Lợi thế đó đảo chiều ở gap dài và ở nhiều khúc cua. Benchmark không có khoảng thiếu fix quan sát được nào chấm được với tham chiếu phù hợp. Running chưa có một cặp GPS smartphone và tham chiếu vị trí độc lập có thể chạy. Vòng lựa chọn WP-06 đã kết thúc. Finding 06.02 vẫn mở về bằng chứng thay thế và provenance của Cycling.

## Phương pháp và kiểm chứng nguồn

| Phương pháp | Công thức và phạm vi | Kiểm chứng thực hiện |
| --- | --- | --- |
| Linear Interpolation | Nội suy affine cho từng tọa độ theo thời gian, `p(t) = p₀ + (t − t₀)/(t₁ − t₀) · (p₁ − p₀)`. Runtime `linearChord` dùng trực tiếp longitude đầu–cuối. Không có hệ số fit. McCool et al. dùng linear trong phần Methods và đánh giá một bài toán GPS travel diary với điều kiện lấy mẫu và đích đánh giá khác. [McCool et al., DOI 10.1007/s11116-022-10328-2](https://link.springer.com/article/10.1007/s11116-022-10328-2) | Fixture 4,5 s so từng điểm, hai nút, timestamp và độ cao với biểu thức affine chính xác. Kết quả McCool không được tái lập theo giao thức workout này. |
| Fritsch–Carlson | DOI `10.1137/0717021`, phương trình (1.4)–(1.8), §4 bước 1, 2A và Fig. 4d. Đạo hàm Bessel, một đạo hàm chung mỗi nút, xử lý dấu và đoạn phẳng, rescale cả hai đạo hàm trên biên S2 bán kính 3. Tách spline latitude/longitude và unwrap longitude là cách áp dụng vô hướng vào dữ liệu của Aetron. [Bài báo SIAM](https://epubs.siam.org/doi/10.1137/0717021) · [Mã spline](../../lib/features/workout/domain/services/trajectory_reconstruction/fritsch_carlson_spline.dart) | Dữ liệu Fig. 4d, 100 mẫu mỗi khoảng trên 10 khoảng. Triển khai đối chiếu độc lập và runtime khớp trong `1e−10`, kiểm cả plateau và không vượt các nút đơn điệu trong ví dụ. |
| Fritsch–Butland | DOI `10.1137/0905021`, Eq. (5) cho đạo hàm trong. Dùng quy tắc endpoint, đổi dấu và hai nút của tác giả trong DPCHIM dòng 168–253. Đánh giá cubic bằng DCHFEV dòng 119–133. Harness dùng cùng phép tách trục và unwrap với S2. [Bài báo](https://doi.org/10.1137/0905021) · [DPCHIM](https://netlib.org/slatec/pchip/dpchim.f) · [DCHFEV](https://netlib.org/slatec/pchip/dchfev.f) | DPCHQ3 khớp 9/9 đạo hàm với sai số tương đối cực đại `9,6974e−10`, trong tolerance tác giả `1e−7`. Kiểm giá trị cubic từ DFDTRU ở ba khoảng của DEVCHK, sai số tương đối cực đại sau áp dụng floor `1,2080e−15`. Kiểm cả secant khi chỉ có hai nút. [DPCHQ3](https://netlib.org/slatec/chk/dpchq3.f) · [DEVCHK](https://netlib.org/slatec/chk/devchk.f) · [DFDTRU](https://netlib.org/slatec/chk/dfdtru.f) |
| Kinematic Hermite hiện hành | `monotonePchip` của Aetron dùng cubic Hermite với đạo hàm hai đầu từ implied speed/heading, cap tốc độ theo môn, phép chiếu cục bộ và limiter theo trục. Đây là phương pháp hiện hành của Cycling dùng làm đối chứng. Quy tắc đạo hàm và lựa chọn đầu vào thuộc triển khai Aetron, do đó không ghi provenance là Fritsch–Carlson S2 hay Fritsch–Butland nguyên bản. [Mã engine](../../lib/features/workout/domain/services/trajectory_reconstruction/kinematic_trajectory_reconstruction_engine.dart#L285) | Chạy cùng entry point production, song song với kiểm tra endpoint, stay, gap và tọa độ. Aetron không có benchmark tác giả độc lập cho biến thể này. |

Bằng chứng Fig. 4d, DPCHQ3 và DEVCHK là fidelity kiểm được của implementation. Hai bài gốc spline không cung cấp thử nghiệm GPS smartphone theo môn hoặc tham chiếu workout tương thích. Benchmark stage bên dưới dùng dữ liệu độc lập với các ví dụ số trong bài báo và tách riêng phép đo WP-06. [Test tác giả](../../test/fritsch_carlson_paper_benchmark_test.dart) · [Giao thức stage đã ghi trước replay](WP06_METHOD_SELECTION_PROTOCOL.md)

## Kết quả từng nguồn

Sai số vị trí ngang tính bằng mét tại các thời điểm được nội suy và có truth chung. Mỗi ô tổng gồm **MAE / RMSE / P95**. Số epoch và gap dưới đây là số tham gia tính điểm, bao gồm lượt từ hai lịch che điểm tương quan. Mỗi tập có trọng số theo epoch trong tập. PedROAM có tham chiếu GNSS/INS của rig tại điểm trên lưng người đi bộ, với độ lệch phone–body không cố định. Phân tích giữ riêng nguồn đó. [TU Wien Walking, DOI 10.48436/y6gxm-6mg51](https://researchdata.tuwien.ac.at/records/y6gxm-6mg51) · [TU Wien Cycling, DOI 10.48436/0g1we-dm372](https://researchdata.tuwien.at/records/0g1we-dm372) · [PedROAM, Sensor setup](https://github.com/IPNL-POLYU/PedROAM-Dataset#sensor-setup)

| Tập che khối | Gap chấm / đủ điều kiện tạo mask | Epoch | Stream / nhóm route có điểm | Linear | Fritsch–Carlson | Fritsch–Butland | Kinematic Hermite |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TU Wien Walking | 2.139 / 2.538 | 11.189 | 10 / 5 | 2,061 / 2,337 / 4,074 | 1,992 / 2,245 / 3,794 | 1,989 / **2,241** / 3,796 | 2,023 / 2,276 / 3,813 |
| PedROAM Walking | 2.224 / 2.299 | 12.305 | 4 / 1 đợt thu | 12,516 / **15,860** / 34,684 | 12,561 / 15,929 / 34,983 | 12,545 / 15,909 / 34,883 | 12,522 / 15,880 / 34,904 |
| TU Wien Cycling | 920 / 4.176 | 4.640 | 7 / 3 | 3,722 / 4,502 / **8,396** | 3,590 / 4,454 / 8,620 | 3,589 / **4,432** / 8,493 | 3,596 / 4,437 / 8,528 |

### Độ dài khoảng bị che

RMSE theo thứ tự Linear, Fritsch–Carlson, Fritsch–Butland và Kinematic Hermite. Kết quả cùng phương pháp ở các khoảng 3 s và 15 s không được suy rộng từ phép che mỗi fix thứ năm của checkpoint.

| Tập | Gap (s) | Epoch ghép | Linear | Fritsch–Carlson | Fritsch–Butland | Kinematic Hermite |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| TU Wien Walking | 3 | 1.537 | **2,095** | 2,105 | 2,102 | 2,103 |
| TU Wien Walking | 5 | 2.376 | **2,112** | 2,130 | 2,122 | 2,136 |
| TU Wien Walking | 10 | 3.412 | 2,250 | 2,215 | **2,204** | 2,216 |
| TU Wien Walking | 15 | 3.864 | 2,618 | **2,389** | 2,392 | 2,470 |
| PedROAM Walking | 3 | 1.696 | 15,913 | 15,925 | 15,923 | **15,908** |
| PedROAM Walking | 5 | 2.628 | **15,915** | 15,938 | 15,933 | 15,919 |
| PedROAM Walking | 10 | 3.753 | **15,750** | 15,842 | 15,817 | 15,761 |
| PedROAM Walking | 15 | 4.228 | **15,902** | 16,002 | 15,969 | 15,949 |
| TU Wien Cycling | 3 | 666 | **4,496** | 4,536 | 4,527 | 4,541 |
| TU Wien Cycling | 5 | 1.003 | **4,488** | 4,539 | 4,525 | 4,535 |
| TU Wien Cycling | 10 | 1.408 | 4,458 | 4,497 | 4,464 | **4,451** |
| TU Wien Cycling | 15 | 1.563 | 4,552 | 4,322 | **4,301** | 4,313 |

### Khúc cua và gap quan sát được

| Tập | Góc | Gap được chấm | Epoch | Linear | Fritsch–Carlson | Fritsch–Butland | Kinematic Hermite |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| TU Wien Walking | 30–<60° | 140 | 898 | 2,748 | **2,290** | 2,371 | 2,529 |
| TU Wien Walking | ≥60° | 300 | 1.703 | 2,558 | **2,325** | 2,366 | 2,397 |
| TU Wien Walking | ≥60°, gap 15 s | 44 | 616 | 3,069 | **2,573** | 2,660 | 2,777 |
| PedROAM Walking | 30–<60° | 87 | 638 | **13,615** | 13,879 | 13,806 | 13,768 |
| PedROAM Walking | ≥60° | 80 | 490 | 8,136 | **8,082** | 8,091 | 8,096 |
| PedROAM Walking | ≥60°, gap 15 s | 16 | 224 | 8,069 | **7,910** | 7,934 | 7,964 |
| TU Wien Cycling | 30–<60° | 72 | 410 | 3,169 | **2,924** | 2,957 | 2,954 |
| TU Wien Cycling | ≥60° | 328 | 1.719 | 3,692 | 3,676 | 3,680 | **3,668** |
| TU Wien Cycling | ≥60°, gap 15 s | 38 | 532 | 3,871 | 3,836 | 3,841 | **3,823** |

Bảng cua chỉ gồm các gap có tham chiếu đầy đủ để tính hai hướng secant. Những gap chấm được vị trí nhưng thiếu điều kiện tính góc vẫn có ô riêng. Ở TU Wien Walking, S2 và Butland cùng có RMSE thấp nhất ở hai nhóm route mỗi phương pháp, Linear thấp nhất ở một nhóm. Ở Cycling, ba ride chấm được lần lượt do Kinematic Hermite, S2 và Butland dẫn ở các nhóm `dataset_04`, `dataset_05`, `dataset_06`. Ride `dataset_07` không có hỗ trợ phase để chấm. Các nhóm route đã từng được dùng trong nghiên cứu Aetron. Số mẫu lớn không tạo thêm route độc lập, nên không dùng để suy luận thứ hạng trên quần thể. Dữ liệu smartphone chấm được đến từ Android. Dart host không xác minh đường lấy mẫu iOS. [Biên nhận đầy đủ theo nhóm, chiều dài và góc](wp06_method_selection_receipt.json)

| Nguồn | Gap quan sát được >2 s | Hỗ trợ chấm |
| --- | ---: | --- |
| TU Wien Walking | 0 | 3.396 epoch điện thoại, các cạnh cách nhau 1 s trong bản chuẩn hóa. |
| PedROAM Walking | 0 trong kiểm tra coverage riêng trước ghép truth | Tạo lại lattice nguồn từ `Location.csv` bằng `location_epochs`, được 1.547 và 1.539 epoch ở hai máy. Không có khoảng >2 s. Có một khoảng đúng 2 s. Panel đánh giá vị trí vẫn chỉ dùng masking theo giao thức. |
| TU Wien Cycling | 20 | 4 khoảng trong (2,5] s và 16 khoảng trong (5,10] s. 9 khoảng mất nút sau admission, 11 khoảng còn nút. Cả 120 epoch bên trong các khoảng đều thiếu RTK tham chiếu trong CSV, kể cả khi kiểm tra vai trò chất lượng khác. 129 khoảng đúng 2 s thuộc lớp nominal theo độ dài nếu hai nút qua admission. |
| Running | Chưa có tập đủ điều kiện | FGO nghiên cứu chạy/jogging với ZED-F9P tham chiếu nhưng tác giả cung cấp dữ liệu theo yêu cầu. OxIOD cung cấp inertial và pose tham chiếu, thiếu GPS smartphone đồng bộ cần cho bài này. SHL có nhãn Running và smartphone GPS, thiếu nguồn tham chiếu vị trí độc lập. 4TU/Twente có GPS tập chạy, nhưng hồ sơ nguồn không ghi cặp GPS smartphone và truth vị trí đồng bộ. [FGO §3 và Data Availability, DOI 10.3390/s26020431](https://www.mdpi.com/1424-8220/26/2/431) · [OxIOD](https://deepio.cs.ox.ac.uk/) · [SHL, DOI 10.3390/s22103613](https://www.mdpi.com/1424-8220/22/10/3613) · [4TU, DOI 10.4121/efa64223-ba51-48fa-91be-53f0e48460b4](https://research.utwente.nl/en/datasets/multi-sensor-running-dataset-imu-heart-rate-and-gps-data-from-12-/) |

Các khoảng quan sát ở Cycling được xác định từ FLP sau chọn fix gần giây UTC nhất, nên bằng chứng không xác định được nguyên nhân mất fix. RobotCycle Oxford có thiết bị INS/RTK của balô xe đạp và không công bố stream GPS smartphone tương ứng trong sơ đồ cảm biến. Dữ liệu đó không lấp được thiếu hụt xác minh smartphone của Cycling. [Chuẩn hóa TU Wien Cycling](../../tooling/benchmark/prepare_tu_wien_bike_reference.py#L48) · [Chuẩn hóa PedROAM](../../tooling/benchmark/prepare_pedroam_reference.py#L19) · [Oxford RobotCycle, Sensor Suite](https://ori-mrg.github.io/robotcycle-dataset/overview/)

## Quyết định theo môn và hợp đồng hệ thống

- **Walking giữ S2.** Linear thắng RMSE tổng trên đợt đô thị PedROAM nhưng S2 có RMSE thấp hơn ở cua ≥60° trên cả hai nguồn, rõ nhất ở khoảng che 15 s của TU Wien. Butland có RMSE tổng thấp hơn S2 0,0045 m tại TU Wien và cao hơn S2 ở cua ≥60° của cả hai nguồn. Chưa có bằng chứng khoảng mất fix quan sát được để chọn thay S2.
- **Running giữ S2.** Các kiểm chứng công thức dùng được chung. Không có số đo stage theo môn để suy ra hiệu quả thực địa.
- **Cycling giữ Kinematic Hermite.** Butland có RMSE tổng thấp hơn 0,0044 m trong benchmark che khối, còn Kinematic Hermite có RMSE thấp hơn ở cua ≥60° và trong tập hợp cua đó tại 15 s. Linear thắng ở 3–5 s nhưng cao hơn Kinematic Hermite ở 10–15 s và ở hai lớp cua. Chỉ 3/4 ride có phase support. Các kết quả không đủ để chọn phương pháp thay thế. Khi mô tả Cycling, ghi đúng biến thể Aetron.
- **Biên tọa độ.** Ở fixture từ 179,9999° đến −179,9999°, S2 và Butland qua kinh tuyến ±180°. Linear và Kinematic Hermite hiện hành đưa midpoint về kinh tuyến 0°. Lỗi tọa độ tái hiện ở hai arm được theo dõi riêng tại mục [WP06-TECH-01](FINAL_DEFECT_REGISTER.md#wp06-tech-01--nội-suy-qua-kinh-tuyến-180).
- **Biên workflow.** Bốn arm giữ gate stay và giới hạn khoảng khôi phục. Fixture xác nhận đúng 2 s không chèn điểm, đúng 15 s có thể chèn, stay và khoảng >15 s không chèn. Mặc định W/R là S2, cycling là Kinematic Hermite, chỉ khi đủ điều kiện finalizer. Route tái dựng thuộc hình học hiển thị và audit. Quãng đường chính thức của ba môn khi có GPS đi qua bộ đếm phiên ghi `state.distanceMeters`; test tích hợp kiểm quãng đường, tốc độ và năng lượng. Phương pháp, quyền sở hữu số đo và đường chạy production giữ nguyên trong checkpoint nghiên cứu. [Dispatch và quyền sở hữu quãng đường](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart#L116) · [Test runtime và quyền sở hữu](../../test/gnss_research_runtime_selection_test.dart#L216)

## Tái chạy

Chuẩn bị ba thư mục CSV theo root nguồn ở trên. Chạy hai suite để xác minh riêng công thức và benchmark stage. File biên nhận chỉ lưu số đếm và số đo tổng hợp.

```sh
TU_WIEN_DATA=/path/to/tu_wien_scientific \
TU_WIEN_CYCLING_DATA=/path/to/bike_latest \
PEDROAM_DATA=/path/to/normalized_0423_pm \
WP06_RESULT=/tmp/wp06_method_selection_receipt.json \
flutter test --no-pub test/fritsch_carlson_paper_benchmark_test.dart \
  test/wp06_method_selection_test.dart
```

[Harness WP-06](../../test/wp06_method_selection_test.dart) · [Báo cáo tại checkpoint trước](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md#wp-06--trajectory-reconstruction--0602)

SHA-256 của ba manifest chuẩn hóa dùng để xác nhận phiên bản nguồn.

- TU Wien Walking `9a500bb72181f62dfc9ff4f61bd01594ac228f3b02bcff19dedd1eef5a91dfb3`
- TU Wien Cycling `8bb8b05713a840e9f56772ac5584d180e5e9e358a8b1f63463bd7f60e356a0a2`
- PedROAM 0423-PM `6ef09bfad2055fcec893d0a694d07c14bb6fe430261baed383fcc17f4c23c537`

Kiểm tra kỹ thuật trên checkpoint gồm 29 test tập trung đã pass với dữ liệu, trong đó có kiểm chứng nguồn, benchmark stage, gate và quyền sở hữu số đo. Flutter regression loại tag `external-data` đạt 1.017 pass, 6 skip, 0 fail. Analyzer sạch trên bản cuối. Lần chạy harness đầu tiên lỗi suy kiểu `fold` khi lập biên nhận. Đã sửa kiểu và hai lint, rồi chạy lại toàn bộ suite tập trung. Hai lần chạy stage hoàn chỉnh tạo cùng biên nhận theo từng byte. Các kiểm tra host giữ vai trò kiểm chứng kỹ thuật và không phải điều kiện thay thế bằng chứng thực địa.
