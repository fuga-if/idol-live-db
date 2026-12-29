// Web のログインと、書くための API の中継。アプリと同じ Apple・Google のアカウントで入る
// (Apple の sub はチームで共通、Google は同じ Web クライアントなので、アプリと同じ uid・@ID・ノートになる)。
//
//   GET  /notes/auth/{apple|google}/start?next=   それぞれのログイン画面へ (state と nonce を短い Cookie に置く)
//   POST /notes/auth/{apple|google}               ログイン画面からの戻り (response_mode=form_post の id_token)
//   POST /notes/auth/logout                       ログアウト
//   *    /api/<API の道>                           決めた口だけ、Cookie のセッションを Bearer にして API へ中継
//   *    /notes/api/<API の道>                     同じ中継の古い入口 (ノートの画面が使う。/api と同じ口)
//
// 外の SDK (script) は読み込まない。どちらも OAuth のリダイレクトと form_post だけで、CSP はそのまま。
// セッションの JWT は HttpOnly の Cookie (__Host-s) にだけ置き、ページの JS からは読めない。
// 書き込み (GET 以外) は Origin が自分のときだけ通す (CSRF)。

export type AuthEnv = {
  /** API の既定の入口 (ログインと書き込み)。WebReader とは別の service binding。 */
  API_RW?: Fetcher;
  /** Sign in with Apple の Services ID。無ければ Apple のボタンは出さない。 */
  APPLE_WEB_SERVICES_ID?: string;
  /** Google の Web クライアント ID (アプリの Android と同じもの)。 */
  GOOGLE_WEB_CLIENT_ID?: string;
};

export const SESSION = "__Host-s";
/**
 * 「ログインしている」の目印 (中身は 1 だけ。HttpOnly ではない)。静的ページのヘッダの JS がこれを見て、
 * あるときだけ /notes/api/auth/me を読んで右上に自分を出す (ログインしていない人には通信を 1 本も足さない)。
 * セッションそのものは __Host-s のまま JS からは読めない。目印は消えても困らない (次の中継で戻る)。
 */
export const SIGNED_IN = "__Host-in";
const LOGIN = "__Host-nl";
const SESSION_MAX_AGE = 365 * 24 * 3600;
const API = "https://api.internal";
/** ログインの戻り先 (Apple・Google に登録した URL の origin)。ほかのドメインから来たらこちらへ寄せる。 */
const SITE = "https://idollivedb.fugaapp.site";

/** Web から中継してよい API の口 (ノートを書く・自分の @ID・自分の状態・自分の記録)。 */
const API_ALLOWED: { method: RegExp; path: RegExp }[] = [
  { method: /^GET$/, path: /^\/auth\/me$/ },
  { method: /^(GET|PUT)$/, path: /^\/users\/me\/handle$/ },
  { method: /^GET$/, path: /^\/handles\/[a-z0-9_]{1,20}$/ },
  { method: /^GET$/, path: /^\/me\/(notes|note-bookmarks|following-notes)$/ },
  // 自分の記録 (参加・お気に入り…) の同期。アプリと同じ口 (routes/marks.ts)。
  { method: /^POST$/, path: /^\/me\/marks\/sync$/ },
  // 回収率と未回収の一覧のシェアのリンク (作る・自分の一覧・消す)。
  { method: /^(GET|POST)$/, path: /^\/me\/collection-shares$/ },
  { method: /^DELETE$/, path: /^\/me\/collection-shares\/[a-z0-9]{8,32}$/ },
  { method: /^(GET|POST)$/, path: /^\/me\/note-drafts$/ },
  { method: /^(GET|PUT|DELETE)$/, path: /^\/me\/note-drafts\/[a-z0-9]{1,20}$/ },
  { method: /^POST$/, path: /^\/notes$/ },
  { method: /^POST$/, path: /^\/notes\/images$/ },
  { method: /^DELETE$/, path: /^\/me\/note-images\/[a-z0-9]{8,32}$/ },
  { method: /^(GET|PUT|DELETE)$/, path: /^\/notes\/[a-z0-9]{1,20}$/ },
  { method: /^GET$/, path: /^\/notes\/[a-z0-9]{1,20}\/me$/ },
  { method: /^(PUT|DELETE)$/, path: /^\/notes\/[a-z0-9]{1,20}\/(like|bookmark)$/ },
  { method: /^POST$/, path: /^\/notes\/[a-z0-9]{1,20}\/report$/ },
  { method: /^(PUT|DELETE)$/, path: /^\/writers\/[a-z0-9]{1,20}\/follow$/ },
  { method: /^GET$/, path: /^\/songs\/[^/]{1,200}\/lyrics$/ },
  { method: /^GET$/, path: /^\/notes\/setlist-songs\/[^/]{1,200}$/ },
  // 曲の差し込みのカード (ジャケ・歌った人・試聴)。ids は ?ids= で渡す。
  { method: /^GET$/, path: /^\/notes\/song-cards$/ },
  // お題 (docs/WEB-POLLS.md)。作る、自分の票を重ねる 1 件読み、投票と取り消し、投票に添える属性 (読む・保存する)。
  // お題を作る (POST /polls) と、今日あと何件作れるか (GET /polls/quota は上の 1 件読みの形で通る)。
  { method: /^POST$/, path: /^\/polls$/ },
  { method: /^GET$/, path: /^\/polls\/[A-Za-z0-9_-]{1,64}$/ },
  { method: /^POST$/, path: /^\/polls\/[A-Za-z0-9_-]{1,64}\/votes$/ },
  { method: /^DELETE$/, path: /^\/polls\/[A-Za-z0-9_-]{1,64}\/votes\/[^/]{1,300}$/ },
  { method: /^(GET|PUT)$/, path: /^\/users\/me\/voter-attributes$/ },
  // お題のコメント (docs/WEB-POLLS.md)。一覧 (自分が見られる中身)・自分の分、書く・取り下げる、♥、通報。
  { method: /^GET$/, path: /^\/polls\/[A-Za-z0-9_-]{1,64}\/comments(\/me)?$/ },
  { method: /^(PUT|DELETE)$/, path: /^\/polls\/[A-Za-z0-9_-]{1,64}\/comment$/ },
  { method: /^(PUT|DELETE)$/, path: /^\/poll-comments\/[a-z0-9]{1,20}\/like$/ },
  { method: /^POST$/, path: /^\/poll-comments\/[a-z0-9]{1,20}\/report$/ },
];
/** 中継する本体の上限 (画像 5 MB + 余白)。 */
const MAX_BODY = 6 * 1024 * 1024;

