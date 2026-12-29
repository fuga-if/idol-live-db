// imas-live-web の Worker。**`/notes/*` だけ**を受け持ち (wrangler.jsonc の run_worker_first)、
// それ以外はすべて静的アセットのまま (Worker は起動しない。docs/ARCHITECTURE-web.md §2 の例外)。
//
// ノートは利用者がいつでも書き足すので、日次ビルドで焼くと翌日まで出ない。そこで:
//   1. 枠は Astro が焼いた `/notes-shell/` (ヘッダ・フッタ・CSS が他のページと同じ)
//   2. 中身は API の WebReader (service binding。インターネットからは届かない口) から読む
//   3. HTMLRewriter で <head> の値と main の中身を差し込む
// 組んだ HTML はエッジに 60 秒置く (D1 を読むのは 1 URL につき 1 分に 1 回まで)。

import { SESSION, SIGNED_IN, handleApi, handleAuth, readCookie, safeNext, signedInCookie, type AuthEnv } from "./auth";
import {
  CARD_CACHE_SECONDS,
  MAX_COMMENTS,
  MAX_ENTRIES,
  NOT_FOUND_CACHE_SECONDS,
  cachedCards,
  cardCacheUrl,
  cardKeys,
  createPage,
  fetchCards,
  listApiPath as pollListApiPath,
  listPage as pollListPage,
  listPath as pollListPath,
  matchPoll,
  matchPollImage,
  matchSegments,
  parseCardsQuery,
  pollPage,
  pollShare,
  shareCardKeys,
  type Card,
  type CardCache,
  type PollComments,
  type PollBrand,
  type PollDetail,
  type PollRoute,
  type PollRow,
  type PollTexts,
} from "./polls";
import { collectionPage, matchCollection, type SharedCollection } from "./collection";
import { listPage, listQuery, loginPage, minePage, notePage, welcomePage, writerPage, type MyDraft, type MyNote, type NoteList, type Page, type RenderedNote, type Writer } from "./render";

type Env = { ASSETS: Fetcher; API: Fetcher } & AuthEnv;

const SITE_ORIGIN = "https://idollivedb.fugaapp.site";
const API = "https://api.internal";
const SHELL = "/notes-shell/";
/** 枠のページと、中身を差し込む場所。ノートは静かな地 (body[data-page="notes"]) にする。 */
type Frame = { path: string; root: string; page?: string };
const NOTES_FRAME: Frame = { path: SHELL, root: "[data-note-root]", page: "notes" };
const POLLS_FRAME: Frame = { path: "/polls-shell/", root: "[data-poll-root]" };
const COLLECTION_FRAME: Frame = { path: "/collection-shell/", root: "[data-collection-root]" };
/** 書く画面の枠 (Astro が焼く。サイトのヘッダ・フッタは無い) と、その中の編集面 (アプリと同じ 1 枚)。 */
const WRITE_SHELL = "/notes-write-shell/";
const EDITOR = "/notes-editor.html";
/** 編集面だけの CSP (インラインの script/style を持つ。開けるのは書く画面の中だけ)。
 *  セトリの 1 曲のカードの試聴は Apple Music 公式の埋め込みプレイヤー (押したときだけ開く iframe)。 */
const EDITOR_CSP =
  "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src https: 'self' blob:; frame-src https://embed.music.apple.com; base-uri 'none'; form-action 'none'; frame-ancestors 'self'";
/** 本文に貼れる外の画像 (imas-article の IMAGE_HOSTS と同じ)。CSP の img-src に足す。 */
const IMAGE_HOSTS = ["https://pbs.twimg.com", "https://i.imgur.com", "https://imgur.com"];
const PLAYER_HOST = "https://embed.music.apple.com";
const FALLBACK_CSP =
  "default-src 'none'; base-uri 'none'; form-action 'self'; frame-ancestors 'none'; img-src 'self' https://*.mzstatic.com https://lh3.googleusercontent.com; style-src 'self'; script-src 'self' 'wasm-unsafe-eval'; connect-src 'self'; font-src 'self'; manifest-src 'self'";

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const url = new URL(request.url);
    const api = handleApi(request, url, env);
    if (api) return api;
    if (url.pathname === "/polls" || url.pathname.startsWith("/polls/")) return withSignedInMark(request, await servePolls(request, url, env, ctx));
    if (url.pathname.startsWith("/collection/")) return serveCollection(request, url, env, ctx);
    if (!url.pathname.startsWith("/notes")) return env.ASSETS.fetch(request);
    const res = await serve(request, url, env, ctx);
    return withSignedInMark(request, res);
  },
};

/**
 * ログインの目印 (auth.ts の SIGNED_IN) を持たないままセッションだけある人 (目印を入れる前にログインした人) に、
 * ノートのどこかを開いた時点で目印を付ける。これでほかのページのヘッダにも自分が出る。
 */
