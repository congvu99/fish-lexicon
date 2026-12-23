import { API_ERROR_CODES, HttpError } from '../http/http-error.js';
import { WORD_ID_PATTERN } from '../learning/srs-snapshot.js';

// Giá trị số lưu DB (khớp CHECK trong 001-fish-schema.sql và scripts/net/event_queue.gd): không đổi số cũ, chỉ thêm ở cuối.
export const GAME_OUTCOME = { CORRECT: 1, WRONG: 2, ESCAPED: 3 } as const;
export const GAME_MODE = { AIM_MEANING: 1, TYPE_BOSS: 2, LISTEN: 3, TYPE_WORD: 4 } as const;

export const EVENT_BATCH_MAX = 200;
export const RESPONSE_MS_MAX = 600_000;
const DAY_MS = 86_400_000;
// Game offline lâu vẫn gửi được; đồng hồ máy chơi được lệch tối đa một ngày về phía trước.
const PAST_LIMIT_MS = 30 * DAY_MS;
const FUTURE_LIMIT_MS = DAY_MS;
const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export interface GameEvent {
  readonly id: string;
  readonly wordId: string;
  readonly outcome: number;
  readonly mode: number;
  readonly confusedWith: string | null;
  readonly responseMs: number | null;
  readonly playedAt: number;
}

function isWordId(value: unknown): value is string {
  return typeof value === 'string' && WORD_ID_PATTERN.test(value);
}

function isEnumValue(value: unknown, values: Readonly<Record<string, number>>): value is number {
  return typeof value === 'number' && Object.values(values).includes(value);
}

function isInteger(value: unknown): value is number {
  return Number.isSafeInteger(value);
}

function isResponseTime(value: unknown): value is number {
  return isInteger(value) && value >= 0 && value <= RESPONSE_MS_MAX;
}

/** Kiểm cấu trúc một sự kiện; sai thì trả `null`. Thời điểm chơi được kiểm riêng ở `isWithinAcceptedWindow`. */
export function parseGameEvent(value: unknown): GameEvent | null {
  if (typeof value !== 'object' || value === null) return null;
  const event = value as Record<string, unknown>;
  const confusedWith = event.confusedWith ?? null;
  const responseMs = event.responseMs ?? null;
  if (typeof event.id !== 'string' || !UUID_PATTERN.test(event.id) || !isWordId(event.wordId)) return null;
  if (!isEnumValue(event.outcome, GAME_OUTCOME) || !isEnumValue(event.mode, GAME_MODE)) return null;
  if (!isInteger(event.playedAt)) return null;
  if (confusedWith !== null && !isWordId(confusedWith)) return null;
  if (responseMs !== null && !isResponseTime(responseMs)) return null;
  return {
    id: event.id.toLowerCase(),
    wordId: event.wordId,
    outcome: event.outcome,
    mode: event.mode,
    confusedWith,
    responseMs,
    playedAt: event.playedAt,
  };
}

/** Đọc cả lô; một sự kiện sai cấu trúc làm hỏng cả lô vì đó là lỗi của game, không phải lỗi mạng. */
export function parseEventBatch(body: unknown): GameEvent[] {
  const events = typeof body === 'object' && body !== null && 'events' in body ? body.events : undefined;
  if (!Array.isArray(events) || events.length === 0 || events.length > EVENT_BATCH_MAX) {
    throw new HttpError(400, `Cần 1–${EVENT_BATCH_MAX} sự kiện`, API_ERROR_CODES.invalidRequest);
  }
  return events.map((value) => {
    const event = parseGameEvent(value);
    if (event === null) throw new HttpError(400, 'Sự kiện sai định dạng', API_ERROR_CODES.invalidRequest);
    return event;
  });
}

export function isWithinAcceptedWindow(event: GameEvent, now: number): boolean {
  return event.playedAt >= now - PAST_LIMIT_MS && event.playedAt <= now + FUTURE_LIMIT_MS;
}
