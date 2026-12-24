# Fish Lexicon — nguồn tài nguyên

- Hình sinh vật (cá, cá mập, cá heo, cá voi, bạch tuộc, tiên cá, sứa, thuỷ quái), đáy biển, tháp pháo, vũ khí, xu, hiệu ứng, âm thanh: vẽ bằng code trong `scripts/game/*.gd` và shader `shaders/*.gdshader` của dự án. Không dùng hình của game khác.
- Âm phát âm từ vựng: MP3 do server LingoBrain cung cấp (thư mục `audio/`).
- Font: font mặc định của Godot Engine (MIT).
- Engine: Godot Engine 4.8 (MIT), https://godotengine.org/license

## Chạy, test, xuất bản

- Mở bằng Godot 4.8: `Godot --path .` (máy dev hiện có Godot ở `D:\tools\godot`).
- Test: `Godot --headless --path . --script res://tests/run_tests.gd` (mã thoát 1 nếu có test hỏng).
- Chụp ảnh soát đồ hoạ: `Godot --path . --script res://tools/capture_preview.gd -- <thư mục>`.
- Xuất `.exe`: cài export templates 4.8 (Editor → Manage Export Templates), rồi `Godot --headless --path . --export-release "Windows Desktop" build/FishLexicon.exe`.
- Lần đầu chạy: nhập địa chỉ server LingoBrain (ví dụ `https://<tên miền>`), tên đăng nhập và mật khẩu.
- Server của game (`fish-server`) mặc định ở `<địa chỉ LingoBrain>/fish`; cách chạy và triển khai: `server/README.md`.

## Điều khiển

- Chuột: ngắm và bắn; con lăn hoặc nút −/+ đổi mức cược.
- Phím 1–4 đổi vũ khí: 1 Lưới (x1), 2 Thuỷ lôi (x2), 3 Laser (x2, trúng ngay con đầu tiên trên đường ngắm), 4 Sấm sét (x3, như laser).
  Hệ số nhân cả giá mỗi phát lẫn xu thưởng khi bắt đúng.
- Tab bật/tắt chế độ gõ chữ: cá mang nghĩa tiếng Việt, gõ từ tiếng Anh, mỗi chữ đúng bắn 1 phát (đổi vũ khí bằng nút).
- Space nghe lại từ; Esc tạm dừng; khi thuỷ quái xuất hiện: gõ từ tiếng Anh.