export function withSignedInMark(request: Request, res: Response): Response {
  if (!readCookie(request, SESSION) || readCookie(request, SIGNED_IN) || res.headers.has("Set-Cookie")) return res;
  if (res.status >= 300 && res.status < 400) return res;
  const out = new Response(res.body, res);
  out.headers.append("Set-Cookie", signedInCookie(365 * 24 * 3600));
  return out;
}

async function serve(request: Request, url: URL, env: Env, ctx: ExecutionContext): Promise<Response> {
  {
    const auth = await handleAuth(request, url, env);
    if (auth) return auth;
    if (request.method !== "GET" && request.method !== "HEAD") return new Response("Method Not Allowed", { status: 405, headers: { Allow: "GET, HEAD" } });

    if (url.pathname === "/notes/refs.json") return refsJson(url, env, ctx);
    const img = noteImage(url.pathname);
    if (img) return image(img, env);
    const og = url.pathname.match(/^\/notes\/([a-z0-9]{1,20})\/og\.png$/);
    if (og) return ogImage(og[1]!, url, env, ctx);
    const face = avatarFile(url.pathname);
    if (face) return image(face, env, "avatars");

    const route = match(url.pathname);
    if (route === "slash") return Response.redirect(`${url.origin}${url.pathname}/${url.search}`, 308);
    if (!route) return notFound(env, 404);
    if (route.kind === "write") return writePage(request, url, env);
    if (route.kind === "me") return mePage(request, url, env);
    if (route.kind === "editor") return editorPage(env);
    if (route.kind === "login" || route.kind === "welcome") {
      const next = safeNext(url.searchParams.get("next"));
      const error = url.searchParams.get("error");
      const page =
        route.kind === "login"
          ? loginPage(next, error, { apple: !!env.APPLE_WEB_SERVICES_ID, google: !!env.GOOGLE_WEB_CLIENT_ID })
          : welcomePage(next, error, (url.searchParams.get("handle") ?? "").slice(0, 20));
      return shell(env, page, 200, "website", false);
    }

    const cache = (caches as unknown as CacheStorage).default;
    const key = new Request(url.toString(), { method: "GET" });
    const hit = await cache.match(key);
    if (hit) return hit;

    const res = await build(route, url, env);
    if (res.status === 200) ctx.waitUntil(cache.put(key, res.clone()));
    return res;
  }
}

/** ノートに貼った画像 (/notes/img/<id>.<ext>)。中身と見せる条件は API (routes/note_images.ts)。 */
export function noteImage(path: string): string | null {
  const m = path.match(/^\/notes\/img\/([a-z0-9]{8,32}\.(?:jpg|png|webp|gif))$/);
  return m ? m[1]! : null;
}

/** 書き手のプロフィール画像 (/notes/avatars/<file>)。見せる条件 (いま誰かが使っている画像だけ) は API。 */
export function avatarFile(path: string): string | null {
  const m = path.match(/^\/notes\/avatars\/([a-z0-9]{16}\.(?:jpg|png|webp))$/);
  return m ? m[1]! : null;
}

async function image(file: string, env: Env, dir: "note-images" | "avatars" = "note-images"): Promise<Response> {
  const res = await env.API.fetch(`${API}/${dir}/${file}`);
  if (!res.ok) return new Response("Not Found", { status: 404, headers: { "Cache-Control": "public, max-age=60" } });
  const headers = new Headers();
  for (const h of ["Content-Type", "Cache-Control", "X-Content-Type-Options", "Content-Security-Policy", "Cross-Origin-Resource-Policy"]) {
    const v = res.headers.get(h);
    if (v) headers.set(h, v);
  }
  return new Response(res.body, { status: 200, headers });
}

type Route = { kind: "login" } | { kind: "welcome" } | { kind: "write" } | { kind: "me" } | { kind: "editor" } | { kind: "list" } | { kind: "note"; id: string } | { kind: "writer"; publicId: string } | { kind: "handle"; handle: string };

export function match(path: string): Route | "slash" | null {
  if (path === "/notes" ) return "slash";
  if (path === "/notes/") return { kind: "list" };
  if (path === "/notes/login/" || path === "/notes/login") return path.endsWith("/") ? { kind: "login" } : "slash";
  if (path === "/notes/welcome/" || path === "/notes/welcome") return path.endsWith("/") ? { kind: "welcome" } : "slash";
  if (path === "/notes/write/" || path === "/notes/write") return path.endsWith("/") ? { kind: "write" } : "slash";
  if (path === "/notes/me/" || path === "/notes/me") return path.endsWith("/") ? { kind: "me" } : "slash";
  if (path === "/notes/write/editor/" || path === "/notes/write/editor") return path.endsWith("/") ? { kind: "editor" } : "slash";
  const h = path.match(/^\/notes\/@([a-z0-9_]{3,20})(\/?)$/);
  if (h) return h[2] ? { kind: "handle", handle: h[1]! } : "slash";
  const w = path.match(/^\/notes\/writers\/([a-z0-9]{1,20})(\/?)$/);
  if (w) return w[2] ? { kind: "writer", publicId: w[1]! } : "slash";
  const n = path.match(/^\/notes\/([a-z0-9]{1,20})(\/?)$/);
  if (n && !["writers", "login", "welcome", "write", "me", "img", "auth", "api"].includes(n[1]!)) return n[2] ? { kind: "note", id: n[1]! } : "slash";
  return null;
}

