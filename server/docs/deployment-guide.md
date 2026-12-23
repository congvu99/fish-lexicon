# Deploy fish-server lên VPS (cạnh LingoBrain)

Chạy trên **đúng VPS đang chạy LingoBrain**, cùng cách với HeroX: user `deploy`, code ở `/srv/apps/<app>`, Caddy dùng chung qua mạng `web`. Agent không deploy; mọi lệnh dưới đây do bạn chạy.

**Nhãn khối lệnh:** `WINDOWS` máy của bạn · `SERVER` phiên `ssh vps`, user `deploy` · `FILE` nội dung file. Thay `<domain>` bằng tên miền LingoBrain.

```
Game (.exe) ── https://<domain>
        │
        ▼
Caddy ─┬─ /fish/api/*  → fish-server:3190   API game. Không mở cổng
       └─ còn lại      → như cũ             LingoBrain: đăng nhập, MP3
                │
fish-server ── mạng lingobrain_default ──► db (Postgres của LingoBrain)
     role fish_app: chỉ ĐỌC các cột cần ở public, ghi trong schema `fish`
```

## 1. Điều kiện trước

`SERVER`
```bash
cd /srv/apps/lingobrain && docker compose ps
docker network ls --format '{{.Name}}' | grep -xE 'web|lingobrain_default'
```

- ☐ `app`, `db` đều `healthy`; in đủ 2 mạng `web` và `lingobrain_default`.
- ☐ Nhánh `main` của repo fish-lexicon trên GitHub đã có thư mục `server/`.

## 2. Clone code

`SERVER`
```bash
cd /srv/apps && git clone --depth 1 https://github.com/congvu99/fish-lexicon.git
```

## 3. Tạo role `fish_app` và file `.env`

Script nằm ngoài repo: `D:\DB-Backup\FishLexicon\2026\20261223\fish.role_fish_app_171512_after.sql` (rollback: file `_before.sql` cùng thư mục). Role chỉ `SELECT` được đúng các cột server dùng, không có `users.pass_hash`.

`WINDOWS`
```powershell
scp "D:\DB-Backup\FishLexicon\2026\20261223\fish.role_fish_app_171512_after.sql" vps:/tmp/fish-role.sql
```

`SERVER` (backup trước, rồi dán nguyên khối thứ hai)
```bash
cd /srv/apps/lingobrain && bash deploy/backup.sh
```
```bash
cd /srv/apps/fish-lexicon/server
if [ -f .env ]; then
  echo ".env đã có, bỏ qua (role đã tạo từ lần trước)"
else
  FISH_DB_PASSWORD=$(openssl rand -hex 24)
  (cd /srv/apps/lingobrain && docker compose exec -T db \
      psql -U lingo -d lingobrain -v ON_ERROR_STOP=1 -v fish_app_password="$FISH_DB_PASSWORD") \
    < /tmp/fish-role.sql \
  && printf 'DATABASE_URL=postgres://fish_app:%s@db:5432/lingobrain\nPGSSL=false\n' "$FISH_DB_PASSWORD" > .env
  unset FISH_DB_PASSWORD
fi
chmod 600 .env
rm -f /tmp/fish-role.sql
```

- ☐ Bảng quyền in ra có `audio_clips`, `deck_meta`, `progress`, `sessions`, `users`, `words`, đều là `SELECT`, **không** có `pass_hash`.
- ☐ Dòng cuối: `fish | fish_app`.

## 4. Chạy server

`SERVER`
```bash
cd /srv/apps/fish-lexicon && bash server/deploy/deploy.sh
cd server && docker compose ps && docker compose logs --tail 30 fish-server
```

- ☐ Kết thúc bằng `deploy ok: <commit>`; `fish-server` là `healthy`.
- ☐ Log có `Đã áp dụng migration: 001-fish-schema.sql`, không có `permission denied` hay `password authentication failed`.

## 5. Gắn vào Caddy

`SERVER`
```bash
cp /srv/caddy/conf/sites/lingobrain.caddy /srv/caddy/conf/sites/lingobrain.caddy.bak-$(date +%Y%m%d-%H%M)
```

