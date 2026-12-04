# GPS từ cảm biến đến kết quả lưu

Phạm vi là GPS của buổi tập ngoài trời. Bảng đi theo thứ tự xử lý trong bản app hiện tại. Cùng một buổi tập có thể có quãng đường hiển thị lúc ghi, quãng đường lưu trên máy và quãng đường backend chốt.

[Bản chọn phương pháp của 15 nhóm thuật toán và số đo chạy lại](APP_PAPER_REPRODUCTION_AUDIT_20261129.md#kết-luận-chọn-phiên-bản-ngày-30112026).

## Cấu hình đếm bước theo nguồn trong mã hiện tại

- **Đi bộ dùng Forest Oak mặc định trong mã app.** Bộ đếm chuyển từ mã Python của Straczkiewicz và cộng sự, dùng cùng tham số. Aetron xử lý gia tốc theo từng đoạn 10 giây, tính cả đoạn đang có dữ liệu trước khi tạm dừng hoặc kết thúc. Oxford WPD dùng làm mốc đối chiếu. [Adapter đi bộ](../../lib/core/services/sensor/research_walking_step_sensor_adapter.dart) · [Bộ đếm Forest Oak](../../lib/core/services/sensor/forest_oak_step_detector.dart)
- **Chạy bộ dùng bản chạy trực tiếp của Xu.** Áp dụng bộ lọc FIR, nhận diện theo tần số, ngưỡng đỉnh thích nghi và cửa sổ biến thiên từ mục 2–3. Đã bỏ ngưỡng phương sai độ lớn gia tốc do Aetron thêm. Phần xử lý theo thời gian vẫn là bản chuyển thể. Replay đạt **98,69%** so với **98,94%** công bố ở nhóm chạy đường bằng, và **86,24%** trên 25 lượt cầm máy tự do so với **98,35%** công bố. Bản trước khi bỏ ngưỡng đạt **96,87%** trên 25 lượt đó. [Bài Xu, mục 2–3 và Bảng 5](https://doi.org/10.3390/rs14122926) · [Mã Xu trong app](../../lib/core/services/sensor/xu_running_step_detector.dart) · [Replay Xu](../../test/xu_published_step_benchmark_test.dart)
- **Cổng chặn riêng đã rời luồng ghi và lưu.** Core Motion Activity và `StepMotionGate` dừng can thiệp vào số bước. Supabase bỏ quy tắc `stationary_gps` và `gps_displacement_unconfirmed` chuyên chặn ca đứng lắc. Worker vẫn chấm tuyến theo cơ chế kiểm tra GPS sẵn có và giữ số bước khi thiếu tuyến. App vẫn đọc lý do đứng yên của các buổi được chốt bằng worker cũ. [Mã cập nhật bước](../../lib/features/workout/presentation/screens/record/record_providers.dart) · [Mã worker](../../backend/supabase/functions/deterministic-finalize-worker/index.ts)

**Giới hạn đo được.** ShakeUnlock có **97/290** lượt đứng lắc sinh bước qua adapter Forest Oak, so với **289/290** của Oxford và **289/290** của Xu. Trong replay Hervanta qua Supabase cục bộ trước đó, **6/6** ca GPS tĩnh vẫn `unverified` theo kiểm tra tuyến. Cả sáu giữ số bước giả lập gửi vào. Có một bản ghi dài lưu **2 m và 449 kcal** do ca replay cấp thời gian vận động và cân nặng. Kết quả trên iPhone và kết quả chốt thật của cùng buổi Forest Oak cần đo trong đợt thử thiết bị chung. [Dữ liệu ShakeUnlock](https://usmile.at/downloads#shakeunlock) · [Replay Supabase](../../backend/tests/backend_http_e2e.py)

Replay bổ sung gọi trực tiếp hàm chốt của worker với **0 bước, 0 mét, 0 kcal và 0 giây vận động** từ client trên sáu bản ghi GPS tĩnh Hervanta. Năm bản giữ 0 m. Worker tính **2 m** trên bản GPS tĩnh đầy đủ của Samsung A52. Cả sáu có 0 bước, 0 kcal và `unverified`. Như vậy, điều kiện xác minh của worker vẫn cho phép lưu quãng đường từ GPS khi số bước bằng 0. [Dữ liệu Hervanta](https://doi.org/10.5281/zenodo.8340005) · [Hàm chốt](../../backend/supabase/functions/deterministic-finalize-worker/index.ts)

Trong lượt kiểm tra này, `flutter analyze` sạch, 42 test và replay nhắm mục tiêu chạy đạt, 28 test Deno đạt và HTTP Supabase cục bộ chạy hết. Suite Flutter đầy đủ ghi **837 đạt, 15 bỏ qua, 14 lỗi**. Test Xu yêu cầu gia tốc ở yên có nhiễu phải cho 0 bước vẫn báo lỗi. Kết quả này giữ nguyên để thể hiện giới hạn của phương pháp khi bỏ cổng chặn. [Test Xu ở trạng thái tĩnh](../../test/xu_running_step_detector_test.dart#L16)

## Tìm thuật toán thay thế cho ca đứng lắc

### Phương pháp được chọn cho Đi bộ

**Forest Oak của Straczkiewicz và cộng sự** có mã đầy đủ theo giấy phép BSD 3-Clause, dùng gia tốc điện thoại và chạy với tham số công bố. Bản gốc tính phổ wavelet, tìm các tần số bước duy trì theo thời gian rồi cộng số bước ước lượng mỗi giây. Nghiên cứu về đếm bước báo sai lệch trung bình **−0,4 bước** trong phép đo bằng mắt trên hai bộ dữ liệu. Chỉ số đó là sai lệch có dấu và khác với accuracy trong bảng dưới. [Bài nhận diện đi bộ](https://doi.org/10.1038/s41746-022-00745-z) · [Bài kiểm chứng số bước](https://doi.org/10.2196/47646) · [Mã Forest Oak](https://github.com/onnela-lab/forest/blob/45fb41038bd46c25d9e6a4442aa74fa03b501317/src/forest/oak/base.py) · [Giấy phép BSD](https://github.com/onnela-lab/forest/blob/45fb41038bd46c25d9e6a4442aa74fa03b501317/LICENSE.md)

| Chạy lại trên cùng bản ghi | Oxford trước khi thay | Forest Oak gốc, đoạn 10 giây | Forest Oak qua adapter Aetron |
|---|---:|---:|---:|
| ShakeUnlock · lượt đứng lắc có bước giả | 289/290 | 112/290 | 97/290 |
| ShakeUnlock · tổng số bước giả | 11.649 | 1.312 | 1.208 |
| Oxford · accuracy trung bình trên 12 bản ghi đi bộ | 93,12% | 92,91% | 92,91% |
| Cambridge · tổng sai số tuyệt đối chia tổng số bước chuẩn trên 117 bản ghi | 17,83% | 23,65% | 23,67% |

Forest Oak chạy bằng mã Python gốc tại commit `45fb41038bd46c25d9e6a4442aa74fa03b501317` và ssqueezepy 0.6.6. Bản Dart dùng cùng lưới tần số, hệ số wavelet, ngưỡng biên độ và điều kiện bước duy trì của tác giả. Tất cả 117 bản ghi Cambridge có nhãn đếm được chấm. Nghiên cứu năm 2023 có thu theo đợt 10 giây, với 20 giây nghỉ giữa đợt. Aetron lấy mẫu về 10 Hz và xử lý từng đoạn 10 giây liền nhau. Bộ tính Dart khớp Python trên **504/509** bản ghi, gồm **417/419** bản ghi trong bảng trên và **87/90** bản ghi PedEval, sai khác lớn nhất **1 bước**. Adapter dùng cùng bộ tính và tách đoạn khi dữ liệu thiếu trên 250 ms theo quy tắc xử lý mất mẫu có sẵn. Vì vậy, kết quả qua adapter khác kết quả bộ tính Dart ở 77 lượt ShakeUnlock. Cả 509 bản ghi trong replay adapter chạy bằng gia tốc. [Dữ liệu Cambridge](https://www.repository.cam.ac.uk/items/8c12b8d3-86fd-4817-9f76-8316c96f675d) · [Dữ liệu ShakeUnlock](https://usmile.at/downloads#shakeunlock) · [Replay mã gốc](../../tooling/benchmark/shake_oak_author_replay.py) · [Replay adapter](../../tooling/benchmark/forest_oak_runtime_replay_test.dart)

Forest Oak giảm tổng bước giả **89,6%** qua adapter so với Oxford và vẫn còn 97 lượt đứng lắc sinh bước. Sai số đếm trên Cambridge cao hơn **5,84 điểm phần trăm**. App cập nhật bước theo từng đoạn, nên có thể chờ tới 10 giây ở giữa buổi. Các bước ở đoạn cuối được tính trước khi đóng số liệu. Nguồn `forestOak` đi cùng các khoảng bước Aetron gửi lên Supabase và tổng bước theo nguồn có trong báo cáo buổi tập. Kết quả chuẩn GPS và phán quyết `Verified` tiếp tục đi qua worker hiện có. [Mã lưu số liệu](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart)

#### Chạy lại trên PedEval của bài Forest Oak

Bài báo dùng gia tốc SHIMMER3 ở thắt lưng và số bước có nhãn từ video. Replay lấy các cột 4–6 trong `Data.zip` của Clemson ở 15 Hz, đổi g sang m/s² và đếm nhãn `left`/`right`. Mỗi nhóm có 30 bản ghi. Hai cột đầu và ba cột sau lần lượt ghi **số bước trung bình mỗi bản ghi** theo bài và theo lần chạy lại. [Bài Forest Oak, phần Visually Assessed Validation](https://doi.org/10.2196/47646) · [Clemson PedEval và cấu trúc tệp](https://cecas.clemson.edu/~ahoover/pedometer/) · [Bài Mattfeld và cộng sự](https://doi.org/10.3390/s21134260)

| Nhóm PedEval | Nhãn trong bài | Forest Oak trong bài | Nhãn từ tệp công khai | Python gốc, cả bản ghi | Forest Oak qua adapter Aetron |
|---|---:|---:|---:|---:|---:|
| Đi đều | 1.025,0 | 1.027,5 | 1.047,8 | 1.048,7 | 1.044,2 |
| Đi tìm đồ, có dừng lại | 648,5 | 641,1 | 663,9 | 531,4 | 486,0 |
| Di chuyển ngắn trong phòng | 179,2 | 210,8 | 177,2 | 174,6 | 146,2 |

Tệp công khai cho **56.668 bước có nhãn** và các trung bình không trùng với bảng công bố. Đặc biệt, ngay cả Python gốc chạy cả bản ghi cũng đếm thấp hơn số công bố ở nhóm đi tìm đồ. Chưa có quy trình chuẩn bị đúng tập tác giả dùng để giải thích chênh lệch này. Trên cùng nhãn công khai, sai số có trọng số của Aetron với Forest Oak là **0,72%** khi đi đều, **28,08%** khi đi tìm đồ và **21,60%** khi di chuyển ngắn. Oxford gốc trên đúng dữ liệu lần lượt là **5,58%**, **9,84%** và **60,25%**. Gộp cả ba nhóm, Forest Oak đạt **12,29%** và Oxford **12,21%**. [Replay PedEval](../../tooling/benchmark/shake_oak_author_replay.py)

Bản iPhone profile với `AETRON_OAK_CAPTURE=true` ghi gia tốc, nguồn bộ đếm và tổng bước ở chế độ Đi bộ. Tệp `Documents/aetron-oak-*.csv` nằm trong sandbox ứng dụng và xuất khi dừng buổi. Bản build release không bật phần ghi dữ liệu này. Trong đợt thử chung, đo riêng đứng lắc, đi chậm có đếm tay, đi bình thường và lắc rồi bắt đầu đi. Đọc bước, km, kcal trong lúc ghi và kết quả chốt trên Supabase của cùng buổi. [Adapter iPhone dùng để ghi mẫu](../../lib/core/services/sensor/research_walking_step_sensor_adapter.dart)

```sh
SSQ_PARALLEL=0 uv run --python 3.11 --with numpy==1.26.4 --with scipy==1.13.1 \
  --with pandas==2.2.3 --with ssqueezepy==0.6.6 python \
  tooling/benchmark/shake_oak_author_replay.py /path/to/forest tooling/data/shakeunlock_2014 \
  --oxford-directory tooling/data/oxford_wpd_validation_20261118/validation \
  --cambridge-directory tooling/data/brajdic_harle_2013/ubicomp13 \
  --pedeval-directory tooling/step_benchmark/pedeval/Data --bout-seconds 10 \
  --dart-fixture /tmp/aetron-forest-oak-reference.jsonl

AETRON_OAK_FIXTURE=/tmp/aetron-forest-oak-reference.jsonl \
  AETRON_OAK_RESULT=/tmp/aetron-forest-oak-results.json \
  flutter test --no-pub tooling/benchmark/forest_oak_runtime_replay_test.dart
```

Thêm `--iphone-directory /path/to/captures` để chạy mã đối chiếu Python với gia tốc iPhone. Các số đo km, kcal và `Verified` của buổi tập dùng Forest Oak chưa có từ thiết bị thật.

**DePedo của Shao và cộng sự có phép thử sát nhất với ca đứng lắc.** Bộ đếm dùng gia tốc điện thoại và phân biệt bước chân trái, bước chân phải và chuyển động không phải bước. Phần IV.C thử lắc ngang, lắc dọc, lắc nhẹ và lắc mạnh trong ba phút. Hình 10 vẫn ghi bước giả ở cả bốn kiểu lắc dù tác giả báo số bước giả dưới một phần mười so với các bộ đếm đối chiếu. Chưa xác minh được mã huấn luyện, trọng số và dữ liệu gốc từ kho tác giả hoặc ấn phẩm. [Hồ sơ bài DePedo](https://doi.org/10.1109/ICC.2018.8422308) · [Toàn văn và Hình 10](https://iris.cnr.it/bitstream/20.500.14243/372966/1/prod_389846-doc_134418.pdf)

### Trạng thái tái lập DePedo

Mục III và Hình 6 công bố cửa sổ đầu vào 154 mẫu độ lớn gia tốc ở 200 Hz, 100 bộ lọc tích chập dài 20 mẫu, ba nhãn đầu ra và một dự đoán mỗi 50 ms. Tác giả dùng dữ liệu đồng bộ từ điện thoại và hai thiết bị gắn chân để lấy mẫu huấn luyện trái/phải. Chưa tìm thấy mô hình đã huấn luyện hoặc dữ liệu và cấu hình huấn luyện gốc để dựng lại mô hình đó. Dữ liệu Oxford và ShakeUnlock đang dùng làm bộ đối chứng, mỗi bản ghi chỉ cung cấp số bước hoặc tư thế và gia tốc điện thoại. Chúng thiếu dữ liệu gắn từng chân để tái lập bước lấy mẫu huấn luyện của tác giả. Ngoài ra, adapter đi bộ hiện yêu cầu mẫu cách nhau 10 ms, còn bài DePedo dùng mẫu 5 ms. Cần đo tốc độ mẫu thực tế trên iPhone trước khi so sánh. [Bài DePedo, mục III–IV](https://doi.org/10.1109/ICC.2018.8422308) · [Adapter Aetron](../../lib/core/services/sensor/research_walking_step_sensor_adapter.dart)

Đã chuyển Algorithm 2 sang Dart ở khu vực benchmark. Bộ lọc nhận dự đoán của CNN. Nó nhận một bước khi CNN báo bước trái hoặc phải sau chuỗi dài hơn sáu nhãn không bước, đúng điều kiện `C > MinNDC` trong bài. Ba test kiểm tra biên 6/7 chu kỳ, nhận cả hai chân và việc đặt lại chuỗi. Phép thử dùng chuỗi nhãn cố định. Muốn đo trên dữ liệu gia tốc cần mô hình sinh ra chuỗi nhãn đó. [Bộ lọc](../../test/helpers/benchmark/depedo_result_filter.dart) · [Test](../../test/depedo_result_filter_test.dart)

| Phép đo | DePedo do tác giả công bố | Mã Aetron chạy lại |
|---|---|---|
| Đi bộ | **97,5–99,5%** tỷ lệ bước đúng ở sáu người, mỗi người đi 200 bước, Bảng 3 | Oxford đạt **93,12%** accuracy trung bình theo 12 bản ghi Oxford |
| Đứng lắc | Khoảng **20–45 bước giả** mỗi lượt ba phút, đọc xấp xỉ từ bốn cột CNN ở Hình 10 | Oxford và Xu đều sinh bước ở **289/290** lượt ShakeUnlock. Tổng số bước giả tương ứng **11.649** và **7.216** |
| DePedo chạy toàn luồng trong Aetron | Bài báo đánh giá bộ đếm trên Android | Chưa chạy được CNN, nên chưa có số bước, km, kcal hoặc `Verified` từ DePedo |

Các hàng đầu dùng bộ dữ liệu và giao thức khác nhau. Cột Aetron xác nhận mốc hiện tại để dùng khi có thể chạy DePedo trên cùng bản ghi. Chưa đủ đầu vào để thay bộ đếm production hoặc dựng bản iPhone chứa DePedo. [Bảng 3 và Hình 10](https://openportal.isti.cnr.it/data/2018/389846/2018_389846.preprint.pdf?id=people______%3A%3A96233d820d3657389b29743e59cb52dc) · [Replay Oxford](../../test/oxford_reference_step_detector_test.dart) · [Replay đứng lắc](../../tooling/benchmark/shake_step_detectors_test.dart)

| Phương pháp đã chạy | Ca đứng lắc bị báo đi bộ hoặc có bước | Đối chứng có đi bộ |
|---|---:|---|
| Oxford và Xu trong Aetron, gia tốc | **259/259** với mỗi bộ, trên đúng các lượt có đủ dữ liệu con quay để chạy Kang. | Xem phép so với bài gốc ở mục trên. |
| Kang, Huang và Qi, con quay hồi chuyển, phương trình 1–5 | **251/259** lượt, gồm **1.533/3.131** cửa sổ báo đi bộ. | **0/485** cửa sổ đi bộ đường bằng trên HAPT và **0/1.304** cửa sổ đi có mốc sải trên ULISS. |
| Bản thử theo Saeb, rừng ngẫu nhiên chỉ học hoạt động thường | **89/89** lượt của chín người giữ riêng, **1.065/1.207** cửa sổ. | **576/576** cửa sổ đi bộ HAPT và **490/1.563** cửa sổ ULISS. |
| Bản thử theo Saeb, rừng ngẫu nhiên học thêm ca lắc | **0/89** lượt của cùng nhóm giữ riêng. | **576/576** cửa sổ đi bộ HAPT và **0/1.563** cửa sổ ULISS. |

Kang dùng **20 Hz, 64 mẫu, bước trượt 1,2 giây** và ngưỡng biên độ **10** của bài. Replay nội suy tuyến tính về 20 Hz và tính biên độ DFT theo rad/s. Một lượt đứng lắc trong 260 lượt có con quay thiếu một đoạn liên tục đủ dài. Hai replay cắt chuỗi tại khoảng mất dữ liệu dài từ một cửa sổ trở lên, để loại cửa sổ nội suy xuyên qua khoảng trống. Oxford và Xu được ghép theo mã của cùng lượt lắc. Phép thử Kang báo nhãn đi bộ của phần 4, chưa chấm phép đếm bước của phần 5. Dữ liệu thử độc lập với tám người trong bài. [Bài Kang, mục 4 và Bảng 3](https://doi.org/10.3390/s18010297) · [Replay Kang](../../tooling/benchmark/kang_gyro_replay.py) · [Dữ liệu HAPT](https://doi.org/10.24432/C54G7M) · [Dữ liệu ULISS](https://doi.org/10.57745/ZCBIIB)

Saeb và cộng sự dùng cửa sổ **4 giây**, 200 cây và 16 đặc trưng ứng viên mỗi nút. Dữ liệu quán tính gốc bị giới hạn công bố theo phần *Data Availability*. Bản thử dùng 234 đặc trưng mượn từ Bảng 1, bỏ phần tương quan và trung bình tổng chưa đủ mô tả để khớp mã gốc. Bản thử dùng entropy của scikit-learn thay tiêu chí Fisher của bài. HAPT tách người theo danh sách tác giả. ShakeUnlock tách 17 người học và chín người thử trên Samsung Galaxy S4 là mẫu điện thoại có con quay trong kho. Hai rừng dùng cùng số cửa sổ học. Sáu lượt cầm tay ULISS chỉ dùng để chấm, ngoài tập huấn luyện. Phép thử này đánh giá khả năng chuyển bộ dữ liệu, còn độ chính xác khoảng **84%** trong bài thuộc giao thức khác. [Bài Saeb, phần Data Availability và Hình 4](https://doi.org/10.1371/journal.pone.0144795) · [Replay rừng ngẫu nhiên](../../tooling/benchmark/saeb_shake_forest_replay.py) · [Dữ liệu ShakeUnlock](https://usmile.at/downloads#shakeunlock)

### Đối chiếu thêm với mã có thể tải

Chạy nguyên hàm R của Shimmer với hai bộ hệ số trong Bảng 1 của Maylor và bản Python theo phương pháp SDT của Ducharme. ShakeUnlock có **290 lượt đứng lắc**, số bước chuẩn bằng 0. Oxford có **12 bản ghi đi bộ**, tổng cộng **4.107 bước theo nhãn tác giả**. Accuracy Oxford là trung bình theo bản ghi của `1 − |số đếm − số bước chuẩn| / số bước chuẩn`. Cột Aetron chỉ chấm những lượt mà ứng viên tương ứng trả kết quả hợp lệ. [Bài Maylor, Bảng 1](https://doi.org/10.3390/s22249984) · [Mã Shimmer và giấy phép MIT](https://github.com/ShimmerEngineering/Verisense-Toolbox/tree/dc18f762410abb6f347a8612c1351b28aed3d180/Verisense_step_algorithm) · [Dữ liệu Oxford](https://github.com/Oxford-step-counter/Java-Step-Counter/tree/dfd079a2678c8d29adbba08de840367f4d4fcd41)

| Phiên bản | Lượt đứng lắc sinh bước | Tổng bước giả | Lượt thiếu kết quả | Oxford đi bộ | Oxford / Xu trong Aetron trên đúng các lượt lắc được chấm |
|---|---:|---:|---:|---:|---:|
| Verisense 1 | 103/231 | 586 | 59 | 77,33% | 231/231 và 231/231 |
| Verisense 2 | 257/283 | 2.757 | 7 | 94,53% | 283/283 và 283/283 |
| Ducharme SDT, ngưỡng cổ tay | 289/289 | 5.765 | 1 | 98,58% | 289/289 và 289/289 |
| Ducharme SDT, ngưỡng thắt lưng | 289/289 | 6.009 | 1 | 98,29% | 289/289 và 289/289 |

Replay sắp xếp và bỏ mốc thời gian trùng, đổi gia tốc sang g và nội suy về 15 Hz như đầu vào hàm Shimmer. Replay tách đoạn khi thiếu ít nhất một giây dữ liệu và chấm các đoạn liên tục dài từ một giây. Trong 59 và 7 lượt thiếu kết quả tương ứng, có một lượt chung thiếu đoạn đủ dài. Các lượt còn lại gặp lỗi ở mã R của Shimmer, chủ yếu về kích thước mảng. Các lượt thiếu kết quả được giữ trong báo cáo vì việc loại chúng có thể làm tỷ lệ bước giả trông thấp hơn khi triển khai. Bài Maylor đo thiết bị đeo cổ tay trong đời sống và bài tập có kiểm soát. Hai cột trên là replay độc lập trên điện thoại ShakeUnlock và Oxford.

Replay SDT dùng 60 Hz theo tần số GENEActiv trong bài, cùng cách tách khoảng trống và đổi đơn vị. Dùng bộ lọc Butterworth hai chiều với tham số bậc 4 và dải 0,25–2,5 Hz theo bản cài đặt `walking` 0.8.2, triển khai bằng SciPy. Đếm cực đại cục bộ trên ngưỡng cổ tay 0,0359 g hoặc thắt lưng 0,0267 g như bài báo. Đây là phép đo dựa trên tham số công bố, chưa đối chiếu từng mẫu với notebook gốc của Ducharme hoặc tái lập trên đúng bộ thiết bị tác giả. Bộ lọc hai chiều đọc cả bản ghi nên phép thử cũng chưa xác nhận độ trễ khi ghi trực tiếp. [Bài Ducharme](https://doi.org/10.1123/jmpb.2021-0011) · [Gói walking 0.8.2](https://cran.r-project.org/package=walking) · [Mã bộ lọc SDT](https://github.com/cran/walking/blob/0.8.2/R/sdt.R)

- **Phạm Văn Thanh và cộng sự** công bố **96,47%** trên hoạt động có bước thật xen lẫn cử động gây nhiễu và **97,04%** trên 12 bản ghi Oxford. Công thức accuracy của bài dùng số bước thật làm mẫu số. Kho tác giả cung cấp tệp MATLAB `.p`, đầu vào mẫu và hình kết quả. Chưa xác minh được mã nguồn, giao diện gọi cho bản ghi mới hoặc giấy phép dùng trong app, nên chưa có replay ShakeUnlock. [Bài báo, mục 4 và Bảng 7](https://doi.org/10.3390/s18103186) · [Kho của tác giả](https://github.com/Pham-Van-Thanh/Step-counting/tree/d10fd97d32550bd423f60b789ceac6dbb5a3aa71)
- **Oxford OxWearables stepcount** công bố bộ đếm của thiết bị đeo cổ tay và phát hành mô hình. Giấy phép trong bản kiểm tra giới hạn ở mục đích học thuật và nghiên cứu nội bộ phi thương mại. [Bài báo](https://doi.org/10.1249/MSS.0000000000003478) · [Giấy phép tại commit kiểm tra](https://github.com/OxWearables/stepcount/blob/63bd959c73f29be8d4f177381cd7aff96c47ecd6/LICENSE.md)
- **Tomlein và cộng sự** thử lắc iPhone tại chỗ chậm và nhanh với mạng nơ-ron FANN. Bảng 2 báo đầu ra mạng theo hoạt động. Chưa xác minh được trọng số gốc và bản ghi đầu vào để chạy lại. **SLAC** có thử chuyển động lắc nhưng công thức phân biệt chuyển động giới thiệu các ngưỡng mà phần mô tả chưa cho đủ giá trị để tái lập. [Tomlein, Bảng 2](https://www2.fiit.stuba.sk/~bielik/publ/abstracts/2012/tomlein-et-al-healthinf2012.pdf) · [SLAC, Hình 4 và phương trình 6–7](https://u2clabuconn.github.io/publications/2018/Journal/he-tmc-2018.pdf)

- **Context-assisted PDR** dùng Dynamic Time Warping để so hình dạng các bước và dùng đặc trưng tần số. Bài so đếm bước khi đi 100 bước trong lúc lắc máy. Giao thức đó chưa có nhóm đứng lắc có 0 bước thật. [Bài báo, Hình 11 và Bảng 4–5](https://doi.org/10.1080/10095020.2024.2338225)

Trong các phép thử trước Forest Oak, Kang và bản thử Saeb loại nhầm ca đi bộ cầm tay. Verisense, SDT và kết quả công bố của DePedo vẫn sinh bước khi đứng lắc. Kết quả Forest Oak đi qua mã phát hành ở đầu phần này.

### Chạy lại benchmark lắc máy

Tải thêm metadata và archive con quay của ShakeUnlock từ trang tác giả. Lưu metadata với tên `gyroscope_metadata.csv`, giải nén archive vào thư mục `gyroscope` cạnh `acceleration`. SHA-256 của archive đã chạy là `39698e31c99bcc06a8f61940d19f2dd2cc80559a3d30808751b4f0c7b0ed302d`.

```sh
AETRON_SHAKE_DATA=tooling/data/shakeunlock_2014 \
  AETRON_SHAKE_TRIAL_OUTPUT=/tmp/aetron-shake-trials.json \
  flutter test --no-pub tooling/benchmark/shake_step_detectors_test.dart

uv run --python 3.11 --with numpy==1.26.4 python tooling/benchmark/kang_gyro_replay.py \
  tooling/data/shakeunlock_2014 tooling/data/hapt/uci_341.zip \
  tooling/data/uliss_zcbiib/Geoloc_ds022023 --aetron-trials /tmp/aetron-shake-trials.json

uv run --python 3.11 --with numpy==1.26.4 --with scipy==1.11.4 --with scikit-learn==1.5.2 \
  python tooling/benchmark/saeb_shake_forest_replay.py \
  tooling/data/shakeunlock_2014 tooling/data/hapt/uci_341.zip \
  tooling/data/uliss_zcbiib/Geoloc_ds022023
```

Chạy Verisense bằng R 4.5.2, với tệp `verisense_count_steps.R` từ commit Shimmer đã dẫn ở trên.

```sh
Rscript tooling/benchmark/verisense_author_replay.R \
  /path/to/Verisense-Toolbox/Verisense_step_algorithm/verisense_count_steps.R \
  tooling/data/shakeunlock_2014 \
  tooling/data/oxford_wpd_validation_20261118/validation

uv run --python 3.11 --with numpy==1.26.4 --with scipy==1.11.4 \
  python tooling/benchmark/ducharme_sdt_replay.py \
  tooling/data/shakeunlock_2014 \
  tooling/data/oxford_wpd_validation_20261118/validation
```

| Bước trong Aetron | Nguồn và phần app đang áp dụng | Cách kiểm chứng |
|---|---|---|
| Lấy và lưu điểm gốc | Vị trí, thời gian, vận tốc, độ chính xác và hướng đến từ API hệ điều hành qua Geolocator. Android bản thường dùng đường lấy vị trí hợp nhất. iOS dùng Core Location. Đây là lớp lấy dữ liệu. [Android Location](https://developer.android.com/reference/android/location/Location) · [Apple Core Location](https://developer.apple.com/documentation/corelocation) · [Code](../../lib/core/services/location_tracking_service.dart) | Dữ liệu công khai cung cấp vị trí đã ghi. Muốn đo cách các sự kiện đi qua bản app trên một máy cụ thể cần chạy app trên máy đó. |
| Kiểm tra điểm và tiền xử lý P01 | Kiểm tra thời gian, độ chính xác, khoảng mất sóng và giới hạn vận động. Tổng quan Li và Zheng mô tả các họ phương pháp; giới hạn theo môn và điều kiện bỏ điểm do app chọn. Xử lý theo lô dùng thêm median và phát hiện điểm dừng khi đủ dữ liệu. [Li](https://doi.org/10.3390/electronics14234694) · [Zheng](https://doi.org/10.1145/2743025) · [Code](../../lib/features/workout/domain/services/trajectory_preprocessing/streaming_trajectory_preprocessor.dart) | So các cách xử lý trên cùng GPS gốc và cùng mốc RTK. Giữ riêng số điểm bị bỏ và đoạn mất tín hiệu. |
| Làm mượt P02 | AEKF bốn trạng thái dùng phương trình dự báo/cập nhật Kalman và kiểm tra độ lớn sai lệch NIS. Việc tăng nhiễu khi rẽ, chặn điểm bất thường và giữ vị trí đứng yên có quy tắc riêng của Aetron. Sukhenko là bài tổng quan kỹ thuật GNSS. [Kalman](https://doi.org/10.1115/1.3662552) · [Sukhenko](https://doi.org/10.3390/app152212304) · [Code](../../lib/features/workout/domain/services/gps_smoothing_service.dart) | Chạy GPS thô, Fixed Alpha lịch sử của app và P01+P02 trên cùng các mốc. Chấm sai số vị trí tách khỏi sai số quãng đường. |
| Cộng quãng đường lúc ghi | Cộng độ dài các đoạn GPS được chấp nhận. App có thể chuyển nguồn sang bước chân khi chạy chế độ hỗn hợp. Tuyến làm mượt trên bản đồ có bộ đệm riêng. [Code](../../lib/features/workout/presentation/screens/record/record_providers.dart) | So tổng cộng trong cùng cửa sổ thời gian với tổng chiều dài RTK. Báo riêng bài thử có bước chân. |
| Chốt buổi tập trên máy | Với outdoor GPS thuần, finalizer ưu tiên quãng đường của các đoạn tuyến đã lọc, rồi mới đến các nguồn dự phòng. Chính sách chọn nguồn thuộc Aetron. [Code](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart) | Gọi chính finalizer với đầu ra replay và đo số km nó lưu. |
| Vẽ đoạn thiếu vị trí P03 | Fritsch–Carlson S2, dùng một đạo hàm chung tại mỗi nút. Điểm thêm chỉ dùng để vẽ và được lưu riêng khỏi số km. [Fritsch–Carlson](https://doi.org/10.1137/0717021) · [Code](../../lib/features/workout/domain/services/trajectory_reconstruction/kinematic_trajectory_reconstruction_engine.dart) | Ẩn một số điểm có RTK, rồi chấm từng điểm vẽ thêm. Phép thử 3.255 mốc đi bộ và đạp xe đã có trong [báo cáo](PUBLISHED_METHOD_BENCHMARK_20261128.md#vẽ-đoạn-mất-gps). |
| Chốt dữ liệu đồng bộ | Worker kiểm tra lại điểm gốc và có thể giữ số km AEKF từ client khi tuyến và số đo thỏa điều kiện đối chiếu. Worker có chính sách xử lý riêng, không chạy lại AEKF. P03 vẫn nằm trong phần lưu kết quả client. [Code](../../backend/supabase/functions/deterministic-finalize-worker/index.ts) | Gọi hàm chốt thật của worker trên cùng các đầu vào. Ghi số km cuối, nguồn được chọn và lý do. |
| Ghép vào đường trên bản đồ | Worker chưa bật ghép đường. Bản thử Newson–Krumm đã chạy trên dữ liệu Seattle công khai; kết quả chưa tái lập số của tác giả. [Bài và dữ liệu Seattle](https://www.microsoft.com/en-us/research/publication/hidden-markov-map-matching-noise-sparseness/) · [Kết quả](PUBLISHED_METHOD_BENCHMARK_20261128.md#ghép-đường-newsonkrumm-trên-seattle) | Khớp chuỗi cạnh đường với tuyến chuẩn của tác giả. Cần dữ liệu đồ thị và tuyến tham chiếu để đánh giá việc mở tính năng. |

IGG-III, IAE và bộ nối GNSS/PDR là các bản thử riêng. Giao thức đủ đầu vào của các nghiên cứu gốc được ưu tiên trước khi xét thay bộ GPS mặc định. [Bảng nguồn gốc](../plans/ALGORITHM_PROVENANCE_TABLE.md)

Khi tải buổi tập đã được backend chốt, Aetron dùng Google Encoded Polyline cho bản sao tuyến hiển thị trong bộ nhớ đệm Isar. Lúc đọc, app giải mã về các đoạn tọa độ như trước. Phiên chưa đồng bộ giữ toàn bộ tọa độ JSON để gửi lại khi cần. [Đo sai số và kích thước bản sao](PUBLISHED_METHOD_BENCHMARK_20261128.md#met-và-nén-tuyến)

## Replay đến số km cuối cùng

Bước đo mới nhận dữ liệu ghi sẵn, chạy lại các hàm nhận điểm/lọc của app, gọi `WorkoutSessionFinalizer`, tạo dữ liệu gửi với chính hợp đồng của app và chạy `computeCanonicalMetrics` của worker. Replay giữ đoạn RTK liên tục dài nhất của nhóm chất lượng đã chọn có vị trí điện thoại ở hai đầu và kéo dài ít nhất 60 giây. Phần sai số quãng đường tính trên toàn đoạn RTK đó. Phần sai số vị trí dùng các mốc chung của ba phương pháp. Báo cáo dùng phần trăm sai số tuyệt đối tính riêng từng đoạn rồi lấy trung bình. Độ chính xác hướng được sử dụng khi dữ liệu có trường này và đáp ứng quy tắc của app.

Đây là phép thử outdoor GPS thuần. Replay ước lượng số giây di chuyển từ tốc độ điện thoại và điều kiện chuyển động của app. Phép thử chưa tái diễn bộ hẹn giờ, thao tác dừng/tập lại, chế độ kết hợp bước chân, nguồn vị trí native hay việc tải dữ liệu qua Supabase. Bảng dưới trả lời cụ thể kết quả thay đổi bao nhiêu sau mỗi lần tính lại quãng đường.

| Sai số quãng đường so với RTK | Đi bộ, RTK pha · 10 đoạn | Đạp xe, RTK pha · 4 đoạn | Đạp xe, RTK pha và mã · 10 đoạn |
|---|---:|---:|---:|
| Tổng đoạn nối GPS thô | 6,05% | 27,86% | 21,09% |
| Tuyến do Fixed Alpha cũ phát ra | 94,28% | 42,33% | 25,60% |
| App cộng lúc ghi | 1,14% | 5,16% | 14,43% |
| Finalizer lưu trên máy | 4,94% | 17,17% | 13,33% |
| Worker chốt | 5,05% | 35,24% | 39,84% |

| RMSE vị trí trên các mốc chung | GPS thô | Fixed Alpha | P01+P02 AEKF |
|---|---:|---:|---:|
| Đi bộ, 1.535 mốc | 2,06 m | 9,41 m | 2,61 m |
| Đạp xe, RTK pha, 793 mốc | 3,70 m | 4,77 m | 5,13 m |
| Đạp xe, RTK pha và mã, 2.113 mốc | 5,15 m | 7,30 m | 7,47 m |

Fixed Alpha chạy cả quy tắc đóng băng và thêm đỉnh của chế độ cũ trong app. Tuyến có chiều dài bằng 0 ở 9/10 đoạn đi bộ, vì vậy hàng 94,28% đặc tả đầu ra của chế độ đó. Worker giữ số client ở 1/10 đoạn đi bộ và 0/10 đoạn đạp xe trong phép thử pha và mã. Các đoạn còn lại dùng kết quả kiểm tra điểm gốc của worker với lý do `raw_audit_not_clean`. Trong nhóm đạp xe pha và mã, các lý do của đoạn bị loại hoặc bị đánh dấu gồm đứng yên/đoạn quá ngắn (48), tốc độ quá thấp (28) và tốc độ cao đáng ngờ (16). Replay này không sinh điểm P03 trong các cửa sổ đã chấm. Phép thử ẩn điểm ở mục P03 trong bảng đầu vẫn là nguồn đánh giá nội suy.

Dữ liệu đi bộ đã từng dùng để phân tích P01/P02. Dữ liệu đạp xe lấy từ bản công khai khác của TU Wien, gồm bốn lượt ghi, ba kiểu điện thoại và 10 cặp thiết bị–lượt ghi. Các bản ghi `Fix,FLP` giữ độ chính xác và hướng do Android xuất. Chuẩn hóa về giây UTC gần nhất (lệch tối đa 0,5 s) để ghép RTK. Thời gian Leica tại Vienna được quy về UTC bằng múi giờ địa phương ngày ghi. Tọa độ RTK lấy từ cột Cartesian và chuyển theo EPSG 9602, giữ nguyên quy chiếu của dữ liệu xuất. Replay chưa hiệu chỉnh vị trí tương đối của từng máy trên giá đỡ. [TU Wien đi bộ](https://doi.org/10.48436/y6gxm-6mg51) · [TU Wien đạp xe](https://doi.org/10.48436/0g1we-dm372) · [Định dạng GNSS Logger](https://github.com/google/gps-measurement-tools/blob/master/LOGGING_FORMAT.md) · [EPSG 9602](https://epsg.io/9602-method)

Ở nhóm đạp xe chỉ dùng RTK pha, 6/10 cặp không có đoạn liên tục đủ 60 giây. Bốn đoạn hợp lệ chỉ dài khoảng 44–45 m, nên phép thử này có ít di chuyển. Chạy thêm RTK pha và mã để xem các đoạn dài hơn, đến khoảng 624 m. RTK mã có độ chính xác tham chiếu thấp hơn và được báo riêng. Các thuật toán giữ nguyên tham số trong ba lần đo. Kết quả cho thấy cần đo quãng đường worker chốt riêng với tuyến GPS đã lọc.

### PedROAM · Bản ghi điện thoại trong khu nhiều nhà cao tầng

Lượt `0423-PM-2026` tại Hong Kong dùng vị trí hệ điều hành từ hai Pixel 10 Pro (P02, P04). Chọn fix gần mỗi giây UTC nhất, giữ sai số vị trí, độ chính xác hướng và mốc thời gian nguồn. Đối chứng là tâm bảng mốc gắn trên lưng từng người, được suy ra từ hệ GNSS/INS và camera. Mỗi người có hai đoạn đối chứng liên tục hợp lệ. Bốn đoạn đến từ cùng một lượt ghi, dài khoảng 666–979 m. Có 3.067 giây đối chứng và 3.066 mốc vị trí chung. Lần đo chạy lại các thành phần Aetron trên máy phát triển, bằng log hệ điều hành thu sẵn. [Kho dữ liệu PedROAM của nhóm PolyU](https://github.com/IPNL-POLYU/PedROAM-Dataset#session-0423-pm-2026)

| Giai đoạn tính quãng đường | Sai số tuyệt đối trung bình theo đoạn |
|---|---:|
| Nối GPS thô | 8,28% |
| Tuyến hiển thị của Fixed Alpha cũ | 59,18% |
| App cộng lúc ghi | 7,63% |
| Finalizer lưu trên máy | 6,42% |
| Worker chốt | 3,96% |

RMSE vị trí trên cùng 3.066 mốc là **16,09 m GPS thô**, **56,21 m Fixed Alpha** và **16,45 m P01+P02 AEKF**. Worker tự tính lại từ điểm gốc ở cả bốn đoạn, giảm sai số quãng đường so với số lưu máy ở ba đoạn. Đoạn P04 thứ hai tăng từ 8,46% lên 10,10%. Kết quả của một lượt đi bộ chưa đủ để đổi chính sách chốt, nhất là khi worker làm tăng sai số trong lượt đạp xe TU Wien. [So sánh IGG-III và IAE trên cùng mốc](PUBLISHED_METHOD_BENCHMARK_20261128.md#đối-chiếu-thêm-trên-điện-thoại-pedroam)

### Vì sao worker làm thiếu quãng đường đạp xe

Chạy lại bốn bộ đầu vào bên dưới bằng mã chốt hiện tại. Trên nhóm 10 cặp thiết bị–lượt đạp xe có RTK pha và mã, worker dùng số tính lại trong cả 10 trường hợp vì `raw_audit_not_clean`. Quãng đường worker thấp hơn RTK ở cả 10. Số lưu máy gần RTK hơn ở 8/10 cặp đạp xe. Trên PedROAM đi bộ, số worker gần RTK hơn ở 3/4 đoạn. [Điều kiện nhận số lưu máy](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L897)

Worker kiểm tra từng nhóm khoảng 100 m hoặc 30 giây, rồi cộng quãng đường của các nhóm hợp lệ. Với đạp xe, chỉ một cặp điểm GPS có tốc độ trên **20 km/h** cũng đủ để gắn cờ cả nhóm. Trong 16 nhóm bị gắn cờ chạy quá nhanh, **cả 16** có tốc độ GPS trung bình dưới 20 km/h. Đối chiếu cùng mốc 1 Hz, 10 nhóm có tốc độ đỉnh tính từ RTK trên 20 km/h. Tổng 16 nhóm tương ứng **1.400,6 m** theo RTK khi cộng các bản ghi thiết bị. Các máy ghi lại một số lượt đạp xe chung. [Mã chia nhóm và ngưỡng đạp xe](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L1393)

| Can thiệp chỉ trong bản sao worker chạy offline | TU Wien đi bộ, 10 đoạn | TU Wien đạp xe, RTK pha, 4 đoạn | TU Wien đạp xe, RTK pha và mã, 10 cặp | PedROAM đi bộ, 4 đoạn |
|---|---:|---:|---:|---:|
| Worker hiện tại | 5,05% | 35,24% | 39,84% | 3,96% |
| Luôn lấy số đã lưu trên máy | 4,94% | 17,17% | 13,33% | 6,42% |
| Bỏ riêng ngưỡng đỉnh 20 km/h của cả nhóm đạp xe | 5,05% | 15,11% | 20,30% | 3,96% |
| Nới riêng điều kiện audit sạch để xét số từ máy | 5,05% | 41,07% | 40,04% | 3,96% |

Mỗi ô là trung bình sai số tuyệt đối theo đoạn. Phép bỏ ngưỡng đỉnh chỉ đặt `maxSpeedKmh` của nhóm đạp xe thành vô hạn trong bản sao. Ngưỡng tốc độ trung bình và kiểm tra từng cặp điểm giữ nguyên. Nới audit sạch chỉ bỏ điều kiện mọi nhóm đều hợp lệ và số cặp điểm bị loại bằng 0. Các điều kiện so quãng đường và khớp hình dạng vẫn áp dụng. Khi nới audit, 8/10 số lưu máy ở nhóm đạp xe đầy đủ còn vướng điều kiện `distance_not_corroborated`, 1/10 vướng điều kiện hình dạng, 1/10 được giữ. Chạy 20 test của worker hiện tại đều đạt.

Hai trường hợp cho thấy vì sao cần kiểm tra từng điểm. Cùng lượt `dataset_07` dài khoảng **624 m** theo RTK, Pixel 7 Pro ghi **588 m** trên máy và worker chốt **275 m**. Bỏ ngưỡng đỉnh, bản thử chốt **588 m**. Với Pixel 7 Pro ở `dataset_05`, khoảng đối chứng chỉ dài **97,7 m**. Bỏ ngưỡng làm worker tăng từ **51 m lên 200 m**. Một nhóm 10 giây của lượt này dài **47,1 m** theo GPS và **0,7 m** theo RTK. Cặp điểm GPS nhanh nhất của nhóm cho **72,8 km/h**.

Kết quả xác định điểm cần sửa ở cách worker xử lý một cặp điểm tốc độ cao trong đoạn đạp xe. Ứng viên cần đánh giá tiếp là cách phát hiện điểm GPS nhảy ở cấp từng cặp, giữ phần chuyển động có dữ liệu ủng hộ, rồi chấm lại số km sau chốt. Các phép can thiệp trên dùng cùng các lượt đã phân tích và phục vụ chẩn đoán. Chưa dùng chúng để chọn ngưỡng hay chính sách mới cho production.

### Bản sửa worker cho GPS đạp xe

Bản sửa trong repo kiểm tra hai cạnh quanh mỗi điểm GPS đạp xe. Nếu cả hai cạnh vượt **20 m/s (72 km/h)** nhưng cạnh trực tiếp giữa hai điểm bên cạnh nằm trong giới hạn, worker loại điểm giữa khỏi phép tính. Khoảng nối phải nằm trong cửa sổ GPS 5 giây hiện có và không được vượt mốc khôi phục GPS. Worker ghi số điểm bị loại vào `cycling_spike_point_count`. Tốc độ đỉnh của khối đạp xe dùng cùng giới hạn 20 m/s để giữ cờ cho những điểm nhảy chưa được xử lý. Ngưỡng tốc độ trung bình theo khối và điều kiện đối chứng số từ máy giữ nguyên. [Phát hiện điểm nhảy bằng hai cạnh](https://doi.org/10.1111/1365-2656.13610) · [Bergman và Oksanen, ngưỡng 20 m/s ở mục 2.1](https://doi.org/10.1111/tgis.12192)

| Replay cùng dữ liệu đầu vào | Worker trước sửa | Worker mới |
|---|---:|---:|
| TU Wien đi bộ, 10 đoạn | 5,05% | 5,05% |
| TU Wien đạp xe, 4 đoạn RTK pha | 35,24% | 15,11% |
| TU Wien đạp xe, 10 cặp thiết bị–lượt có RTK pha và mã | 39,84% | 14,60% |
| PedROAM đi bộ, 4 đoạn | 3,96% | 3,96% |

Trên lượt Pixel 7 Pro dài **624 m** theo RTK, worker mới chốt **587,9 m** so với **275 m** trước đó. Worker vẫn chốt **51 m** trên lượt chỉ dài **97,7 m** có nhiễu nhiều điểm liên tiếp. Kiểm tra hai cạnh chủ yếu xử lý điểm nhảy đơn lẻ, nên sai số ở lượt thứ hai vẫn lớn.

Đối chiếu ngoài TU Wien chạy **12 bản ghi SnapperGPS, 26.171 mốc khớp RTK**. Sai số quãng đường trung bình là **99,72%** cho worker trước sửa, **98,98%** khi chạy riêng bước loại cạnh 20 m/s của Bergman và Oksanen trong cùng worker, và **99,56%** cho bản sửa. Nguồn này là đầu thu chuyên dụng. Bán kính tin cậy 50% được dùng làm xấp xỉ độ chính xác. Worker nhận tọa độ mà không có số quãng đường máy báo, tốc độ hay hướng. Kết quả ghi nhận giới hạn trên dữ liệu nhiễu và chưa xác nhận bản sửa trên một bộ điện thoại đạp xe độc lập. Tái lập toàn bộ nghiên cứu Helsinki cần đúng dữ liệu và quy trình của tác giả. [Dữ liệu SnapperGPS](https://doi.org/10.5287/ora-xq5b8xva7) · [Mã replay worker](../../tooling/benchmark/snapper_cloud_distance_replay.ts)

Ba test mới kiểm tra đỉnh tốc độ ngắn, điểm nhảy đơn lẻ, khoảng mất GPS và mốc khôi phục. Suite Deno chạy **42 test đạt**. Kịch bản HTTP trên Supabase cục bộ cũng qua luồng tải GPS, chốt và lưu chỉ số. Bản sửa đang ở repo và được kiểm tra trên môi trường cục bộ.

### Lịch sử thử nghiệm chặn đứng yên

Các mục từ đây đến **Từ phương pháp công bố đến mã mặc định** ghi mã và số liệu của bản cổng trước khi gỡ. Cấu hình hiện hành và phép đo mới ở đầu báo cáo.

Hai mốc GPS có tốc độ thiết bị từ 0 đến 0,3 m/s và độ chính xác từ trên 0 đến 15 m giúp nhận diện điểm trôi trong vùng sai số. Luồng ghi và worker kiểm tra điều kiện này trước khi cộng quãng đường. Lúc lưu, một buổi đã ghi 0 m với toàn bộ mốc đứng yên quanh điểm đầu giữ kết quả 0 m. Cổng đếm bước bỏ bộ đệm khi GPS mất tín hiệu sau khi xác nhận đứng yên. Bước đệm chỉ được cộng khi GPS xác nhận có chuyển động. Các giới hạn GPS là quy tắc của Aetron.

Khi GPS thiếu bằng chứng chuyển động, trạng thái Core Motion trên iPhone bổ sung điều kiện xác nhận đi bộ hoặc chạy bộ trước khi nhận bước. Aetron gọi `CMMotionActivityManager.startActivityUpdates` và chỉ gửi tín hiệu xác nhận dáng đi khi `walking` hoặc `running` được bật, `stationary` tắt và `confidence` đạt `medium` hoặc `high`. Đây là điều kiện do Aetron đặt. Nếu thiết bị không cấp dữ liệu Core Motion, app vẫn dùng các tín hiệu GPS và cổng xác nhận bước có sẵn. [API nhận cập nhật của Apple](https://developer.apple.com/documentation/coremotion/cmmotionactivitymanager.md) · [Mã Swift của Aetron](../../ios/Runner/AetronStepSensorPlugin.swift#L163)

Tài liệu Apple liệt kê các trạng thái trong mục **Getting the Type of Motion** và mức tin cậy trong **Getting Metadata for the Motion**. Mục **Overview** giải thích rằng các trạng thái có thể cùng bật hoặc cùng tắt. Tài liệu mô tả đầu ra API. Bảng trạng thái không có nhãn lắc máy, và tài liệu không có benchmark riêng cho ca đứng lắc. [Trạng thái Core Motion của Apple](https://developer.apple.com/documentation/coremotion/cmmotionactivity.md) · [Ba mức độ tin cậy của Apple](https://developer.apple.com/documentation/coremotion/cmmotionactivityconfidence.md)

Test mô phỏng thân máy lắc đều, mất tín hiệu, đi lại và GPS dao động khi dừng. Test worker trước sửa cộng 90 m từ GPS đứng yên trong 60 giây. Sau sửa kết quả là **0 m, 0 bước và 0 kcal**. Cần chạy tình huống lắc và đi lại trên iPhone để xác nhận trạng thái Core Motion trên thiết bị. [Test cổng bước](../../test/stationary_step_gating_test.dart) · [Test lưu kết quả](../../test/scientific_result_integration_test.dart) · [Test worker](../../backend/supabase/functions/deterministic-finalize-worker/index_test.ts)

Trên 10 đoạn đi bộ TU Wien, sai số khi lưu trên máy đổi từ **4,94% lên 5,82%**, còn khi backend chốt đổi từ **5,05% lên 5,45%**. Kết quả backend ở PedROAM vẫn là **3,96%** và ở nhóm đạp xe TU Wien vẫn là **14,60%** so với bản sửa đạp xe. Bộ cài iOS **1.0.1 build 4** đã qua kiểm tra chữ ký và được cấp quyền cài trên iPhone 15 Pro Max đã đăng ký. Backend mới chạy ở môi trường cục bộ.

### Chặn Verified ở backend cho buổi đứng yên

Backend áp dụng phán quyết `unverified` với lý do `stationary_gps` cho buổi Đi bộ hoặc Chạy bộ ngoài trời khi các mốc hợp lệ liên tiếp cùng xác nhận đứng yên quanh vị trí đầu. Chuỗi phải dài ít nhất 5 giây, không có khoảng mất tín hiệu và có hai đầu nằm trong 5 giây so với lúc bắt đầu và kết thúc buổi. Khi đủ bằng chứng, backend chốt **0 m, 0 bước, 0 kcal và 0 giây vận động**, kể cả khi app gửi kết quả dựa trên bước. Gói kết quả gốc vẫn nằm trong dữ liệu đối chiếu. Buổi trong nhà dùng bước chân vẫn được lưu với trạng thái `unverified`. [Mã worker](../../backend/supabase/functions/deterministic-finalize-worker/index.ts)

Khi các mốc chỉ dao động trong vùng sai số và GPS thiếu tốc độ hoặc thiếu độ bao phủ để xác nhận đứng yên, backend dùng `unverified` với lý do `gps_displacement_unconfirmed`. Phán quyết này không xóa bước đã ghi do bằng chứng còn thiếu. App đọc cả hai lý do sau đồng bộ.

Trong kiểm tra HTTP trên Supabase cục bộ, app gửi **90 m, 120 bước và 10 kcal** và dữ liệu GPS cho thấy chỉ có dao động quanh vị trí cũ. Worker ghi đè các chỉ số về 0 và lưu lý do `stationary_gps` vào bản ghi server. Kiểm tra bổ sung xác nhận đi bộ có tuyến GPS đủ căn cứ vẫn có thể được `verified`, và một đoạn đứng yên ngắn chưa đủ căn cứ xóa số của một buổi dài hơn. Khi đồng bộ phán quyết đứng yên, app thay cả nhãn và phân tích GPS cũ trong bộ nhớ đệm. [Test qua HTTP](../../backend/tests/backend_http_e2e.py) · [Test đồng bộ](../../test/workout_repository_sync_ownership_test.dart)

#### Kiểm tra worker trên dữ liệu nghiên cứu ngày 30/11/2026

Spang và cộng sự dùng hình dạng cụm điểm GNSS và các dấu hiệu chuyển động để phân biệt dừng với di chuyển. Các ngưỡng hiện tại của worker (`0,3 m/s`, `15 m`, sàn `2,5 m`, cửa sổ `5 s`) do Aetron đặt. Quyết định `Verified` và xóa chỉ số buổi tập là quy tắc của Aetron. [Bài Spang](https://doi.org/10.5194/isprs-archives-XLVIII-4-W1-2022-435-2022) · [Mã gốc Spang](https://github.com/RGreinacher/Stop-Go-Classifier/blob/8cb9b70694e353e6bad6e78c46cdb5c20d27e51d/StopGoClassifier.py)

Mình dùng hai kịch bản có trạng thái do nhóm Grenier xác định bằng cách thu dữ liệu. S1 đặt máy trên chân máy cố định ngoài trời. S2 đi bộ qua các tòa nhà, có đoạn dừng đầu và cuối. Từ Pixel 7, OnePlus Nord 2 và Samsung A52, phép thử lấy toàn bộ S1, một đoạn S1 60 giây bắt đầu 120 giây sau mốc GPS đầu và toàn bộ S2. Bộ chuyển chỉ lấy `Fix` từ nguồn GPS, giữ tọa độ, tốc độ, độ chính xác, độ lệch thời gian và trường thiếu. Test gửi qua HTTP của Aetron và đọc kết quả worker lưu trong Supabase cục bộ. Các số bước, kcal và mét gửi từ client được đặt giả lập để kiểm tra phán quyết. [Bài Grenier, mục 4.1](https://doi.org/10.3390/electronics12234781) · [Dữ liệu Hervanta, CC BY 4.0](https://doi.org/10.5281/zenodo.8340005) · [Bộ đọc dữ liệu](../../backend/tests/hervanta_gps_cases.py)

| Dữ liệu chuẩn | Worker Aetron | Mã gốc Spang chỉ dùng GPS |
| --- | --- | --- |
| S1 · Đứng yên cả bản ghi · 3 lượt | Cả 3 `unverified`, 0 m và 0 kcal. Cả 3 giữ bước và thời gian vận động. Pixel 7 thiếu tốc độ ở 2.532/2.704 mốc. | 0/2 lượt chạy được có một khoảng dừng phủ toàn buổi. OnePlus không đủ tọa độ khác nhau theo yêu cầu mã gốc. |
| S1 · Đứng yên 60 giây · 3 lượt | Cả 3 `unverified`. OnePlus và Samsung chốt 0 cho cả bốn chỉ số. Pixel 7 thiếu tốc độ ở 9/61 mốc và vẫn giữ 120 bước và 60 giây vận động. | 0/2 lượt chạy được xác nhận toàn buổi. OnePlus thiếu tọa độ khác nhau. Mặc định của Spang lọc lượt dừng dưới 63 giây. |
| S2 · Có đi bộ · 3 lượt | Không lượt nào bị xóa chỉ số vì `stationary_gps`. Worker giữ 383–679 m, cả 3 lượt có trạng thái `unverified` qua kiểm tra tuyến. | 0/3 lượt bị phân loại đứng yên suốt buổi. |

Ở hai bản ghi S1 dài của OnePlus và Samsung, tốc độ luôn nằm trong ngưỡng nhưng tọa độ sau đó trôi ra ngoài bán kính quanh mốc GPS đầu. Cả hai bản ghi đủ điều kiện ở đoạn 60 giây. Điều này cho thấy điều kiện neo vào mốc đầu có thể bỏ sót buổi đứng yên khi GPS mới khởi động.

Đối chiếu dùng nguyên mã Spang tại commit đã dẫn, tọa độ chiếu EPSG:3035 và tắt motion score khi dữ liệu đầu vào chỉ có GPS. Hai bên cùng được chấm theo buổi đứng yên toàn thời gian với dung sai 5 giây ở mỗi đầu. Chỉ số này khác F1 theo từng mẫu trên STAGA. Mã gốc phát cảnh báo số học `arccos` ở một lượt Samsung. Kết quả hiện có chưa đủ để thay detector của worker bằng Spang, nhất là với buổi 60 giây. Phép thử nghiên cứu dùng điện thoại Android đặt cố định. Kiểm chứng hành vi cầm iPhone lắc tại chỗ cần ghi thiết bị thật. [Kết quả STAGA](PUBLISHED_METHOD_BENCHMARK_20261128.md#phát-hiện-dừng-trên-staga)

Chạy lại từ thư mục gốc sau khi tải `Android_GNSS_Dataset_Hervanta.zip` từ Zenodo, MD5 `75fc37bc51ab816e91afa1d0da4fd759`. Xem cách dựng và dừng Supabase cục bộ trong hướng dẫn test. Dùng checkout Spang tại commit `8cb9b70694e353e6bad6e78c46cdb5c20d27e51d`.

```sh
python3 backend/tests/backend_http_e2e.py backend/.aetron-e2e-ci \
  --hervanta-zip /path/to/Android_GNSS_Dataset_Hervanta.zip

uv run --python 3.11 --with numpy==1.26.4 --with pandas==1.5.3 \
  --with scipy==1.11.4 --with geopandas==0.14.4 python \
  test/helpers/benchmark/staga_author_replay.py /path/to/Stop-Go-Classifier \
  --hervanta-zip /path/to/Android_GNSS_Dataset_Hervanta.zip
```

[Hướng dẫn test Supabase](../../backend/tests/README.md)

#### Đối chiếu nguồn của các ngưỡng chặn

| Giá trị trong Aetron | Chỗ tương ứng trong nguồn gốc | Phạm vi nguồn đã kiểm chứng |
| --- | --- | --- |
| `0,3 m/s` | Pedrelli và cộng sự, phụ lục A.3 bước 1 | Gắn nhãn điểm đứng yên khi **quãng đường giữa hai tọa độ chia cho thời gian dưới 0,3 m/s**. Worker hiện dùng tốc độ do điện thoại báo và yêu cầu `≤ 0,3 m/s`. [Bài Pedrelli](https://doi.org/10.3389/fpsyt.2020.584711) · [Phụ lục, trang 1](https://public-pages-files-2025.frontiersin.org/articles/584711/file/data_sheet_1.pdf/584711_supplementary-materials_datasheets_1_pdf/2) |
| `15 m` | Salvi và cộng sự, mục *Outdoor Distance Estimation Algorithm* và phụ lục 2 | Kiểm tra điện thoại có bắt được tín hiệu GPS đủ tốt trước khi đo. Caramaschi và cộng sự dùng `15 m` để bắt đầu và `25 m` để loại mốc kém khi đo. Các bài dùng độ chính xác này để đánh giá chất lượng tín hiệu. [Bài Salvi](https://doi.org/10.2196/13756) · [Bài Caramaschi, mục 3.2](https://www.mdpi.com/1424-8220/24/8/2632#sec3dot2-sensors-24-02632) |
| `5 s` | Salvi và cộng sự, Hình 4 và phụ lục 2 | Chu kỳ chọn mốc GPS để cộng quãng đường, với cửa sổ chọn mốc dài một phần tư chu kỳ. Chưa xác minh nguồn cho việc dùng `5 s` làm thời lượng dừng tối thiểu, giới hạn khoảng mất GPS và dung sai biên khi phủ toàn buổi. [Bài Salvi và Hình 4](https://mhealth.jmir.org/2020/1/e13756/) · [Mã Timed Walk 0.3.2](https://github.com/dariosalvi78/TimedWalkApp/blob/ae0485cf0b85729f262372cb9adac70db548f35b/src/modules/outdoorDistance.js) |
| `max(2,5 m, accuracy)` quanh điểm đầu | Chưa có nguồn kiểm chứng cho công thức này | Hai bản ghi S1 dài đã vượt bán kính này dù thiết bị được đặt cố định. |

Phép tính của Pedrelli được chạy lại với khoảng cách Haversine, cùng bán kính Trái Đất mà worker dùng. Trên ba bản S1 đầy đủ, phép tính gắn nhãn đứng yên **2.703/2.703**, **2.698/2.699** và **2.683/2.699** cạnh. Cả ba đoạn S1 60 giây đạt **60/60**. Mỗi bản S2 có từ **77 đến 116** cạnh dưới ngưỡng, gồm các đoạn dừng thật chưa được tách nhãn theo từng giây. Phụ lục công bố quy tắc theo từng điểm và dùng nó để trích đặc trưng trong ngày. Hai bản S1 có cạnh vượt ngưỡng dù cả buổi đứng yên. Kết quả này chưa xác nhận một quy tắc chốt cả buổi. Dữ liệu gốc của Pedrelli bị giới hạn truy cập. [Phép chạy trên Hervanta](../../backend/tests/hervanta_gps_cases.py) · [Điều kiện truy cập dữ liệu Pedrelli](https://www.frontiersin.org/journals/psychiatry/articles/10.3389/fpsyt.2020.584711/full#h8)

Mã JavaScript nguyên văn trong phụ lục 2 của Salvi cho kết quả `0 m` trên cả ba đoạn GPS đứng yên 60 giây khi bộ đếm bước luôn bằng `0`. Khi thử số bước giả lập tăng 2 bước mỗi giây trên cùng tọa độ, kết quả lần lượt là **0,731 m**, **0 m** và **0,255 m**. Phép thử bắt đầu sau bước kiểm tra tín hiệu và không có dữ liệu lắc thật. Quy tắc Salvi ở đây loại dao động vị trí khi bộ đếm bước đã cho biết người dùng dừng. [Mã JavaScript phụ lục 2](https://www.jmir.org/api/download?alt_name=mhealth_v8i1e13756_app2.txt&filename=95e51c694b5ad045251fc36c6014e086.txt)

Huang và cộng sự công bố cách lọc bước giả bằng hình dạng tín hiệu gia tốc (DTW) và dải tần **0,5–3,5 Hz** (STFT). Kết quả bài báo là sai số đếm bước giảm từ khoảng **13% xuống 2% khi người thử đi bộ và lắc máy**. Đây là nguồn cho bước xử lý tín hiệu gia tốc trên điện thoại. Worker hiện nhận số bước theo khoảng thời gian và GPS. Chưa có dữ liệu trong lượt này để tái lập thử nghiệm Huang hoặc xác nhận người đứng yên lắc máy ngoài trời. Điều kiện chốt production chưa thay đổi. [Bài Huang, mục 3.2 và 4.1](https://doi.org/10.1080/10095020.2024.2338225) · [Đầu vào worker](../../backend/supabase/functions/deterministic-finalize-worker/index.ts)

```sh
python3 backend/tests/hervanta_gps_cases.py /path/to/Android_GNSS_Dataset_Hervanta.zip
```

#### Lựa chọn thuật toán thay cho điều kiện chặn đứng yên

Trong các phương pháp đã chạy trực tiếp, POSMIT của Bermingham và Lee là ứng viên đáng đối chiếu cho việc **phân đoạn GPS thành đứng yên và di chuyển** sau khi ghi. Nó dùng vị trí của các mốc lân cận để tính xác suất đứng yên, chạy được khi GPS thiếu tốc độ thiết bị và có thí nghiệm đối chiếu cho các lượt dừng khoảng 15 và 22 giây. Mình chạy nguyên mã Java của tác giả với cấu hình ví dụ **Short Walk** trong Hình 5.3 (`h_i = 4`, `h_d = 0,6 m`, `ε = 0,20`) và cấu hình tự ước lượng cả ba tham số bằng hàm của tác giả. Hai cấu hình được giữ nguyên qua cả ba nhóm dữ liệu. [Bài POSMIT](https://doi.org/10.1007/s10618-018-0568-8) · [Luận án tác giả, mục 5.2.5](https://doi.org/10.4225/28/5afa1141b90e5) · [Mã POSMIT](https://github.com/lukehb/137-stopmove/blob/b91a05a7319414433df529bfdab0ed4423729cae/src/main/java/onethreeseven/stopmove/algorithm/POSMIT.java)

| Cách chốt đứng yên toàn buổi | Hervanta đứng yên · 6 lượt | Hervanta có đi bộ · 3 lượt bị nhận nhầm đứng yên | Đối chứng di chuyển 12 m trong 60 giây |
| --- | --- | --- | --- |
| Worker Aetron hiện tại | 2/6 có `stationary_gps` qua Supabase cục bộ | 0/3 | Không có phán quyết `stationary_gps`, giữ 60 bước và 60 giây. Quãng đường của worker vẫn bằng 0 trong đối chứng này. |
| POSMIT · cấu hình Short Walk công bố | 5/6 có toàn bộ mốc là STOP, gồm cả 3 đoạn 60 giây | 0/3 | **61/61 mốc là STOP** dù vị trí thay đổi liên tục. |
| POSMIT · tác giả tự ước lượng tham số | 2/6 có toàn bộ mốc là STOP, cả hai đều trên OnePlus với ngưỡng xác suất tự ước lượng bằng 0 | 0/3 | 4/61 mốc là STOP. |

Bốn đoạn đi bộ độc lập từ PedROAM cũng không có đoạn nào bị POSMIT nhận là đứng yên toàn thời gian ở cả hai cấu hình. Đối chứng 12 m là GPS giả lập đi thẳng, dùng để phát hiện việc xóa nhầm cả buổi khi có di chuyển chậm. Kết quả hiện hỗ trợ dùng POSMIT cho phân đoạn để đối chiếu. Mã production giữ điều kiện chốt hiện tại vì cấu hình Short Walk có thể xóa nhầm số bước nếu áp kết quả `STOP` toàn buổi để chốt về 0, còn cấu hình tự ước lượng chưa cải thiện số buổi tĩnh được phát hiện. Bộ dữ liệu gốc đi kèm bài POSMIT trả HTTP 403 tại nơi lưu trữ khi thử tải. Số liệu đã chạy là đối chiếu độc lập trên Hervanta và PedROAM. [Dữ liệu PedROAM](https://github.com/IPNL-POLYU/PedROAM-Dataset) · [Dữ liệu gốc POSMIT](https://doi.org/10.13140/RG.2.2.29896.01281) · [Test worker cho đi chậm](../../backend/supabase/functions/deterministic-finalize-worker/index_test.ts)

Các nguồn khác đã được đối chiếu theo kịch bản 60 giây:

- **Spang Stop & Go** có mã gốc và nhãn STAGA. Mặc định lọc khoảng dừng dưới 63 giây. [Bài Spang và mã gốc](https://doi.org/10.5194/isprs-archives-XLVIII-4-W1-2022-435-2022)
- **SOC của Xiang**, **STC-SMoT của Hwang** và **SeqScan của Damiani** khai thác cụm vị trí và thời gian. Các cấu hình GPS ngoài trời đã công bố lần lượt dùng tối thiểu 3 phút, 5 phút và 15 phút trong ví dụ GeoLife. [Bài Xiang, mục 7.1](https://doi.org/10.3390/ijgi5030029) · [Bài Hwang, mục 4.3](https://doi.org/10.1080/13658816.2018.1423685) · [Mã và ví dụ SeqScan](https://github.com/ElsevierSoftwareX/SOFTX-D-24-00156/tree/e7de340b34f88c4cde48e04c24e8c9b7daaff8e8)
- **Phát hiện dừng bằng khoảng trống 10 giây** do nhóm nghiên cứu Barcelona kiểm chứng trên dữ liệu Wikiloc. Wikiloc tự ngưng ghi khi dừng, nên đặc trưng của phương pháp này phụ thuộc cách app thu dữ liệu. Aetron gửi các mốc GPS cả khi đứng yên. [Bài Scientific Data, phần Technical Validation](https://doi.org/10.1038/s41597-025-05307-y)
- **CWT của Straczkiewicz và cộng sự** dùng gia tốc kế, được kiểm chứng trên 20 bộ công khai. Bài báo ghi nhận độ nhạy từ 0 đến 0,19 với đi chậm 1 mph. Dùng kết quả nhận diện của nó làm điều kiện duy nhất để xóa một buổi đi bộ sẽ bỏ sót người đi chậm. [Bài báo và mã tác giả](https://doi.org/10.1038/s41746-022-00745-z)

Chạy đối chiếu bằng Python và JDK 21. Thư mục `authors` chứa checkout các kho tác giả được ghim commit trong script. Hai cấu hình chạy cùng lớp `POSMIT.java` gốc và phép chiếu equirectangular mà tác giả dùng trong ví dụ. [Script tải đầu vào và chạy mã Java](../../tooling/benchmark/posmit_author_replay.py) · [Log kết quả](../../tooling/benchmark/results/posmit_20261130/author.log)

```sh
python3 tooling/benchmark/posmit_author_replay.py /path/to/authors \
  /path/to/Android_GNSS_Dataset_Hervanta.zip \
  tooling/data/pedroam/normalized_0423_pm
```

#### Rà soát mở rộng và dữ liệu lắc máy thật

Lượt rà soát dùng hai nghiên cứu so sánh nhiều phương pháp, truy ngược bài gốc và xét ba điều kiện của Aetron. Phương pháp cần hoạt động với đầu vào hiện có, xử lý được buổi 60 giây và giữ kết quả khi có di chuyển chậm. Phạm vi này chưa phải tổng quan hệ thống toàn bộ tài liệu.

- **Berjisian và Bigazzi** đánh giá 14 thuật toán đi bộ, chạy và đạp xe trên GPS khoảng 1 Hz. Biến thể Tran được báo cáo tốt dùng thời lượng dừng tối thiểu 3 phút, so với 5 phút của bản gốc. Marra và Schüssler–Axhausen báo nhầm nhãn dừng nhiều hơn ở đi bộ/chạy so với đạp xe trong bộ dữ liệu của nghiên cứu. [Nghiên cứu so sánh, mục 4.3 và Hình 8](https://doi.org/10.1016/j.trc.2022.103588)
- **Kim, Ebert và Weibel** so sánh CandidateStops, SOC, POSMIT và MBGP trên MOASIS 1 Hz. Nhãn chuẩn của họ định nghĩa lượt dừng từ 10 phút, nên kết quả không cho biết phương pháp nào nhận ra đúng một buổi 60 giây. MBGP tương đối tốt trên bộ đó, nhưng bài gốc đề xuất từ 20 đến 40 phút để xác định địa điểm dừng. [So sánh MOASIS](https://doi.org/10.34726/1759) · [Bài MBGP, mục 6.5](https://doi.org/10.1007/s11042-011-0982-z)
- **T-DBSCAN của Chen, Ji và Wang** có mã giả rõ. Cấu hình công bố dùng `MinPts = 120`, `Eps = 20 m` và `CEps = 300 m`. Một buổi 60 giây lấy mẫu khoảng 1 Hz không có đủ số điểm để lập cụm theo cấu hình này. **Servizi và cộng sự** có RNN dùng GPS và mô hình GPS + bản đồ cho cả lượt dừng ngắn. Chưa chạy lại được checkpoint và dữ liệu gốc của họ trên giao thức Aetron. [Bài T-DBSCAN, mục IV](https://doi.org/10.3991/ijoe.v10i6.3881) · [Bài Servizi](https://doi.org/10.1016/j.trc.2020.102834)

Mã gốc POSMIT được kiểm tra thêm trên **bốn cửa sổ 60 giây của PedROAM**, chọn đoạn có quãng đường nhỏ nhất trong mỗi bản ghi theo thiết bị GNSS/INS tham chiếu. Hai cấu hình nhận được cùng 61 mốc GPS điện thoại và giữ nguyên tham số. Thiết bị tham chiếu đo **15,55–21,00 m** trong bốn cửa sổ. POSMIT Short Walk gắn `STOP` cho **41–52/61** mốc mỗi đoạn, nhưng không gắn cả đoạn là đứng yên. Cấu hình tự ước lượng gắn `STOP` cho **22–31/61** mốc. Nhãn `STOP` từng mốc có thể bao gồm lúc dừng thật trong các cửa sổ. [Dữ liệu PedROAM](https://github.com/IPNL-POLYU/PedROAM-Dataset) · [Script replay POSMIT](../../tooling/benchmark/posmit_author_replay.py)

Phép thử gia tốc dùng **290 lượt điện thoại được lắc khi đứng và 290 lượt khi ngồi** của 29 người trong ShakeUnlock. Forest Oak của nhóm Straczkiewicz là bản Python hậu công bố, ghim tại `45fb41038bd46c25d9e6a4442aa74fa03b501317` và dùng cấu hình smartphone mặc định. Cùng dữ liệu được đưa qua bộ đếm bước Aetron và `StepMotionGate` khi thiếu GPS và Core Motion. Bộ này không thu GPS hoặc Core Motion. [Dữ liệu và giao thức ShakeUnlock](https://usmile.at/downloads#shakeunlock) · [Bài nhận diện đi bộ CWT](https://doi.org/10.1038/s41746-022-00745-z) · [Mã Forest Oak được chạy](https://github.com/onnela-lab/forest/blob/45fb41038bd46c25d9e6a4442aa74fa03b501317/src/forest/oak/base.py)

| Mã chạy trên gia tốc điện thoại | Lượt đứng lắc có ít nhất một phát hiện nhầm | Lượt ngồi lắc có ít nhất một phát hiện nhầm |
| --- | --- | --- |
| Forest Oak · nhận diện có đi bộ | **110/290** | **109/290** |
| Oxford + `StepMotionGate` của Aetron · nhận bước | **287/290** | **286/290** |
| Xu + `StepMotionGate` của Aetron · nhận bước chạy | **289/290** | **288/290** |

Các kết quả đo sai theo lượt trên đầu vào gia tốc. Chúng chưa đo số bước, kcal hoặc phán quyết Supabase trên thiết bị thật. CWT giảm số lượt báo nhầm trên dữ liệu này, đồng thời vẫn gắn nhãn đi bộ cho hơn một phần ba lượt đứng lắc. POSMIT và CWT đã có kết quả đủ rõ để giữ ở vai trò đối chiếu. Phép thử còn thiếu để chọn bộ chốt mặc định là **GPS và gia tốc đồng bộ trên cùng iPhone** cho ba ca đứng lắc, đi rất chậm và đi bình thường, với quãng đường hoặc nhãn chuyển động đo độc lập. [Test Aetron trên dữ liệu lắc](../../tooling/benchmark/shake_step_detectors_test.dart) · [Script chạy Forest Oak](../../tooling/benchmark/shake_oak_author_replay.py)

Sau khi tải dữ liệu gia tốc ShakeUnlock, đặt `metadata.csv` và thư mục giải nén `acceleration/` trong cùng thư mục. Chạy lại từ gốc repository với Flutter trong `PATH`.

```sh
AETRON_SHAKE_DATA=/path/to/shake_data \
  flutter test tooling/benchmark/shake_step_detectors_test.dart

SSQ_PARALLEL=0 uv run --python 3.11 --with numpy==1.26.4 --with scipy==1.13.1 \
  --with pandas==2.2.3 --with ssqueezepy==0.6.6 python \
  tooling/benchmark/shake_oak_author_replay.py /path/to/forest /path/to/shake_data
```

#### Quyết định cho chặn đứng lắc và Verified

**Giữ cổng hiện tại trong bản Aetron đang đánh giá.** Trên iPhone, giữ xác nhận bước dựa trên GPS và Core Motion khi nền tảng cung cấp. Ở worker, tiếp tục dùng dữ liệu GPS gốc để xác định `stationary_gps`, với kết quả 0 cho quãng đường, bước, kcal và thời gian vận động. Khi GPS chỉ cho thấy dao động trong vùng sai số nhưng thiếu căn cứ kết luận, worker giữ bước và gắn `gps_displacement_unconfirmed`. Các quy tắc và tham số chốt buổi thuộc Aetron. [Mã cổng bước](../../lib/features/workout/domain/services/step_motion_gate.dart) · [Mã worker](../../backend/supabase/functions/deterministic-finalize-worker/index.ts) · [Trạng thái vận động của Apple](https://developer.apple.com/documentation/coremotion/cmmotionactivity.md)

| Ứng viên | Bằng chứng liên quan trực tiếp đến Aetron | Quyết định |
|---|---|---|
| Pedrelli · tốc độ tính từ tọa độ | **60/60** cạnh ở mỗi đoạn tĩnh 60 giây được gắn STOP. Theo đúng công thức, một buổi di chuyển liên tục **0,2 m/s** cũng có tốc độ từng cạnh dưới **0,3 m/s**. | Dùng đối chứng từng cạnh. Giữ quy tắc xóa số của worker hiện tại. [Phụ lục A.3](https://doi.org/10.3389/fpsyt.2020.584711) |
| Spang · Stop & Go | **0/4** lượt tĩnh đủ dữ liệu được phát hiện đứng yên toàn buổi. Hai lượt OnePlus không chạy được vì thiếu số tọa độ khác nhau. Bản gốc bỏ lượt dừng dưới **63 giây** và dùng dữ liệu hai phía của mốc cần phân loại. | Dùng làm đối chứng phân đoạn theo lô. [Bài Spang](https://doi.org/10.5194/isprs-archives-XLVIII-4-W1-2022-435-2022) · [Replay Hervanta](#kiểm-tra-worker-trên-dữ-liệu-nghiên-cứu-ngày-30112026) |
| POSMIT · xác suất dừng | Cấu hình Short Walk phân loại đứng yên toàn thời gian ở **5/6** ca tĩnh, đồng thời gắn STOP **61/61** mốc ở ca 12 m/60 s. Cấu hình tự ước lượng chốt đúng **2/6** ca tĩnh. | Giữ làm đối chứng có thể chạy khi thiếu tốc độ thiết bị. [Bài POSMIT](https://doi.org/10.1007/s10618-018-0568-8) · [Kết quả](#lựa-chọn-thuật-toán-thay-cho-điều-kiện-chặn-đứng-yên) |
| Infostop · phát hiện địa điểm dừng | Mã tác giả với mặc định **300 giây** và thiết lập **600 giây** trong Hình 3–5 đều gắn STOP cho mọi mốc của **3/3** lượt tĩnh dài, **0/3** lượt tĩnh 60 giây và **0/3** lượt S2 có đi bộ. | Dùng để đối chiếu buổi dài. Giữ nguyên tham số công bố trong phép so. [Bản thảo tác giả](https://arxiv.org/abs/2003.14370) · [Mã ghim commit](https://github.com/ulfaslak/infostop/tree/79de9a38b0a929d391ca706feb152d6c42174197) · [Script replay](../../tooling/benchmark/infostop_author_replay.py) |
| Các họ tìm điểm dừng theo cụm hoặc thời gian lưu | Hai nghiên cứu so sánh bao phủ Tran, Marra, Schüssler–Axhausen, CandidateStops, SOC và MBGP. T-DBSCAN dùng tối thiểu 120 điểm trong cấu hình công bố. Các nguồn này chủ yếu đo điểm dừng dài hơn ca đang cần hoặc chấm nhầm nhiều ở nhóm đi bộ. | Đã rà nguồn và điều kiện đầu vào. Benchmark của từng bài giữ theo thời lượng và định nghĩa gốc. [Tổng hợp nguồn](#rà-soát-mở-rộng-và-dữ-liệu-lắc-máy-thật) |
| Salvi và Caramaschi · quãng đường và chất lượng 6MWT | Mã gốc Salvi cho **0 m** trên ba đoạn tĩnh khi số bước bằng 0. Với bước giả lập, hai đoạn còn **0,731 m** và **0,255 m**. Caramaschi có mã phân loại chất lượng buổi 6MWT, với nhãn là sai số quãng đường hoặc loại bài đi do người thử khai. | Đối chiếu quãng đường và chất lượng tín hiệu theo bài gốc. Dữ liệu Dryad có cả GNSS, IMU và quãng đường đối chứng, nhưng lần rà này tải tệp qua trang công khai nhận HTTP 403. [Salvi](https://doi.org/10.2196/13756) · [Caramaschi](https://doi.org/10.3390/s24082632) · [Dữ liệu Dryad](https://doi.org/10.5061/dryad.n2z34tn5q) |
| Forest Oak, Huang và phương pháp FFT từ gyro | Forest Oak còn báo đi bộ ở **110/290** lượt đứng lắc thật. Huang thử **đi bộ trong khi lắc**, với thước đo sai số đếm bước khi đang đi. Phương pháp FFT của Kang, Huang và Qi thử đứng gõ, rút máy và cầm máy. Bảng hoạt động công bố thiếu tình huống đứng lắc có chủ ý. | So với cổng bước ở điện thoại nếu có đủ cảm biến, nguồn và dữ liệu kiểm chứng. [Forest Oak](https://doi.org/10.1038/s41746-022-00745-z) · [Huang](https://doi.org/10.1080/10095020.2024.2338225) · [Bài FFT, Bảng 1](https://doi.org/10.3390/s18010297) |
| Skog · ZUPT và Servizi · RNN | Skog kiểm tra pha chân đặt xuống đất bằng IMU gắn chân. Servizi phân loại điểm dừng ngắn bằng RNN, nhưng chưa có lượt chạy với checkpoint và dữ liệu gốc phù hợp Aetron. | Chưa tái lập đối với buổi cầm điện thoại đứng lắc. [Skog](https://doi.org/10.1109/TBME.2010.2060723) · [Servizi](https://doi.org/10.1016/j.trc.2020.102834) |

Đối chiếu trực tiếp Infostop dùng cùng đầu vào GPS với POSMIT, không đổi tham số theo thiết bị và chỉ dùng nhãn của giao thức để chấm. API báo không có lượt dừng được tính là phát hiện 0 mốc STOP. Phép đo nói về mã của tác giả chạy trên dữ liệu độc lập với bài Infostop.

```sh
uv run --python 3.11 \
  --with 'git+https://github.com/ulfaslak/infostop.git@79de9a38b0a929d391ca706feb152d6c42174197' \
  python tooling/benchmark/infostop_author_replay.py \
  /path/to/Android_GNSS_Dataset_Hervanta.zip \
  tooling/data/pedroam/normalized_0423_pm
```

**Điểm yếu cần giữ trong báo cáo.** Worker chặn Verified ở **6/6** ca Hervanta đứng yên, nhưng chỉ xóa cả bốn chỉ số ở **2/6**. Đây là ba phép đo GPS đặt trên chân máy và ba đoạn trích từ chúng, với bước và kcal giả lập. Cả ba ca có đi bộ cũng bị `unverified` qua kiểm tra tuyến dù giữ được quãng đường. Ca chuyển động giả lập **12 m trong 60 giây** giữ **60 bước và 60 giây vận động**, còn worker tính **0 m**. Các kết quả này cho thấy cần đo riêng tỷ lệ xóa nhầm, bỏ sót và từ chối Verified ở người thực sự đi. [Replay qua Supabase](#kiểm-tra-worker-trên-dữ-liệu-nghiên-cứu-ngày-30112026) · [Ca đi chậm](../../backend/supabase/functions/deterministic-finalize-worker/index_test.ts#L261)

**Phép đo trên iPhone cần để chốt.** Ghi riêng các buổi đứng lắc tại chỗ, đi chậm trên đoạn đã đo, đi bình thường và lắc rồi bắt đầu đi. Dùng video hoặc người quan sát để chấm thời điểm và số bước. Ghi cùng giờ GPS, gia tốc, Core Motion và số hiển thị. Sau khi lưu, đối chiếu với số backend và lý do Verified. Dữ liệu công khai SideSeeing có GNSS, IMU và video đồng bộ trên điện thoại gắn ngực, thích hợp xem thêm ca đi và dừng ở vỉa hè. Điều kiện cầm tay đứng lắc và trạng thái Core Motion cần bản ghi iPhone riêng. [SideSeeing](https://arxiv.org/abs/2407.06464) · [Hướng dẫn khi cần điện thoại](#khi-nào-cần-điện-thoại)

## Từ phương pháp công bố đến mã mặc định

1. Chọn một bài gốc cho từng chức năng. Với P01 cần chọn phương pháp lọc có đầu vào và độ trễ phù hợp GPS đang ghi. Phép quét Li/Zheng cần chờ điểm ra khỏi vùng nên phù hợp với phân đoạn sau khi ghi. Kiểm tra trên STAGA đã sửa cách xét lần rời vùng đầu tiên. [Kết quả Li/Zheng và P01](PUBLISHED_METHOD_BENCHMARK_20261128.md#phát-hiện-dừng-trên-staga)
2. Chạy nguyên mã tác giả hoặc hiện thực các phương trình trên đúng dữ liệu, tham số và thước đo công bố. Với P02 đã chạy phép kiểm tra NIS của Piché và đối chiếu công thức trong app. Muốn thay AEKF vẫn phải chọn và tái lập một phương pháp **ước lượng vị trí** hoàn chỉnh có đầu vào phù hợp điện thoại. [Kiểm tra Piché](PUBLISHED_METHOD_BENCHMARK_20261128.md#kiểm-tra-nis-của-p02-theo-piché)
3. Chạy phương pháp đã tái lập cạnh Aetron và Fixed Alpha trên cùng tuyến RTK giữ riêng, rồi đo đầu ra đến số km lưu. Báo cả lúc mất GPS, mốc bị bỏ và độ trễ trước khi chọn cấu hình mặc định. Dữ liệu thiếu trường cảm biến hoặc thiếu tuyến chuẩn cần ghi rõ phạm vi kiểm chứng.

Worker chốt số km là quy tắc sản phẩm của Aetron. Muốn worker tái chạy và ra cùng số với điện thoại, hai bên cần cùng phiên bản thuật toán và cùng dữ liệu đầu vào. Ví dụ bảng raw GPS hiện gửi hướng nhưng chưa gửi độ chính xác hướng, trong khi luồng ghi dùng trường đó để quyết định có cấp hướng vào bộ lọc hay không. Đối chiếu worker theo hợp đồng dữ liệu và theo quãng đường RTK. Kết quả này được ghi riêng với phép đối chiếu phương trình trong bài báo.

## Khi nào cần điện thoại

- Replay dữ liệu công khai và tái lập bài báo có dữ liệu sẵn chạy được trên máy phát triển. Benchmark chỉ cần thêm bản build trên điện thoại khi phải kiểm chứng cảm biến của máy, tốc độ cập nhật, tắt màn hình hoặc kết quả người dùng lưu và đồng bộ.
- Phép đo **độ chính xác vị trí** của Aetron đang chạy trên iPhone/Android theo giao thức TU Wien cần ghi đồng thời app và thiết bị RTK, rồi ghép mốc thời gian. Nếu chỉ có một tuyến có chiều dài đã đo, phép đó vẫn chấm được **tổng quãng đường**. Bài kiểm tra tích hợp iPhone trước đây có dữ liệu lưu/đồng bộ nhưng thiếu quãng đường chuẩn. [Ghi thử iPhone đã thực hiện](../IPHONE_RECORDING_E2E.md)
- Khi có phép đo trực tiếp, thao tác của người cầm máy là mở bản build đã chuẩn bị, bật vị trí chính xác, ghi một buổi tập trên tuyến đối chứng và lưu phiên. Máy phát triển xử lý xuất kết quả, ghép mốc, tính sai số và đối chiếu số lưu/đồng bộ.

## Chạy lại phép replay quãng đường

```sh
TU_WIEN_DATA=tooling/data/tu_wien_scientific \
  flutter test --no-pub tooling/benchmark/gps_saved_distance_replay_test.dart

deno run --allow-read=tooling/benchmark/results/gps_saved_distance \
  tooling/benchmark/gps_saved_distance_worker.ts \
  tooling/benchmark/results/gps_saved_distance/walking.json
```

Với bộ đạp xe, tải `datasets.zip` từ trang TU Wien (MD5 do tác giả công bố `5436ed4db6b21d10347bd4c10158ea9e`). Lượt chạy này lấy đúng 10 file logger, 4 file RTK và README từ archive gốc, kiểm tra CRC từng entry. Script chuẩn hóa ghi SHA-256 nguồn của từng thiết bị và RTK vào `manifest.json`.

```sh
python3 tooling/benchmark/prepare_tu_wien_bike_reference.py \
  tooling/data/tu_wien_scenarios_20261117/datasets.zip \
  tooling/data/tu_wien_scenarios_20261117/bike_latest

replay_out=tooling/benchmark/results/gps_saved_distance
for cohort in cycling_phase cycling_phase_and_code; do
  include_code=false
  if [ "$cohort" = cycling_phase_and_code ]; then include_code=true; fi
  TU_WIEN_DATA=tooling/data/tu_wien_scenarios_20261117/bike_latest \
    GPS_REPLAY_ACTIVITY=cycling GPS_REPLAY_INCLUDE_CODE_RTK="$include_code" \
    GPS_REPLAY_RESULT="$replay_out/$cohort.json" \
    flutter test --no-pub tooling/benchmark/gps_saved_distance_replay_test.dart
  deno run --allow-read="$replay_out" \
    tooling/benchmark/gps_saved_distance_worker.ts "$replay_out/$cohort.json"
done
```

Với PedROAM, tải archive **Recordings** của `0423-PM-2026` từ kho tác giả. SHA-256 của file đã dùng là `cc295689f6c26f2a33871835bfe0f6d14a578ad27feb9a76890569b3ad10dd48`. Script lưu thêm SHA-256 của bốn file đầu vào trong `manifest.json`. [Phiên ghi của tác giả](https://github.com/IPNL-POLYU/PedROAM-Dataset#session-0423-pm-2026)

```sh
pedroam=tooling/data/pedroam
unzip "$pedroam/0423-PM-2026.zip" \
  'phones/P02/sensorlogger/Location.csv' 'reference/P02/trajectory-gt.csv' \
  'phones/P04/sensorlogger/Location.csv' 'reference/P04/trajectory-gt.csv' \
  -d "$pedroam/0423-PM-2026"
python3 tooling/benchmark/prepare_pedroam_reference.py \
  "$pedroam/0423-PM-2026" "$pedroam/normalized_0423_pm"

replay_out=tooling/benchmark/results/gps_saved_distance
GPS_REPLAY_DATA="$pedroam/normalized_0423_pm" \
  GPS_REPLAY_REFERENCE_ROLE=PedRoamRigGnssIns GPS_REPLAY_COMPARE_VARIANTS=true \
  GPS_REPLAY_RESULT="$replay_out/pedroam_0423_pm.json" \
  flutter test --no-pub tooling/benchmark/gps_saved_distance_replay_test.dart
deno run --allow-read="$replay_out" \
  tooling/benchmark/gps_saved_distance_worker.ts "$replay_out/pedroam_0423_pm.json"
```
