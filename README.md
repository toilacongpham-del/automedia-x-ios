# V4 · Bản thử tìm kiếm YouTube khi đỗ
Ba mục là ba truy vấn YouTube mẫu, không cung cấp kho phim. Bản xe hiển thị ba mục khi có quyền, hỗ trợ video, khóa API và iPhone đang mở app. Từ khóa tự nhập vẫn đặt trên iPhone. Không có khóa thì chỉ chuyển tới ứng dụng YouTube trên điện thoại. Không dùng kết quả âm thanh để xác nhận có hình. Chưa build hoặc thử xe.
 
# AutoMedia X · YouTube — nguyên mẫu thử khi đỗ

Chưa biên dịch hoặc kiểm thử xe. Không có mã bí mật trong gói. Không cần dùng video cá nhân.
 
## Dừng sớm trước khi làm thủ tục
Khi đỗ an toàn, kết nối CarPlay, phát video trong ứng dụng hỗ trợ AirPlay và chọn màn hình xe. Nếu chỉ có âm thanh, cần kiểm tra Video in Car theo đúng đầu xe và firmware. Không coi AirPlay Audio là đầu nhận hình. Không can thiệp khóa an toàn.

## Hai cấu hình, dùng chung App/Probe.swift
- AMXPhone (project.yml) dùng iOS 17 trở lên, không có biểu tượng CarPlay. Có thể thay nội dung App/Probe.swift trên nhánh thử của dự án cũ và chạy workflow cũ để build riêng phần iPhone. Giữ nguyên cấu hình cũ khi làm theo cách này.
- AMXCar (car.yml) dùng SDK iOS 27, cần Apple cấp com.apple.developer.carplay-video và profile phù hợp. Không ký lại bằng tài khoản miễn phí để thay thế quyền này. Cần đổi bundle ID trong car.yml theo App ID thực sự được cấp và chọn Team phù hợp trước khi chạy trên máy thật.
- Với kho thử sạch, đưa App, project.yml, car.yml và .github/workflows/probe.yml vào gốc nhánh mặc định. Vào Actions → YouTube test → Run workflow. Kiểm tra từng job riêng. Bản unsigned không cài trực tiếp. Nếu runner thiếu SDK 27 thì job xe dừng và báo lỗi. Trên Mac với XcodeGen chạy mkdir -p Config rồi xcodegen generate --spec car.yml và mở AMXCar.xcodeproj bằng Xcode 27. Chọn Signing & Capabilities, Team, iPhone, Run. Bản điện thoại dùng xcodegen generate --spec project.yml.
 
## Kiểm thử
1. Không có khóa: tìm bằng Universal Link, chuyển sang YouTube chính thức nếu máy cho phép. Không có kết quả trong AutoMedia X theo cách này.
2. Muốn tìm trong app: bật YouTube Data API v3 ở https://console.cloud.google.com/apis/library/youtube.googleapis.com và tạo khóa thử riêng giới hạn API và bundle iOS thực tế. Không gửi khóa qua chat hoặc lưu trong GitHub. Nhập khóa trên iPhone ở mục Tìm trong AutoMedia X. Khóa chỉ giữ trong bộ nhớ. Truy vấn và yêu cầu phát gửi tới Google/YouTube. Không sử dụng khóa sản xuất. Kiểm tra hạn mức trước khi thử.
3. Gõ từ khóa trên iPhone, chọn Tìm video. Tối đa 8 kết quả trước khi lọc. Bỏ video không cho nhúng hoặc chưa xác định chắc chắn không phải video cho trẻ em. HTTP 403 cần kiểm tra hạn mức, khóa và bundle. Lỗi player 153 cần kiểm tra định danh Referer. Chọn kết quả để phát. Nếu hệ thống chặn tự phát, bấm Play trong trình phát YouTube.
4. Bản xe đã ký đúng quyền: mở AutoMedia X trên iPhone, giữ ứng dụng ở tiền cảnh, mở trên xe. Chọn kết quả hoặc tìm lại một trong ba từ khóa gần nhất. Chưa hỗ trợ gõ mới trực tiếp trên xe. Nếu cần, bấm AirPlay trên iPhone và chọn màn hình xe. WKWebView chỉ chứa trình phát chính thức, chưa xác minh chuyển hình từ trình phát này sang CarPlay. Rời app sang nền sẽ đóng trình phát. Không tự nhận diện số P qua API.
5. Chỉ đạt khi màn hình xe có hình YouTube chuyển động và tiếng đồng bộ. Nếu video khác lên hình còn video YouTube không lên, ghi lỗi riêng theo trình phát. Nếu không có app trên xe, kiểm tra quyền đã ký và khả năng xe. Nếu xe không hỗ trợ video thì dừng đường này. Ghi mẫu xe, năm, đầu màn hình, firmware, cách kết nối, mã lỗi và kết quả, không gửi khóa API.
 
## Tài liệu
https://support.apple.com/guide/iphone/xykemxkw6he5/ios
https://developer.apple.com/videos/play/wwdc2026/212/
https://developer.apple.com/contact/carplay
https://developers.google.com/youtube/data/v3/docs/search/list
https://developers.google.com/youtube/terms/required-minimum-functionality
https://developers.google.com/youtube/data/guides/made_for_kids_status
