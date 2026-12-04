# Ghi chú thuyết trình tiếng Việt

## 01 · AETRON

**Thông điệp.** Câu hỏi chính là nghiên cứu khoa học đã quyết định thuật toán nào được dùng trong AETRON như thế nào. Đây là bài trình bày về phương pháp, benchmark và tích hợp cho luận văn *A Mobile Fitness Tracking Application for Indoor and Outdoor Activities*. Runtime nghiên cứu được cố định ở `6579d87`.

**Hỏi — Đây có phải kết quả cuối cùng trên điện thoại thật?** Chưa. P0–P7 đã được chấp nhận với giới hạn. Cả 14 tình huống P8 vẫn chưa kiểm thử trên iPhone thật và P9 vẫn chờ.

## 02 · Chuỗi bằng chứng

**Thông điệp.** Một số đo GPS, một trạng thái ước lượng, mét được ghi nhận và kết quả worker có chức năng khác nhau. Ví dụ, tọa độ phục dựng để hiển thị chỉ làm liền hình tuyến; không có quyền cộng quãng đường. Ba chế độ dùng chung quy trình lưu trữ nhưng Cycling không nhận quãng đường từ bước chân.

**Hỏi — Vì sao dùng nhiều thước đo?** RMSE tọa độ, MAE tổng quãng đường, F1 nhãn STOP, độ trễ chuyển trạng thái và tỷ lệ có đầu ra đo các tính chất khác nhau. H1–H4 được phát biểu và đánh giá ở từng phạm vi. Nguồn kiểm tra là hợp đồng WP-01 và WP-14.

## 03 · Phương pháp đánh giá

**Thông điệp.** Y là bài gốc, Y′ là phát lại hoặc tái dựng kiểm chứng, Z1 là thành phần, Z2 là tích hợp, Z3 là tập độc lập được bảo vệ và F là quan sát thiết bị thật. G04 đóng băng nhóm, ground truth, phép tính và điều kiện chấp nhận trước khi chấm. Ngưỡng 2 điểm phần trăm và 5% là màn sàng lọc tạm thời, không phải chuẩn phổ quát. Z3 hiện có 0 nhóm đủ điều kiện.

**Hỏi — Có thể gọi replay trên bộ dữ liệu khác là tái lập bài gốc không?** Chỉ khi giao thức, đầu vào và phép đo đủ tương đương. Khi thiếu mã hay nhãn gốc, ghi rõ tái dựng độc lập, kết quả không so sánh được hoặc bị chặn. Xem P0 holdout, P0 tolerances và G04 từng WP.

## 04 · Tổng quan lựa chọn

**Thông điệp.** Đọc sơ đồ theo đường chạy thực tế. GNSS dùng heading EKF và cộng mét đã nhận. Walking dùng Forest Oak. Running giữ bản Xu đang chạy với lỗi đã biết. IOD cung cấp tư vấn. IMM, PDR thử nghiệm, nâng vai trò pedometer và đường lưu mâu thuẫn thế hệ mới hiện chưa kích hoạt.

**Hỏi — KEEP có nghĩa là thuật toán tốt nhất không?** KEEP giữ phạm vi đã chứng minh hoặc cấu hình nền để tránh đổi khi các tiêu chí độc lập và thiết bị chưa đủ. Chỉ dùng nhãn ACTIVE để mô tả đường gọi thực tế. Nguồn: P7 tổng hợp và bảng WP-01–16.

## 05 · NIS và heading EKF

**Thông điệp.** Innovation là đo trừ dự đoán; NIS dùng covariance dự đoán và nhiễu đo để chuẩn hóa. Piché Eq. (7) là nguồn công thức. Đối chiếu 20.000 vector 2D dùng sai số tuyệt đối 1e−10; 22/22 kiểm tra correction có phạm vi riêng. Các ngưỡng 5.991 và 13.816 là policy triển khai. Heading EKF thực dùng cập nhật covariance (I−KH)P kèm đối xứng/chặn, không gán Joseph cho đường live.

**Hỏi — Mathematically correct nghĩa là GPS đã hiệu chuẩn?** Chưa. Công thức khớp trong fixture; mô phỏng Piché đầy đủ và hiệu chuẩn covariance vật lý chưa được chứng minh. Xem WP-03/WP-04.

