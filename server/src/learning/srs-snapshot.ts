import type { Queryable } from '../db/pool.js';
import { API_ERROR_CODES, HttpError } from '../http/http-error.js';

/** Phiên bản `progress.data` của LingoBrain mà server hiểu (eng/js/sync-merge.js). */
export const SUPPORTED_PROGRESS_VERSION = 1;
export const WORD_ID_PATTERN = /^[A-Za-z0-9_-]{1,100}$/;
export const SRS_STATES = ['new', 'learning', 'review', 'relearn'] as const;

/** Lịch ôn rút gọn của một từ; không kèm lịch sử chấm hay câu người học viết. */
export interface SrsSnapshotRecord {
  readonly ivl: number;
  readonly due: number;
  readonly state: (typeof SRS_STATES)[number];
  readonly reps: number;
  readonly lapses: number;
}

export type SrsSnapshot = Readonly<Record<string, SrsSnapshotRecord>>;

export interface SrsSource {
  readSnapshot(userId: number): Promise<SrsSnapshot>;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function toNumber(value: unknown): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : 0;
}

/** Rút gọn `progress.data.srs`; bản ghi hỏng bị bỏ qua để không làm hỏng cả lịch ôn. */
export function toSrsSnapshot(srs: unknown): SrsSnapshot {
  if (!isRecord(srs)) return {};
  const snapshot: Record<string, SrsSnapshotRecord> = {};
  for (const [wordId, record] of Object.entries(srs)) {
    if (!WORD_ID_PATTERN.test(wordId) || !isRecord(record)) continue;
    const state = SRS_STATES.find((known) => known === record.state);
    if (state === undefined) continue;
    snapshot[wordId] = {
      ivl: toNumber(record.ivl),
      due: toNumber(record.due),
      state,
      reps: toNumber(record.reps),
      lapses: toNumber(record.lapses),
    };
  }
  return snapshot;
}

/** Đọc lịch ôn từ `public.progress`; chỉ SELECT, không bao giờ ghi SM-2. */
export class PgSrsRepository implements SrsSource {
  constructor(private readonly db: Queryable) {}

  async readSnapshot(userId: number): Promise<SrsSnapshot> {
    const result = await this.db.query<{ version: unknown; srs: unknown }>(
      `SELECT data->'v' AS version, data->'srs' AS srs FROM public.progress WHERE user_id = $1`,
      [userId],
    );
    const row = result.rows[0];
    if (row === undefined) return {};
    // Cấu trúc tiến độ đã đổi: trả lỗi tạm thời thay vì lịch ôn sai.
    if (row.version !== SUPPORTED_PROGRESS_VERSION) {
      throw new HttpError(503, 'Game đang cập nhật để đọc tiến độ LingoBrain mới, thử lại sau', API_ERROR_CODES.progressVersion);
    }
    return toSrsSnapshot(row.srs);
  }
}