async function build(route: Exclude<Route, { kind: "login" } | { kind: "welcome" } | { kind: "write" } | { kind: "me" } | { kind: "editor" }>, url: URL, env: Env): Promise<Response> {
  let page: Page;
  try {
    if (route.kind === "list") {
      const q = listQuery(url);
      const p = new URLSearchParams({ sort: q.sort, with: "show", limit: "20" });
      if (q.kind) p.set("kind", q.kind);
      if (q.before) p.set("before", q.before);
      const r = await api<NoteList>(env, `/notes?${p}`);
      if (typeof r === "number") return r === 404 ? notFound(env, 404) : unavailable(env);
      page = listPage(r, q);
    } else if (route.kind === "note") {
      const r = await api<RenderedNote>(env, `/notes/${route.id}/rendered`);
      if (typeof r === "number") return r === 404 || r === 410 ? notFound(env, r) : unavailable(env);
      page = notePage(r, SITE_ORIGIN, new Date(), await links(env));
    } else {
      // @ID で来たら @ID で引く。手放された @ID は持ち主の今の @ID へ (伏せている 30 日のあいだだけ)。
      // 公開 id の道で来た書き手に @ID があれば、@ID の道へ寄せる (URL を 1 つに)。
      const r = await api<Writer | { movedTo: string }>(
        env,
        route.kind === "handle" ? `/writers/@${route.handle}?with=show` : `/writers/${route.publicId}?with=show`
      );
      if (typeof r === "number") return r === 404 ? notFound(env, 404) : unavailable(env);
      if ("movedTo" in r) return redirectTo(url, r.movedTo);
      if (route.kind === "writer" && r.writer.handle) return redirectTo(url, r.writer.handle);
      page = writerPage(r);
    }
  } catch {
    return unavailable(env);
  }
  return shell(env, page, 200, route.kind === "note" ? "article" : "website");
}

/**
 * ノートの共有画像 (og.ts)。?v= (更新日時) 付きの道は中身が変わらないので 1 日エッジに置く。
 * 組めなかったら (書体が読めない等) サイト共通の画像へ回す。
 */
async function ogImage(id: string, url: URL, env: Env, ctx: ExecutionContext): Promise<Response> {
  const cache = (caches as unknown as CacheStorage).default;
  const v = url.searchParams.get("v");
  const key = new Request(`${url.origin}/notes/${id}/og.png${v && /^\d{1,20}$/.test(v) ? `?v=${v}` : ""}`, { method: "GET" });
  const hit = await cache.match(key);
  if (hit) return hit;
  let r: RenderedNote | number;
  try {
    r = await api<RenderedNote>(env, `/notes/${id}/rendered`);
  } catch {
    r = 503;
  }
  if (typeof r === "number") {
    if (r === 404 || r === 410) return new Response("Not Found", { status: 404, headers: { "Cache-Control": "public, max-age=60" } });
    return Response.redirect(`${url.origin}/og/default.png`, 302);
  }
  let png: Uint8Array;
  try {
    // resvg の wasm は共有画像のときだけ読む (記事のページの起動を重くしない)。
    const { renderOg } = await import("./og-render");
    png = await renderOg(r.note, env.ASSETS, SITE_ORIGIN);
  } catch {
    return Response.redirect(`${url.origin}/og/default.png`, 302);
  }
  const res = new Response(png as Uint8Array<ArrayBuffer>, {
    headers: {
      "Content-Type": "image/png",
      "X-Content-Type-Options": "nosniff",
      "Cache-Control": v ? "public, max-age=86400" : "public, max-age=300",
    },
  });
  ctx.waitUntil(cache.put(key, res.clone()));
  return res;
}

/**
 * 「このタグ (曲・言葉…) が出てくるノート」。静的なページ (NoteRefs.astro) が開いたときに読む。
 * 題・道・書いた人・頭の一文だけを返す。60 秒エッジに置く。
 */
