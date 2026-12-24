/** Cấu hình server đọc từ biến môi trường; bất biến sau khi khởi động. */
export interface ServerConfig {
  readonly port: number;
  /** Bắt buộc khi chạy server (kiểm ở `server.ts`); để trống được trong test không cần DB. */
  readonly databaseUrl: string | undefined;
  readonly trustProxyHops: number;
  readonly pgSsl: boolean;
  /** File CA xác thực chứng chỉ Postgres khi `pgSsl` bật; trống thì dùng CA hệ thống. */
  readonly pgSslRootCert: string | undefined;
  /** Số kết nối DB tối đa; chạy thử với PGlite dùng 1 vì backend nhúng không cô lập transaction giữa nhiều socket như Postgres thật. */
  readonly pgPoolMaxConnections: number;
}

export const DEFAULT_PORT = 3190;
export const DEFAULT_PG_POOL_MAX_CONNECTIONS = 5;
const MAX_PORT = 65_535;
const MAX_PG_POOL_CONNECTIONS = 100;

type Env = Readonly<Record<string, string | undefined>>;

export class ConfigError extends Error {
  constructor(variableName: string, reason: string) {
    super(`Biến môi trường ${variableName} không hợp lệ: ${reason}`);
    this.name = 'ConfigError';
  }
}

function readNonNegativeInteger(env: Env, name: string, fallback: number, max: number): number {
  const raw = env[name]?.trim();
  if (raw === undefined || raw === '') return fallback;
  if (!/^\d+$/.test(raw)) throw new ConfigError(name, 'phải là số nguyên không âm');
  const value = Number(raw);
  if (value > max) throw new ConfigError(name, `phải không lớn hơn ${max}`);
  return value;
}

function readPositiveInteger(env: Env, name: string, fallback: number, max: number): number {
  const value = readNonNegativeInteger(env, name, fallback, max);
  if (value === 0) throw new ConfigError(name, 'phải lớn hơn 0');
  return value;
}

function readBoolean(env: Env, name: string, fallback: boolean): boolean {
  const raw = env[name]?.trim().toLowerCase();
  if (raw === undefined || raw === '') return fallback;
  if (raw === 'true') return true;
  if (raw === 'false') return false;
  throw new ConfigError(name, 'phải là true hoặc false');
}

function readOptionalString(env: Env, name: string): string | undefined {
  const raw = env[name]?.trim();
  return raw === undefined || raw === '' ? undefined : raw;
}

/** Đọc và kiểm tra cấu hình; `ConfigError` không chứa giá trị gốc để tránh lộ bí mật vào log. */
export function loadConfig(env: Env = process.env): ServerConfig {
  return {
    port: readNonNegativeInteger(env, 'PORT', DEFAULT_PORT, MAX_PORT),
    databaseUrl: readOptionalString(env, 'DATABASE_URL'),
    trustProxyHops: readNonNegativeInteger(env, 'TRUST_PROXY_HOPS', 0, Number.MAX_SAFE_INTEGER),
    pgSsl: readBoolean(env, 'PGSSL', false),
    pgSslRootCert: readOptionalString(env, 'PGSSLROOTCERT'),
    pgPoolMaxConnections: readPositiveInteger(
      env,
      'PGPOOL_MAX_CONNECTIONS',
      DEFAULT_PG_POOL_MAX_CONNECTIONS,
      MAX_PG_POOL_CONNECTIONS,
    ),
  };
}