export function apiAllowed(method: string, path: string): boolean {
  return API_ALLOWED.some((a) => a.method.test(method) && a.path.test(path));
}

/** ログインのあとに戻す先。ノートとお題の中の道と、自分の回収率だけ (外へは飛ばさない)。 */
export function safeNext(raw: string | null | undefined): string {
  if (!raw || !(raw.startsWith("/notes/") || raw.startsWith("/polls/") || raw === "/collection/") || raw.startsWith("//") || /[\\\s]/.test(raw) || raw.startsWith("/notes/auth/")) return "/notes/";
  return raw;
}

export function readCookie(request: Request, name: string): string | null {
  const header = request.headers.get("Cookie") ?? "";
  for (const part of header.split(";")) {
    const [k, ...v] = part.trim().split("=");
    if (k === name) return v.join("=") || null;
  }
  return null;
}

function cookie(name: string, value: string, maxAge: number, sameSite: "Lax" | "None"): string {
  return `${name}=${value}; Path=/; Max-Age=${maxAge}; HttpOnly; Secure; SameSite=${sameSite}`;
}

/** ログインの目印 (JS から読める)。maxAge 0 で消す。 */
export function signedInCookie(maxAge: number): string {
  return `${SIGNED_IN}=${maxAge > 0 ? "1" : ""}; Path=/; Max-Age=${maxAge}; Secure; SameSite=Lax`;
}

