# Mã nguồn Sức khỏe và Tập luyện

[Hướng dẫn cài APK trên điện thoại](../HUONG_DAN_CAI_DAT.md)

## Cấu trúc

- **health_tracker** chứa mã Dart của ứng dụng Flutter, các tệp cấu hình dự án Android và dữ liệu bài tập đã chọn.
- **Admin_Spark/backend/functions** chứa mã Node.js xử lý các yêu cầu quản trị. Ứng dụng và máy chủ trao đổi qua HTTPS.
- Ứng dụng dùng Firebase Authentication và Cloud Firestore. Các chức năng quản trị cần máy chủ riêng và tài khoản có quyền tương ứng.

## Phạm vi mã nộp

Đây là bản mã nguồn để đối chiếu đồ án. Cấu hình Firebase riêng, chứng chỉ máy chủ, khóa ký, thư viện đã cài và tệp đầu ra khi biên dịch được giữ ngoài kho.
Ảnh, phông chữ và video cục bộ được giữ ngoài bản mã nguồn này.
Để tự biên dịch cần cấu hình một dự án Firebase phù hợp, bổ sung tài nguyên theo pubspec.yaml và các tệp nền tảng còn thiếu. Các script chạy thử liên quan tới máy chủ có thể phụ thuộc đường dẫn trên máy phát triển.

## Kiểm tra mã sau khi cấu hình

Trong thư mục health_tracker, chạy lần lượt `flutter pub get`, `flutter analyze lib` và `flutter test`.
Trong thư mục Admin_Spark/backend/functions, chạy `npm ci --ignore-scripts` nếu có package-lock.json, sau đó chạy `npm test`.
