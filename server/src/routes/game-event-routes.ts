import type { FastifyInstance } from 'fastify';
import { isWithinAcceptedWindow, parseEventBatch } from '../game-events/event-rules.js';
import type { GameEventStore } from '../game-events/game-event-repository.js';
import type { AuthorizeRequest } from '../http/api-guard.js';
import { apiPath } from '../http/api-path.js';
import type { DeckSource } from '../learning/deck-repository.js';

export interface GameEventRouteServices {
  readonly deck: DeckSource;
  readonly events: GameEventStore;
  readonly now?: () => number;
}

// Lô 200 sự kiện khoảng 50 KB.
const EVENTS_BODY_LIMIT_BYTES = 64 * 1024;
const WEAK_DAYS_DEFAULT = 14;
const WEAK_DAYS_MAX = 90;

/** Số ngày xét từ yếu: thiếu hoặc sai thì dùng mặc định, ngoài khoảng thì kẹp về 1–90. */
export function parseWeakDays(raw: unknown): number {
  if (typeof raw !== 'string' || !/^\d{1,3}$/.test(raw)) return WEAK_DAYS_DEFAULT;
  return Math.min(WEAK_DAYS_MAX, Math.max(1, Number(raw)));
}

export function registerGameEventRoutes(
  scope: FastifyInstance,
  services: GameEventRouteServices,
  authorize: AuthorizeRequest,
): void {
  const now = services.now ?? Date.now;

  scope.post(apiPath('events'), { bodyLimit: EVENTS_BODY_LIMIT_BYTES }, async (request) => {
    const user = await authorize(request);
    const batch = parseEventBatch(request.body);
    const { wordIds } = await services.deck.readDeck();
    const receivedAt = now();
    // Sự kiện quá cũ hoặc của từ đã gỡ khỏi bộ chỉ bị bỏ qua: trả 400 sẽ làm game vứt cả lô.
    const accepted = batch.filter((event) => isWithinAcceptedWindow(event, receivedAt) && wordIds.has(event.wordId));
    const inserted = await services.events.insertEvents(user.userId, accepted);
    return { accepted: inserted, duplicate: accepted.length - inserted, skipped: batch.length - accepted.length };
  });

  scope.get<{ Querystring: { days?: unknown } }>(apiPath('weak-words'), async (request) => {
    const user = await authorize(request);
    const days = parseWeakDays(request.query.days);
    return { days, words: await services.events.readWeakWords(user.userId, days) };
  });
}
