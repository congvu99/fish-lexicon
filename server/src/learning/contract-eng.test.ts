import { existsSync, readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { PGlite } from '@electric-sql/pglite';
import { describe, expect, it } from 'vitest';
import { ENG_SESSION_IDLE_DAYS, hashSessionToken } from '../auth/eng-session.js';
import { SUPPORTED_PROGRESS_VERSION, toSrsSnapshot } from './srs-snapshot.js';

// Test hợp đồng với repo LingoBrain đặt cạnh fish-lexicon (mặc định ../eng); không có repo thì bỏ qua.
// Đổi vị trí bằng biến môi trường ENG_REPO_DIR.
const ENG_REPO_DIR = process.env.ENG_REPO_DIR ?? fileURLToPath(new URL('../../../../eng/', import.meta.url));
const engFile = (relativePath: string) => `${ENG_REPO_DIR.replace(/[\\/]$/, '')}/${relativePath}`;
const hasEngRepo = existsSync(engFile('js/sync-merge.js'));
const NOW = Date.UTC(2026, 11, 23);
const TABLES_READ = ['audio_clips', 'deck_meta', 'progress', 'sessions', 'users', 'words'];

interface EngSyncMerge {
  sanitizePayload(payload: unknown, now: number): { v: number; srs: Record<string, unknown> };
}
interface EngHashing {
  hashToken(token: string): string;
}
interface ColumnRow {
  readonly table_name: string;
  readonly column_name: string;
  readonly data_type: string;
}

async function readColumns(schemaSql: string): Promise<ColumnRow[]> {
  const pglite = await PGlite.create();
  await pglite.exec(schemaSql);
  const columns = await pglite.query<ColumnRow>(
    `SELECT table_name, column_name, data_type FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = ANY($1) ORDER BY table_name, column_name`,
    [TABLES_READ],
  );
  await pglite.close();
  return columns.rows;
}

describe.skipIf(!hasEngRepo)('contract with the LingoBrain repository', () => {
  const requireEng = createRequire(engFile('package.json'));

  it('tests against the same tables LingoBrain creates', async () => {
    const testSchema = readFileSync(new URL('../../test/eng-public-schema.sql', import.meta.url), 'utf8');
    const [actual, copied] = await Promise.all([
      readColumns(readFileSync(engFile('server/schema.sql'), 'utf8')),
      readColumns(testSchema),
    ]);
    expect(actual.length).toBeGreaterThan(0);
    expect(copied).toEqual(actual);
  });

  it('reads the progress payload LingoBrain stores', () => {
    const syncMerge = requireEng('./js/sync-merge.js') as EngSyncMerge;
    const record = { ef: 2.5, ivl: 3, due: NOW, state: 'review', reps: 2, lapses: 1, last: NOW, hist: [] };
    const payload = syncMerge.sanitizePayload({ v: 1, srs: { 'w-run': record } }, NOW);
    expect(payload.v).toBe(SUPPORTED_PROGRESS_VERSION);
    expect(toSrsSnapshot(payload.srs)).toEqual({
      'w-run': { ivl: 3, due: NOW, state: 'review', reps: 2, lapses: 1 },
    });
  });

  it('identifies sessions exactly like LingoBrain', () => {
    const hashing = requireEng('./server/password-hashing-and-session-tokens.js') as EngHashing;
    const token = 'Zm9vYmFyYmF6cXV4LXRva2VuX3ZhbHVl';
    expect(hashSessionToken(token)).toBe(hashing.hashToken(token));
    const authSource = readFileSync(engFile('server/auth-and-sync-routes.js'), 'utf8');
    expect(authSource).toContain('/^Bearer ([A-Za-z0-9_-]{20,200})$/');
    expect(authSource).toMatch(new RegExp(`SESSION_DAYS = ${ENG_SESSION_IDLE_DAYS}\\b`));
  });
});
