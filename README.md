# RoleChat (iOS)

Ứng dụng nhắn tin **AI Roleplay** cho iOS (iOS 14+, UIKit / Objective-C), build tự động ra cả **`.ipa`** (sideload) và **`.tipa`** (TrollStore) trên GitHub Actions (`ubuntu-22.04` + Theos).

## Tính năng nổi bật

- **Giao diện nhắn tin quen thuộc**: Danh sách đoạn chat, tìm kiếm offline, ghim/nhân bản/xoá đoạn chat, bong bóng tin nhắn hỗ trợ định dạng roleplay (`*hành động*`, `**nhấn mạnh**`, `` `code` ``).
- **Tuỳ biến riêng từng đoạn chat**: Mỗi cuộc trò chuyện có tên nhân vật, avatar (emoji hoặc ảnh), **System Prompt** riêng, lời chào mở đầu, Persona người dùng, và có thể chọn Provider/Model/tham số riêng (`temperature`, `top_p`, `max_tokens`, `presence_penalty`, `frequency_penalty`, `stop`, `streaming`, `context_message_limit`, `extra_body` JSON).
- **Chỉnh sửa output AI & Swipes**: Sửa trực tiếp bất kỳ tin nhắn nào của AI sau khi tạo xong, tạo lại (Regenerate) với nhiều phiên bản (`◀ 1/3 ▶`), tiếp tục viết (Continue), và xoá từ mốc bất kỳ.
- **Chi tiết lỗi đầy đủ**: Hiển thị bong bóng lỗi trong khung chat kèm nút **Xem chi tiết** (HTTP status, `NSError`, URL, model, raw response body, sao chép báo lỗi) và **Thử lại**.
- **Offline-first & LAN AI**: Lưu toàn bộ dữ liệu trên máy (đọc, tìm kiếm, chỉnh sửa, sao lưu JSON/Markdown không cần mạng), lưu API Key trong iOS Keychain, hỗ trợ gọi trực tiếp các server OpenAI-compatible nội bộ (Ollama, LM Studio) qua LAN.
- **Khoá ứng dụng bằng Face ID / Touch ID / Mật mã iPhone**: Tích hợp `LocalAuthentication`, màn hình làm mờ bảo vệ quyền riêng tư khi chuyển ứng dụng (App Switcher) và tuỳ chọn thời gian tự động khoá.

## Build trên GitHub Actions

Workflow `.github/workflows/build.yml` chạy trên `ubuntu-22.04` với Theos + Linux iOS Toolchain và xuất 2 file trong artifact `RoleChat-iOS`:
- `RoleChat.ipa` (cài qua AltStore / SideStore / Sideloadly / ESign)
- `RoleChat.tipa` (cài qua TrollStore)