async function refsJson(url: URL, env: Env, ctx: ExecutionContext): Promise<Response> {
  const kind = url.searchParams.get("kind") ?? "";
  const id = url.searchParams.get("id") ?? "";
  const headers = { "Content-Type": "application/json; charset=utf-8", "X-Content-Type-Options": "nosniff" };
  if (!/^[a-z_]{1,20}$/.test(kind) || !id || id.length > 200 || id.includes("/")) {
    return new Response('{"items":[]}', { status: 400, headers: { ...headers, "Cache-Control": "no-store" } });
  }
  const cache = (caches as unknown as CacheStorage).default;
  const key = new Request(`${url.origin}/notes/refs.json?${new URLSearchParams({ kind, id })}`, { method: "GET" });
  const hit = await cache.match(key);
  if (hit) return hit;
  let r: NoteList | number;
  try {
    r = await api<NoteList>(env, `/notes/refs/${kind}/${encodeURIComponent(id)}?limit=5`);
  } catch {
    r = 503;
  }
  if (typeof r === "number") return new Response('{"items":[]}', { status: r === 400 ? 400 : 503, headers: { ...headers, "Cache-Control": "no-store" } });
  const items = r.notes.map((n) => ({
    title: n.title,
    path: `/notes/${n.id}/`,
    author: n.author.name,
    preview: n.preview ? n.preview.slice(0, 80) : null,
  }));
  const res = new Response(JSON.stringify({ items }), { headers: { ...headers, "Cache-Control": "public, max-age=60" } });
  ctx.waitUntil(cache.put(key, res.clone()));
  return res;
}

/** タグ・言葉のページの行き先表 (ビルドが書き出す /notes-links.json)。isolate ごとに 1 度だけ読む。 */
let linksCache: { at: number; map: Record<string, string> } | null = null;
async function links(env: Env): Promise<Record<string, string>> {
  if (linksCache && Date.now() - linksCache.at < 600_000) return linksCache.map;
  try {
    const res = await env.ASSETS.fetch(new Request(`${SITE_ORIGIN}/notes-links.json`));
    const map = res.ok ? ((await res.json()) as Record<string, string>) : {};
    linksCache = { at: Date.now(), map };
    return map;
  } catch {
    return {};
  }
}

/** 書き手の @ID の道へ 301。@ID の形のものだけ。 */
function redirectTo(url: URL, handle: string): Response {
  if (!/^[a-z0-9_]{3,20}$/.test(handle)) return new Response("Not Found", { status: 404 });
  return new Response(null, { status: 301, headers: { Location: `${url.origin}/notes/@${handle}/`, "Cache-Control": "public, max-age=60" } });
}

async function api<T>(env: Env, path: string): Promise<T | number> {
  const res = await env.API.fetch(`${API}${path}`);
  if (!res.ok) return res.status;
  return (await res.json()) as T;
}

/** 枠のページに head と main を差し込む。 */
async function shell(env: Env, page: Page, status: number, ogType: "article" | "website", cacheable = true, frame: Frame = NOTES_FRAME): Promise<Response> {
  const base = await env.ASSETS.fetch(new Request(`${SITE_ORIGIN}${frame.path}`));
  const { head } = page;
  const canonical = `${SITE_ORIGIN}${head.canonical}`;
  const set = (attr: string, value: string) => ({ element: (e: HTMLRewriterElement) => void e.setAttribute(attr, value) });
  let rw = new HTMLRewriter()
    .on("title", { element: (e) => void e.setInnerContent(head.title) })
    .on('meta[name="description"]', set("content", head.description))
    .on('meta[name="robots"]', set("content", head.robots))
    .on('link[rel="canonical"]', set("href", canonical))
    .on('meta[property="og:type"]', set("content", ogType))
    .on('meta[property="og:title"]', set("content", head.title))
    .on('meta[property="og:description"]', set("content", head.description))
    .on('meta[property="og:url"]', set("content", canonical))
    .on('meta[name="twitter:title"]', set("content", head.title))
    .on('meta[name="twitter:description"]', set("content", head.description))
    .on('meta[property="og:image"]', set("content", `${SITE_ORIGIN}${head.ogImage ?? "/og/default.png"}`))
    .on('meta[name="twitter:image"]', set("content", `${SITE_ORIGIN}${head.ogImage ?? "/og/default.png"}`))
    .on(frame.root, { element: (e) => void e.setInnerContent(page.main, { html: true }) });
  // ノートのページだけは、サイトの紙とチケットの質感から離れた静かな地 (notes.css の body[data-page="notes"])。
  if (frame.page) rw = rw.on("body", set("data-page", frame.page));
  if (page.theme) rw = rw.on("body", set("data-theme", page.theme));
  if (head.jsonLd) {
    const json = JSON.stringify(head.jsonLd).replace(/</g, "\\u003c");
    rw = rw.on("head", { element: (e) => void e.append(`<script type="application/ld+json">${json}</script>`, { html: true }) });
  }
  const headers = new Headers({
    "Content-Type": "text/html; charset=utf-8",
    "Content-Security-Policy": csp(base.headers.get("Content-Security-Policy")),
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "strict-origin-when-cross-origin",
    "Cache-Control": status === 200 && cacheable ? "public, max-age=60" : "no-store",
  });
  return rw.transform(new Response(base.body, { status, headers }));
}

