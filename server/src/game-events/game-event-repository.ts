import type { Queryable } from '../db/pool.js';
import { GAME_OUTCOME, type GameEvent } from './event-rules.js';

const EVENT_RETENTION_DAYS = 90;
const WEAK_WORDS_MAX = 200;

export interface WeakWord {
  readonly id: string;
  readonly wrong: number;
  readonly correct: number;
  readonly lastWrongAt: number;
  readonly confusedWith: readonly string[];
}

export interface GameEventStore {
  /** Ghi các sự kiện chưa có; trả số dòng mới (gửi lại cùng id thì không tính). */
  insertEvents(userId: number, events: readonly GameEvent[]): Promise<number>;
  /** Từ chơi sai trong `days` ngày gần đây, lần sai mới nhất đứng trước. */
  readWeakWords(userId: number, days: number): Promise<WeakWord[]>;
}

interface WeakWordRow {
  readonly word_id: string;
  readonly wrong: number;
  readonly correct: number;
  readonly last_wrong_at: Date;
  readonly confused_with: string[] | null;
}

export class PgGameEventRepository implements GameEventStore {
  constructor(private readonly db: Queryable) {}

  async insertEvents(userId: number, events: readonly GameEvent[]): Promise<number> {
    if (events.length === 0) return 0;
    const inserted = await this.db.query<{ id: string }>(
      `INSERT INTO fish.game_events
         (user_id, client_event_id, word_id, outcome, mode, confused_with, response_ms, played_at)
       SELECT $1::int, * FROM unnest(
         $2::uuid[], $3::text[], $4::smallint[], $5::smallint[], $6::text[], $7::int[], $8::timestamptz[])
       ON CONFLICT (user_id, client_event_id) DO NOTHING
       RETURNING id`,
      [
        userId,
        events.map((event) => event.id),
        events.map((event) => event.wordId),
        events.map((event) => event.outcome),
        events.map((event) => event.mode),
        events.map((event) => event.confusedWith),
        events.map((event) => event.responseMs),
        events.map((event) => new Date(event.playedAt).toISOString()),
      ],
    );
    return inserted.rows.length;
  }

  async readWeakWords(userId: number, days: number): Promise<WeakWord[]> {
    // Boss/cá thoát (ESCAPED) cũng tính là chưa nhớ, nên "sai" là mọi kết quả khác CORRECT.
    const result = await this.db.query<WeakWordRow>(
      `SELECT word_id,
              (count(*) FILTER (WHERE outcome <> $3))::int AS wrong,
              (count(*) FILTER (WHERE outcome = $3))::int AS correct,
              max(played_at) FILTER (WHERE outcome <> $3) AS last_wrong_at,
              array_agg(DISTINCT confused_with) FILTER (WHERE confused_with IS NOT NULL) AS confused_with
         FROM fish.game_events
        WHERE user_id = $1 AND played_at > now() - make_interval(days => $2)
        GROUP BY word_id
       HAVING count(*) FILTER (WHERE outcome <> $3) > 0
        ORDER BY last_wrong_at DESC, word_id
        LIMIT ${WEAK_WORDS_MAX}`,
      [userId, days, GAME_OUTCOME.CORRECT],
    );
    return result.rows.map((row) => ({
      id: row.word_id,
      wrong: row.wrong,
      correct: row.correct,
      lastWrongAt: row.last_wrong_at.getTime(),
      confusedWith: row.confused_with ?? [],
    }));
  }
}

/** Xoá sự kiện quá hạn lưu; trả số dòng đã xoá. */
export async function purgeExpiredEvents(db: Queryable): Promise<number> {
  const deleted = await db.query<{ id: string }>(
    'DELETE FROM fish.game_events WHERE played_at < now() - make_interval(days => $1) RETURNING id',
    [EVENT_RETENTION_DAYS],
  );
  return deleted.rows.length;
}

/**
 * Xoá sự kiện của tài khoản LingoBrain đã bị xoá; trả số dòng đã xoá.
 * Bỏ qua khi `public.users` rỗng: nhiều khả năng đang trỏ nhầm database, xoá lúc đó sẽ mất sạch dữ liệu game.
 */
export async function purgeEventsOfDeletedUsers(db: Queryable): Promise<number> {
  const deleted = await db.query<{ id: string }>(
    `DELETE FROM fish.game_events AS event
      WHERE EXISTS (SELECT 1 FROM public.users)
        AND NOT EXISTS (SELECT 1 FROM public.users AS account WHERE account.id = event.user_id)
      RETURNING event.id`,
  );
  return deleted.rows.length;
}
