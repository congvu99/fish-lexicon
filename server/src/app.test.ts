import { randomUUID } from 'node:crypto';
import type { FastifyInstance } from 'fastify';
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { EmbeddedPostgres } from '../test/embedded-postgres.js';
import { buildApp } from './app.js';
import { hashSessionToken } from './auth/eng-session.js';
import { PgSessionRepository } from './auth/session-repository.js';
import { loadConfig } from './config.js';
import { loadMigrations, runMigrations } from './db/migrate.js';
import {
  PgGameEventRepository,
  purgeEventsOfDeletedUsers,
  purgeExpiredEvents,
} from './game-events/game-event-repository.js';
import { PgDeckRepository } from './learning/deck-repository.js';
import { PgSrsRepository } from './learning/srs-snapshot.js';

const WORDS = [
  { id: 'w-run', word: 'run', ipa: '/rʌn/', pos: 'verb', meaning: 'chạy', emoji: '🏃' },
  { id: 'w-walk', word: 'walk', ipa: '/wɔːk/', pos: 'verb', meaning: 'đi bộ', emoji: '🚶' },
];
const AUDIO = { run: '0123456789ab.mp3' };
const REVIEW_RECORD = { ivl: 3, due: 1000, state: 'review', reps: 2, lapses: 1 };
const PROGRESS = { v: 1, srs: { 'w-run': { ...REVIEW_RECORD, ef: 2.5, hist: [], sentences: ['riêng tư'] } } };
const TOKEN = 'a'.repeat(43);
const OTHER_TOKEN = 'b'.repeat(43);
const EXPIRED_TOKEN = 'c'.repeat(43);
const DAY_MS = 86_400_000;

let database: EmbeddedPostgres;
let app: FastifyInstance;
let userId: number;
let otherUserId: number;
let ready = true;

function get(path: string, token: string | null = TOKEN) {
  return app.inject({
    method: 'GET',
    url: `/fish/api/${path}`,
    headers: token === null ? {} : { authorization: `Bearer ${token}` },
  });
}

function postEvents(events: unknown, token = TOKEN) {
  return app.inject({
    method: 'POST',
    url: '/fish/api/events',
    headers: { authorization: `Bearer ${token}` },
    payload: { events },
  });
}

function event(overrides: Record<string, unknown> = {}) {
  return { id: randomUUID(), wordId: 'w-run', outcome: 2, mode: 4, playedAt: Date.now(), ...overrides };
}

async function countEvents(): Promise<number> {
  const result = await database.query<{ total: number }>('SELECT count(*)::int AS total FROM fish.game_events');
  return result.rows[0]?.total ?? -1;
}

beforeAll(async () => {
  database = await EmbeddedPostgres.create();
  await runMigrations(database, await loadMigrations());
  userId = await database.seedUser('player', PROGRESS);
  otherUserId = await database.seedUser('other', { v: 1, srs: {} });
  await database.seedSession(userId, hashSessionToken(TOKEN));
  await database.seedSession(otherUserId, hashSessionToken(OTHER_TOKEN));
  await database.seedSession(userId, hashSessionToken(EXPIRED_TOKEN), 181);
});

beforeEach(async () => {
  ready = true;
  await database.exec('DELETE FROM fish.game_events');
  await database.query('UPDATE public.progress SET data = $2 WHERE user_id = $1', [userId, JSON.stringify(PROGRESS)]);
  await database.seedDeck(WORDS, AUDIO, 'hash-1');
  // App mới cho mỗi test: bộ đếm giới hạn tần suất và cache bộ từ bắt đầu lại từ đầu.
  app = buildApp(loadConfig({}), {
    logger: false,
    services: {
      sessions: new PgSessionRepository(database),
      deck: new PgDeckRepository(database),
      srs: new PgSrsRepository(database),
      events: new PgGameEventRepository(database),
      isReady: () => ready,
    },
  });
});

