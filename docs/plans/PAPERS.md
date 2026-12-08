# Danh mục Bài báo Khoa học Tham chiếu (Đã xác minh DOI qua Crossref)

> **PDF đã tải về lưu cục bộ tại `docs/plans/papers/`:**
> - [Bakirtzis2022_IOD_JIoT.pdf](papers/Bakirtzis2022_IOD_JIoT.pdf) — **Bài lõi cho IOD (SDD-06)** *(đã đọc toàn văn & trích xuất thông số)*
> - [Bai2022_HybridIOD.pdf](papers/Bai2022_HybridIOD.pdf) — Hybrid Wi-Fi/GNSS SNR IOD *(tham khảo bổ sung)*
> - [10_1109_EMBC_2018_8513319.pdf](papers/10_1109_EMBC_2018_8513319.pdf) — Oxford WPD *(đã đọc toàn văn Table III)*
>
> Các bài đóng quyền truy cập (IEEE/ACM/Springer) hoặc MDPI chặn tải tự động được giữ **link DOI chính thức** bên dưới; có thể mở trực tiếp qua trình duyệt hoặc tài khoản thư viện trường nếu cần đối chiếu sâu thêm.

## A. Nhóm cốt lõi cho phạm vi ít sửa đổi (Core Thesis Scope)

| Ref | Bài báo | DOI / Link | PDF cục bộ | Dùng cho |
|---|---|---|---|---|
| **[Bk22]** | Bakirtzis, Qiu, Wassell, Fiore, Zhang. *Deep-Learning-Based Multivariate Time-Series Classification for Indoor/Outdoor Detection.* IEEE Internet of Things Journal 9(23), 24529–24540 (2022) | https://doi.org/10.1109/JIOT.2022.3190555 | [PDF](papers/Bakirtzis2022_IOD_JIoT.pdf) | **SDD-06 (Offline comparator: CAP-ALSTM + SHAP)** & bộ dữ liệu CIOD (`10.17863/CAM.82668`) |
| **[D24]** | Dastagir, Tariq, Han. *DeepIOD: Towards a Context-Aware Indoor–Outdoor Detection Framework Using Smartphone Sensors.* Sensors 24(16), 5125 (2024) | https://doi.org/10.3390/s24165125 | Link OA (MDPI) | **SDD-06 (Android 4-ch Model C-Mobile; tham khảo thiết kế trên iOS)** |
| **[A18]** | Ashraf, Hur, Park. *MagIO: Magnetic Field Strength Based Indoor–Outdoor Detection with a Commercial Smartphone.* Micromachines 9(10), 534 (2018) | https://doi.org/10.3390/mi9100534 | Link OA (MDPI/PMC6215188) | **SDD-06 (Thích nghi đặc trưng từ trường cho iOS không dùng cảm biến ánh sáng)** |
| **[Z19]** | Zhu, Luo, Wang, Zhao, Ning, Ke, Zhang. *A Fast Indoor/Outdoor Transition Detection Algorithm Based on Machine Learning.* Sensors 19(4), 786 (2019) | https://doi.org/10.3390/s19040786 | Link OA (MDPI) | **SDD-06 (Tham khảo cấu trúc HMM 2 trạng thái; tham số causal HMM trong app là quy tắc kỹ thuật L0)** |
| **[L14]** | Li, Zhou, Zheng, Li, Shen. *IODetector: A Generic Service for Indoor/Outdoor Detection.* ACM Trans. Sensor Networks 11(2), 28:1–28:29 (2014) | https://doi.org/10.1145/2659466 | Link DOI | **SDD-06 (Baseline ngưỡng kinh điển; trọng số app là L0 riêng)** |
| **[Ba22]** | Bai, Holden, Kealy, Zaminpardaz, Choy. *A hybrid indoor/outdoor detection approach for smartphone-based seamless positioning.* J. Navigation 75(4), 946–965 (2022) | https://doi.org/10.1017/S0373463322000194 | [PDF](papers/Bai2022_HybridIOD.pdf) | Tham khảo đối sánh ngưỡng SNR GPS (không triển khai trên iOS) |
| **[HP25]** | Woo, Hwang, Oh, Kang, Lee, Kim, Cha, Kim. *Human Activity Recognition Dataset for Pedestrians with Mobility Disabilities.* Scientific Data 13(1), 211 (2026) | https://doi.org/10.1038/s41597-025-06527-y | Dataset v2 (2024) `10.5281/zenodo.7939223` | **SDD-06 (Kiểm thử tổng quát hoá ngoài phân phối & locomotion confounding)** |
| **[St23a]** | Straczkiewicz, Huang, Onnela. *A "one-size-fits-most" walking recognition method for smartphones, smartwatches, and wearable accelerometers.* npj Digital Medicine 6(1), 29 (2023) | https://doi.org/10.1038/s41746-022-00745-z | Link OA (Nature) | **WP-07 (Mặc định live Đi bộ tại `965f9c1`: tiền xử lý 10 Hz & nhận diện đi bộ CWT của Forest Oak)** |
| **[St23b]** | Straczkiewicz, Keating, Thompson, Matulonis, Campos, Wright, Onnela. *Open-Source, Step-Counting Algorithm for Smartphone Data Collected in Clinical and Nonclinical Settings: Algorithm Development and Validation Study.* JMIR Cancer 9, e47646 (2023) | https://doi.org/10.2196/47646 | Link OA (JMIR/PMC10687676) | **WP-07 (Mặc định live Đi bộ tại `965f9c1`: đếm bước Forest Oak, mã nguồn `onnela-lab/forest` @ `45fb410`)** |
| **[S18]** | Salvi, Velardo, Brynes, Tarassenko (Oxford). *An Optimised Algorithm for Accurate Steps Counting From Smart-Phone Accelerometry.* EMBC 2018, pp. 4423–4427 | https://doi.org/10.1109/EMBC.2018.8513319 | [PDF](papers/10_1109_EMBC_2018_8513319.pdf) | **SDD-04, 05 (Bộ so sánh tùy chọn đếm bước đi bộ; mặc định live tại `965f9c1` là Forest Oak)** |
| **[X22]** | Xu, Li, Li, Yu, Cui, Wang, Chen. *Smartphone-Based Unconstrained Step Detection Fusing a Variable Sliding Window and an Adaptive Threshold.* Remote Sensing 14(12), 2926 (2022) | https://doi.org/10.3390/rs14122926 | Link OA (MDPI) | **SDD-04, 05 (Mặc định live Đếm bước chạy bộ dạng streaming L3; còn lỗi bước giả khi đứng yên)** |
| **[Sk10]** | Skog, Händel, Nilsson, Rantakokko. *Zero-Velocity Detection—An Algorithm Evaluation.* IEEE TBME 57(11), 2657–2666 (2010) | https://doi.org/10.1109/TBME.2010.2060723 | Link DOI | **SDD-04 (Công thức phương sai véc-tơ trên IMU gắn chân; đối chiếu lịch sử với `StepMotionGate` không còn chạy live)** |
| **[BH13]** | Brajdic, Harle. *Walk Detection and Step Counting on Unconstrained Smartphones.* UbiComp 2013, pp. 225–234 | https://doi.org/10.1145/2493432.2493449 | Link DOI | **SDD-04 (Khái niệm walk-bout & benchmark ngoài `10.17863/CAM.12982`)** |
| **[R12]** | Renaudin, Susi, Lachapelle. *Step Length Estimation Using Handheld Inertial Sensors.* Sensors 12(7), 8507–8525 (2012) | https://doi.org/10.3390/s120708507 | Link OA (MDPI) | Dạng Phương trình 8 (fit lại hệ số theo dữ liệu benchmark); Phương trình 11 chỉ dùng đối chiếu cadence offline |

