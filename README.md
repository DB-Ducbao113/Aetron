# Aetron

Phát triển ứng dụng trên dev theo [AGENTS.md](AGENTS.md); xem [cấu trúc nhánh](REPOSITORY_LAYOUT.md), [kiến trúc đã khóa](https://github.com/DB-Ducbao113/Aetron/blob/84a1c67614e8a79ffaa8c2cd6ad94b548379f58d/docs/research/FINAL_TRACKING_ARCHITECTURE.md) và [luận văn](https://github.com/DB-Ducbao113/Aetron/tree/report/thesis/docs/thesis). Physical Field Evaluation: **NOT_TESTED**.

Ứng dụng Flutter cho Android và iOS để ghi buổi đi bộ, chạy và đạp xe. Aetron dùng GPS và cảm biến bước chân để ghi buổi tập, lưu kết quả trên máy và đồng bộ lên Supabase.

- Android có thể cài từ [thư mục APK của dự án](https://drive.google.com/drive/u/1/folders/18ez4C2HK8CwyL7eStFa6fUMWuSv1KDPp).
- iOS dùng bản native được ký cho thiết bị hoặc kênh phân phối của dự án.

## Phát triển

Cài Flutter theo [phiên bản trong CI](.github/workflows/ci.yml). Kết nối thiết bị Android hoặc iOS rồi chạy:

```sh
flutter pub get
./run.sh
```

`run.sh` truyền cấu hình Supabase và Google Sign-In vào app qua `--dart-define`. Có thể chuyển `-d <device-id>` cho script để chọn thiết bị. Đóng gói production qua `bash tooling/verification/release/package_mobile_release.sh android|ios|mobile` sau khi cấu hình môi trường theo [raw tracking release gate](tooling/verification/raw_tracking_contract/README.md). Script cục bộ cũ `package.sh` không phải đường phát hành được kiểm soát.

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
| [docs/](docs/) | Fixture và dữ liệu máy đọc phục vụ test/tooling |

## Nghiên cứu và báo cáo

Các báo cáo, kết quả benchmark và tiến độ QA nằm ở các nhánh riêng trong [REPOSITORY_LAYOUT.md](REPOSITORY_LAYOUT.md). Kiểm chứng dataset là bổ trợ; đánh giá khoảng cách chính dùng thiết bị thật và bánh xe đo đường.

## Bản quyền

Dự án được phân phối theo giấy phép **MIT License**.
