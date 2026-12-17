# Variante AMX27Compat
Nhánh feature/amx-v5-compat biên dịch riêng bằng SDK 18.5 cho thiết bị mới, mức cài đặt từ iOS 18. Chỉ thử CarPlay video trên iOS 27. Khi chạy ứng dụng kiểm tra thuộc tính công khai supportsVideoPlayback của iOS 27, mặc định tắt nếu không có. Việc dùng SDK cũ có thể ảnh hưởng khả năng hiện ứng dụng. Vẫn phải có quyền CarPlay Video và xe hỗ trợ. Bản chuẩn SDK 27 và Classic nằm ở nhánh feature/amx-v5-dual. Hướng dẫn bản chuẩn ở dưới.

# AutoMedia X 5 • Thử trên iPhone và Mitsubishi Xforce khi đỗ

Hai cấu hình cùng dùng UIKit, WKWebView và AVPlayer. Chưa được kiểm chứng trên xe. Chỉ thử khi xe đỗ an toàn. Dừng trước khi lái. Xác nhận trong app là thao tác người dùng, không đọc được số P. Hệ thống xe và iOS kiểm soát đầu ra.

* AMXClassic (project.yml) đặt mức tối thiểu iOS 12. Chạy trên điện thoại và thử AirPlay. Không có biểu tượng riêng trên CarPlay. Có thể dùng làm đối chứng trên iOS 27. WebKit cũ có thể không còn được YouTube hỗ trợ.
* AMX27 (car.yml) yêu cầu SDK và iPhone iOS 27, App ID được Apple duyệt CarPlay Video, profile và chữ ký khớp. Chỉ xe hỗ trợ Video in Car mới hiện ứng dụng video. Danh sách CarPlay điều khiển clip thử, mở lại liên kết đã dán và dừng. Trang web chạy trên iPhone. Không chiếu toàn màn hình điện thoại. Không có chế độ tìm bằng bàn phím trên xe.

## Cách thử
1. Đỗ an toàn, kết nối CarPlay, mở app trên điện thoại. Chọn Thử 30 giây, xác nhận đã đỗ, chọn nút AirPlay trên cùng và tìm màn hình xe. Với AMX27, mở cả ứng dụng trên CarPlay nếu xuất hiện.
2. Quan sát hình chuyển động trên màn hình xe. Trạng thái phát ngoài là tín hiệu AVPlayer, không chứng minh có hình. Nếu chỉ có tiếng hoặc không thấy màn hình, ghi lại phiên bản iOS, loại đầu xe, cách kết nối và dòng trạng thái. Không cần thử thêm YouTube nếu clip cũng không lên hình.
3. Nếu clip lên hình, nhập từ khóa hoặc dán URL watch, youtu.be, shorts hay live, bấm YouTube rồi bấm phát. Chọn lại AirPlay nếu cần. Giữ app mở. Chỉ liên kết dán trực tiếp được nhớ trong phiên. Video web có thể không truyền hình dù clip thử thành công. Không cần khóa API. Không nhập mật khẩu vào bản thử. YouTube nhận truy vấn và dữ liệu web khi mở. Không lưu cookie lâu dài.
4. Bấm Dừng trước khi rời chỗ đỗ. Vào nền sẽ dừng phát.

## Biên dịch
GitHub Actions → AMX V5 trên nhánh feature/amx-v5-dual. Mỗi job tạo một IPA chưa ký nếu thành công. Không cài trực tiếp IPA chưa ký. Ký thông thường không tạo quyền CarPlay Video.
Trên Mac có XcodeGen, ở gốc dự án chạy mkdir -p Config rồi xcodegen generate --spec project.yml hoặc xcodegen generate --spec car.yml. Mở dự án sinh ra, chọn Team và App ID của bạn trong Signing & Capabilities, chọn iPhone rồi Run. Classic dùng Xcode 16 hỗ trợ deployment target 12. AMX27 dùng Xcode 27. Không gửi chứng chỉ, mật khẩu hay khóa riêng.
https://developer.apple.com/contact/carplay/
https://developer.apple.com/videos/play/wwdc2026/212/