afterEach(() => app.close());
afterAll(() => database.close());

describe('readiness and authentication', () => {
  it('stays healthy but not ready while migrations run', async () => {
    ready = false;
    expect((await get('health', null)).statusCode).toBe(200);
    expect((await get('ready', null)).statusCode).toBe(503);
    expect((await get('snapshot')).statusCode).toBe(503);
  });

  it.each(['words', 'audio-index', 'snapshot', 'weak-words'])('requires a live LingoBrain session for %s', async (path) => {
    expect((await get(path, null)).statusCode).toBe(401);
    expect((await get(path, EXPIRED_TOKEN)).statusCode).toBe(401);
    expect((await get(path, 'z'.repeat(43))).statusCode).toBe(401);
    expect((await get(path)).statusCode).toBe(200);
  });

  it('rejects events without a live session', async () => {
    expect((await postEvents([event()], EXPIRED_TOKEN)).statusCode).toBe(401);
    expect(await countEvents()).toBe(0);
  });

  it('limits requests per user', async () => {
    const statuses: number[] = [];
    for (let index = 0; index < 61; index += 1) statuses.push((await get('snapshot')).statusCode);
    expect(statuses.slice(0, 60).every((status) => status === 200)).toBe(true);
    expect(statuses[60]).toBe(429);
    expect((await get('snapshot', OTHER_TOKEN)).statusCode).toBe(200);
  });
});

describe('learning data', () => {
  it('returns the deck in LingoBrain order and the audio index', async () => {
    expect((await get('words')).json()).toEqual({ words: WORDS });
    expect((await get('audio-index')).json()).toEqual({ items: AUDIO });
  });

  it('reloads the deck when its content hash changes', async () => {
    await get('words');
    await database.seedDeck(WORDS.slice(1), {}, 'hash-2');
    expect((await get('words')).json()).toEqual({ words: WORDS.slice(1) });
    expect((await get('audio-index')).json()).toEqual({ items: {} });
  });

  it('answers 503 until LingoBrain has seeded the deck', async () => {
    await database.exec('DELETE FROM public.deck_meta');
    expect((await get('words')).statusCode).toBe(503);
  });

  it('returns only the scheduling fields of the signed-in user', async () => {
    const response = await get('snapshot');
    expect(response.json<{ srs: unknown }>().srs).toEqual({ 'w-run': REVIEW_RECORD });
    expect((await get('snapshot', OTHER_TOKEN)).json<{ srs: unknown }>().srs).toEqual({});
  });

  it('answers 503 instead of a wrong schedule for an unknown progress version', async () => {
    await database.query('UPDATE public.progress SET data = $2 WHERE user_id = $1', [userId, '{"v":2,"srs":{}}']);
    expect((await get('snapshot')).statusCode).toBe(503);
  });
});

describe('game events', () => {
  it('stores a batch once even when it is sent again', async () => {
    const batch = [event(), event({ wordId: 'w-walk', outcome: 1, confusedWith: null, responseMs: 900 })];
    expect((await postEvents(batch)).json()).toEqual({ accepted: 2, duplicate: 0, skipped: 0 });
    expect((await postEvents(batch)).json()).toEqual({ accepted: 0, duplicate: 2, skipped: 0 });
    expect(await countEvents()).toBe(2);
  });

  it('counts a repeated id inside one batch as a duplicate', async () => {
    const repeated = event();
    expect((await postEvents([repeated, repeated])).json()).toEqual({ accepted: 1, duplicate: 1, skipped: 0 });
  });

  it('lets two users use the same event id', async () => {
    const shared = event();
    expect((await postEvents([shared])).json()).toMatchObject({ accepted: 1 });
    expect((await postEvents([shared], OTHER_TOKEN)).json()).toMatchObject({ accepted: 1 });
  });

  it('skips removed words and out-of-window events but keeps the rest', async () => {
    const batch = [event(), event({ wordId: 'w-removed' }), event({ playedAt: Date.now() - 31 * DAY_MS })];
    expect((await postEvents(batch)).json()).toEqual({ accepted: 1, duplicate: 0, skipped: 2 });
  });

  it('rejects the whole batch when one event is malformed', async () => {
    expect((await postEvents([event(), event({ mode: 9 })])).statusCode).toBe(400);
    expect((await postEvents([])).statusCode).toBe(400);
    expect(await countEvents()).toBe(0);
  });

  it('accepts a full batch and rejects an oversized body', async () => {
    const fullBatch = Array.from({ length: 200 }, () => event({ confusedWith: 'w-walk', responseMs: 599_999 }));
    expect((await postEvents(fullBatch)).json()).toMatchObject({ accepted: 200 });
    expect((await postEvents('x'.repeat(70_000))).statusCode).toBe(413);
  });

  it('never changes LingoBrain progress', async () => {
    const readProgress = () => database.query('SELECT data, updated_at FROM public.progress ORDER BY user_id');
    const before = await readProgress();
    await postEvents([event(), event({ outcome: 1 })]);
    expect((await readProgress()).rows).toEqual(before.rows);
  });
});