## 06 · GNSS vị trí và tổng quãng đường

**Thông điệp.** RMSE vị trí Raw → AEKF lần lượt 2.057 → 2.609 m, 5.150 → 7.467 m, 16.089 → 16.454 m. MAE tổng tuyến Raw → số đã ghi là 4.946 → 2.028 m, 33.987 → 24.726 m, 65.067 → 59.739 m. Cùng m là hai phép đo: RMSE theo epoch trên mask chung; MAE theo tổng mỗi tuyến. WP04–05 và dữ liệu RTK TU Wien/PedROAM ghi rõ mẫu và nhóm.

**Hỏi — Kết quả này chứng minh EKF tốt hơn GPS thô?** Không. Vị trí thô tốt hơn theo RMSE ở ba cohort; tổng quãng đường live giảm sai số theo cách tính riêng. Thuật toán và policy sở hữu mét không thể tách hiệu ứng chỉ từ so sánh này. SnapperGPS không vào H1 chính vì lỗi custody.

## 07 · Forest Oak

**Thông điệp.** Forest Oak xây dựng trên đặc trưng gia tốc/CWT; so sánh trên 509 bout xác nhận 504 khớp chính xác, năm lệch còn lại tối đa một bước. Adapter host giữ nguyên số bước ở 219 fixture vận động dương. Trên tập quấy nhiễu đứng đã dẫn xuất, 97/290 bout adapter vẫn dương.

**Hỏi — 504/509 có phải độ chính xác bước ngoài thực tế?** Không. Mẫu số là bout so với tham chiếu tác giả, khác sai số so với nhãn bước ngoài thực tế. WP07; Straczkiewicz và cộng sự (2023), DOI 10.2196/47646 cùng bài phương pháp bước.

## 08 · Xu Running

**Thông điệp.** Trên 25 trial tự do, so với nhãn Table 5, bài gốc báo 98.35%, tái dựng offline 84.85%, bản đang chạy 85.97%, contrast 89.116%, fixed cap 97.70%. Trial 8 ghi 171 ở Table 5 và 180 workbook. Fixed cap cải thiện tập tự do nhưng làm sai MAE Running G3 từ 3.00 thành 4.80 bước.

**Hỏi — Tại sao giữ bản với lỗi thay vì dùng 97.70%?** G04 yêu cầu giữ vận động thật theo các nhóm. Fixed cap không đạt, contrast còn nhiều nhầm lẫn và tập độc lập vẫn trống. Bản chạy giữ nguyên để không có thay đổi ngầm; lỗi và phạm vi Running vẫn là điều kiện chặn. Nguồn: Xu Table 5 và WP08–09.

## 09 · Kiểm soát âm

**Thông điệp.** Bản Xu đang chạy phát 107 bước sai trên fixture đứng yên 60 giây, seed 42. Hai phương án thử nghiệm đưa riêng fixture này về 0. Contrast đạt các ngưỡng sàng lọc G04 đã đăng ký; 579/580 trial ShakeUnlock vẫn dương. Tách ngồi và đứng, chuẩn hóa trong báo cáo theo thời lượng. Phát hiện dương và tần suất bước/phút là hai số đo.

**Hỏi — Contrast có thất bại nuisance guard đăng ký không?** Không. Qua màn sàng lọc và chưa đủ bằng chứng nhận làm runtime là hai nhận định riêng. Nguồn WP08/WP09 contrast; ShakeUnlock và HAPT là stress với nhãn quấy nhiễu, không xác nhận event recall.

## 10 · Cadence và độ dài bước

**Thông điệp.** ULISS: 1.502 stride khớp từ 6 track và 2 người. MAE cadence cửa sổ đếm 19.23, phổ 7.64 bước/phút. LOSO chiều dài mỗi bước: SLEDataset2 9.51 → 8.61 cm, RBDS 20.42 → 17.80 cm. Trên ULISS, tỷ lệ chiều cao 9.54 cm tốt hơn adaptive count-window 10.95 cm và phổ adaptive 10.12 cm.

**Hỏi — Có thể dùng kết quả này để đổi bộ cadence hoặc bước?** Chưa. Mẫu đã phơi lộ, ULISS có hai người; per-step MAE không phải sai số tổng tuyến NavCube. Hai kết quả Oxford 12.05 và 11.20 spm thuộc pipeline riêng. Renaudin Eq. 8 và 11; WP10–11.

