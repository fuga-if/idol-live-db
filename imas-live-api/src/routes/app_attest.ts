// routes/app_attest.ts — アプリ証明 (App Attest) の口と、コミュニティ集計の読み取りのゲート。
//
// 正規アプリだけが集計を読めるようにする (クローンのただ乗り対策)。検証そのものは appattest.ts。
//   GET  /app/challenge — チャレンジの発行 (D1 を使わない)
//   POST /app/attest    — 鍵の登録 → アプリ実体トークン
//   POST /app/assert    — アサーションの検証 → アプリ実体トークン
// ゲート (gateCommunityRead) は、集計の読み取りにアプリ実体トークンかログインを求める。
// APP_ATTEST_MODE が monitor の間はログだけで通し、enforce で 401 にする。

import { startupDocs } from "./startup_doc";
import { getAuthUser } from "../auth";
import {
  verifyAttestation, verifyAssertion,
  mintAppToken, verifyAppToken, makeChallenge, checkChallenge,
} from "../appattest";
import { base64ToBytes, bytesToBase64Url } from "../bytes";
import { checkRateLimit } from "../rate_limit";
import type { Route } from "../routing";
import type { RouteContext } from "./context";
import { isNonEmptyString } from "../validation";
import { clientIp, readJsonBody } from "./guards";

type AppAttestPath = "/app/challenge" | "/app/attest" | "/app/assert";

/**
 * アプリ証明 (App Attest) の口。IP 単位の日次上限 (app_attest) を掛ける。
 * 枠は method を見る前に数える (method 違いも数えてから 404) ので、method を問わないルートにする。
 */
export const appAttestRoutes: readonly Route[] = [
  { method: "ALL", path: "/app/challenge", handler: (ctx) => handleAppAttest(ctx, "/app/challenge"), docs: { GET: startupDocs.challenge } },
  { method: "ALL", path: "/app/attest", handler: (ctx) => handleAppAttest(ctx, "/app/attest"), docs: { POST: startupDocs.attest } },
  { method: "ALL", path: "/app/assert", handler: (ctx) => handleAppAttest(ctx, "/app/assert"), docs: { POST: startupDocs.assert } },
];

async function handleAppAttest(ctx: RouteContext, endpoint: AppAttestPath): Promise<Response | null> {
  const { request, env, json, error } = ctx;
  const secret = env.SESSION_JWT_SECRET;

  // アプリ証明の口は IP 単位レート制限 (クォータ枯渇による自爆 DoS 防止)。
  // 同じ /app/ の下にある共有リンクの着地ページ (/app/{events,shows,polls}/:id) には掛けない。
  // 閲覧や OGP のクローラーで、同じ IP の端末のアプリ証明が 429 になるため。
  const rl = await checkRateLimit(env.DB, "ip:" + clientIp(request), "app_attest");
  if (!rl.allowed) return error("rate limited", 429);

  if (endpoint === "/app/challenge" && request.method === "GET") {
    if (!secret) return error("server not configured", 500);
    return json({ challenge: bytesToBase64Url(await makeChallenge(secret)) });
  }
  if (endpoint === "/app/attest" && request.method === "POST") {
    if (!secret) return error("server not configured", 500);
    const req = await readProof(ctx, "attestation");
    if (req instanceof Response) return req;
    const { keyId, proof, challenge } = req;
    if (!(await checkChallenge(challenge, secret))) return error("bad challenge", 400);
    try {
      const { spki, counter } = await verifyAttestation(challenge, base64ToBytes(keyId), proof, env.APP_ATTEST_ALLOW_DEV === "true");
      const now = Date.now();
      // OR IGNORE: 既存 keyId への再 attest (リプレイ) で counter を 0 に戻させない
      await env.DB.prepare(
        "INSERT OR IGNORE INTO app_attest_keys (key_id, public_key, counter, created_at, updated_at) VALUES (?,?,?,?,?)"
      ).bind(keyId, bytesToBase64Url(spki), counter, now, now).run();
      return json({ appToken: await mintAppToken(keyId, secret) });
    } catch (e) {
      return proofFailed(ctx, "attestation", e);
    }
  }
  if (endpoint === "/app/assert" && request.method === "POST") {
    if (!secret) return error("server not configured", 500);
    const req = await readProof(ctx, "assertion");
    if (req instanceof Response) return req;
    const { keyId, proof, challenge } = req;
    if (!(await checkChallenge(challenge, secret))) return error("bad challenge", 400);
    const row = await env.DB.prepare("SELECT public_key, counter FROM app_attest_keys WHERE key_id=?")
      .bind(keyId)
      .first<{ public_key: string; counter: number }>();
    if (!row) return error("unknown key", 401);
    try {
      const newCounter = await verifyAssertion(challenge, proof, base64ToBytes(row.public_key), row.counter);
      await env.DB.prepare("UPDATE app_attest_keys SET counter=?, updated_at=? WHERE key_id=?").bind(newCounter, Date.now(), keyId).run();
      return json({ appToken: await mintAppToken(keyId, secret) });
    } catch (e) {
      return proofFailed(ctx, "assertion", e);
    }
  }
  return null;
}

