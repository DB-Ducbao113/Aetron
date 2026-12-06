# Aetron

Tài liệu nghiên cứu hiện hành: [chỉ mục chính thức](docs/research/README.md), [tổng quan](docs/research/CURRENT_RESEARCH_OVERVIEW.md) và [bộ chuẩn bị bảo vệ](docs/defense/RESEARCH_SUMMARY.md). Luận văn duy nhất đang dùng là [docs/thesis/main.tex](docs/thesis/main.tex) / [main.pdf](docs/thesis/main.pdf). Physical Field Evaluation: **NOT_TESTED**; 24/32 là độ phủ kiểm chứng yêu cầu phần mềm, không phải độ chính xác theo dõi.

Ứng dụng Flutter cho Android và iOS để ghi buổi đi bộ, chạy và đạp xe. Aetron dùng GPS và cảm biến bước chân để ghi buổi tập, lưu kết quả trên máy và đồng bộ lên Supabase.

- Android có thể cài từ [thư mục APK của dự án](https://drive.google.com/drive/u/1/folders/18ez4C2HK8CwyL7eStFa6fUMWuSv1KDPp).
- iOS dùng bản native được ký cho thiết bị hoặc kênh phân phối của dự án.

## Phát triển

Cài Flutter theo [phiên bản trong CI](.github/workflows/ci.yml). Kết nối thiết bị Android hoặc iOS rồi chạy:

```sh
flutter pub get
./run.sh
```

`run.sh` truyền cấu hình Supabase và Google Sign-In vào app qua `--dart-define`. Có thể chuyển `-d <device-id>` cho script để chọn thiết bị. Khi đóng gói bằng script `package.sh` trên máy phát triển, đầu ra nằm trong `dist/`.

```sh
flutter analyze
flutter test --exclude-tags external-data
cd backend
deno lint supabase/functions
deno test --allow-env supabase/functions
```

## Cấu trúc repo

| Thư mục | Nội dung |
| --- | --- |
| [lib/](lib/) | App Flutter, Riverpod, lưu cục bộ với Isar và SQLite |
| [backend/](backend/) | Supabase Edge Functions, migrations và [kiểm thử cục bộ](backend/tests/README.md) |
| [test/](test/) và [tooling/benchmark/](tooling/benchmark/) | Kiểm thử app và mã chạy lại benchmark |
| [docs/](docs/) | Tài liệu kiến trúc, nghiên cứu và luận văn |

## Nghiên cứu

- [Năm tầng GPS và ảnh trích cách đo trong bài báo](docs/research/AETRON_ALGORITHM_EVIDENCE_20261130.html)
- [Kết quả kiểm chứng Aetron và các ca cần thu trên điện thoại](docs/research/AUTOMATED_ALGORITHM_VALIDATION_20261130.md)
- [Nguồn thuật toán, dữ liệu đối chứng và lệnh chạy lại](docs/research/PUBLISHED_METHOD_BENCHMARK_20261128.md)

Dữ liệu nghiên cứu và kết quả sinh khi chạy benchmark lưu cục bộ trong `tooling/data/` và `tooling/benchmark/results/`. Các liên kết đến kết quả sinh tự động chỉ có tệp sau khi chạy phép đo tương ứng.

## Bản quyền

Dự án được phân phối theo giấy phép **MIT License**.