Thêm khối dưới đây vào trong site `<domain>`, **giữ nguyên mọi khối đang có** (LingoBrain, HeroX nếu có):

`FILE` `/srv/caddy/conf/sites/lingobrain.caddy`
```caddy
	# Game Fish Lexicon: dùng handle, không dùng handle_path, vì server định tuyến theo /fish/api/…
	handle /fish/api/* {
		reverse_proxy fish-server:3190
	}
```

Nếu LingoBrain đang là `reverse_proxy lingobrain:3000` đứng một mình, bọc nó lại thành `handle { reverse_proxy lingobrain:3000 }`; không bọc thì hai khối có thể xử lý chồng nhau.

`SERVER`
```bash
cd /srv/caddy
docker compose exec caddy caddy validate --config /etc/caddy/Caddyfile \
  && docker compose exec -w /etc/caddy caddy caddy reload
```

## 6. Kiểm tra

`WINDOWS`
```powershell
curl.exe -s https://<domain>/fish/api/ready                                  # {"status":"ready"}
curl.exe -s -o NUL -w "%{http_code}\n" https://<domain>/fish/api/snapshot    # 401 (chưa đăng nhập)
curl.exe -s -o NUL -w "%{http_code}\n" https://<domain>/api/words            # 200 (LingoBrain như cũ)
```

- ☐ Mở game, nhập `https://<domain>`, đăng nhập, chơi vài lượt rồi thoát. Kết quả đã vào DB:

`SERVER`
```bash
cd /srv/apps/lingobrain && docker compose exec -T db psql -U lingo -d lingobrain \
  -c "SELECT mode, outcome, count(*) FROM fish.game_events GROUP BY 1, 2 ORDER BY 1, 2;"
```

Giám sát: gọi `https://<domain>/fish/api/ready`. Không dùng `health`, vì nó vẫn 200 khi DB chết.

## 7. Cập nhật, backup, gỡ

- **Bản mới:** push lên GitHub rồi `ssh vps "cd /srv/apps/fish-lexicon && bash server/deploy/deploy.sh"`. Script backup DB, thay container, và tự quay về bản cũ nếu bản mới không sẵn sàng.
- **Backup:** schema `fish` nằm trong DB LingoBrain nên cron backup của LingoBrain đã gồm. Khôi phục bản backup đó sẽ đưa cả LingoBrain về cùng thời điểm.
- **Tạm tắt:** chép lại file Caddy `.bak-…`, reload Caddy, rồi `cd /srv/apps/fish-lexicon/server && docker compose down`. Dữ liệu còn nguyên; LingoBrain không bị ảnh hưởng.
- **Gỡ hẳn (mất dữ liệu game):** backup, rồi chạy hai lệnh `DROP` trong file `_before.sql` bằng tài khoản `lingo`.

## 8. Sự cố thường gặp

| Hiện tượng | Nguyên nhân | Xử lý |
|---|---|---|
| `/fish/api/ready` mãi 503, log `permission denied` | Chưa chạy script role | Làm lại mục 3 |
| `password authentication failed for user "fish_app"` | `.env` tạo lại sau khi role đã có (script không đổi mật khẩu cũ) | `ALTER ROLE fish_app PASSWORD …` cho khớp `.env`, rồi `docker compose up -d --force-recreate fish-server` |
| `/fish/api/*` trả 404 của LingoBrain | Thiếu khối Caddy | Mục 5 |
| `/fish/api/*` trả 502 | Container chưa chạy | `docker compose logs fish-server` |
| Game báo "đang cập nhật để đọc tiến độ…" hoặc snapshot 503 | LingoBrain đổi phiên bản `progress.data` | Cập nhật `SUPPORTED_PROGRESS_VERSION` cùng cách đọc, chạy lại test hợp đồng |
| Ai cũng bị 429 cùng lúc | Sai số proxy | `TRUST_PROXY_HOPS=1`; có Cloudflare trước Caddy thì `2` |