/**
 * 証明の検証 (と、その後の鍵の保存) に失敗したときの 401 "<attestation|assertion> failed"。
 * 理由 (内部の例外メッセージ) は本文に載せず、request id と一緒にログにだけ出す
 * (どこで落ちたかの手がかりを外に渡さない)。
 */
function proofFailed(ctx: RouteContext, step: "attestation" | "assertion", e: unknown): Response {
  console.error(JSON.stringify({
    event: "app_attest_failed",
    requestId: ctx.requestId,
    step,
    error: e instanceof Error ? e.message : String(e),
  }));
  return ctx.error(`${step} failed`, 401);
}

/**
 * /app/attest・/app/assert の本文: keyId・challenge と、証明 (attestation / assertion) の文字列。
 * どれかが無い・文字列でなければ 400 "bad request"、challenge が base64 として読めなければ
 * 400 "bad challenge" (チャレンジの検証に通らないときと同じ応答)。
 */
async function readProof(
  ctx: RouteContext,
  field: "attestation" | "assertion"
): Promise<{ keyId: string; proof: string; challenge: Uint8Array } | Response> {
  const body = await readJsonBody(ctx, "bad request");
  if (body instanceof Response) return body;
  const { keyId, challenge } = body;
  const proof = body[field];
  if (!isNonEmptyString(keyId) || !isNonEmptyString(proof) || !isNonEmptyString(challenge)) {
    return ctx.error("bad request", 400);
  }
  try {
    return { keyId, proof, challenge: base64ToBytes(challenge) };
  } catch {
    return ctx.error("bad challenge", 400);
  }
}

/**
 * Web の Worker (imas-live-web) から service binding で来た読み取り。index.ts の WebReader だけが
 * 足す。WebReader は binding からしか呼べない (インターネットからは届かない) ので、ヘッダの
 * ような偽れる印ではなく、Request そのものを覚えておく。
 */
export const internalReads = new WeakSet<Request>();

/** ゲートの対象 = 認証不要で開いているコミュニティ集計の読み取り。 */
function isCommunityRead(path: string, method: string): boolean {
  if (method !== "GET") return false;
  // D1 固定無料枠に乗る集計 read を網羅する (CLAUDE.md 名指しの予想/いいね/ランキング含む)
  if (/^\/(polls|favorites|penlight|tags|master|community)(\/|$)/.test(path)) return true;
  if (/^\/songs\/[^/]+\/(tags|similar|detail)$/.test(path)) return true;
  if (/^\/idols\/[^/]+\/similar$/.test(path)) return true;
  if (/^\/units\/[^/]+\/similar$/.test(path)) return true;
  if (/^\/shows\/[^/]+\/(predictions|likes|credits)$/.test(path)) return true;
  // コールガイドの整備状況。歌詞本文もコール本文も含まない件数・日時・表示名だけの
  // 集計なので、歌詞の枠 (認証必須・no-store) ではなくこちら側に置く。
  if (path === "/calls/dashboard") return true;
  // コールガイド・タイミングがある曲の id (曲 id と真偽だけ)。同じく本文を含まない集計。
  if (path === "/lyrics/annotations") return true;
  // みんなのプレイリスト (曲 id の並びとタイトル)。
  if (/^\/playlists(\/|$)/.test(path)) return true;
  // 記事 (用語辞典)。利用者が書いた読み物と版の一覧。
  if (/^\/articles(\/|$)/.test(path)) return true;
  // ノート (ユーザーのブログ) と書き手。Web の記事ページは service binding の口 (WebReader) から
  // 読み、そちらは internalReads で関所を通す。
  if (/^\/(notes|writers)(\/|$)/.test(path)) return true;
  // 札 (名前・色・Web の URL)。Web のお題のページが候補の名前を引く (WebReader は関所を通る)。
  if (path === "/cards") return true;
  return false;
}

/**
 * コミュニティ集計の読み取りを、正規アプリ (アプリ実体トークン) かログイン済みだけに開く。
 * 通すなら null、enforce で断るなら 401 を返す。
 */
export async function gateCommunityRead(ctx: RouteContext): Promise<Response | null> {
  const { request, env, path, error } = ctx;
  const attestMode = env.APP_ATTEST_MODE || "monitor";
  if (attestMode === "off" || !isCommunityRead(path, request.method)) return null;
  if (internalReads.has(request)) return null;
  const secret = env.SESSION_JWT_SECRET;
  const appTok = request.headers.get("X-App-Token");
  const genuine =
    (!!appTok && !!secret && (await verifyAppToken(appTok, secret))) ||
    (await getAuthUser(request, env)) !== null;
  if (!genuine) {
    if (attestMode === "enforce") return error("app attestation required", 401);
    console.log(`[appattest:monitor] ungated community read ${path}`);
  }
  return null;
}
