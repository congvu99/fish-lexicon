import { describe, expect, it } from 'vitest';
import { EVENT_BATCH_MAX, GAME_MODE, GAME_OUTCOME, isWithinAcceptedWindow, parseEventBatch, parseGameEvent } from './event-rules.js';

const DAY_MS = 86_400_000;
const NOW = Date.UTC(2026, 11, 23);
const VALID = {
  id: '0B6F3C1E-5A5B-4C7D-8E9F-001122334455',
  wordId: 'w-run',
  outcome: GAME_OUTCOME.WRONG,
  mode: GAME_MODE.TYPE_WORD,
  confusedWith: 'w-walk',
  responseMs: 1200,
  playedAt: NOW,
};

describe('parseGameEvent', () => {
  it('accepts a full event and normalises the id', () => {
    expect(parseGameEvent(VALID)).toEqual({ ...VALID, id: VALID.id.toLowerCase() });
  });

  it('treats missing optional fields as null', () => {
    const { id, wordId, outcome, mode, playedAt } = VALID;
    expect(parseGameEvent({ id, wordId, outcome, mode, playedAt })).toMatchObject({ confusedWith: null, responseMs: null });
  });

  it.each([
    ['id', 'not-a-uuid'],
    ['wordId', 'có dấu'],
    ['wordId', 'x'.repeat(101)],
    ['outcome', 0],
    ['outcome', 4],
    ['mode', 5],
    ['mode', '1'],
    ['confusedWith', 7],
    ['responseMs', -1],
    ['responseMs', 600_001],
    ['responseMs', 1.5],
    ['playedAt', 'today'],
  ])('rejects %s = %s', (field, value) => {
    expect(parseGameEvent({ ...VALID, [field]: value })).toBeNull();
  });
});

describe('parseEventBatch', () => {
  it.each([undefined, {}, { events: 'x' }, { events: [] }, { events: [VALID, null] }])('rejects %j', (body) => {
    expect(() => parseEventBatch(body)).toThrow();
  });

  it('limits the batch size', () => {
    expect(parseEventBatch({ events: Array(EVENT_BATCH_MAX).fill(VALID) })).toHaveLength(EVENT_BATCH_MAX);
    expect(() => parseEventBatch({ events: Array(EVENT_BATCH_MAX + 1).fill(VALID) })).toThrow();
  });
});

describe('isWithinAcceptedWindow', () => {
  it.each([
    [-30 * DAY_MS, true],
    [-30 * DAY_MS - 1, false],
    [DAY_MS, true],
    [DAY_MS + 1, false],
  ])('offset %d ms → %s', (offset, expected) => {
    expect(isWithinAcceptedWindow({ ...VALID, playedAt: NOW + offset }, NOW)).toBe(expected);
  });
});
