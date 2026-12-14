# Aetron

Phát triển sản phẩm trên `integration/final-system-rc`; nghiên cứu và luận văn trên `research/final-refinement`. Xem [cấu trúc kho mã](REPOSITORY_LAYOUT.md) và [AGENTS.md](AGENTS.md). Physical Field Evaluation: **NOT_TESTED**. Production release hold vẫn có hiệu lực.

Ứng dụng Flutter cho Android và iOS để ghi buổi đi bộ, chạy và đạp xe. Aetron dùng GPS và cảm biến bước chân để ghi buổi tập, lưu kết quả trên máy và đồng bộ lên Supabase.

- Android có thể cài từ [thư mục APK của dự án](https://drive.google.com/drive/u/1/folders/18ez4C2HK8CwyL7eStFa6fUMWuSv1KDPp).
- iOS dùng bản native được ký cho thiết bị hoặc kênh phân phối của dự án.

## Phát triển

Cài Flutter theo [phiên bản trong CI](.github/workflows/ci.yml). Kết nối thiết bị Android hoặc iOS rồi chạy:

```sh
flutter pub get
./run.sh
```

`run.sh` lấy `SUPABASE_URL`, `SUPABASE_ANON_KEY` và các Google client ID tùy chọn từ biến môi trường. Dùng backend cô lập; không commit cấu hình. Script từ chối `--release`. Có thể chuyển `-d <device-id>` cho script để chọn thiết bị. Đóng gói production qua `bash tooling/verification/release/package_mobile_release.sh android|ios|mobile` sau khi cấu hình môi trường theo [raw tracking release gate](tooling/verification/raw_tracking_contract/README.md). Script cục bộ cũ `package.sh` không phải đường phát hành được kiểm soát.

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

Nghiên cứu và luận văn tập trung trên `research/final-refinement`; các phiên bản lịch sử được tham chiếu bằng commit/tag trong [REPOSITORY_LAYOUT.md](REPOSITORY_LAYOUT.md). Kiểm chứng dataset là bổ trợ; đánh giá khoảng cách chính dùng thiết bị thật và bánh xe đo đường.

[iOS handoff](docs/integration/FINAL_IOS_FIELD_HANDOFF.md) · [Consolidation](docs/integration/REPOSITORY_CONSOLIDATION.md) · [Research archive index](docs/research/RESEARCH_ARCHIVE_INDEX.md) · [Thesis](docs/thesis/README.md) · [Scientific presentation](docs/scientific_presentation/README.md)

## Bản quyền

Dự án được phân phối theo giấy phép **MIT License**.