## 11 · Indoor/Outdoor

**Thông điệp.** Macro-F1 ghép đầu vào, AETRON/CAP-ALSTM: CIOD 76.36/75.56%, HAR-PMD 48.46/36.71%, ADVIO bỏ đồng thời GPS và áp suất 19.95/42.60%. Full input ADVIO 85.79% theo giả định ban ngày, báo riêng. Kết quả ablation hai kênh chưa tách riêng GPS hay áp suất.

**Hỏi — Tại sao IOD chỉ advisory?** iOS thiếu kênh của các phương pháp gốc; độ tươi pressure và timing cửa ra vào chưa có nghiệm chứng vật lý. Macro-F1 epoch không xác nhận routing. Nguồn WP13, CIOD, HAR-PMD và ADVIO.

## 12 · Auto-Pause

**Thông điệp.** Trên 20.000 epoch nhật ký STAGA, STOP F1 82.8084 → 93.7438%, false STOP epoch 453 → 1.087, false onset 277 → 270. Resume median 5 → 20 s nhưng tính trên 70/81 versus 79/81 event khớp. Spang GPS-only offline 97.10% bài gốc và 97.3992% replay là nguồn khác, giao thức chỉ tái lập một phần.

**Hỏi — IMM có đáng dùng vì F1 tăng?** Chưa. Cần dữ liệu vận động causal và độ trễ được định nghĩa. Timer 3 s/8 s hiện tại vẫn xung đột giải theo đường báo Oak đến 10 s. Không thể coi đây là đo độ trễ thực địa. Nguồn STAGA, Spang, WP12.

## 13 · Fusion

**Thông điệp.** Velocity hold so với gyro trên cửa sổ khớp: RMSE vị trí 6.020 → 4.183 m, MAE quãng đường 2.611 → 2.877 m; số epoch có vị trí 280/280 → 270/280. H3 không qua màn sàng lọc đồng thời. H4 inherited → gyro 4.889 → 4.183 m ở cùng 270/280; MAE khoảng cách tương đương đến sáu chữ số, hai session xấu đi.

**Hỏi — Đây là EKF đã cập nhật bằng PDR?** Chưa. Thử nghiệm dùng propagation ở đầu ra với 28 gap, 27 gap khớp, 6 session và 2 người. Shared posterior vẫn chưa kiểm tra. GNSS-only không phát đầu ra trong phần bị che. Nguồn Rehman, ULISS, WP14.

## 14 · Metrics và MET

**Thông điệp.** Đồng hồ elapsed active và support đủ điều kiện có mẫu số khác nhau. Tính tốc độ từ mét và ms; moving rate và kcal cần hỗ trợ khớp. Compendium 2024 xác nhận 35 mã qua 38 điểm tham chiếu; 9.000 lookup kiểm tra đồng nhất triển khai. Công thức kcal gross ước tính không xác nhận chuyển hóa cá nhân. Running 12026 là chạy chậm 3.3 MET.

**Hỏi — Ô kcal 0 có nghĩa không tốn năng lượng?** Khi metadata đánh dấu unavailable, zero lưu trữ là sentinel. Zero hợp lệ theo policy là trạng thái khác. Nguồn WP15, P6 và Herrmann et al.

## 15 · Tích hợp

**Thông điệp.** Chỉ nguồn phù hợp cộng mét. Finalizer lưu archive và dữ liệu raw để đồng bộ; worker đánh giá canonical theo kiểm tra riêng. Isar chứa local. Polyline precision 6 dành cho cache tuyến hiển thị đã xác nhận; cloud giữ mảng tọa độ. IOD đường tư vấn, PDR/IMM đường thử nghiệm, prototype custody đường chưa kích hoạt.

**Hỏi — Client và worker bất đồng có mất hồ sơ gốc?** Thử nghiệm giữ cả 23 bộ client distance/count/raw; worker vẫn có thể từ chối canonical. Mâu thuẫn cùng khóa trên transport active còn phụ thuộc thứ tự đến, nên EC-P6-03 vẫn FAIL. Nguồn WP14–16/P6.

