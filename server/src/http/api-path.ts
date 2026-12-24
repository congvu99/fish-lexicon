/** Mọi API nằm dưới tiền tố này; Caddy chuyển nguyên đường dẫn vào server. */
export const API_PREFIX = '/fish/api';

export function apiPath(name: string): string {
  return `${API_PREFIX}/${name}`;
}
