/** Mã lỗi nội bộ để log và theo dõi; không chứa dữ liệu người dùng. */
export const API_ERROR_CODES = {
  authMissing: 'FISH_AUTH_MISSING',
  authExpired: 'FISH_AUTH_EXPIRED',
  rateLimited: 'FISH_RATE_LIMITED',
  notReady: 'FISH_NOT_READY',
  databaseUnavailable: 'FISH_DB_UNAVAILABLE',
  deckNotReady: 'FISH_DECK_NOT_READY',
  progressVersion: 'FISH_PROGRESS_VERSION',
  invalidRequest: 'FISH_INVALID_REQUEST',
  payloadTooLarge: 'FISH_PAYLOAD_TOO_LARGE',
  unsupportedMediaType: 'FISH_UNSUPPORTED_MEDIA_TYPE',
  internal: 'FISH_INTERNAL',
} as const;

export type ApiErrorCode = (typeof API_ERROR_CODES)[keyof typeof API_ERROR_CODES];

/** Lỗi có chủ đích: `message` là câu thân thiện gửi về client, `code` dùng cho log. */
export class HttpError extends Error {
  constructor(
    readonly statusCode: number,
    message: string,
    readonly code: ApiErrorCode,
  ) {
    super(message);
    this.name = 'HttpError';
  }
}
