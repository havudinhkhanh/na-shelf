# na trên kệ sách

App iOS nhỏ: nền đen hoặc trắng trơn, kệ sách vẽ nét, **na** leo trèo trên các kệ. Chuyển động dùng đúng bộ khung quay từ video của na bên my-bit (đi, nhảy, ngồi, liếm chân, nằm, ngủ, vươn vai…), nắn hình giữa các khung nên mượt theo tần số màn hình.

- **Trong app**: chạm na → na phản ứng · chạm một kệ → na nhảy tới đó · chạm chỗ trống → hiện nút (◐ đổi nền, ◎ lưu hình nền).
- **Live Photo**: chọn động tác → app lưu Live Photo vào Ảnh → Cài đặt › Hình nền › Thêm hình nền mới › Ảnh › chọn ảnh đó.
- **Widget**: nhỏ / vừa / lớn, màn hình khoá (chữ nhật, tròn, dòng chữ). na đổi dáng theo giờ; chạm widget = vuốt ve.

## Build bằng Xcode trên Mac

```
cd ~/Documents/GitHub/na-shelf
git pull && xcodegen generate && open NaShelf.xcodeproj
```
Cắm iPhone, chọn iPhone ở thanh trên cùng, bấm ▶︎. Lần đầu: iPhone › Cài đặt › Cài đặt chung › VPN & Quản lý thiết bị › tin cậy "Apple Development: Khanh Ha". Apple ID miễn phí: app chạy 7 ngày, hết hạn thì bấm ▶︎ lại.

## Cài lên iPhone (không cần tài khoản 99 USD)

Mỗi lần đẩy code lên `main`, GitHub Actions build ra `NaShelf.ipa` (chưa ký) và đăng ở bản phát hành **latest**.

**Làm 1 lần trên Mac:**
1. iPhone: Cài đặt › Quyền riêng tư & Bảo mật › **Chế độ nhà phát triển** → bật.
2. Cài **SideStore** theo hướng dẫn tại sidestore.io (dùng Apple ID của bạn, cài thêm LocalDevVPN).

**Từ đó về sau, chỉ trên điện thoại:**
1. Mở SideStore › Sources › **+** → dán nguồn:
   `https://github.com/havudinhkhanh/na-shelf/releases/latest/download/apps.json`
2. Cài **na** từ nguồn đó. Bản mới hiện ở tab Updates.
3. Apple ID miễn phí: app hết hạn sau 7 ngày — SideStore tự gia hạn (mở SideStore › My Apps › Refresh All nếu cần).

## Cấu trúc

App vẽ thẳng bằng **Core Animation ở 120 hình/giây** (WKWebView trên iPhone bị khoá 60), na được nắn hình liên tục giữa các khung video nên mịn đúng nhịp màn hình ProMotion.

| Thư mục | Nội dung |
|---|---|
| `NaShelf/Engine/` | bộ máy hình mèo (giải mã bảng khung, nắn hình DTW, phát clip, đi, nhảy) + bộ não & tính cách đanh đá |
| `NaShelf/Scene/` | cảnh: CADisplayLink 120 Hz, CAShapeLayer, bụi CAEmitter, parallax UIMotionEffect, kệ nhún, đổi nền vòng lan, bong bóng lời, xuất Live Photo |
| `NaShelf/` | SwiftUI: nút Liquid Glass, sheet Live Photo, rung phản hồi |
| `NaWidget/` | widget WidgetKit có nút chạm (không cần App Group) |
| `web/` | bản xem thử trên trình duyệt + nguồn dựng ảnh widget; `web/seq/` là bảng khung video (app dùng chung) |
| `tools/render_assets.py` | dựng sẵn ảnh widget + biểu tượng |
| `project.yml` | XcodeGen – CI tự tạo `.xcodeproj` |

Nhật ký build mới nhất nằm ở nhánh `ci-log`.