/**
 * 書く画面 (/notes/write/?draft=… | ?note=… | ?kind=…)。ログインしていなければログインへ。
 * 中身はページの JS が /notes/api/ から読む (本人だけのものなので置かない)。
 */
async function writePage(request: Request, url: URL, env: Env): Promise<Response> {
  if (!readCookie(request, SESSION)) {
    const next = safeNext(`${url.pathname}${url.search}`);
    return new Response(null, { status: 302, headers: { Location: `/notes/login/?next=${encodeURIComponent(next)}`, "Cache-Control": "no-store" } });
  }
  const base = await env.ASSETS.fetch(new Request(`${SITE_ORIGIN}${WRITE_SHELL}`));
  const headers = new Headers({
    "Content-Type": "text/html; charset=utf-8",
    "Content-Security-Policy": `${csp(base.headers.get("Content-Security-Policy"))} 'self'`,
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "same-origin",
    "Cache-Control": "no-store",
  });
  return new Response(base.body, { status: base.ok ? 200 : 503, headers });
}

/**
 * 自分のノート (/notes/me/): 下書きと公開したもの。アプリで書いた下書きも同じアカウントならここに出る
 * (下書きは API の note_drafts にあり、アプリと Web で同じ表を読む)。本人だけのものなのでエッジに置かない。
 */
async function mePage(request: Request, url: URL, env: Env): Promise<Response> {
  const toLogin = (clear: boolean) => {
    const headers = new Headers({ Location: `/notes/login/?next=${encodeURIComponent("/notes/me/")}`, "Cache-Control": "no-store" });
    if (clear) {
      headers.append("Set-Cookie", `${SESSION}=; Path=/; Max-Age=0; HttpOnly; Secure; SameSite=Lax`);
      headers.append("Set-Cookie", signedInCookie(0));
    }
    return new Response(null, { status: 302, headers });
  };
  const token = readCookie(request, SESSION);
  if (!token) return toLogin(false);
  if (!env.API_RW) return unavailable(env);
  const get = async <T>(path: string): Promise<T | number> => {
    const res = await env.API_RW!.fetch(`${API}${path}`, {
      headers: { Authorization: `Bearer ${token}`, "CF-Connecting-IP": request.headers.get("CF-Connecting-IP") ?? "" },
    });
    return res.ok ? ((await res.json()) as T) : res.status;
  };
  let drafts: { drafts: MyDraft[] } | number;
  let notes: { notes: MyNote[] } | number;
  try {
    [drafts, notes] = await Promise.all([get<{ drafts: MyDraft[] }>("/me/note-drafts"), get<{ notes: MyNote[] }>("/me/notes")]);
  } catch {
    return unavailable(env);
  }
  if (drafts === 401 || notes === 401) return toLogin(true);
  if (typeof drafts === "number" || typeof notes === "number") return unavailable(env);
  return shell(env, minePage(drafts.drafts, notes.notes), 200, "website", false);
}

async function editorPage(env: Env): Promise<Response> {
  const base = await env.ASSETS.fetch(new Request(`${SITE_ORIGIN}${EDITOR}`));
  if (!base.ok) return new Response("Not Found", { status: 404 });
  return new Response(base.body, {
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Content-Security-Policy": EDITOR_CSP,
      "X-Content-Type-Options": "nosniff",
      "Cache-Control": "public, max-age=300",
    },
  });
}

/** 静的ページと同じ CSP に、本文の外の画像と試聴のプレイヤーだけを足す。 */
export function csp(fromAssets: string | null): string {
  const base = fromAssets || FALLBACK_CSP;
  // 楽曲の札の試聴は Apple Music 公式の埋め込みプレイヤー (押したときだけ開く iframe)。
  return `${base.replace(/img-src ([^;]*)/, (_, v: string) => `img-src ${v} ${IMAGE_HOSTS.join(" ")}`)}; frame-src ${PLAYER_HOST}`;
}