## 16 · Regression

**Thông điệp.** Flutter 1.009 đạt, 24 skip, 3 fail; Deno 147/147; 0 lỗi analyzer. Một fail do Xu stationary; hai fail thiếu fixture DB iPhone thật. Bảo toàn 28/28 tổng GPS; worker lịch sử 20/23 và sau sửa accounting 19/23 canonical distance. Active provenance 6/7 không đạt toàn bộ guard.

**Hỏi — Vì sao không bỏ hai bài thiếu fixture?** Giữ kết quả nguyên trạng và phân loại nguyên nhân. Kết quả adapter đã chuẩn hóa được trình bày cạnh bản gốc nhưng không thay thế bản gốc. Nguồn P7 regression, P6 final independent closure.

## 17 · H1–H4

**Thông điệp.** H1 DEFER; H2 DEFER; H3 FAIL màn sàng lọc kết hợp và deferred giao thức gốc; H4 KEEP kết quả hạn chế của heading, vẫn DEFER hiệu lực hệ thống và adoption. Hiệu ích pooled có thể đi kèm nhiều nhóm xấu hơn, như H3 position xấu hơn trong 17/27 gap.

**Hỏi — Có thể tổng hợp thành một phần trăm chính xác ứng dụng không?** Không. Các tập, mẫu số, các độ đo, chiều tốt hơn và mức độ evidence khác nhau. Nguồn P7 independent hypothesis arithmetic.

## 18 · Đóng góp và giới hạn

**Thông điệp.** Đóng góp là nối nguồn khoa học, benchmark có kiểm soát, quyền sở hữu số đo, đường code đang chạy và quyết định giữ/hoãn. Kết quả âm được ghi rõ: stationary Xu, drift GNSS tĩnh, Auto-Pause và active provenance. P8 thật NOT TESTED, Z3/G06 BLOCKED, G08 FAIL, P9/release còn gated.

**Hỏi — Tuyên bố mạnh nhất được phép là gì?** Có thể bảo vệ một kiến trúc và bộ kiểm tra truy vết với quyết định có phạm vi. Chưa thể tuyên bố ứng dụng ưu việt trên quần thể, độ chính xác sinh lý hay sẵn sàng phát hành. Nguồn P7 closure và verdict §§5.26–5.28.

## 19 · Appendix A — WP-01–08

**Thông điệp.** Dùng bảng khi được hỏi về acquisition, GNSS và step parity. Nhấn vào nhãn WP để đến bằng chứng tương ứng. WP01 chưa chứng minh timing iPhone; WP03 chỉ parity công thức; WP06 phục dựng chỉ display. WP08 lỗi stationary vẫn mở.

**Hỏi — Giấy phép và mẫu chia theo gì?** Xem P0 registry và manifest từng WP; khóa theo participant/session/device và cửa sổ liên quan nếu dữ liệu đủ.

## 20 · Appendix B — WP-09–16

**Thông điệp.** So sánh false motion, cadence, độ dài, STOP/IOD và kết quả finalizer. Outcome hẹp hơn một claim toàn hệ thống. Đi từ WP tới bài và liên kết code thực tế.

**Hỏi — Metrics đậu thì persistence đậu?** Đây là các guard riêng. EC-P6-03 FAIL dù coverage arithmetic và một số kiểm tra Isar/worker đạt.

## 21 · Appendix C — NIS và S2

**Thông điệp.** Trình bày invariant covariance/innovation và giới hạn absolute 1e−10. Với S2, Walking 2.116 so với linear 2.108 m trên 2.150 epoch và Cycling 4.481 so với 4.448 m trên 1.105 epoch. Ba tuyến Cycling không có epoch mask chung. Nguồn Piché Eq. 7, Fritsch–Carlson Fig. 4d, WP03 và WP06.

**Hỏi — Tại sao giữ S2?** Bằng chứng chỉ giữ tính chất hình học và quyền hiển thị, không ghi nhận lợi thế RMSE hoặc cộng mét.

## 22 · Appendix D — GNSS chi tiết

**Thông điệp.** Fixed Alpha là baseline bổ sung cho GNSS, không phải bộ phân loại STOP. So sánh hợp lệ theo từng estimand với máy đo và mask cung cấp. Phase-only Cycling giảm còn 4/10 cặp, đổi support nên là sensitivity. SnapperGPS có mismatch checksum và chỉ giữ diễn giải lịch sử.

