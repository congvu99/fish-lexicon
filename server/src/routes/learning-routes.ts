import type { FastifyInstance } from 'fastify';
import type { AuthorizeRequest } from '../http/api-guard.js';
import { apiPath } from '../http/api-path.js';
import type { DeckSource } from '../learning/deck-repository.js';
import type { SrsSource } from '../learning/srs-snapshot.js';

export interface LearningRouteServices {
  readonly deck: DeckSource;
  readonly srs: SrsSource;
  readonly now?: () => number;
}

/** Dữ liệu học của LingoBrain mà game cần; tất cả chỉ đọc. */
export function registerLearningRoutes(
  scope: FastifyInstance,
  services: LearningRouteServices,
  authorize: AuthorizeRequest,
): void {
  const now = services.now ?? Date.now;

  scope.get(apiPath('words'), async (request) => {
    await authorize(request);
    return { words: (await services.deck.readDeck()).words };
  });

  scope.get(apiPath('audio-index'), async (request) => {
    await authorize(request);
    return { items: (await services.deck.readDeck()).audioItems };
  });

  scope.get(apiPath('snapshot'), async (request) => {
    const user = await authorize(request);
    return { srs: await services.srs.readSnapshot(user.userId), at: now() };
  });
}