async function notFound(env: Env, status: number, cacheSeconds = 0): Promise<Response> {
  const page = await env.ASSETS.fetch(new Request(`${SITE_ORIGIN}/404.html`));
  const cacheControl = cacheSeconds > 0 ? `public, max-age=${cacheSeconds}` : "no-store";
  return new Response(page.body, { status, headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": cacheControl } });
}

function unavailable(env: Env): Promise<Response> {
  return shell(
    env,
    {
      head: { title: "ノート | アイドルライブDB", description: "", canonical: "/notes/", robots: "noindex,follow" },
      main: `<div class="note-empty"><p>ノートを読み込めませんでした。</p><p class="u-muted">少し時間をおいて開き直してください。</p></div>`,
    },
    503,
    "website"
  );
}

// ---------------------------------------------------------------------------
// お題 (/polls/*)。組み方は polls.ts の頭 (docs/WEB-POLLS.md)。
// ---------------------------------------------------------------------------

/** シェアされた未回収の一覧 (/collection/<id>/)。/collection/ そのものは静的ページ (自分の回収率)。 */
async function serveCollection(request: Request, url: URL, env: Env, ctx: ExecutionContext): Promise<Response> {
  const route = matchCollection(url.pathname);
  if (!route) return env.ASSETS.fetch(request);
  if (request.method !== "GET" && request.method !== "HEAD") return new Response("Method Not Allowed", { status: 405, headers: { Allow: "GET, HEAD" } });
  if (route === "slash") return Response.redirect(`${url.origin}${url.pathname}/`, 308);
  const cache = (caches as unknown as CacheStorage).default;
  const key = new Request(`${url.origin}${url.pathname}`, { method: "GET" });
  const hit = await cache.match(key);
  if (hit) return hit;
  let r: SharedCollection | number;
  try {
    r = await api<SharedCollection>(env, `/collection-shares/${route.id}`);
  } catch {
    r = 503;
  }
  if (typeof r === "number") {
    if (r === 404) return notFound(env, 404);
    const main = `<p role="alert">読み込めませんでした。少し時間をおいて開き直してください。</p>`;
    return shell(env, { head: { title: "未回収の曲 | アイドルライブDB", description: "", canonical: "/collection/", robots: "noindex,follow" }, main }, 503, "website", false, COLLECTION_FRAME);
  }
  // 本人が消したら見られなくなるまで最長 1 分 (shell の public, max-age=60)。
  const res = await shell(env, collectionPage(route.id, r, await pollBrands(env)), 200, "website", true, COLLECTION_FRAME);
  ctx.waitUntil(cache.put(key, res.clone()));
  return res;
}

async function servePolls(request: Request, url: URL, env: Env, ctx: ExecutionContext): Promise<Response> {
  if (request.method !== "GET" && request.method !== "HEAD") return new Response("Method Not Allowed", { status: 405, headers: { Allow: "GET, HEAD" } });
  if (url.pathname === "/polls/cards.json") return pollCardsJson(url, env, ctx);
  const img = matchPollImage(url.pathname);
  if (img) return pollImage(img.id, img.kind, url, env, ctx);
  const seg = matchSegments(url.pathname);
  if (seg) return pollSegmentsJson(seg, url, env, ctx);
  const route = matchPoll(url.pathname, url.searchParams);
  if (route === "slash") return Response.redirect(`${url.origin}${url.pathname}/${url.search}`, 308);
  if (!route) return notFound(env, 404);
  if (route.kind === "jump") return Response.redirect(`${url.origin}/polls/${route.id}/`, 302);
  const cache = (caches as unknown as CacheStorage).default;
  // 一覧は終了と 4 つの並びだけを鍵に入れる (ほかのクエリで鍵を増やさない)。
  const keyUrl = route.kind === "list" ? `${url.origin}${pollListPath(route.past, route.feed)}` : `${url.origin}${url.pathname}`;
  const key = new Request(keyUrl, { method: "GET" });
  const hit = await cache.match(key);
  if (hit) return hit;
  const res = await buildPoll(route, env);
  // 無いお題 (404) も短く置く。置かないと、無い id を開くたびに API と D1 を読む。
  if (res.status === 200 || res.status === 404) ctx.waitUntil(cache.put(key, res.clone()));
  return res;
}

async function buildPoll(route: PollRoute, env: Env): Promise<Response> {
  const read = (path: string) => env.API.fetch(`${API}${path}`);
  try {
    if (route.kind === "create") return shell(env, createPage(Date.now(), await createDays(env)), 200, "website", true, POLLS_FRAME);
    if (route.kind === "list") {
      const r = await api<PollRow[]>(env, pollListApiPath(route.past, route.feed));
      if (typeof r === "number") return pollsUnavailable(env);
      const keys = r.flatMap((p) => (p.top_entity_id ? cardKeys(p.target_type, p.top_entity_id) : []));
      const cards = await fetchCards(read, keys);
      return shell(env, pollListPage(r, cards, route.past, Date.now(), route.feed), 200, "website", true, POLLS_FRAME);
    }
    const id = encodeURIComponent(route.id);
    const [r, comments, texts] = await Promise.all([
      api<PollDetail>(env, `/polls/${id}?kinds=v2`),
      // コメントと言葉は読めなくてもページは出す (節ごと省く)。
      api<PollComments>(env, `/polls/${id}/comments?sort=popular&limit=${MAX_COMMENTS}`).catch(() => 0),
      pollTexts(env),
    ]);
    if (typeof r === "number") return r === 404 ? notFound(env, 404, NOT_FOUND_CACHE_SECONDS) : pollsUnavailable(env);
    const c = typeof comments === "number" ? null : comments;
    const keys = [...r.entries.slice(0, MAX_ENTRIES).map((e) => e.entity_id), ...(c?.comments ?? []).flatMap((m) => (m.entityId ? [m.entityId] : []))];
    const cards = await fetchCards(read, keys.flatMap((e) => cardKeys(r.poll.target_type, e)));
    return shell(env, pollPage(r, cards, Date.now(), c, texts), 200, "website", true, POLLS_FRAME);
  } catch {
    return pollsUnavailable(env);
  }
}

/** お題を作るページの募集期間の選択肢 (imas-core が出す /poll-pick/create.json)。読めなければ既定。 */
async function createDays(env: Env): Promise<number[] | undefined> {
  try {
    const res = await env.ASSETS.fetch(new Request(`${SITE_ORIGIN}/poll-pick/create.json`));
    if (!res.ok) return undefined;
    const days = ((await res.json()) as { days?: unknown }).days;
    return Array.isArray(days) && days.every((d) => Number.isInteger(d)) ? (days as number[]) : undefined;
  } catch {
    return undefined;
  }
}

/**
 * お題の共有画像。/polls/<id>/og.png はリンクのカード (ページの og:image)、/polls/<id>/share.png は
 * アプリのシェアが投稿に付ける縦長 (poll-og.ts)。票が動くので短く置く: カードは版 (1 時間ごと) 付きなら
 * 1 時間、縦長はアプリが開くたびに今の票を出したいので 1 分。組めなかったら (書体が読めない等)
 * カードはサイト共通の画像へ回し、縦長は 503 (アプリは本文だけでシェアする)。
 */
async function pollImage(id: string, kind: "card" | "post", url: URL, env: Env, ctx: ExecutionContext): Promise<Response> {
  const cache = (caches as unknown as CacheStorage).default;
  const v = url.searchParams.get("v");
  const versioned = kind === "card" && !!v && /^\d{1,12}$/.test(v);
  const file = kind === "card" ? "og.png" : "share.png";
  const key = new Request(`${url.origin}/polls/${id}/${file}${versioned ? `?v=${v}` : ""}`, { method: "GET" });
  const hit = await cache.match(key);
  if (hit) return hit;
  const fail = () => (kind === "card" ? Response.redirect(`${url.origin}/og/default.png`, 302) : new Response("Unavailable", { status: 503, headers: { "Cache-Control": "no-store" } }));
  let r: PollDetail | number;
  try {
    r = await api<PollDetail>(env, `/polls/${encodeURIComponent(id)}?kinds=v2`);
  } catch {
    r = 503;
  }
  if (typeof r === "number") {
    if (r === 404) return new Response("Not Found", { status: 404, headers: { "Cache-Control": "public, max-age=60" } });
    return fail();
  }
  let png: Uint8Array;
  try {
    const read = (path: string) => env.API.fetch(`${API}${path}`);
    const drawsStamps = ["idol", "pair"].includes(r.poll.target_type);
    const [cards, brands, marks] = await Promise.all([fetchCards(read, shareCardKeys(r)), pollBrands(env), drawsStamps ? idolMarks(env) : {}]);
    const { renderPollImage } = await import("./og-render");
    png = await renderPollImage(pollShare(r, cards, brands, Date.now(), marks), kind, env.ASSETS, SITE_ORIGIN);
  } catch {
    return fail();
  }
  const res = new Response(png as Uint8Array<ArrayBuffer>, {
    headers: {
      "Content-Type": "image/png",
      "X-Content-Type-Options": "nosniff",
      "Cache-Control": `public, max-age=${kind === "post" ? 60 : versioned ? 3600 : 300}`,
    },
  });
  ctx.waitUntil(cache.put(key, res.clone()));
  return res;
}

/** ブランドの短い名前と色 (imas-core が出す /poll-pick/brands.json)。読めなければ空 (帯はスタンプの赤、名前なし)。 */
async function pollBrands(env: Env): Promise<PollBrand[]> {
  try {
    const res = await env.ASSETS.fetch(new Request(`${SITE_ORIGIN}/poll-pick/brands.json`));
    return res.ok ? (((await res.json()) as { brands?: PollBrand[] }).brands ?? []) : [];
  } catch {
    return [];
  }
}

/** アイドルの判子の略称 (id → 「瑞希」。imas-core が出す /poll-pick/idol-marks.json)。読めなければ空 (名前をそのまま刷る)。 */
async function idolMarks(env: Env): Promise<Record<string, string>> {
  try {
    const res = await env.ASSETS.fetch(new Request(`${SITE_ORIGIN}/poll-pick/idol-marks.json`));
    const { idols = [] } = res.ok ? ((await res.json()) as { idols?: { id: string; mark: string }[] }) : {};
    return Object.fromEntries(idols.map((i) => [i.id, i.mark]));
  } catch {
    return {};
  }
}

/** お題のページの決まった言葉 (imas-core が出す静的アセット)。読めなければ null (コメントの節を省く)。 */
async function pollTexts(env: Env): Promise<PollTexts | null> {
  try {
    const res = await env.ASSETS.fetch(new Request(`${SITE_ORIGIN}/poll-pick/texts.json`));
    return res.ok ? ((await res.json()) as PollTexts) : null;
  } catch {
    return null;
  }
}

/**
 * 締切後の属性別の集計 (/polls/<id>/segments.json)。API の /polls/<id>/segments をそのまま回し、
 * 1 時間エッジに置く (締切後は動かない)。締切前 (409)・無い (404) はそのまま返す。
 */
async function pollSegmentsJson(id: string, url: URL, env: Env, ctx: ExecutionContext): Promise<Response> {
  const cache = (caches as unknown as CacheStorage).default;
  const key = new Request(`${url.origin}${url.pathname}`, { method: "GET" });
  const hit = await cache.match(key);
  if (hit) return hit;
  let upstream: Response;
  try {
    upstream = await env.API.fetch(`${API}/polls/${encodeURIComponent(id)}/segments`);
  } catch {
    return new Response('{"error":"unavailable"}', { status: 503, headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" } });
  }
  const ok = upstream.status === 200;
  // 無いお題 (404) は短く置く (無い id を開くたびに API と D1 を読まないため)。締切前 (409) などは置かない。
  const missing = upstream.status === 404;
  const res = new Response(upstream.body, {
    status: upstream.status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "X-Content-Type-Options": "nosniff",
      "Cache-Control": ok ? "public, max-age=3600" : missing ? `public, max-age=${NOT_FOUND_CACHE_SECONDS}` : "no-store",
    },
  });
  if (ok || missing) ctx.waitUntil(cache.put(key, res.clone()));
  return res;
}

/**
 * 島が後から足す候補 (伏せたお題で自分が入れた候補・ピッカーで選んだ候補) の名前。
 * /polls/cards.json?keys=song:<id>,… を API の /cards へ回す。
 * エッジには札を 1 枚ずつ 5 分置き、置いていない札だけを API に聞く。鍵の組み合わせごとに置くと、
 * 組み合わせを変えるたびに API と D1 を読ませられる (この口はログインも App Attest も無しで開いている)。
 */
async function pollCardsJson(url: URL, env: Env, ctx: ExecutionContext): Promise<Response> {
  const headers = { "Content-Type": "application/json; charset=utf-8", "X-Content-Type-Options": "nosniff" };
  const keys = parseCardsQuery(url.searchParams.get("keys"));
  if (!keys) {
    return new Response('{"cards":{}}', { status: 400, headers: { ...headers, "Cache-Control": "no-store" } });
  }
  const cache = (caches as unknown as CacheStorage).default;
  const store: CardCache = {
    async get(k) {
      const hit = await cache.match(new Request(cardCacheUrl(url.origin, k), { method: "GET" }));
      if (!hit) return undefined;
      try {
        return ((await hit.json()) as { card: Card | null }).card;
      } catch {
        return undefined;
      }
    },
    put(k, card) {
      const res = new Response(JSON.stringify({ card }), { headers: { ...headers, "Cache-Control": `public, max-age=${CARD_CACHE_SECONDS}` } });
      ctx.waitUntil(cache.put(new Request(cardCacheUrl(url.origin, k), { method: "GET" }), res));
    },
  };
  let cards: Record<string, Card>;
  try {
    cards = await cachedCards(keys, store, (path) => env.API.fetch(`${API}${path}`));
  } catch {
    return new Response('{"cards":{}}', { status: 503, headers: { ...headers, "Cache-Control": "no-store" } });
  }
  return new Response(JSON.stringify({ cards }), { status: 200, headers: { ...headers, "Cache-Control": `public, max-age=${CARD_CACHE_SECONDS}` } });
}

function pollsUnavailable(env: Env): Promise<Response> {
  return shell(
    env,
    {
      head: { title: "みんなのお題 | アイドルライブDB", description: "", canonical: "/polls/", robots: "noindex,follow" },
      main: `<div class="list-body"><p>お題を読み込めませんでした。</p><p class="u-muted">少し時間をおいて開き直してください。</p></div>`,
    },
    503,
    "website",
    false,
    POLLS_FRAME
  );
}
