# fish-server

API của game Fish Lexicon. Chạy riêng, chỉ dùng chung PostgreSQL với LingoBrain:

- Bảng `public.*` của LingoBrain: chỉ đọc (phiên đăng nhập, bộ từ, audio index, lịch ôn). Không bao giờ ghi SM-2.
- Schema `fish`: dữ liệu game, bảng do server tự tạo lúc khởi động (`src/db/migrations`).
- Đăng nhập, đăng xuất và file MP3: game gọi thẳng LingoBrain. fish-server chỉ kiểm token trong `public.sessions`.

## API (`/fish/api/*`)

Trừ `health` và `ready`, mọi API cần `Authorization: Bearer <token LingoBrain>`, tối đa 60 lần/phút mỗi tài khoản.

| API | Trả về |
|---|---|
| `GET health` | Process còn sống (200 cả khi DB sập) |
| `GET ready` | 200 khi đã nối DB và chạy xong migration, ngược lại 503 |
| `GET words` | `{words: [{id, word, ipa, pos, meaning, emoji}]}` |
| `GET audio-index` | `{items: {<câu>: <file mp3>}}` |
| `GET snapshot` | `{srs: {<id>: {ivl, due, state, reps, lapses}}, at}` |
| `GET weak-words?days=14` | `{days, words: [{id, wrong, correct, lastWrongAt, confusedWith}]}`, `days` 1–90 |
| `POST events` | Gửi `{events: [...]}` (1–200), trả `{accepted, duplicate, skipped}`; gửi lại cùng `id` không nhân đôi |

## Chạy trên máy dev

Cần Node ≥ 22.13 và biến môi trường `DATABASE_URL` trỏ tới DB LingoBrain bằng role `fish_app`. `PORT` mặc định 3190.

```bash
npm ci
npm run dev        # chạy từ mã nguồn
npm test           # Postgres nhúng, không cần DB; so hợp đồng với repo LingoBrain đặt cạnh (../eng) nếu có
npm run typecheck && npm run lint && npm run build
```

Game mặc định gọi `<địa chỉ LingoBrain>/fish`. Khi chạy local không có Caddy, ghi đè trong `settings.cfg` ở thư mục dữ liệu của game (`%APPDATA%\Godot\app_userdata\<tên project>`):

```ini
[server]
url="http://localhost:3000"
fish_url="http://localhost:3190/fish"
```

Đổi địa chỉ LingoBrain trên màn đăng nhập sẽ xoá `fish_url`, để token không bị gửi sang server cũ.

Triển khai: [`docs/deployment-guide.md`](docs/deployment-guide.md).
