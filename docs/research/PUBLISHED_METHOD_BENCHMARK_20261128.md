# Benchmark theo bài báo của Aetron

Các ảnh trích cách đo trong bài gốc và phép đo thực địa cần bổ sung nằm trong [báo cáo HTML năm tầng GPS](AETRON_ALGORITHM_EVIDENCE_20261130.html#paper-excerpts).

[Kết quả kiểm chứng tự động và các ca cần thu trên điện thoại](AUTOMATED_ALGORITHM_VALIDATION_20261130.md).

Mỗi phép so sánh dưới đây dùng chung dữ liệu kiểm tra và cách tính điểm. Kết quả đo lại được ghi cùng tên phiên bản đã chạy. Các bản áp dụng công thức lên loại cảm biến khác hoặc thay đổi cách huấn luyện được ghi là bản điều chỉnh. [Bảng toàn bộ thuật toán, nguồn và đường dùng trong app](../plans/ALGORITHM_PROVENANCE_TABLE.md).

## Phát hiện dừng trên STAGA

Chạy 40.000 mốc có nhãn theo thứ tự thời gian. 20.000 mốc đầu dùng chọn tham số cho hai bản causal. Mọi hàng dưới đây được chấm trên cùng 20.000 mốc sau. STAGA là nhật ký di chuyển của một người. Các mốc STOP/TRIP chỉ dùng để chấm, còn vận tốc cho hai phương pháp cần nó được tính từ hai tọa độ liên tiếp. [Dữ liệu STAGA](https://doi.org/10.5194/isprs-archives-XLVIII-4-W1-2022-443-2022)

| Phương pháp | Precision | Recall | F1 | Mẫu đang đi bị báo dừng | Trễ trung vị dừng / đi lại |
|---|---:|---:|---:|---:|---:|
| Ngưỡng tốc độ 0,5 m/s | 95,73% | 72,96% | 82,81% | 453 | 20 s / 5 s |
| Aetron Sequential Dwell offline | 98,78% | 65,04% | 78,43% | 112 | — |
| Quét offline theo Li, dùng 200 m và 20 phút của Zheng | 91,87% | 97,63% | 94,66% | 1.201 | — |
| P01 xử lý theo lô của app, cấu hình đi bộ | 100,00% | 0,02% | 0,04% | 0 | — |
| Zheng causal, cùng 200 m và 20 phút | 95,65% | 83,88% | 89,38% | 531 | — |
| Zheng causal, 100 m và 120 s chọn trên validation | 95,49% | 95,87% | 95,68% | 630 | 120 s / 50 s |
| IMM hai trạng thái, tham số chọn trên validation | 92,41% | 95,12% | 93,74% | 1.087 | 20 s / 20 s |

Bản offline dùng mã giả Hình 2 của Li 2008 và tham số mục 5.1.3 của Zheng 2009. Bản quét xét lần đầu quỹ đạo ra ngoài bán kính của điểm bắt đầu. Nếu lần đó đến quá sớm, thuật toán chuyển sang điểm bắt đầu tiếp theo. Số cũ 82,10% F1 và 6.065 mẫu sai đến từ bản tối ưu bỏ qua lần rời sớm, đã thay bằng kết quả chạy lại. Để chấm STOP/TRIP, benchmark đánh dấu các mẫu trong khoảng đến–rời được trả về, gồm cả hai đầu. Một khoảng dự đoán dài bắt đầu khi đang dừng vẫn có thể bao nhiều mẫu đang đi. Vì vậy báo cáo đếm cả số lần bắt đầu dừng giả, số khoảng dừng lấn sang lúc đi, và số mẫu bị báo sai. [Mã giả Li](https://www.microsoft.com/en-us/research/wp-content/uploads/2016/02/Mining20user20similarity20based20on20location20history.pdf) · [Bài Zheng](https://www.microsoft.com/en-us/research/wp-content/uploads/2016/02/fp120-zheng.pdf)

Hàng P01 gọi trực tiếp `BatchTrajectoryPreprocessor` dùng giới hạn đi bộ mặc định và truyền độ chính xác giả định 10 m vì STAGA thiếu trường này. P01 chỉ gắn nhãn đúng ba mốc dừng, nên precision 100% đi cùng recall 0,02%. Có 19.879 trong 19.999 khoảng lấy mẫu dài hơn 5 giây. Quy tắc tách mất tín hiệu của cấu hình đi bộ vì vậy cắt gần như toàn bộ chuỗi trước khi đủ thời gian gom một lần dừng. Đây là kết quả về một nguồn lấy mẫu chậm so với cấu hình app. Bài Zheng công bố số stay point trên cohort GeoLife riêng, chưa xác định được đúng tập con 107 người để tái lập con số đó. [Bài Zheng, mục 5.1](https://www.microsoft.com/en-us/research/wp-content/uploads/2016/02/fp120-zheng.pdf) · [GeoLife bản công khai](https://www.microsoft.com/en-us/download/details.aspx?id=52367)

Độ trễ tính từ mốc đầu có nhãn mới trong mỗi đoạn hoàn chỉnh đến lần đầu thuật toán chuyển đúng trạng thái trong đoạn đó. Mẫu số của mỗi loại là 81. Zheng causal bắt được 66 lần dừng và 69 lần đi lại. IMM bắt được 74 và 79. Ngưỡng tốc độ bắt được 78 và 70. Đây là độ trễ trên dữ liệu STAGA lấy mẫu không đều. Bản offline cần điểm quan sát trong tương lai. IMM là bản điều chỉnh hai trạng thái cho dấu vết GPS, còn ngưỡng tốc độ và Sequential Dwell là hai bộ đối chiếu ngoài luồng ghi buổi tập. [Bài IMM](https://doi.org/10.1109/9.1299)

### Mã chính chủ Stop & Go của Spang trên STAGA

Chạy tệp Python nguyên vẹn ở commit `8cb9b70694e353e6bad6e78c46cdb5c20d27e51d`, bản công khai gần thời điểm bài báo. Mã nhận timestamp và tọa độ EPSG:3035 từ CSV tác giả, có hoặc không có motion score. Nhãn nhật ký chỉ dùng để chấm. Gán nhãn cho toàn bộ 122.808 mẫu nguồn theo khoảng nửa mở [bắt đầu, kết thúc) của các lần dừng sau bước lọc và nhập khoảng của tác giả. [Bài Spang, Bảng 1](https://doi.org/10.5194/isprs-archives-XLVIII-4-W1-2022-435-2022) · [Mã chính chủ](https://github.com/RGreinacher/Stop-Go-Classifier/tree/8cb9b70694e353e6bad6e78c46cdb5c20d27e51d) · [Mã chấm](../../test/helpers/benchmark/staga_author_replay.py)

| Toàn bộ STAGA | F1 bài báo | F1 chạy lại | Mẫu đang đi bị báo dừng | Số khoảng dừng |
|---|---:|---:|---:|---:|
| Không dùng motion score | 97,10% | 97,40% | 1.672 | 691 |
| Dùng motion score | 97,50% | 97,44% | 2.006 | 666 |

Bản CSV có 78.865 mẫu STOP theo cột nhãn, bài báo mô tả 78.900. Mã tái lập chính thức được dẫn ở mục 5 trỏ đến kho `njamster/stop-trip-evaluation-framework` hiện trả lỗi không tìm thấy. Phép trên chạy được mã tác giả và gần F1 công bố, còn khác số hàng dự đoán và số khoảng dừng. Khi chấm riêng đúng 20.000 mẫu ở bảng STAGA trên, mã tác giả không dùng motion score đạt 98,33% F1 và 249 mẫu dừng sai. Các mặc định của tác giả đã được thiết lập trên STAGA, nên lượt này dùng để so trên cùng mẫu và không phải phép kiểm tra độc lập của Spang. Mã dùng cửa sổ hình học hai phía và cấu hình bỏ qua lượt dừng dưới 63 giây ở bước lọc. Giữ bản này làm đối chứng theo lô cho Auto-Pause. [Mã cài đặt tham số của tác giả](https://github.com/RGreinacher/Stop-Go-Classifier/blob/8cb9b70694e353e6bad6e78c46cdb5c20d27e51d/StopGoClassifier.py)

## GNSS trên TU Wien và SnapperGPS

Xem [phép replay đến quãng đường lưu trên app và backend](GPS_FROM_SENSOR_TO_SAVED_RESULT.md) để đối chiếu các điểm cuối của cả luồng ghi.

Hai tập có RTK làm tọa độ đối chứng. Bảng so trực tiếp bộ làm mượt AEKF của Aetron với các bản lọc vị trí tốc độ không đổi. Mỗi cụm dùng cùng các mốc RTK đã ghép. Sai số quãng đường là chênh lệch tuyệt đối tổng quãng đường sau khi cộng các tuyến trong tập, chia tổng quãng đường RTK.

| Dữ liệu | Phương pháp | RMSE vị trí | MAE vị trí | Sai số quãng đường |
|---|---|---:|---:|---:|
| TU Wien Pixel 9a, 1.346 mốc | GPS thô | 1,848 m | 1,618 m | 4,11% |
| TU Wien Pixel 9a | Fixed Alpha | 3,658 m | 3,332 m | 1,20% |
| TU Wien Pixel 9a | AEKF-NIS | 2,285 m | 2,020 m | 0,36% |
| TU Wien Pixel 9a | IGG-III, không IAE | 1,881 m | 1,646 m | 2,99% |
| TU Wien Pixel 9a | IGG-III + IAE | 1,859 m | 1,627 m | 3,37% |
| SnapperGPS, 26.171 mốc | GPS thô | 29,50 m | 19,72 m | 397,61% |
| SnapperGPS | Fixed Alpha | 19,13 m | 15,88 m | 55,09% |
| SnapperGPS | AEKF-NIS | 15,46 m | 12,38 m | 48,31% |
| SnapperGPS | IGG-III, không IAE | 14,86 m | 11,97 m | 43,20% |
| SnapperGPS | IAE, không IGG-III | 26,93 m | 18,16 m | 95,41% |

Trên Pixel 9a, bật IGG-III cho đúng kết quả của bộ lọc tốc độ không đổi khi tắt trọng số, với hoặc không kèm IAE. Cửa sổ IAE được chọn trên Pixel 7 Pro. Trên SnapperGPS, dữ liệu thiếu tốc độ và hướng, và bán kính CEP50 được dùng làm đại diện cho độ chính xác. Kết quả 138,226 m đến từ một phép replay P01+P02 khác trên 20.770 mốc chung, qua cổng nhận điểm trước khi làm mượt. [Báo cáo SnapperGPS P01+P02](CYCLING_GNSS_SNAPPERGPS_BENCHMARK_20261119.md) · [Nguồn dữ liệu SnapperGPS](https://github.com/JonasBchrt/snapshot-gnss-data-2)

Phép replay riêng của P01+P02 trên 2.694 mốc TU Wien đo sai số khoảng cách liền kề trung bình từ 4,15% (thô) xuống 1,34% (AEKF), đồng thời vị trí RMSE tăng từ 2,11 m lên 3,43 m. Đây là phép đo khác với tổng quãng đường trong bảng.

Thí nghiệm gốc của Yang–He–Xu dùng dữ liệu định vị máy bay và mô hình quan sát ở mức vệ tinh. Mohamed–Schwarz dùng hệ INS/GPS tích hợp. Dữ liệu vị trí 2D trong phép replay này không cung cấp bộ quan sát gốc của hai thí nghiệm. Hai thí nghiệm gốc được ghi **chưa tái lập**. Bảng trên đo bản điều chỉnh vị trí 2D. [Yang–He–Xu](https://doi.org/10.1007/s001900000157) · [Mohamed–Schwarz](https://doi.org/10.1007/s001900050236)

### Đối chiếu thêm trên điện thoại PedROAM

Một lượt đi bộ ở Hong Kong ghi bằng hai Pixel 10 Pro cho 3.066 mốc chung tại 1 Hz. Hai bộ lọc của app đi qua cổng nhận điểm P01. Bốn bản lọc CV nhận tọa độ, thời gian và độ chính xác vị trí, dùng tham số giữ nguyên từ TU Wien với cửa sổ IAE 10 mẫu. Chấm cùng vị trí và cùng phép nối điểm trên các mốc chung của bốn đoạn đối chứng. Cột quãng đường là trung bình sai số tuyệt đối tính theo đoạn từ tọa độ tại các mốc chấm. Con số này có thể khác với độ dài tuyến hiển thị và số km app lưu. [Nguồn dữ liệu](https://github.com/IPNL-POLYU/PedROAM-Dataset#session-0423-pm-2026) · [Phép đo đến số km cuối và lệnh chạy](GPS_FROM_SENSOR_TO_SAVED_RESULT.md#pedroam--bản-ghi-điện-thoại-trong-khu-nhiều-nhà-cao-tầng)

| Phương pháp | RMSE vị trí | MAE vị trí | Sai số quãng đường nối mốc chung |
|---|---:|---:|---:|
| GPS thô | 16,09 m | 12,65 m | 8,28% |
| Fixed Alpha | 56,21 m | 40,20 m | 5,96% |
| P01+P02 AEKF | 16,45 m | 12,82 m | 6,40% |
| Kalman vận tốc không đổi (CV) | 16,19 m | 12,72 m | 8,78% |
| CV + IGG-III | 16,19 m | 12,72 m | 8,78% |
| CV + IAE | 16,10 m | 12,66 m | 8,37% |
| CV + IGG-III + IAE | 16,10 m | 12,66 m | 8,37% |

Bật riêng IGG-III cho cùng RMSE, MAE và sai số quãng đường như CV cơ sở. IAE giảm nhẹ RMSE so với CV nhưng sai số quãng đường vẫn cao hơn AEKF. Kết quả PedROAM chưa đủ để chọn IGG-III hoặc IAE thay AEKF mặc định.

### Đối chiếu bộ lọc với cùng điểm đầu vào P01

Phép thử trước cho các bản CV nhận fix vị trí trực tiếp. Phép thử này cấp cho cả AEKF và các bản CV đúng các fix P01 nhận, cùng độ chính xác đã điều chỉnh và cùng mốc đặt lại điểm neo. Mỗi phương án giữ vị trí riêng của mình khi P01 bỏ một fix. AEKF vẫn dùng tốc độ và hướng hợp lệ như trong app, còn CV chỉ dùng tọa độ, thời gian và độ chính xác vị trí. Giữ cửa sổ IAE 10 mẫu đã chọn trên Pixel 7 Pro. Báo RMSE vị trí gộp và sai số quãng đường nối cùng mốc trung bình theo đoạn. [Mã replay](../../tooling/benchmark/gps_saved_distance_replay_test.dart)

| Phương pháp | TU Wien Pixel 9a đi bộ, 767 mốc | TU Wien đạp xe, 2.113 mốc | PedROAM, 3.066 mốc |
|---|---:|---:|---:|
| GPS thô | 1,63 m / 9,09% | 5,15 m / 20,99% | 16,09 m / 8,28% |
| Fixed Alpha lịch sử | 7,21 m / 10,21% | 7,30 m / 12,90% | 56,21 m / 5,96% |
| P01+P02 AEKF | 2,15 m / 3,33% | 7,47 m / 12,29% | 16,45 m / 6,40% |
| P01 + CV | 1,62 m / 0,67% | 6,61 m / 7,68% | 16,21 m / 7,98% |
| P01 + CV + IGG-III | 1,62 m / 0,67% | 6,61 m / 7,68% | 16,21 m / 7,98% |
| P01 + CV + IAE | 1,61 m / 0,94% | 8,70 m / 9,17% | 16,14 m / 7,44% |
| P01 + CV + IGG-III + IAE | 1,61 m / 0,94% | 6,87 m / 7,20% | 16,14 m / 7,44% |

IGG-III riêng cho cùng kết quả với CV cả ba bộ. Trên bộ đạp xe, IGG-III giảm RMSE khi thêm vào IAE, còn RMSE của bản kết hợp vẫn cao hơn CV cơ sở. AEKF giảm sai số quãng đường tốt hơn ba bản CV trên PedROAM. Các phép đo này kiểm tra bản rút gọn từ tọa độ điện thoại. Thí nghiệm gốc của Yang–He–Xu dùng quan sát GNSS mức vệ tinh và Mohamed–Schwarz dùng INS/GPS. [Yang–He–Xu](https://doi.org/10.1007/s001900000157) · [Mohamed–Schwarz](https://doi.org/10.1007/s001900050236)

### Kiểm tra NIS của P02 theo Piché

Piché kiểm tra độ nhất quán của mô hình Kalman tuyến tính. Mục 3 công bố mô hình chuyển động, mô hình quan sát và các cấu hình nhiễu. Test chạy lại các phương trình 1, 7, 14 và 18–21 với 500 lần mô phỏng 100 bước cho mỗi cấu hình. Mỗi lần dùng dữ liệu mô phỏng mới từ seed đã ghi trong mã. Kết quả chấm tỷ lệ thống kê rơi ra ngoài khoảng chấp nhận; số từng bảng của tác giả phụ thuộc lần sinh nhiễu gốc. [Bài Piché](https://doi.org/10.1002/acs.2571) · [Bản tác giả](https://researchportal.tuni.fi/files/3250626/KFconsistency2015.pdf) · [Test](../../test/gnss_piche_consistency_benchmark_test.dart)

| NIS một quan sát, Bảng 1 | Trên ngưỡng trong bài | Trên ngưỡng, chạy lại |
|---|---:|---:|
| Nhiễu đúng giả định của bộ lọc | 3% | 2,49% |
| Nhiễu chuyển động gấp 10 | 27% | 26,23% |
| Nhiễu đo gấp 10 | 27% | 39,63% |

Bản tác giả ghi cửa sổ 5 mẫu trong Bảng 2 cùng khoảng 3,25–20,48. Hai cận đó khớp khoảng giữa 95% của phân phối chi bình phương 10 bậc tự do. Test thử cả hai cặp cận. Với nhiễu đúng giả định, tỷ lệ rơi dưới cận là 33,43% khi dùng cận đã in và 2,40% khi dùng cận 0,831–12,832 của 5 bậc tự do. Thử thêm cửa sổ 10 mẫu với cận đã in cho hai đuôi NIS ở trường hợp đúng mô hình là 2,38% và 2,11%. Diễn giải này vẫn cho tỷ lệ rơi dưới cận của thống kê posterior là 98,98%, khác 59% của Bảng 2. Với cửa sổ 5 và cận chi bình phương 5 bậc tự do, giá trị posterior đó là 66,95%. Bảng 2 **chưa tái lập theo số công bố**. Đối chiếu cả ba cách cho thấy đổi sang 10 mẫu chỉ làm cận in trong bài nhất quán với phân phối NIS khi mô hình đúng.

Gọi thẳng cổng NIS sản xuất của Aetron với 20.000 đầu vào 2D có tương quan và hiệp phương sai đã biết. Mọi giá trị NIS khớp phương trình 7 trong sai số tuyệt đối `1e-10`. Với cùng dữ liệu mô phỏng, phép kiểm tra hai phía của Piché đặt 476 điểm ở đuôi dưới và 465 ở đuôi trên. Hai ngưỡng trên của Aetron có lần lượt 968 và 10 điểm vượt. Đây là bằng chứng về công thức NIS và khác biệt cách dùng ngưỡng. Piché không mô tả bộ AEKF bốn trạng thái, tăng nhiễu khi rẽ hay đặt lại điểm neo của Aetron.

## Trong nhà và ngoài trời

Chạy lại hai bộ của app và các checkpoint CAP-ALSTM đã đóng băng. CIOD giữ riêng 13 phiên kiểm tra. HAR-PMD và ADVIO dùng kiểm tra ngoài tập huấn luyện. Cả hai bộ được chấm trên cùng các mốc theo thứ tự thời gian và từng điều kiện cảm biến. [CIOD](https://doi.org/10.17863/CAM.82668) · [Giao thức và kết quả IOD chi tiết](IOD_CROSS_PLATFORM_PUBLIC_REPLAY_20261128.md)

| Dữ liệu và cấu hình | Aetron Macro-F1 | CAP-ALSTM Macro-F1 |
|---|---:|---:|
| CIOD Android | 69,57% | 78,65% |
| CIOD iOS | 76,36% | 75,56% |
| HAR-PMD Android, giả định ban ngày | 54,42% | 41,55% |
| HAR-PMD cấu hình cảm biến iOS, giả định ban ngày | 48,46% | 36,71% |
| ADVIO iPhone 6s, bỏ vị trí và áp suất để khớp đầu vào | 19,95% | 42,60% |

Ở ADVIO, CAP-ALSTM đoán sai tất cả mẫu trong nhà. Với vị trí và áp suất được giữ lại, app đạt 85,79% Macro-F1. Đây là hai điều kiện đầu vào khác nhau. Bài CAP-ALSTM báo cáo accuracy trung bình 89,36% ở Bảng I với sáu tập con và cửa sổ 6 mẫu. Các checkpoint vừa replay dùng cách tách theo phiên của Aetron, cửa sổ 12 mẫu và HMM. Giao thức huấn luyện sáu tập con với 250 epoch của tác giả **chưa được tái lập** trong lượt chạy này. [Bài CAP-ALSTM, mục IV](https://dspace.networks.imdea.org/handle/20.500.12761/1607)

DeepIOD Android dùng cấu hình kênh rút gọn và trọng số của Aetron. Bài DeepIOD chỉ dẫn đến dữ liệu trong bài, chưa xác định được checkpoint tác giả tương ứng để rerun. MagIO gốc dùng từ trường theo cửa sổ trên thiết bị của nhóm tác giả. Đường iOS của Aetron dùng từ trường cùng các cảm biến khác, một MLP và bộ làm trơn xác suất HMM. Chưa tái lập các thử nghiệm thiết bị gốc của DeepIOD, MagIO và Zhu. [DeepIOD](https://doi.org/10.3390/s24165125) · [MagIO](https://doi.org/10.3390/mi9100534) · [Zhu](https://doi.org/10.3390/s19040786)

### CAP-ALSTM và SHAP theo Hình 4–5

Runner mới dùng tám cảm biến CIOD, cửa sổ sáu giây bước một giây, Adam 0,001, batch 512 và BCE không trọng số. Mỗi tập con theo thời gian gồm 590.000 dòng đầu để huấn luyện và 196.000 dòng sau để chấm. Hình 5 cho kích thước và khoảng dịch xấp xỉ. Runner chia sáu điểm bắt đầu đều từ 0 đến điểm cuối đủ dữ liệu của CSV. Giữ ranh giới phiên với `New_Recording`. Mỗi lượt lấy ngưỡng phân vị 99 và min-max từ riêng dữ liệu huấn luyện. Cửa sổ chấm thiếu mẫu sau lọc được bỏ. Dùng thứ tự batch xáo trộn với seed cố định, không dùng HMM. [Bài Bakirtzis, mục III–IV](https://api.repository.cam.ac.uk/server/api/core/bitstreams/b524fd65-e551-466b-8811-2c5f2106ce19/content) · [Dữ liệu CIOD](https://doi.org/10.17863/CAM.82668)

Hình 4 ghi kernel 1 cho hai lớp đầu và nhánh thường của ASPP, cùng lớp kernel 3 sau lớp hợp nhất. Đoạn văn ghi kernel 3 ở lớp đầu và nhánh thường. Bản cũ gần theo đoạn văn và có 84.737 tham số. Runner mới chọn Hình 4 và có 75.041 tham số PyTorch; bài báo ghi khoảng 74 nghìn. Đã chạy thử **3 epoch cho từng tập con**. Accuracy trung bình **85,77%**, Macro-F1 **83,94%**. Accuracy từng tập là 92,95%, 92,02%, 78,02%, 77,80%, 82,23%, 91,59%. Đây là kết quả kiểm tra quy trình. Bảng I công bố **89,36%** accuracy sau **250 epoch**. Chưa có ranh giới tập con, mã huấn luyện và trọng số nguyên bản để xác nhận hai kết quả đo cùng giao thức. [Runner](../../test/helpers/iod/replay_bakirtzis_protocol.py)

Theo phương trình 6, mỗi lượt tính đủ 256 tổ hợp cảm biến cho 32 cửa sổ đánh giá và 8 cửa sổ nền từ phần huấn luyện. Tổng đóng góp cộng dự đoán nền khớp xác suất trong nhà với sai số tối đa `3,34e-16`. RSRP có đóng góp tuyệt đối trung bình lớn nhất trong phép thử này. Đây là kiểm tra công thức trên mô hình dựng lại. Mô hình tám kênh không có đủ đầu vào trong bản iOS hiện tại. [Bài Bakirtzis, mục III-D](https://api.repository.cam.ac.uk/server/api/core/bitstreams/b524fd65-e551-466b-8811-2c5f2106ce19/content)

```sh
python test/helpers/iod/replay_bakirtzis_protocol.py \
  tooling/data/ciod/Data_Supporting_IOD_DL_MTSC_JIoT.csv --epochs 3
```

Lượt này chạy PyTorch 2.15.0 trên MPS. Bỏ `--epochs 3` để chạy 250 epoch mỗi tập theo cấu hình công bố. Dùng `--fold 0` đến `--fold 5` để chạy riêng từng tập.

## Đếm bước và độ dài bước

Đã biên dịch và chạy mã Java của tác giả Oxford ở commit `dfd079a2678c8d29adbba08de840367f4d4fcd41` trên cùng 12 bản ghi có 4.107 bước tham chiếu của dataset commit `922cc0d8511a7189f7a667d173c21e9472729603`. Benchmark đưa vào cùng ba trục gia tốc và mốc thời gian gốc. Accuracy là trung bình của `1 − |đếm − tham chiếu| / tham chiếu` theo bản ghi. [Mã Java của tác giả](https://github.com/Oxford-step-counter/Java-Step-Counter/tree/dfd079a2678c8d29adbba08de840367f4d4fcd41) · [Bài Salvi](https://ora.ox.ac.uk/objects/uuid%3Ab1b3cf44-8fa6-4866-9408-bb65129340a8)

| Oxford, cùng 12 bản ghi | Bước đếm | Accuracy | WAPE |
|---|---:|---:|---:|
| Java của tác giả, chạy lại | 4.224 | 93,12% | 6,89% |
| Số đếm tác giả đã lưu trong CSV | 4.220 | 93,36% | 6,65% |
| Aetron Oxford với bộ chặn bước giả tắt | 4.225 | 93,09% | 6,92% |
| Aetron Oxford với bộ chặn bước giả bật | 4.218 | 93,16% | 6,84% |

### Mã Oxford của tác giả trong luồng ghi đi bộ

`OxfordReferenceStepDetector` chuyển trực tiếp các bước xử lý của mã Java Oxford sang Dart để chạy trên Android và iOS. Harness đưa đúng timestamp nanô-giây và ba trục gia tốc thô có trọng lực vào cả hai bản. Bản Dart khớp số đếm Java ở từng bản ghi trong toàn bộ 12 bản ghi, tổng 4.224 bước. Phép đối chiếu này kiểm tra số bước trên mỗi bản ghi. Bản gốc xác nhận một bước khi đỉnh kế tiếp đủ cách xa, nên độ trễ xác nhận bước cuối phụ thuộc tín hiệu sau đó. [Mã tham chiếu Oxford](https://github.com/Oxford-step-counter/Java-Step-Counter/tree/dfd079a2678c8d29adbba08de840367f4d4fcd41)

Mục IV của Salvi công bố **93% ± 13%** trên 12 bản ghi xác nhận bằng điện thoại. Đo lại trên đúng 12 CSV Samsung S6, độ chính xác trung bình và độ lệch chuẩn mẫu của số bước trước cổng xác nhận là **93,36% ± 12,60%** ở cột do điện thoại tác giả ghi, **93,12% ± 12,62%** ở adapter Aetron bật nhánh tác giả, và **93,09% ± 12,54%** ở adapter mặc định. Cả hai nhánh Aetron dùng luồng cảm biến và chuyển timestamp sang microsecond của adapter ghi bước của app. Con số 93,16% là phép đo khác có thêm `StepMotionGate`. [Bài Salvi](https://ora.ox.ac.uk/objects/uuid%3Ab1b3cf44-8fa6-4866-9408-bb65129340a8) · [Test adapter](../../test/oxford_reference_step_detector_test.dart)

Kịch bản đứng yên 60 giây có lắc tay nhẹ và nhiễu mô phỏng của Aetron cho 109 bước ở bản Oxford gốc và 0 bước ở bộ đang dùng. Bộ xác nhận cụm bước bên ngoài vẫn nhận 109 bước khi chạy bản Oxford gốc với điều kiện không có GPS xác nhận đứng yên. Vì vậy bản gốc được nạp vào luồng ghi **Đi bộ** qua cờ chọn của bản thử. Adapter dùng thời gian tương đối tính từ đầu đoạn cảm biến và reset tại các điểm ngắt, còn thuật toán bên trong giữ cách tính của Java. [Kịch bản đứng yên](../../test/stationary_step_gating_test.dart)

Phép thử độc lập HAPT lấy 19 bản ghi 50 Hz từ 9 người trong danh sách kiểm tra do UCI cung cấp. Hai bộ đếm nhận cùng gia tốc thô từ điện thoại đeo hông và cùng một bản `StepMotionGate`, với nhịp phát sự kiện như adapter. Nhãn video chỉ dùng để chấm lúc phát bước. Bản hiện tại đếm 12 bước khi ngồi, 22 khi đứng và 58 khi nằm, tổng **92**. Bản Salvi đếm lần lượt 31, 34 và 84, tổng **149**. Có 2.264,3 giây thuộc ba tư thế. Mốc đổi tư thế và đoạn thiếu nhãn được bỏ khi chấm. Dataset không gắn nhãn từng bước đi bộ để so accuracy đếm bước. HAPT chỉ có một kiểu điện thoại ở hông. [Dữ liệu HAPT](https://doi.org/10.24432/C54G7M) · [Mã replay HAPT](../../test/oxford_hapt_held_out_benchmark_test.dart)

```sh
./run.sh --profile --dart-define=FLOWFIT_USE_OXFORD_REFERENCE_STEP_DETECTOR=true
```

Với HAPT, tải ZIP mã 341 từ UCI (SHA-256 `4ac4ae064227c07045a99551876b54d204837e995e298b6488559e209b3deb09`). Giải nén `RawData/acc_*`, `RawData/labels.txt` và `Test/subject_id_test.txt`. Chạy lại bằng `AETRON_HAPT_DATA=tooling/data/hapt/extracted flutter test --no-pub test/oxford_hapt_held_out_benchmark_test.dart`. [Kho UCI](https://archive.ics.uci.edu/dataset/341/smartphone+based+recognition+of+human+activities+and+postural+transitions)

### Xu trên cả 50 bản ghi của Bảng 5

Đã dựng một bản offline theo mục 2–3 và Bảng 1 của Xu. Bản chạy dùng FIR Hamming bậc 10 với tần số cắt 5 Hz, FFT/DFT 256 mẫu cập nhật mỗi giây, trung bình trượt 15 mẫu và cửa sổ tìm đỉnh biến thiên theo hướng dẫn. Giữ timestamp tác giả và dùng tần số thực trung bình của từng bản ghi. Khi bài không nêu cách xử lý biên, bản này lặp mẫu gần nhất cho hai bộ lọc, dùng ngưỡng 11,6 m/s² trước FFT đầu và chốt đỉnh đang chờ ở cuối bản ghi. Đầu vào không gồm số bước nhãn. Aetron chạy bộ đếm tương ứng với hoạt động trong thí nghiệm, trước StepMotionGate. [Bài Xu](https://doi.org/10.3390/rs14122926) · [25 bản giữ máy phẳng](https://github.com/jackleenotjackma/StepCountingData/tree/3da2d6e683f56e39eb74cda79eaa8ee93e033d6c) · [25 bản cầm máy tự do](https://github.com/jackleenotjackma/StepCountingData/tree/0b31ed58d5e591a6603fcad8471ed4799c3d0d7d) · [Mã benchmark](../../test/xu_published_step_benchmark_test.dart)

| 5 bản ghi mỗi nhóm | Bài báo, accuracy | Bản theo mô tả offline | Bộ đếm Aetron |
|---|---:|---:|---:|
| Đi chậm trên đường bằng | 99,56% | 95,58% | 87,68% |
| Đi thường trên đường bằng | 99,48% | 98,23% | 93,48% |
| Chạy trên đường bằng | 98,94% | 98,34% | 98,46% |
| Lên cầu thang | 98,46% | 95,02% | 95,36% |
| Xuống cầu thang | 98,52% | 92,09% | 93,68% |
| Trung bình cả 25 bản ghi | 98,99% | 95,85% | 93,73% |

Nhánh mặc định `constrain` chỉ chứa 25 bản ghi giữ máy phẳng. Nhánh `unconstrain` chứa đủ 25 bản ghi còn lại, gồm đi, chạy, đứng và đổi cách cầm máy trong cùng một lượt. Với các lượt hỗn hợp, mỗi bộ đếm Aetron xử lý trọn lượt. Không dùng nhãn vận động theo đoạn để đổi bộ đếm. Bản ghi số 3 có thêm cột độ lớn gia tốc, đã kiểm tra bằng căn bậc hai của tổng bình phương ba trục rồi chỉ dùng ba trục gốc. Bảng tính nhánh tự do ghi 180 bước cho người số 8, Bảng 5 ghi 171.

| 5 bản ghi tự do mỗi nhóm | Accuracy bài báo | Bản dựng offline, nhãn bảng tính | Aetron chế độ Đi bộ | Aetron chế độ Chạy bộ |
|---|---:|---:|---:|---:|
| Nhóm 1 | 99,00% | 79,04% | 88,43% | 94,52% |
| Nhóm 2 | 98,98% | 78,49% | 95,19% | 97,38% |
| Nhóm 3 | 98,10% | 92,05% | 29,48% | 98,13% |
| Nhóm 4 | 98,66% | 89,96% | 83,53% | 97,39% |
| Nhóm 5 | 97,02% | 86,13% | 72,78% | 96,94% |
| Trung bình 25 bản ghi | 98,35% | 85,13% | 73,88% | 96,87% |

Accuracy là trung bình theo bản ghi của `1 − |đếm − tham chiếu| / tham chiếu`. Dùng cả 25 nhãn từ Bảng 5 cho bản dựng tự do cho kết quả 84,85%. Kho tác giả có đủ dữ liệu và bảng thông tin, chưa tìm thấy mã xử lý gốc để đối chiếu cửa sổ, lọc biên và ngưỡng trước FFT đầu. Bản dựng chưa tái lập số công bố. Các số trong hai bảng là kết quả bộ đếm trước StepMotionGate. Riêng Group 3 giữ máy phẳng, A/B của StepMotionGate đạt 98,46% ở cả hai cấu hình. Replay trực tiếp bộ đếm mặc định và replay qua service cùng ghi 229 bước cho người số 11. Số 236 thuộc lượt lịch sử.

Với công thức Renaudin, chạy lại việc fit trên các người còn lại và chấm từng người được giữ riêng. So với tỷ lệ chiều cao cố định, MAE của độ dài bước trung bình giảm từ 9,51 xuống 8,61 cm trên 114 phiên đi bộ SLEDataset2 và từ 20,42 xuống 17,80 cm trên 84 phiên chạy máy RBDS. Riêng nhóm tốc độ 3,5 m/s của RBDS, MAE tăng từ 6,53 lên 12,15 cm. RBDS tính độ dài tham chiếu từ tốc độ băng chạy và nhịp bước đo bằng lực. Kết quả này kiểm tra việc áp dụng phương trình lên hai tập khác, với hệ số fit riêng theo tập. Mục 5 của bài dùng 12 người để fit và 10 người riêng để chấm bằng NavCube. Chưa có bản ghi NavCube và bộ hệ số fit gốc cần thiết để chạy đúng phép thử Bảng 2. [Bài Renaudin, phương trình 8](https://doi.org/10.3390/s120708507)

### Độ dài bước trên ULISS có mốc sải chân đồng bộ

Bộ ULISS V2.1 cung cấp sáu chuyến đi của hai người. IMU cầm tay ghi ở 200 Hz, còn thiết bị gắn chân ghi thời điểm và độ dài từng sải. Trên 1.502 sải có đủ đầu vào, nhịp tham chiếu là hai bước chia cho thời gian sải và độ dài một bước là một nửa chiều dài sải. Điểm chấm chỉ lấy mẫu cảm biến đã đến tại thời điểm đối chứng. Dùng cửa sổ phổ 2,56 giây như phép fit SLEDataset2 và ngưỡng 1,4 Hz của phương trình 11. Giữ hệ số SLEDataset2 và điều kiện nhận nhịp của Aetron, không huấn luyện lại trên ULISS. [Dữ liệu ULISS](https://doi.org/10.57745/ZCBIIB) · [Bài Renaudin](https://doi.org/10.3390/s120708507) · [Mã replay](../../test/renaudin_uliss_benchmark_test.dart)

| Nguồn nhịp bước và phương án độ dài | Sai số nhịp bước MAE | Sai số độ dài bước MAE |
|---|---:|---:|
| Oxford, cổng xác nhận bước và cửa sổ nhịp 6 s của Aetron | 19,23 bước/phút | 10,95 cm |
| Phổ gia tốc và ngưỡng phương trình 11, cùng hệ số độ dài bước của app | 7,64 bước/phút | 10,12 cm |
| Độ dài mặc định theo chiều cao khi thiếu nhịp | — | 9,54 cm |

Các hàng dùng cùng mốc sải. Cả hai bản thích ứng đều dùng độ dài mặc định tại mốc nhịp nằm ngoài miền áp dụng. Nhịp theo phổ giảm sai số nhịp ở bộ này. Phép đo độ dài vẫn nghiêng về phương án mặc định theo chiều cao. Phép thử đo từng bước với thiết bị ULISS, chưa tái lập sai số tổng quãng đường 5,7% và 4,2% của Bảng 2 trên NavCube. Luận văn Susi chương 5 xác nhận thiết kế 12 người để fit và 10 người riêng để kiểm tra, phần liên quan vẫn thiếu hệ số số học và bản ghi gốc. [Luận văn Susi](https://doi.org/10.11575/PRISM/26254)

### Brajdic–Harle trên dữ liệu của tác giả và Oxford độc lập

Bộ Cambridge có 132 tệp gia tốc của 27 người. Ghép theo mã lượt và cách đeo được 131 tệp có nhãn đi bộ và 117 tệp có thêm số bước, tổng 9.122 bước đối chứng. Bài báo chấm số bước trên 80 bản ghi. Gói công khai gán số bước theo mã lượt, có thể dùng cho nhiều thiết bị trong cùng lượt, và thiếu danh sách chính xác của 80 bản ghi được chọn. Vì vậy phép chạy sử dụng toàn bộ bản ghi có thể ghép nhãn. [Bài Brajdic–Harle](https://doi.org/10.1145/2493432.2493449) · [Bộ dữ liệu Cambridge](https://doi.org/10.17863/CAM.12982) · [Mã benchmark](../../test/brajdic_harle_paper_benchmark_test.dart)

WPD làm mượt độ lớn của gia tốc bằng trung bình tâm 0,31 giây và chọn đỉnh mạnh nhất trong cửa sổ tâm tổng 0,59 giây, theo thông số Bảng 4. Chạy thêm cách hiểu 0,59 giây là bán kính loại các đỉnh lân cận theo câu mô tả khoảng cách tối thiểu trong bài. Hai cách cho sai số tuyệt đối trung vị khác nhau nhiều trên Cambridge, lần lượt 2,17% và 44,19%. Với cách cửa sổ tổng, sai số có dấu trung vị là +1,43%. Bài công bố độ lớn sai số trung vị khoảng 1,3% trên 80 bản ghi. Với STD_TH của Bảng 3 (0,8 giây, 0,60 m/s²), tỷ lệ mẫu sai trung vị đo trên toàn bộ bản ghi là 24,07%, so với nhận xét dưới 2% của bài trên tập tác giả chấm. README yêu cầu bỏ các dao động đầu/cuối nhưng gói công khai thiếu mốc cắt riêng cho phần này. Kết quả **chưa tái lập đúng giao thức và số công bố**.

| Bộ đếm, sai số tuyệt đối có trọng số | Cambridge, 117 đoạn đi bộ có nhãn bước | Oxford, 12 bản ghi độc lập | Bước báo trên 60 s đứng yên mô phỏng |
|---|---:|---:|---:|
| WPD cửa sổ tổng 0,59 s | 4,13% | 3,70% | 115 |
| STD_TH và WPD, phương án kết hợp thử offline | 3,39% | 2,63% | 0 |
| OxfordStepDetector mặc định, trước StepMotionGate | 17,02% | 6,92% | 0 |
| Oxford Java chuyển sang Dart | 17,83% | 6,89% | 109 |

Phương án kết hợp chỉ nhận đỉnh khi STD_TH nhận diện đang đi. Nó chạy trên toàn bộ bản ghi Cambridge, không nhận nhãn làm đầu vào. Trên 131 bản ghi có nhãn đi bộ, phương án kết hợp báo 2.065 bước ngoài khoảng được gắn nhãn đi, OxfordStepDetector báo 1.717. Con số này gồm các dao động đầu/cuối có trong tệp và chưa đánh giá cả StepMotionGate của app. Cả hai phương án từ Brajdic–Harle chỉ chạy offline. Chưa đủ bằng chứng để đưa vào luồng đếm bước mặc định.

## Kiểm tra công thức chặn đứng yên của Skog

OpenShoe công khai mã `src/MV.m` và `square2.mat` ở commit `fa386021cc9f86de97d84a9e1ee371e88c46dae3`. Phép tính của Skog Eq. 13 lấy bình phương độ lệch véc-tơ gia tốc ba trục quanh véc-tơ trung bình và chia cho phương sai nhiễu. Oxford của app lấy phương sai của một giá trị độ lớn cho mỗi mẫu. Xu lấy phương sai sau khi lọc các độ lớn. Ví dụ một cảm biến xoay mà giữ nguyên độ lớn gia tốc có phương sai bằng 0 theo cách tính độ lớn, trong khi công thức Skog vẫn phát hiện thay đổi ba trục. [Bài Skog](https://doi.org/10.1109/TBME.2010.2060723) · [Mã và dữ liệu OpenShoe](https://github.com/hcarlsso/ZUPT-aided-INS/tree/fa386021cc9f86de97d84a9e1ee371e88c46dae3)

Replay Python tính trực tiếp hai công thức từ cùng 8.687 véc-tơ ở 250 Hz. Trong 8.685 cửa sổ 3 mẫu, hai công thức khác quyết định 533 lần với cùng ngưỡng phương sai thô 0,01 (m/s²)². Cửa sổ một giây và ngưỡng 0,36 (m/s²)² khác 1.365 trên 8.438 cửa sổ. Hai ngưỡng ở đây phục vụ đối chiếu số học. Thiếu nhãn đứng yên theo mẫu, và cảm biến gắn chân khác tư thế điện thoại cầm tay. Phép thử không chấm accuracy của Skog và không chạy chuỗi lọc riêng của Xu. Mã và luận văn gọi đúng cổng app là phương sai độ lớn gia tốc. [Mã replay](../../test/helpers/benchmark/openshoe_mv_replay.py)

## Vẽ đoạn mất GPS

Phương pháp số mục 4 của Fritsch–Carlson dùng đạo hàm Bessel ba điểm, ràng buộc S2 và một độ dốc chung tại mỗi nút. Phép tính độc lập dùng dữ liệu Hình 4d để kiểm tra đoạn đầu phẳng, đi qua các nút, đơn điệu trong mỗi khoảng và có đạo hàm liên tục. Engine Aetron cho kết quả khớp phép tính đó trong sai số làm tròn 0,00001 m ở mọi mốc RTK được chấm. [Bài Fritsch–Carlson](https://doi.org/10.1137/0717021) · [Test và replay](../../test/fritsch_carlson_paper_benchmark_test.dart)

| Phương pháp trên cùng đầu mút và mốc ẩn | Đi bộ, RMSE / MAE (2.150 mốc) | Đạp xe, RMSE / MAE (1.105 mốc) |
|---|---:|---:|
| Fritsch–Carlson S2 trong engine Aetron | 2,116 / 1,888 m | 4,481 / 3,568 m |
| Hermite động học trước đây của Aetron | 2,125 / 1,893 m | 4,488 / 3,572 m |
| Nối thẳng | 2,108 / 1,881 m | 4,448 / 3,553 m |

Fritsch–Carlson S2 được bật mặc định ở bước hoàn tất buổi tập trong mã app. Test gọi bước lưu mặc định và kiểm tra quãng đường, tốc độ, năng lượng cùng tuyến GPS đã lọc. Các điểm nội suy được lưu riêng để vẽ những khoảng mất GPS ngắn đủ điều kiện. Nối thẳng có RMSE thấp nhất trong cả hai bộ, chênh dưới 4 cm so với S2. S2 được chọn để vẽ đoạn nối trơn theo công thức công bố. Đây là replay dữ liệu thu sẵn, chưa đo chuyến đi mới bằng bản app đã cài lên điện thoại. Nghiên cứu Czerwiński dựng tuyến tham chiếu từ những lượt ghi lại cùng lộ trình. Gói bổ sung chứa một PDF bảng và hình, thiếu dấu vết GPS thô của các lần ghi, nên phép thử đó chưa tái lập. [Tệp bổ sung](https://mdpi-res.com/d_attachment/applsci/applsci-16-08972/article_deploy/applsci-16-08972-s001.zip) · [Dữ liệu đi bộ](https://doi.org/10.48436/y6gxm-6mg51) · [Dữ liệu đạp xe](https://doi.org/10.48436/0g1we-dm372) · [Bài Czerwiński](https://doi.org/10.3390/app16188972)

## Nối quãng mất GNSS bằng PDR

### Sửa phép thử TU Wien

Bản replay trước đọc tốc độ ở chính các mẫu GPS bị che rồi dùng giá trị này làm tốc độ đại diện cho bước chân. Kết quả 5,10 m vì vậy đánh giá một phép thử còn thấy thông tin từ GPS trong đoạn mất. Bản chạy lại giữ tốc độ giả định cố định 1,35 m/s suốt đoạn và thêm phương án tiếp tục theo vận tốc ước lượng trước đoạn mất. Trên cùng 224 mốc RTK, RMSE vị trí là 8,11 m khi giữ vị trí, 4,46 m khi tiếp tục theo vận tốc cũ và 5,52 m với tốc độ đi bộ cố định. TU Wien thiếu mốc bước đồng bộ và phép thử này không đo PDR thực từ gia tốc. [Mã replay TU Wien](../../tooling/benchmark/sdd08_unified_ablation_test.dart)

### Replay với IMU và quỹ đạo gắn chân trên ULISS

Sáu bản ghi ULISS V2.1 có IMU cầm tay 200 Hz và quỹ đạo tham chiếu gắn chân trong hệ Bắc–Đông, đồng bộ theo GPS time-of-week. Trích 1.945 fix UBX NAV-PVT hợp lệ, có khoảng cách thông thường 1 giây giữa hai fix vị trí. Ở mỗi mốc 60 giây, chọn fix đầu tiên trong vòng 1 giây và che các fix đến hết 10 giây tiếp theo. Chỉ chấm các đoạn có đủ quỹ đạo tham chiếu, IMU và fix để che. Sáu bản ghi đóng góp 28 đoạn, tổng 280 mốc chấm. [Dữ liệu tác giả ULISS](https://doi.org/10.57745/ZCBIIB) · [Mã tách NAV-PVT](../../test/helpers/benchmark/prepare_uliss_nav_pvt.py) · [Mã replay](../../test/uliss_pdr_outage_benchmark_test.dart)

Ba phương án bắt đầu từ cùng vị trí do bộ lọc ước lượng ngay trước đoạn mất. Phương án PDR lấy nhịp từ bộ đếm Oxford, cổng xác nhận bước và cửa sổ nhịp Aetron, dùng công thức độ dài bước đang có rồi giữ hướng cuối ước lượng từ GNSS. Mọi fix, tốc độ và hướng GNSS trong đoạn che đều bị loại khỏi đầu vào. Quỹ đạo gắn chân chỉ dùng để chấm dịch chuyển tính từ đầu đoạn. Đo quãng đường bằng tổng các đoạn nối mốc 1 Hz để cả ba phương án cùng được chấm như nhau.

| Phương án | RMSE / MAE dịch chuyển | RMSE điểm cuối sau 10 s | MAE quãng đường trong đoạn |
|---|---:|---:|---:|
| Giữ vị trí cuối | 8,01 / 6,93 m | 12,85 m | 12,76 m |
| Tiếp tục theo vận tốc trước khi mất GNSS | 5,91 / 3,16 m | 9,62 m | 2,53 m |
| PDR Aetron từ gia tốc kế | 4,80 / 3,22 m | 7,84 m | 2,77 m |
| PDR với hướng quay từ con quay hồi chuyển | 4,11 / 2,77 m | 6,41 m | 2,77 m |

PDR giảm RMSE dịch chuyển gộp khoảng 19% so với tiếp tục theo vận tốc cũ. RMSE giảm ở 3/6 bản ghi và tăng ở 3 bản còn lại. MAE dịch chuyển và MAE quãng đường đều cao hơn phương án vận tốc cũ. Đây là độ trôi tương đối trong đoạn che, trên thiết bị ULISS cầm tay của hai người. Thử nghiệm gốc của Rehman cần dữ liệu điện thoại và đối chứng SBG tương ứng. `UnifiedBayesianEstimator` hiện phục vụ benchmark. [Bài Rehman](https://doi.org/10.1134/S2075108720020054)

Nhánh mới dùng cùng độ dài bước và nhịp bước rồi áp dụng phần tính đổi hướng của Rehman, phương trình 7–8. Tại đầu đoạn, hướng lấy từ GNSS trước khi che. Phép chạy xấp xỉ phương thẳng đứng từ một giây gia tốc trước đoạn mất và tích phân vận tốc góc quanh phương này. RMSE giảm ở 4/6 bản ghi so với PDR giữ hướng. Sai số quãng đường vẫn 2,77 m vì hai bản dùng cùng tốc độ. Thí nghiệm này kiểm tra riêng hướng bằng dữ liệu độc lập, chưa tái lập bộ EKF năm trạng thái và các lượt có SBG/u-blox của bài. [Toàn văn Rehman, mục 1–3](https://www.elektropribor.spb.ru/upload/medialibrary/841/91_108_Rekhman.pdf) · [Dữ liệu ULISS](https://doi.org/10.57745/ZCBIIB)

## Ghép đường Newson–Krumm trên Seattle

Dữ liệu Microsoft có 7.531 fix GPS, 158.167 cạnh đường và tuyến đối chứng 576 lượt cạnh có hướng. Bản đọc cũ coi mã nút ở hai ô bản đồ là hai nút rời, dù hai đầu cạnh trùng tọa độ tuyệt đối. Quy tắc mới nối các cặp nút trùng tọa độ có hai tiền tố ô khác nhau, giữ riêng các nút trong cùng ô và nhóm có hơn hai nút. Quy tắc dùng toàn bộ đồ thị, không dùng tuyến đối chứng để nối. Nó hợp nhất 3.007 cặp và giảm số mối nối bị đứt trên tuyến đối chứng từ 14 xuống 0. Phép đếm loại cả các cạnh chỉ chạm đầu nút mà không đi trên cạnh. [Nguồn Microsoft](https://www.microsoft.com/en-us/research/publication/hidden-markov-map-matching-noise-sparseness/) · [Mã replay](../../test/helpers/benchmark/newson_krumm_seattle.ts)

| Nhịp | Bài báo | Bản replay trước sửa, β = 6 m | Sau sửa, β = 6 m | Sau sửa, β ≈ 0,1544 m từ Hình 5 |
|---|---:|---:|---:|---:|
| 1 s | 0% | 8,51% | 1,14% | 0,54% |
| 30 s | 0,11% | 13,92% | 2,78% | 13,94% |

Mỗi lượt sau sửa cho một tuyến liền mạch. Ở 1 s, cả hai cấu hình đi qua đủ các cạnh đối chứng theo số lượt, còn cạnh thừa. Bản β = 6 m ở 30 s ghép đủ 239 mẫu giữ lại. Giá trị 0,1544 m được tính từ hệ số góc của log mật độ trên 16 điểm đầu của đường mũ vẽ trong PDF Hình 5. Dùng chung giá trị đó ở 30 s là phép kiểm tra độ nhạy. Bộ công khai thiếu cặp fix–cạnh được gán bằng tay, nên chưa hiệu chuẩn được β theo đúng phương trình 6 cho từng nhịp như mục 5.2. Phép thử **chưa tái lập hai số công bố**. Worker production báo ghép đường chưa khả dụng. [Bài Newson–Krumm, mục 4–6](https://www.microsoft.com/en-us/research/wp-content/uploads/2016/12/map-matching-ACM-GIS-camera-ready.pdf)

Lượt đối chiếu mới chọn cạnh gần nhất rồi tìm đường có hướng giữa các cạnh, dùng cùng dữ liệu, nhịp và quy tắc nối làm mốc so. Sai tuyến là **17,72% ở 1 s** và **2,68% ở 30 s**, so với **1,14%** và **2,78%** của HMM β = 6 m. Chấm thêm độ dài chuỗi cạnh trùng nhau theo đúng hướng và thứ tự. Điểm số không đổi trên sáu cấu hình Seattle, và test nhân tạo xác nhận thước đo này nhận ra vòng lặp sai thứ tự. Chưa có đồ thị đường đã kiểm chứng cho địa bàn sử dụng của Aetron. [Mã và cách chấm](../../test/helpers/benchmark/newson_krumm_seattle.ts) · [Nguồn Microsoft](https://www.microsoft.com/en-us/research/publication/hidden-markov-map-matching-noise-sparseness/)

## MET và nén tuyến

Các giá trị của 35 mã MET đang dùng (9 đi bộ, 19 chạy, 7 đạp xe) được so với bảng Compendium chính thức ở 38 điểm đầu vào. Dart và Deno đều chọn mã chạy chậm **12026, 3,3 MET** ở 2,6, 3,2 và 3,7 mph. Trước sửa cả hai trả **12028, 6,5 MET**. Công thức chốt của worker cho **231 kcal** ở 3,2 mph với người nặng 70 kg trong 1 giờ chuyển động. Trong khoảng trống trước mã 12028, quy tắc dải gần nhất của app đặt ranh giới ở trung điểm 3,85 mph. Ngoài dải công bố, việc chọn dải vẫn là quy tắc ứng dụng. Phép kiểm tra dùng giá trị tra bảng, chưa có phép đo calo thực tế. [Đi bộ](https://pacompendium.com/walking/) · [Chạy](https://pacompendium.com/running/) · [Đạp xe](https://pacompendium.com/bicycling/) · [Dữ liệu đối chiếu](../../test/helpers/benchmark/compendium_2024_rows.json)

Google Encoded Polyline được đối chiếu bằng chuỗi mẫu của Google và các test encode/decode với các mức độ chính xác khác nhau. Các số giảm kích thước đo trên dữ liệu benchmark. Luồng lưu và đồng bộ hiện gửi các đoạn tọa độ JSON. [Đặc tả Google](https://developers.google.com/maps/documentation/utilities/polylinealgorithm) · [Test Dart](../../test/polyline_compression_service_test.dart) · [Mã đồng bộ](../../lib/features/workout/data/datasources/remote/workout_remote_datasource.dart)

Bản iOS 1.0.1 build 3 dùng bộ mã Google cho bản sao tuyến hiển thị trong Isar sau khi nhận kết quả đã chốt từ backend. Mức chính xác của bản sao là sáu chữ số thập phân. Dữ liệu gốc, quãng đường, tuyến tái tạo có nhãn từng điểm và định dạng JSON trên Supabase giữ nguyên. Test Isar kiểm tra dữ liệu cũ, phiên còn chờ đồng bộ và cập nhật lặp. Test dữ liệu dưới đây gọi cùng bộ mã lưu đệm trên tuyến xuất từ replay. Số byte đo chuỗi UTF-8, không gồm phần điều phối lưu trữ Isar. [Mã lưu đệm](../../lib/features/workout/data/local/schema/local_workout.dart) · [Test Isar](../../test/workout_repository_sync_ownership_test.dart)

| Dữ liệu | Tọa độ | JSON → bản sao nén | Giảm kích thước | Lệch vị trí lớn nhất |
|---|---:|---:|---:|---:|
| TU Wien đi bộ, 10 đoạn | 721 | 36.641 → 2.330 byte | 93,64% | 0,065 m |
| PedROAM đi bộ, 4 đoạn | 1.507 | 77.463 → 4.357 byte | 94,38% | 0,074 m |

Đặt `AETRON_ROUTE_REPLAY_RESULTS` bằng đường dẫn JSON đầu ra của replay rồi chạy `flutter test --no-pub test/polyline_local_cache_public_benchmark_test.dart`. [Lệnh tạo JSON replay](GPS_FROM_SENSOR_TO_SAVED_RESULT.md#chạy-lại-phép-replay-quãng-đường)

Chạy trực tiếp `src/index.ts` từ [Google Maps JS Polyline Codec, commit `d0b4f42f`](https://github.com/googlemaps/js-polyline-codec/tree/d0b4f42f6409d7e4d68f317578cf23c61c5ed939). Ở precision 6, toàn bộ chuỗi mà hàm lưu đệm Aetron thực sự tạo cho 14 đoạn TU Wien/PedROAM, gồm 2.228 tọa độ, khớp từng ký tự với mã Google. Mỗi lần chạy truyền cùng tệp replay cho hai bên.

```sh
deno run --allow-read test/helpers/benchmark/google_polyline_reference.ts \
  "$google_codec/src/index.ts" "$route_replay_json" > "$google_reference_json"
AETRON_GOOGLE_POLYLINE_JSON="$google_reference_json" \
  AETRON_ROUTE_REPLAY_RESULTS="$route_replay_json" \
  flutter test --no-pub test/polyline_local_cache_public_benchmark_test.dart
```

## Chạy lại

Các bộ dữ liệu và checkpoint thử nghiệm nằm trong các thư mục nghiên cứu cục bộ, có thể tải theo nguồn đã dẫn. Chạy từ thư mục gốc dự án với Flutter trong `PATH`.

```sh
AETRON_STAGA_CSV=tooling/data/staga/staga_gps_aggregated.csv \
  flutter test --no-pub test/staga_published_stop_benchmark_test.dart

flutter test --no-pub tooling/benchmark/sdd02_sdd03_gnss_eval_test.dart \
  tooling/benchmark/sdd02_sdd03_snappergps_eval_test.dart

AETRON_CIOD_CSV=tooling/data/ciod/Data_Supporting_IOD_DL_MTSC_JIoT.csv \
  AETRON_HAR_PMD_EPOCHS=tooling/data/har_pmd/public_iod_epochs.csv \
  AETRON_ADVIO_EPOCHS=tooling/data/advio/public_iod_epochs.csv \
  flutter test --no-pub test/iod_cross_platform_public_benchmark_test.dart

# Dùng checkout Oxford DataSet và StepCountingData đúng commit tại hai đường dẫn
# cục bộ mà script đọc nếu chạy A/B cadence và đếm bước.
flutter test --no-pub tooling/step_benchmark/run_step_gate_and_cadence_ab_test.dart
AETRON_XU_DATA=tooling/data/xu_step_counting_20261118 \
  AETRON_XU_UNCONSTRAINED_DATA=tooling/data/xu_step_counting_unconstrain \
  flutter test --no-pub test/xu_published_step_benchmark_test.dart
```

SHA-256 của CSV STAGA đã dùng là `7a712216959121a31c3cbd144e5b389a2303be34f97491bada3f12eaaf9105df`. File JSON mặc định được ghi vào `tooling/benchmark/results/staga_published_stop_benchmark.json`. Phần IOD ghi ba JSON vào `tooling/benchmark/results/iod_public_replay/`. [Tạo dữ liệu đầu vào IOD](IOD_CROSS_PLATFORM_PUBLIC_REPLAY_20261128.md#appendix-a-reproduction-and-artifact-identity)

Chạy bản Spang gốc trên cùng STAGA CSV bằng Python 3.11. Có thể thêm `--comparison-slice` để chấm riêng 20.000 mẫu dùng trong bảng A/B của app.

```sh
spang_source=$(mktemp -d)
git clone https://github.com/RGreinacher/Stop-Go-Classifier.git "$spang_source"
git -C "$spang_source" checkout 8cb9b70694e353e6bad6e78c46cdb5c20d27e51d
for mode in gps motion; do
  args=()
  if [ "$mode" = motion ]; then args+=(--motion); fi
  uv run --python 3.11 --with numpy==1.26.4 --with pandas==1.5.3 \
    --with scipy==1.11.4 --with geopandas==0.14.4 python \
    test/helpers/benchmark/staga_author_replay.py "$spang_source" \
    tooling/data/staga/staga_gps_aggregated.csv "${args[@]}"
done
```

Với Xu, tải cả hai nhánh và dùng đúng commit ghi cạnh liên kết dữ liệu ở trên.

```sh
mkdir -p tooling/data
git clone --branch constrain --single-branch https://github.com/jackleenotjackma/StepCountingData.git \
  tooling/data/xu_step_counting_20261118
git -C tooling/data/xu_step_counting_20261118 checkout 3da2d6e683f56e39eb74cda79eaa8ee93e033d6c
git clone --branch unconstrain --single-branch https://github.com/jackleenotjackma/StepCountingData.git \
  tooling/data/xu_step_counting_unconstrain
git -C tooling/data/xu_step_counting_unconstrain checkout 0b31ed58d5e591a6603fcad8471ed4799c3d0d7d
```

Với Java 16 trở lên, tải mã Oxford đúng commit rồi biên dịch các lớp gốc cùng adapter đọc CSV của benchmark.

```sh
oxford_source=$(mktemp -d)
classes=$(mktemp -d)
git clone https://github.com/Oxford-step-counter/Java-Step-Counter.git "$oxford_source"
git -C "$oxford_source" checkout dfd079a2678c8d29adbba08de840367f4d4fcd41
javac -d "$classes" "$oxford_source"/src/main/java/uk/ac/ox/eng/stepcounter/*.java \
  test/helpers/benchmark/OxfordPaperReplay.java
oxford_data=$(mktemp -d)
git clone https://github.com/Oxford-step-counter/DataSet.git "$oxford_data"
git -C "$oxford_data" checkout 922cc0d8511a7189f7a667d173c21e9472729603
oxford_traces="$oxford_data/validation"
java -cp "$classes" OxfordPaperReplay "$oxford_traces" > "$classes/oxford_java.csv"
AETRON_OXFORD_TRACES="$oxford_traces" AETRON_OXFORD_JAVA_CSV="$classes/oxford_java.csv" \
  flutter test --no-pub test/oxford_reference_step_detector_test.dart
```

Để chạy phép thử Brajdic–Harle, dùng cùng thư mục Oxford và CSV ở trên. Tệp Cambridge gốc có MD5 `e745f874cf15e15e5a3c0141b296647c`.

```sh
brajdic_data=$(mktemp -d)
curl -fsSL --retry 3 \
  https://www.repository.cam.ac.uk/bitstreams/e0f7852d-16ea-4bfa-8805-d8e111aef593/download \
  -o "$brajdic_data/ubicomp13.tar.gz"
tar -xzf "$brajdic_data/ubicomp13.tar.gz" -C "$brajdic_data"
AETRON_BRAJDIC_DATA="$brajdic_data/ubicomp13" \
  AETRON_OXFORD_TRACES="$oxford_traces" AETRON_OXFORD_JAVA_CSV="$classes/oxford_java.csv" \
  flutter test --no-pub test/brajdic_harle_paper_benchmark_test.dart
```

Hai lệnh Renaudin dưới đây dùng NumPy và SciPy. SLEDataset2 ở commit `6b8a8d475e6984b4d2744ff31fe4ad254cf76896`. RBDS dùng dữ liệu lực và bảng thông tin người tham gia. [SLEDataset2](https://github.com/repositoryadmin/SLERepository/tree/6b8a8d475e6984b4d2744ff31fe4ad254cf76896) · [RBDS](https://doi.org/10.7717/peerj.3298). Chúng xuất kết quả cho từng bộ vào thư mục được chỉ định.

```sh
results=$(mktemp -d)
python3 tooling/benchmark/renaudin_step_length_replay.py \
  --data tooling/data/sle_research_2026/SLEDataset2 --out "$results/walking"
python3 tooling/benchmark/renaudin_running_rbds.py \
  --data tooling/data/rbds_research_2026 --out "$results/running"
```

Phép thử P03 và bộ ước lượng PDR dùng cây thư mục TU Wien đã chuẩn hóa: `Pixel_7_Pro` và `Pixel_9a`, mỗi thiết bị có `dataset_31` đến `dataset_35`. Mỗi tuyến chứa `raw_gps.csv` và `truth.csv`. GPS dùng mốc UTC GNSS. File RTK giữ nhãn chất lượng gốc để benchmark chọn `GNSSPhaseMeasuredRTK`. [Quy trình đồng bộ TU Wien](P01_P02_ACTIVE_RUNTIME_20261118.md). Bộ SnapperGPS có thể lấy bằng script phiên bản trong repo.

```sh
python3 tooling/benchmark/download_snappergps_cycling.py
TU_WIEN_DATA=tooling/data/tu_wien_scientific \
TU_WIEN_CYCLING_DATA=tooling/data/tu_wien_scenarios_20261117/bike_latest \
SNAPPER_CYCLING_DATA=tooling/data/snappergps_cycling_20261119 \
  flutter test --no-pub test/fritsch_carlson_paper_benchmark_test.dart \
  tooling/benchmark/gnss_p01_p02_active_replay_test.dart \
  tooling/benchmark/cycling_snappergps_replay_test.dart \
  tooling/benchmark/sdd08_unified_ablation_test.dart
```

Lấy dữ liệu ULISS V2.1 từ Dataverse. Archive có MD5 `58f6ec6c40cc9feaf3b43d8bdea14184`. Giải nén cả hai tệp theo người bên trong archive để thấy sáu thư mục `TEST_01`–`TEST_06`.

```sh
uliss_data=$(mktemp -d)
curl -fsSL --retry 3 https://entrepot.recherche.data.gouv.fr/api/access/datafile/163262 \
  -o "$uliss_data/ULISS.7z"
bsdtar -xf "$uliss_data/ULISS.7z" -C "$uliss_data"
for archive in "$uliss_data"/Geoloc_ds022023/S?.7z; do
  bsdtar -xf "$archive" -C "$uliss_data/Geoloc_ds022023"
done
AETRON_ULISS_DATA="$uliss_data/Geoloc_ds022023" \
  flutter test --no-pub test/renaudin_uliss_benchmark_test.dart
uv run --with pyubx2==1.4.1 python test/helpers/benchmark/prepare_uliss_nav_pvt.py \
  "$uliss_data/Geoloc_ds022023" "$uliss_data/nav_pvt"
AETRON_ULISS_DATA="$uliss_data/Geoloc_ds022023" AETRON_ULISS_PVT="$uliss_data/nav_pvt" \
  flutter test --no-pub test/uliss_pdr_outage_benchmark_test.dart
```

Với bộ gốc Seattle và OpenShoe, chạy từ thư mục gốc dự án.

```sh
seattle=$(mktemp -d)
msr_source=https://www.microsoft.com/en-us/research/wp-content/uploads/2017/07
for name in gps_data.txt road_network.zip ground_truth_route.txt; do
  curl -fsSL "$msr_source/$name" -o "$seattle/$name"
done
unzip -p "$seattle/road_network.zip" road_network.txt > "$seattle/road_network.txt"
deno run --allow-read="$seattle" test/helpers/benchmark/newson_krumm_seattle.ts "$seattle"

openshoe=$(mktemp -d)
git clone https://github.com/hcarlsso/ZUPT-aided-INS.git "$openshoe"
git -C "$openshoe" checkout fa386021cc9f86de97d84a9e1ee371e88c46dae3
uv run --no-project --with scipy==1.17.1 python \
  test/helpers/benchmark/openshoe_mv_replay.py "$openshoe/square2.mat"
```

| File | SHA-256 |
|---|---|
| `gps_data.txt` | `d68a05a15564d961c0a0a4f2e905362e9dd86772ece98cc0b6835cf41d705bf6` |
| `road_network.zip` | `6e561e0bb347f463244718cc60a1ae6720de3eaad88bd12d0474d7707d71ccaa` |
| `ground_truth_route.txt` | `539c380d20e11d71bbf4ad14d54e0377fd583ed545546fdfc9a910e3f7ea1ef9` |
| `square2.mat` | `b146a4bc48fee7d9be565e40e68fadfd3065e32cf649da4131aeba578fab032d` |

```sh
flutter test --no-pub test/workout_data_consistency_test.dart
deno test --allow-env --allow-net --allow-read \
  backend/supabase/functions/deterministic-finalize-worker/index_test.ts \
  backend/supabase/functions/route-correction-worker/
```

## Kiểm tra phần mềm

`flutter analyze --no-pub` sạch. Suite Flutter không cần dữ liệu ngoài đạt 808 test và 3 bỏ qua. Lượt đóng gói iOS chạy thêm replay HAPT và hai phép đo nén tuyến với TU Wien/PedROAM. Bản release 1.0.1 build 3 đã kiểm tra chữ ký trong gói IPA. Các lượt trước chạy lại PDR TU Wien/ULISS, chốt quãng đường trên PedROAM và TU Wien đi bộ, 25 test backend Deno, test dữ liệu Xu, mô phỏng Piché, bốn cấu hình Seattle và ba cấu hình Spang. Các kết quả GNSS dùng dữ liệu thu sẵn. Một số test lịch sử cần tệp export buổi tập riêng ngoài workspace.
