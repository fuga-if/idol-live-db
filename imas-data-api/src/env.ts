export interface Env {
  DB: D1Database;
  RATE_LIMITER: { limit(options: { key: string }): Promise<{ success: boolean }> };
}

export interface Deps {
  /** 検索語の畳み込み (本番は imas-fold-wasm) */
  fold: (text: string) => string;
  /** エッジのキャッシュ (本番は caches.default) */
  cache: Cache;
  now?: () => number;
}