**Hỏi — Có thể tính một interval lấy mỗi epoch làm độc lập?** Không hợp lý vì kết nối cùng xe/người/tuyến và cùng thiết bị. Nguồn mã arithmetic P7 và WP04–05.

## 23 · Appendix E — Cadence và step length

**Thông điệp.** Renaudin Eq. 11 ánh xạ đỉnh phổ sang tần số bước hoặc hai lần tần số stride. Eq. 8 là mô hình chiều dài có tương tác. Hệ số Walking/Running, giới hạn và fallback trong registry tuyến tính có đơn vị riêng; các fit toàn cohort phải tách khỏi LOSO.

**Hỏi — Được dùng công thức ngoài miền quan sát không?** Quy tắc runtime chọn fallback khi thiếu đầu vào hoặc ngoài miền. Kết quả replay chưa xác nhận hiệu lực mở rộng. Nguồn WP10–11.

## 24 · Appendix F — Runtime source

**Thông điệp.** Chỉ link commit bất biến; caller trong Record xác nhận đang chạy. Bảng dùng định danh file và symbol, còn toàn bộ đoạn code ở trang tham chiếu. Các nhánh nghiên cứu không được tô như active.

**Hỏi — Tìm dòng áp dụng NIS, Xu hay chuyển ownership bằng cách nào?** Mở trực tiếp locator tương ứng và xem caller ở cùng pin. Nguồn implementation registry; runtime 6579d87.

## 25 · Appendix G — Tái tạo

**Thông điệp.** Các lệnh là lệnh lịch sử đã ghi trong manifests. Kiểm tra quyền truy cập, fixture, checksum, pin và tham số trước khi chạy. Hồ sơ đầy đủ của Flutter không lưu toàn bộ argv/env; Deno cache thiếu khóa bắc cầu được theo dõi.

**Hỏi — Có chạy lại benchmark khi tạo deck không?** Không. Chỉ tạo và kiểm tra những hiện vật trình bày từ registry đã xác minh.

## 26 · Appendix H — Kiểm tra gốc và thích nghi

**Thông điệp.** S2 3/4 gốc và 4/4 chuẩn hóa; ownership 7/9 gốc và 9/9 thích nghi; Flutter exact metrics 19/26 gốc và 26/26 có ownership; Deno 48/52 và 52/52; strict suite 24/25 và 25/25. Không hợp nhất những bộ oracle khác nhau. Tất cả 23 archive nguyên trạng theo hợp đồng kiểm tra.

**Hỏi — Kết quả chuẩn hóa có xóa fail gốc?** Không. Verdict giữ các thử nghiệm và seaming assumptions riêng. Nguồn P6/P7 và ledger.

## 27 · Appendix I — Thiết bị thật

**Thông điệp.** F01–F07/F10 Walking, F08/F11/F12 Running, F09/F13/F14 Cycling đều NOT TESTED vật lý. Run Simulator chỉ Walking tổng hợp với quyền cấp riêng, có lỗi 503 loopback, một row sống qua relaunch. Không chứng minh native sensor, server canonical, hoặc radio reconnect.

**Hỏi — Đã có IPA chưa, có thể chấm PASS không?** IPA và hướng dẫn là chuẩn bị. Phải xác minh cài đặt đúng thiết bị, fingerprint, nguồn, quyền và các quan sát gắn với từng scenario. Nguồn P8 protocol và verdict.

## 28 · Appendix J — Bài phương pháp

**Thông điệp.** DOI và locator dẫn vào phần áp dụng, ví dụ Piché Eq. 7, Xu Table 5 và Renaudin Eq. 8/Eq. 11. Bài báo là cơ sở phương pháp; các ngưỡng kỹ thuật app có dẫn nguồn riêng.

**Hỏi — Bằng chứng nào thay thế chỗ mã tác giả không có?** Ghi rõ tái dựng độc lập và sai khác; không gán là tái lập hoàn chỉnh. Mở citation registry để xem giới hạn truy cập.

## 29 · Appendix K — Dữ liệu và nguồn