function randomToken(): string {
  const b = crypto.getRandomValues(new Uint8Array(18));
  return btoa(String.fromCharCode(...b)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** JWT の中身 (署名は API が確かめる。ここで見るのは nonce だけ)。 */
export function jwtPayload(token: string): Record<string, unknown> | null {
  const part = token.split(".")[1];
  if (!part) return null;
  try {
    const json = atob(part.replace(/-/g, "+").replace(/_/g, "/") + "===".slice((part.length + 3) % 4));
    return JSON.parse(new TextDecoder().decode(Uint8Array.from(json, (c) => c.charCodeAt(0)))) as Record<string, unknown>;
  } catch {
    return null;
  }
}

const noStore = { "Cache-Control": "no-store" };

/** /notes/auth/* と /notes/api/* を受け持つ。ほかの道なら null。 */
export async function handleAuth(request: Request, url: URL, env: AuthEnv): Promise<Response | null> {
  const p = url.pathname;
  if (p.startsWith("/notes/api/")) return proxy(request, url, env, "/notes/api");

  const start = p.match(/^\/notes\/auth\/(apple|google)\/start$/);
  if (start && request.method === "GET") return startLogin(start[1] as "apple" | "google", url, env);

  const back = p.match(/^\/notes\/auth\/(apple|google)$/);
  if (back && request.method === "POST") return finishLogin(back[1] as "apple" | "google", request, url, env);

  if (p === "/notes/auth/logout" && request.method === "POST") {
    if (!sameOrigin(request, url)) return new Response("Forbidden", { status: 403, headers: noStore });
    const headers = new Headers({ Location: `${url.origin}/notes/`, ...noStore });
    headers.append("Set-Cookie", cookie(SESSION, "", 0, "Lax"));
    headers.append("Set-Cookie", signedInCookie(0));
    return new Response(null, { status: 303, headers });
  }
  if (p === "/notes/auth/handle" && request.method === "POST") return setHandle(request, url, env);
  if (p.startsWith("/notes/auth/")) return new Response("Not Found", { status: 404, headers: noStore });
  return null;
}

function startLogin(provider: "apple" | "google", url: URL, env: AuthEnv): Response {
  if (url.origin !== SITE && url.hostname !== "localhost") {
    return new Response(null, { status: 302, headers: { Location: `${SITE}${url.pathname}${url.search}`, ...noStore } });
  }
  const clientId = provider === "apple" ? env.APPLE_WEB_SERVICES_ID : env.GOOGLE_WEB_CLIENT_ID;
  if (!clientId) return new Response("この方法ではまだログインできません", { status: 503, headers: { ...noStore, "Content-Type": "text/plain; charset=utf-8" } });
  const state = randomToken();
  const nonce = randomToken();
  const next = safeNext(url.searchParams.get("next"));
  const redirect = `${SITE}/notes/auth/${provider}`;
  const q = new URLSearchParams(
    provider === "apple"
      ? { client_id: clientId, redirect_uri: redirect, response_type: "code id_token", response_mode: "form_post", state, nonce }
      : { client_id: clientId, redirect_uri: redirect, response_type: "id_token", response_mode: "form_post", scope: "openid profile", state, nonce, prompt: "select_account" }
  );
  const to = provider === "apple" ? `https://appleid.apple.com/auth/authorize?${q}` : `https://accounts.google.com/o/oauth2/v2/auth?${q}`;
  // 戻りは相手のサイトからの POST (クロスサイト) なので、この Cookie だけ SameSite=None。
  return new Response(null, {
    status: 302,
    headers: { Location: to, "Set-Cookie": cookie(LOGIN, `${provider}.${state}.${nonce}.${encodeURIComponent(next)}`, 600, "None"), ...noStore },
  });
}

async function finishLogin(provider: "apple" | "google", request: Request, url: URL, env: AuthEnv): Promise<Response> {
  const fail = (why: string) =>
    new Response(null, {
      status: 303,
      headers: { Location: `${url.origin}/notes/login/?error=${encodeURIComponent(why)}`, "Set-Cookie": cookie(LOGIN, "", 0, "None"), ...noStore },
    });
  const saved = readCookie(request, LOGIN)?.split(".");
  if (!saved || saved.length !== 4 || saved[0] !== provider) return fail("expired");
  const [, state, nonce, nextRaw] = saved;
  const form = await request.formData().catch(() => null);
  const idToken = form?.get("id_token");
  if (form?.get("state") !== state || typeof idToken !== "string" || !idToken) return fail("cancelled");
  if (jwtPayload(idToken)?.nonce !== nonce) return fail("mismatch");
  if (!env.API_RW) return fail("unavailable");
  const res = await env.API_RW.fetch(`${API}/auth/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json", "CF-Connecting-IP": request.headers.get("CF-Connecting-IP") ?? "" },
    body: JSON.stringify(provider === "apple" ? { identity_token: idToken } : { google_id_token: idToken }),
  });
  if (!res.ok) return fail(res.status === 429 ? "busy" : "rejected");
  const body = (await res.json()) as { sessionToken?: string; handle?: string | null };
  if (!body.sessionToken || !/^[A-Za-z0-9._-]+$/.test(body.sessionToken)) return fail("rejected");
  const next = safeNext(decodeURIComponent(nextRaw ?? ""));
  const headers = new Headers({ Location: `${url.origin}${body.handle ? next : `/notes/welcome/?next=${encodeURIComponent(next)}`}`, ...noStore });
  headers.append("Set-Cookie", cookie(SESSION, body.sessionToken, SESSION_MAX_AGE, "Lax"));
  headers.append("Set-Cookie", signedInCookie(SESSION_MAX_AGE));
  headers.append("Set-Cookie", cookie(LOGIN, "", 0, "None"));
  return new Response(null, { status: 303, headers });
}

function sameOrigin(request: Request, url: URL): boolean {
  const origin = request.headers.get("Origin");
  if (origin) return origin === url.origin;
  return request.headers.get("Sec-Fetch-Site") === "same-origin";
}

/** /api/* (書き込みの中継の入口)。ほかの道なら null。 */
export function handleApi(request: Request, url: URL, env: AuthEnv): Promise<Response> | null {
  return url.pathname.startsWith("/api/") ? proxy(request, url, env, "/api") : null;
}

async function proxy(request: Request, url: URL, env: AuthEnv, prefix: "/api" | "/notes/api"): Promise<Response> {
  const json = (status: number, error: string) =>
    new Response(JSON.stringify({ error }), { status, headers: { "Content-Type": "application/json; charset=utf-8", ...noStore } });
  const path = url.pathname.slice(prefix.length);
  const method = request.method;
  if (!apiAllowed(method, path)) return json(404, "Not found");
  // 書き込みも読み取りも、自分のページの JS からだけ (ほかのサイトに Cookie を使わせない)。
  if (!sameOrigin(request, url)) return json(403, "Forbidden");
  const token = readCookie(request, SESSION);
  if (!token) return json(401, "Unauthorized");
  if (!env.API_RW) return json(503, "unavailable");
  const declared = Number(request.headers.get("Content-Length") ?? "0");
  if (declared > MAX_BODY) return json(413, "too large");
  const headers = new Headers({ Authorization: `Bearer ${token}`, "CF-Connecting-IP": request.headers.get("CF-Connecting-IP") ?? "" });
  const type = request.headers.get("Content-Type");
  if (type) headers.set("Content-Type", type);
  const res = await env.API_RW.fetch(`${API}${path}${url.search}`, {
    method,
    headers,
    body: method === "GET" || method === "HEAD" ? undefined : await request.arrayBuffer(),
  });
  const out = new Headers({ "Content-Type": res.headers.get("Content-Type") ?? "application/json; charset=utf-8", ...noStore, "X-Content-Type-Options": "nosniff" });
  for (const h of ["Retry-After", "X-RateLimit-Limit", "X-RateLimit-Remaining"]) {
    const v = res.headers.get(h);
    if (v) out.set(h, v);
  }
  // セッションが切れていたら Cookie も消す (次はログインから)。
  if (res.status === 401) {
    out.append("Set-Cookie", cookie(SESSION, "", 0, "Lax"));
    out.append("Set-Cookie", signedInCookie(0));
  } else if (!readCookie(request, SIGNED_IN)) {
    // 目印より前にログインした人 (と、目印だけ消えた人) にも、使えたセッションなら付け直す。
    out.append("Set-Cookie", signedInCookie(SESSION_MAX_AGE));
  }
  return new Response(res.body, { status: res.status, headers: out });
}

/** はじめての @ID (ようこその画面のフォーム)。決めたら戻す先へ、だめなら理由を持って画面に戻す。 */
async function setHandle(request: Request, url: URL, env: AuthEnv): Promise<Response> {
  if (!sameOrigin(request, url)) return new Response("Forbidden", { status: 403, headers: noStore });
  const form = await request.formData().catch(() => null);
  const handle = String(form?.get("handle") ?? "").trim().toLowerCase().replace(/^@/, "");
  const next = safeNext(String(form?.get("next") ?? ""));
  const back = (reason: string) =>
    new Response(null, {
      status: 303,
      headers: { Location: `${url.origin}/notes/welcome/?${new URLSearchParams({ next, error: reason, handle: handle.slice(0, 20) })}`, ...noStore },
    });
  const token = readCookie(request, SESSION);
  if (!token) return new Response(null, { status: 303, headers: { Location: `${url.origin}/notes/login/?next=${encodeURIComponent(next)}`, ...noStore } });
  if (!/^[a-z0-9_]{3,20}$/.test(handle)) return back("format");
  if (!env.API_RW) return back("unavailable");
  const res = await env.API_RW.fetch(`${API}/users/me/handle`, {
    method: "PUT",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json", "CF-Connecting-IP": request.headers.get("CF-Connecting-IP") ?? "" },
    body: JSON.stringify({ handle }),
  });
  if (res.ok) return new Response(null, { status: 303, headers: { Location: `${url.origin}${next}`, ...noStore } });
  const body = (await res.json().catch(() => ({}))) as { reason?: string };
  return back(res.status === 401 ? "expired" : body.reason ?? (res.status === 429 ? "busy" : "unavailable"));
}
