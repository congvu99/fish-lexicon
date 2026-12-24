import { describe, expect, it } from 'vitest';
import { toSrsSnapshot } from './srs-snapshot.js';

describe('toSrsSnapshot', () => {
  it('keeps only the scheduling fields', () => {
    const snapshot = toSrsSnapshot({
      'w-run': { ef: 2.5, ivl: 3, due: 1000, state: 'review', reps: 2, lapses: 1, hist: [1], sentences: ['private'] },
    });
    expect(snapshot).toEqual({ 'w-run': { ivl: 3, due: 1000, state: 'review', reps: 2, lapses: 1 } });
  });

  it('drops broken records without losing the valid ones', () => {
    const snapshot = toSrsSnapshot({
      good: { ivl: 'x', due: 5, state: 'learning' },
      'bad id': { state: 'review' },
      unknownState: { state: 'archived' },
      notObject: null,
    });
    expect(snapshot).toEqual({ good: { ivl: 0, due: 5, state: 'learning', reps: 0, lapses: 0 } });
  });

  it.each([undefined, null, [], 'srs', 3])('returns an empty schedule for %s', (srs) => {
    expect(toSrsSnapshot(srs)).toEqual({});
  });
});