describe('weak words', () => {
  it('lists missed words, latest miss first, with confused words', async () => {
    const now = Date.now();
    await postEvents([
      event({ playedAt: now - 5000, confusedWith: 'w-walk' }),
      event({ playedAt: now - 1000, outcome: 1 }),
      event({ wordId: 'w-walk', outcome: 3, playedAt: now - 2000 }),
    ]);
    expect((await get('weak-words')).json()).toEqual({
      days: 14,
      words: [
        { id: 'w-walk', wrong: 1, correct: 0, lastWrongAt: now - 2000, confusedWith: [] },
        { id: 'w-run', wrong: 1, correct: 1, lastWrongAt: now - 5000, confusedWith: ['w-walk'] },
      ],
    });
    expect((await get('weak-words', OTHER_TOKEN)).json()).toMatchObject({ words: [] });
  });

  it('ignores words only answered correctly and misses outside the range', async () => {
    await postEvents([event({ outcome: 1 }), event({ wordId: 'w-walk', playedAt: Date.now() - 3 * DAY_MS })]);
    expect((await get('weak-words?days=2')).json()).toEqual({ days: 2, words: [] });
  });

  it.each([
    ['0', 1],
    ['999', 90],
    ['abc', 14],
    ['-5', 14],
  ])('reads days=%s as %d', async (raw, days) => {
    expect((await get(`weak-words?days=${raw}`)).json()).toMatchObject({ days });
  });
});

describe('cleanup', () => {
  async function insertEvent(target: EmbeddedPostgres, ownerId: number, ageDays: number): Promise<void> {
    await target.query(
      `INSERT INTO fish.game_events (user_id, client_event_id, word_id, outcome, mode, played_at)
       VALUES ($1, $2, 'w-run', 1, 1, now() - make_interval(days => $3))`,
      [ownerId, randomUUID(), ageDays],
    );
  }

  it('removes events older than 90 days', async () => {
    await insertEvent(database, userId, 89);
    await insertEvent(database, userId, 91);
    expect(await purgeExpiredEvents(database)).toBe(1);
    expect(await countEvents()).toBe(1);
  });

  it('removes events of deleted accounts', async () => {
    await insertEvent(database, userId, 1);
    await insertEvent(database, 987_654, 1);
    expect(await purgeEventsOfDeletedUsers(database)).toBe(1);
    expect(await countEvents()).toBe(1);
  });

  it('keeps every event when the account table is empty', async () => {
    const emptyDatabase = await EmbeddedPostgres.create();
    await runMigrations(emptyDatabase, await loadMigrations());
    await insertEvent(emptyDatabase, 1, 1);
    expect(await purgeEventsOfDeletedUsers(emptyDatabase)).toBe(0);
    await emptyDatabase.close();
  });
});