**Thông điệp.** Kho dữ liệu và bài phương pháp được phân biệt. RTK TU Wien và ULISS cung cấp các reference khác nhau. IOD trên CIOD/HAR-PMD/ADVIO có điều kiện đầu vào riêng.

**Hỏi — Dataset có sẵn có nghĩa là unseen?** Không. Hầu hết đã phơi lộ trong development, research hay regression. Không có protected membership đủ điều kiện.

## 30 · Appendix L — Hướng tiếp theo

**Thông điệp.** Đề xuất tiếp theo là có điều kiện và chưa triển khai: nuisance và giữ gait thật, timing nguồn, báo cáo uncertainty, static drift, custody hợp lệ khi retry/rollback.

**Hỏi — Có tự động bật khi được đề xuất?** Không. Cần scope, tiêu chí, G04 và chấp thuận riêng; deck không chạy thử nghiệm tiếp theo.

## Phản biện · 10 câu hỏi chuẩn bị

1. **Thuật toán đến từ bài nào?** Kalman cho họ bộ lọc, Piché Eq. 7 cho NIS, Straczkiewicz cho Oak, Xu cho Running, Renaudin cho phổ/độ dài, Spang/Blom/Zheng cho so sánh STOP, DeepIOD/MagIO/CAP cho lineage context và Herrmann cho MET. Tách phần triển khai và policy kỹ thuật. Appendix J/K và registry chứa DOI và locator.
2. **Đã tái lập bài gốc như thế nào?** Đăng ký paper, phiên bản/commit, dữ liệu, đầu vào, mask, label và phép đo. Chạy author/reference khi đủ điều kiện, đối chiếu Y với Y′, Z1, Z2 riêng. Forest Oak là parity, Xu là tái dựng độc lập, Spang là phát lại offline một phần.
3. **Vì sao số khác bài gốc?** Khác nhãn (Xu 171/180), tiền xử lý/tần số, artifact chưa có, cửa sổ vận hành và support, hoặc endpoint khác. Chỉ định nguyên nhân được kiểm chứng, không suy đoán rằng một thay đổi đơn lẻ giải thích toàn bộ.
4. **Ngưỡng chấp nhận định nghĩa thế nào?** G04 khóa ngưỡng theo mục tiêu và độ phân giải. 1e−10 cho oracle số NIS/S2, exact cho invariant rời rạc, 2 pp/5% chỉ sàng lọc tạm thời. Adoption cần ngưỡng và group phù hợp, cùng guardrail đã duyệt.
5. **Vì sao giữ phương pháp không có lỗi thấp nhất?** Chọn theo estimand, coverage, runtime và invariants. Raw ít lỗi vị trí; live ít lỗi tổng tuyến trên ba cohort. S2 được dùng riêng cho hiển thị. Độ ưu việt độc lập chưa thiết lập.
6. **Vì sao không chọn fixed cap gần Xu?** 97.70% trên thử nghiệm tự do, nhưng Running G3 3.00→4.80 bước MAE và có trial vận động vượt ngưỡng sai số đếm đăng ký; còn 578/580 ShakeUnlock dương. Contrast đạt guard sàng lọc nhưng 579/580 dương, adoption hoãn.
7. **Code nào chạy thật?** 6579d87: native/Dart ingress → P01/P02/heading EKF → Record ownership; Oak Walking, stock Xu Running với fallback; IOD tư vấn; finalizer→Isar→raw sync/queue→worker. Xem các liên kết source bất biến.
8. **Bằng chứng tích hợp là gì?** Actual Record host fixtures, exact-ms/ownership, Isar và UI reader 1/1. 28/28 GPS custody, 23/23 client archive; canonical distance 20/23 và 19/23. Các phép thử giả lập transport đi riêng với hosted.
9. **Đánh giá thực tế thiếu gì?** F01–F14 chưa có trên thiết bị thật; first-use, độ trễ native, clock và pressure, chạy nền, accuracy route/step, cloud và nhóm protected. Simulator không thay thế các quan sát đó.
10. **Đóng góp khoa học là gì?** Một quy trình truy vết từ bài–công thức–dữ liệu–mã–số đo–quyết định, phân tách tính đúng số học, so sánh có điều kiện, quyền đo và độ chính xác. Nêu kết quả âm và điều kiện không được diễn giải rộng.
