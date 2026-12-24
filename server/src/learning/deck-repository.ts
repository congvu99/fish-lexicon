import type { Queryable } from '../db/pool.js';
import { API_ERROR_CODES, HttpError } from '../http/http-error.js';

/** Một từ của bộ từ LingoBrain, chỉ các cột game dùng. */
export interface DeckWord {
  readonly id: string;
  readonly word: string;
  readonly ipa: string;
  readonly pos: string;
  readonly meaning: string;
  readonly emoji: string;
}

export interface Deck {
  readonly contentHash: string;
  readonly words: readonly DeckWord[];
  readonly wordIds: ReadonlySet<string>;
  /** Câu/từ đã chuẩn hoá → tên file MP3 trong thư mục `audio/` của LingoBrain. */
  readonly audioItems: Readonly<Record<string, string>>;
}

export interface DeckSource {
  readDeck(): Promise<Deck>;
}

/** Đọc bộ từ và audio index của LingoBrain (chỉ SELECT); cache trong RAM tới khi `deck_meta.content_hash` đổi. */
export class PgDeckRepository implements DeckSource {
  private cache: Deck | undefined;
  // Single-flight: nhiều request cùng lúc thấy hash mới chỉ dựng lại bộ từ một lần.
  private pendingLoad: Promise<Deck> | undefined;

  constructor(private readonly db: Queryable) {}

  async readDeck(): Promise<Deck> {
    const meta = await this.db.query<{ content_hash: string }>('SELECT content_hash FROM public.deck_meta WHERE id = 1');
    const contentHash = meta.rows[0]?.content_hash;
    if (contentHash === undefined) {
      throw new HttpError(503, 'Bộ từ LingoBrain chưa sẵn sàng, thử lại sau', API_ERROR_CODES.deckNotReady);
    }
    if (this.cache?.contentHash === contentHash) return this.cache;
    this.pendingLoad ??= this.load(contentHash).finally(() => {
      this.pendingLoad = undefined;
    });
    return this.pendingLoad;
  }

  private async load(contentHash: string): Promise<Deck> {
    const words = await this.db.query<DeckWord>(
      'SELECT id, word, ipa, pos, meaning, emoji FROM public.words ORDER BY sort_order',
    );
    const clips = await this.db.query<{ text: string; file: string }>('SELECT text, file FROM public.audio_clips');
    this.cache = {
      contentHash,
      words: words.rows,
      wordIds: new Set(words.rows.map((word) => word.id)),
      audioItems: Object.fromEntries(clips.rows.map((clip) => [clip.text, clip.file])),
    };
    return this.cache;
  }
}
