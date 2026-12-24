-- Dữ liệu game Fish Lexicon, tách hẳn khỏi bảng LingoBrain ở schema public (chỉ đọc).
-- Schema fish và bảng fish.schema_migrations do migrate.ts tạo trước khi chạy file này.
-- Không có FK sang public.users để role fish_app không cần quyền REFERENCES; tài khoản đã xoá được dọn định kỳ.

-- Kết quả chơi. outcome: 1=đúng, 2=sai, 3=cá/boss thoát khi đang gõ.
-- mode: 1=bắn theo nghĩa, 2=gõ từ boss, 3=nghe, 4=chế độ gõ chữ. Không đổi số cũ, chỉ thêm số mới ở cuối.
-- UNIQUE (user_id, client_event_id): game gửi lại cùng lô sau khi mất mạng không nhân đôi dòng.
CREATE TABLE IF NOT EXISTS fish.game_events (
  id bigserial PRIMARY KEY,
  user_id int NOT NULL,
  client_event_id uuid NOT NULL,
  word_id text NOT NULL,
  outcome smallint NOT NULL CHECK (outcome BETWEEN 1 AND 3),
  mode smallint NOT NULL CHECK (mode BETWEEN 1 AND 4),
  confused_with text,
  response_ms int CHECK (response_ms BETWEEN 0 AND 600000),
  played_at timestamptz NOT NULL,
  UNIQUE (user_id, client_event_id)
);
CREATE INDEX IF NOT EXISTS game_events_user_played ON fish.game_events (user_id, played_at);
