// responders.ts — 応答の作り方 (CORS・JSON・エラーの形・キャッシュ指示)。
// どのルートも、入口の 404・405・429・503 もここで作る。

export const CORS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, HEAD, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
  "Access-Control-Max-Age": "86400",
  "X-Content-Type-Options": "nosniff",
};
export const OK_CACHE = "public, max-age=3600";
export const MISS_CACHE = "public, max-age=60";

/** 本文が文字列ならそのまま (D1 の文書は完成した JSON)、それ以外は JSON にする。 */
export function json(status: number, body: unknown, cacheControl?: string): Response {
  const headers: Record<string, string> = {
    ...CORS,
    "Content-Type": "application/json; charset=utf-8",
  };
  if (cacheControl) headers["Cache-Control"] = cacheControl;
  return new Response(typeof body === "string" ? body : JSON.stringify(body), { status, headers });
}

/** `{"error":{"code","message"}}`。キャッシュ指示を渡さなければ no-store。 */
export function fail(status: number, code: string, message: string, cacheControl?: string): Response {
  return json(status, { error: { code, message } }, cacheControl ?? "no-store");
}
