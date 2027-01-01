// responders.ts — 応答の組み立てと、入口の共通の層 (CORS・Origin の検査・セキュリティヘッダ)。
//
// json / error / rateLimit* はリクエストごとの CORS ヘッダを閉じ込めたクロージャ
// (makeResponders)。ルートには RouteContext に入れて渡す。
// 入口 (index.ts) と Hono のアダプタ (hono_context.ts) の両方から使うので、ここに切り出してある。

import type { Env } from "./env";

// ALLOWED_ORIGINS は wrangler.jsonc の vars で設定する。
// iOS ネイティブは Origin ヘッダを送らないため、空リストでも動作する。
// Web フロントエンドを追加する際はカンマ区切りで列挙すること。
const DEFAULT_ALLOWED_ORIGINS: string[] = [];

export const CORS_BASE_HEADERS = {
  "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Device-Id",
  "Vary": "Origin",
};

function getAllowlist(env: Env): string[] {
  return env.ALLOWED_ORIGINS
    ? env.ALLOWED_ORIGINS.split(",").map((s) => s.trim()).filter(Boolean)
    : DEFAULT_ALLOWED_ORIGINS;
}

/** リクエストの Origin に応じた CORS ヘッダを返す。
 *  - allowlist に一致する Origin → その Origin をエコー
 *  - Origin なし → Access-Control-Allow-Origin ヘッダを付けない (iOS native 等)
 *  - 不一致 → 同上 (403 は checkOrigin で制御)
 */
export function getCorsHeaders(request: Request, env: Env): Record<string, string> {
  const origin = request.headers.get("Origin");
  const base = { ...CORS_BASE_HEADERS };
  if (origin && getAllowlist(env).includes(origin)) {
    return { ...base, "Access-Control-Allow-Origin": origin };
  }
  return base;
}

function isWriteMethod(method: string): boolean {
  return method === "POST" || method === "PUT" || method === "DELETE";
}

/** 書き込み系メソッドで Origin が不正な場合 false を返す。
 *  - Origin なし (iOS native 等) → 書き込みも許可 (Apple JWT で認証済み)
 *  - Origin あり & allowlist 一致 → 許可
 *  - Origin あり & 不一致 → 拒否
 */
export function checkOrigin(request: Request, env: Env): boolean {
  if (!isWriteMethod(request.method)) return true;
  const origin = request.headers.get("Origin");
  if (!origin) return true; // iOS URLSession は Origin を送らない
  return getAllowlist(env).includes(origin);
}

export function addRequestId(response: Response, requestId: string): Response {
  const newHeaders = new Headers(response.headers);
  newHeaders.set("X-Request-Id", requestId);
  return new Response(response.body, { status: response.status, headers: newHeaders });
}

/**
 * JSON 応答共通の X-Content-Type-Options: nosniff と、Universal Links フォールバック
 * HTML (renderAppFallbackPage) 共通の CSP を、応答経路の合流点で一括付与する。
 * 個々の handler 内の大量の return json(...) 呼び出し側は一切変更しない。
 * HTML はインライン <style> のみで外部リソース・script を持たないため、
 * default-src 'none' + style-src 'unsafe-inline' で十分 (<a href> のトップレベル遷移は
 * default-src の対象外)。スクリプトの要る画面 (docs.ts) は自分で CSP を付け、それを優先する。
 */
export function applySecurityHeaders(response: Response): Response {
  const contentType = response.headers.get("Content-Type") || "";
  if (contentType.includes("application/json")) {
    const headers = new Headers(response.headers);
    headers.set("X-Content-Type-Options", "nosniff");
    return new Response(response.body, { status: response.status, statusText: response.statusText, headers });
  }
  if (contentType.includes("text/html")) {
    const headers = new Headers(response.headers);
    headers.set("X-Content-Type-Options", "nosniff");
    if (!headers.has("Content-Security-Policy")) {
      headers.set(
        "Content-Security-Policy",
        "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
      );
    }
    return new Response(response.body, { status: response.status, statusText: response.statusText, headers });
  }
  return response;
}

export function makeResponders(request: Request, env: Env) {
  const cors = getCorsHeaders(request, env);

  function json(data: unknown, status = 200, extraHeaders: Record<string, string> = {}): Response {
    return new Response(JSON.stringify(data), {
      status,
      headers: { "Content-Type": "application/json; charset=utf-8", ...cors, ...extraHeaders },
    });
  }

  function error(message: string, status = 400): Response {
    return json({ error: message }, status);
  }

  function rateLimitResponse(used: number, limit: number, resetAt: string): Response {
    const retryAfterSec = Math.ceil(
      (new Date(resetAt).getTime() - Date.now()) / 1000
    );
    return new Response(
      JSON.stringify({ error: "rate_limit_exceeded", limit, used, reset_at: resetAt }),
      {
        status: 429,
        headers: {
          "Content-Type": "application/json; charset=utf-8",
          "Retry-After": String(Math.max(retryAfterSec, 0)),
          ...cors,
        },
      }
    );
  }

  function rateLimitSimple(retryAfter = 60): Response {
    return new Response(
      JSON.stringify({ error: "rate_limit_exceeded" }),
      {
        status: 429,
        headers: {
          "Content-Type": "application/json; charset=utf-8",
          "Retry-After": String(retryAfter),
          ...cors,
        },
      }
    );
  }

  return { json, error, rateLimitResponse, rateLimitSimple, cors };
}