## B. Nhóm mở rộng / Future Work (Không bắt buộc trước hạn nộp thesis)

| Ref | Bài báo | DOI / Link | Dùng cho |
|---|---|---|---|
| **[Z09]** | Zheng, Zhang, Xie, Ma. *Mining Interesting Locations and Travel Sequences from GPS Trajectories.* WWW 2009, pp. 791–800 | https://doi.org/10.1145/1526709.1526816 | SDD-01 (Baseline Stay-Point offline) |
| **[BB88]** | Blom, Bar-Shalom. *The Interacting Multiple Model Algorithm for Systems with Markovian Switching Coefficients.* IEEE TAC 33(8), 780–783 (1988) | https://doi.org/10.1109/9.1299 | SDD-01, 08 (IMM offline / Future Work) |
| **[Y01]** | Yang, He, Xu. *Adaptively Robust Filtering for Kinematic Geodetic Positioning.* J. Geodesy 75(2–3), 109–116 (2001) | https://doi.org/10.1007/s001900000157 | SDD-02 (IGG-III offline / Future Work) |
| **[MS99]** | Mohamed, Schwarz. *Adaptive Kalman Filtering for INS/GPS.* J. Geodesy 73(4), 193–203 (1999) | https://doi.org/10.1007/s001900050236 | SDD-03 (IAE offline / Future Work) |
| **[NK09]** | Newson, Krumm. *Hidden Markov Map Matching Through Noise and Sparseness.* ACM SIGSPATIAL GIS 2009, pp. 336–343 | https://doi.org/10.1145/1653771.1653818 | SDD-07 (HMM Map Matching offline / Future Work) |
| **[K60]** | Kalman. *A New Approach to Linear Filtering and Prediction Problems.* J. Basic Eng. 82(1), 35–45 (1960) | https://doi.org/10.1115/1.3662552 | SDD-08 (Nền tảng Kalman) |
| **[GP20]** | Rehman, Shahid, Afzal, Bhatti. *Accurate and Direct GNSS/PDR Integration Using Extended Kalman Filter for Pedestrian Smartphone Navigation.* Gyroscopy and Navigation 11(2), 124–137 (2020) | https://doi.org/10.1134/S2075108720020054 | SDD-08 (GNSS/PDR offline / Future Work) |
