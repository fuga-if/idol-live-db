/**
 * ノートのページ (web の Worker がその場で組む) の枠。本文の HTML は API が組むので、
 * ここで見るのは道順・文字の無害化・<head> の値・CSP の足し方だけ。
 */
import { describe, expect, it } from "vitest";
import { csp, match } from "../worker/index";
import { draftPreview, listPage, listQuery, minePage, notePage, withToc, writerPage, type NoteItem } from "../worker/render";

const NOW = new Date("2026-12-01T12:00:00Z");
const item = (over: Partial<NoteItem> = {}): NoteItem => ({
  id: "abc123",
  kind: "report",
  title: "DAY2 <b>泣いた</b>",
  preview: "2日目は2階スタンドから。",
  charCount: 1800,
  showId: "show_1",
  likeCount: 12,
  publishedAt: "2026-11-30 16:00:00",
  updatedAt: "2026-11-30 16:00:00",
  author: { name: "しおりP", publicId: "p1x" },
  show: { title: "DAY2", eventName: "定期公演", date: "2026-11-29", venue: "会場", color: "#ffc30b", themeKey: "brand:ml", path: "/shows/show_1/", songCount: 24 },
  ...over,
});

describe("道順", () => {
  it("一覧・記事・書き手と、末尾の / 寄せ", () => {
    expect(match("/notes/")).toEqual({ kind: "list" });
    expect(match("/notes")).toBe("slash");
    expect(match("/notes/abc123/")).toEqual({ kind: "note", id: "abc123" });
    expect(match("/notes/abc123")).toBe("slash");
    expect(match("/notes/writers/p1x/")).toEqual({ kind: "writer", publicId: "p1x" });
    expect(match("/notes/writers/")).toBeNull();
    expect(match("/notes/ABC/")).toBeNull();
    expect(match("/notes/a/b/")).toBeNull();
  });

  it("知らないクエリは既定に倒す", () => {
    expect(listQuery(new URL("https://x/notes/?sort=hot&kind=nope"))).toEqual({ sort: "latest", kind: null, before: null });
    expect(listQuery(new URL("https://x/notes/?sort=popular&kind=oshi&before=x"))).toEqual({ sort: "popular", kind: "oshi", before: null });
  });
});

describe("一覧", () => {
  it("題を無害化し、絵 (ジャケ・判子) と公演の帯とタグを付け、並びと種類を選べる", () => {
    const cover = {
      brand: "ミリオン",
      themeKey: "brand:ml",
      tiles: [
        { kind: "song" as const, title: "曲", artworkUrl: "https://is1-ssl.mzstatic.com/a.jpg", themeKey: "brand:ml" },
        { kind: "idol" as const, title: "春日未来", artworkUrl: null, themeKey: "idol:x" },
        { kind: "song" as const, title: "曲2", artworkUrl: "javascript:x", themeKey: null },
      ],
    };
    const page = listPage({ notes: [item({ cover })], next: "2026-11-30 16:00:00|abc123" }, { sort: "latest", kind: null, before: null }, NOW);
    expect(page.main).toContain("DAY2 &lt;b&gt;泣いた&lt;/b&gt;");
    expect(page.main).toContain('data-count="3" data-theme="brand:ml"');
    expect(page.main).toContain('<img src="https://is1-ssl.mzstatic.com/a.jpg"');
    expect(page.main).not.toContain("javascript:");
    expect(page.main).toContain('<span class="stamp">春</span>');
    expect(page.main).toContain("定期公演 DAY2");
    expect(page.main).toContain('<span class="num">11/29</span>');
    expect(page.main).toContain('<span class="note-item__meta">参戦レポ · ミリオン</span>');
    expect(page.main).toContain('href="/notes/abc123/"');
    expect(page.main).toContain("20時間前");
    expect(page.main).toContain('href="/notes/?before=2026-11-30+16%3A00%3A00%7Cabc123"');
    expect(page.main).not.toContain("style=");
    expect(page.head.robots).toBe("index,follow");
    expect(listPage({ notes: [], next: null }, { sort: "popular", kind: null, before: null }).head.robots).toBe("noindex,follow");
  });

  it("空なら書き方を案内する", () => {
    expect(listPage({ notes: [], next: null }, { sort: "latest", kind: null, before: null }).main).toContain("まだノートはありません");
  });
});

describe("記事", () => {
  it("札の HTML はそのまま、枠の文字は無害化。色は data-theme (形を絞る)", () => {
    const page = notePage({ note: item({ show: { ...item().show!, themeKey: 'brand:ml" onload="x' } }), html: "<p><strong>本文</strong></p>" }, "https://site", NOW);
    expect(page.main).toContain("<p><strong>本文</strong></p>");
    expect(page.main).not.toContain("onload");
    expect(page.theme).toBeUndefined();
    expect(notePage({ note: item(), html: "" }, "https://site", NOW).theme).toBe("brand:ml");
    expect(page.main).toContain("4分で読めます");
    expect(page.main).toContain('href="/notes/writers/p1x/"');
    expect(page.main).toContain('href="/shows/show_1/"');
    expect(page.head).toMatchObject({ title: "DAY2 <b>泣いた</b> | ノート | アイドルライブDB", canonical: "/notes/abc123/", robots: "index,follow" });
    expect(page.head.jsonLd).toMatchObject({ "@type": "BlogPosting", url: "https://site/notes/abc123/" });
  });

  it("同じライブの複数公演のレポは公演ごとに 1 枚ずつ重ね、絵の帯は「ライブ名 DAY1・DAY2」", () => {
    const d1 = { ...item().show!, title: "DAY1", day: "DAY1", date: "2026-11-28", path: "/shows/show_0/" };
    const d2 = { ...item().show!, day: "DAY2" };
    const page = notePage({ note: item({ show: d1, shows: [d1, d2] }), html: "" }, "https://site", NOW);
    expect(page.main).toContain('<div class="note-showrefs">');
    expect(page.main).toContain('href="/shows/show_0/"');
    expect(page.main).toContain('href="/shows/show_1/"');
    expect(page.main).toContain("2 公演のレポ");
    expect(page.main.match(/note-showref__label/g)).toHaveLength(1);
    const list = listPage({ notes: [item({ show: d1, shows: [d1, d2] })], next: null }, { sort: "latest", kind: null, before: null }).main;
    expect(list).toContain('<span class="note-cover__show">定期公演 DAY1・DAY2</span>');
    // DAY を持たない札 (古い札) は公演の数で。
    const old = listPage({ notes: [item({ shows: [{ ...d1, day: undefined }, d2] })], next: null }, { sort: "latest", kind: null, before: null }).main;
    expect(old).toContain('<span class="note-cover__show">定期公演 2 公演</span>');
  });

  it("公演の無いノートは種類だけを出す。書き手の id が変なら札にしない", () => {
    const page = notePage({ note: item({ kind: "oshi", show: null, author: { name: "", publicId: "../x" } }), html: "" }, "https://site", NOW);
    expect(page.main).toContain('<p class="note-head__kind">推し語り</p>');
    expect(page.main).toContain("<span>#推し語り</span>");
    expect(page.main).not.toContain("note-showref");
    expect(page.main).not.toContain("/notes/writers/");
  });
});

describe("書き手", () => {
  it("ノートが無ければ検索に載せない", () => {
    const w = { writer: { publicId: "p1x", name: "しおりP", followerCount: 3, noteCount: 0 }, notes: [] };
    expect(writerPage(w).head.robots).toBe("noindex,follow");
    expect(writerPage({ ...w, writer: { ...w.writer, noteCount: 1 }, notes: [item()] }, NOW).head.canonical).toBe("/notes/writers/p1x/");
  });
});

it("CSP は静的ページと同じものに、本文の外の画像だけを足す", () => {
  const out = csp("default-src 'none'; img-src 'self' https://*.mzstatic.com; style-src 'self'");
  expect(out).toBe(
    "default-src 'none'; img-src 'self' https://*.mzstatic.com https://pbs.twimg.com https://i.imgur.com https://imgur.com; style-src 'self'; frame-src https://embed.music.apple.com",
  );
  expect(csp(null)).toContain("img-src 'self' https://*.mzstatic.com https://lh3.googleusercontent.com https://pbs.twimg.com");
});

it("小見出しが 2 つ以上なら目次を作り、見出しに飛び先を振る", () => {
  const one = withToc("<h2>A</h2><p>x</p>");
  expect(one.toc).toBe("");
  const two = withToc("<h2>A</h2><p>x</p><h2>B &amp; C</h2>");
  expect(two.html).toBe('<h2 class="article-page__h" id="h1">A</h2><p>x</p><h2 class="article-page__h" id="h2">B &amp; C</h2>');
  expect(two.toc).toContain('<a href="#h2">B &amp; C</a>');
});

it("大見出しのある本文は大見出しだけで目次を作り、小見出し (h3) は入れない", () => {
  const r = withToc('<h2 class="h-large">LOVE</h2><h3>MC</h3><p>x</p><h2 class="h-large">CHILL</h2>');
  expect(r.html).toBe('<h2 class="article-page__h h-large" id="h1">LOVE</h2><h3>MC</h3><p>x</p><h2 class="article-page__h h-large" id="h2">CHILL</h2>');
  expect(r.toc).toContain('<a href="#h2">CHILL</a>');
  expect(r.toc).not.toContain("MC");
});

it("本文のタグ・言葉へのリンクは、ビルドの行き先表にあるものだけ道を付ける", async () => {
  const { resolveRefs } = await import("../worker/render");
  const html = '<p><a data-ref="song_tag:uo">UO</a>と<a data-ref="term:ペンラ芸">ペンラ芸</a>と<a data-ref="term:無い言葉">無い</a>と<a data-ref="song_tag:x">外</a></p>';
  const out = resolveRefs(html, { "song_tag:uo": "/tags/uo/", "term:ペンラ芸": "/words/%E3%83%9A/", "song_tag:x": "//evil.example/" });
  expect(out).toBe('<p><a href="/tags/uo/">UO</a>と<a href="/words/%E3%83%9A/">ペンラ芸</a>と無いと外</p>');
});

it("書き手は @ID の道で開ける (@ID が無ければ公開 id の道)", async () => {
  const { match } = await import("../worker/index");
  const { writerPath } = await import("../worker/render");
  expect(match("/notes/@shiori_p/")).toEqual({ kind: "handle", handle: "shiori_p" });
  expect(match("/notes/@shiori_p")).toBe("slash");
  expect(match("/notes/@ab/")).toBeNull();
  expect(match("/notes/@Shiori/")).toBeNull();
  expect(writerPath("pa", "shiori_p")).toBe("/notes/@shiori_p/");
  expect(writerPath("pa", null)).toBe("/notes/writers/pa/");
  expect(writerPath("pa", "../x")).toBe("/notes/writers/pa/");
});

it("ノートの画像は /notes/img/<id>.<ext> だけを API に回す", async () => {
  const { noteImage } = await import("../worker/index");
  expect(noteImage("/notes/img/abc123def456.jpg")).toBe("abc123def456.jpg");
  expect(noteImage("/notes/img/abc123def456.svg")).toBeNull();
  expect(noteImage("/notes/img/../x.jpg")).toBeNull();
  expect(noteImage("/notes/img/ABC123def456.png")).toBeNull();
});

describe("Web のログイン", () => {
  it("戻す先はノートの中だけ、中継する API の口は決めたものだけ", async () => {
    const { safeNext, apiAllowed, jwtPayload } = await import("../worker/auth");
    expect(safeNext("/notes/write/")).toBe("/notes/write/");
    expect(safeNext("https://evil.example/")).toBe("/notes/");
    expect(safeNext("//evil.example/")).toBe("/notes/");
    expect(safeNext("/notes/auth/logout")).toBe("/notes/");
    expect(apiAllowed("POST", "/notes")).toBe(true);
    expect(apiAllowed("PUT", "/me/note-drafts/abc")).toBe(true);
    // 自分の記録の同期 (アプリと同じ口)。読むのも POST 1 本。
    expect(apiAllowed("POST", "/me/marks/sync")).toBe(true);
    expect(apiAllowed("GET", "/me/marks/sync")).toBe(false);
    expect(apiAllowed("GET", "/notes/setlist-songs/show_1")).toBe(true);
    expect(apiAllowed("POST", "/notes/setlist-songs/show_1")).toBe(false);
    expect(apiAllowed("GET", "/notes/song-cards")).toBe(true);
    expect(apiAllowed("POST", "/notes/song-cards")).toBe(false);
    expect(apiAllowed("DELETE", "/users/me")).toBe(false);
    expect(apiAllowed("PUT", "/admin/notes/abc")).toBe(false);
    expect(apiAllowed("POST", "/notes/images")).toBe(true);
    const tok = `x.${btoa(JSON.stringify({ nonce: "n1" })).replace(/=+$/, "")}.y`;
    expect(jwtPayload(tok)?.nonce).toBe("n1");
  });

  it("ログインと @ID の画面は道を持ち、ノートの id と取り違えない", () => {
    expect(match("/notes/login/")).toEqual({ kind: "login" });
    expect(match("/notes/welcome/")).toEqual({ kind: "welcome" });
  });
});

describe("書く画面", () => {
  it("道を見分け、ノートの id と取り違えない", async () => {
    const { match } = await import("../worker/index");
    expect(match("/notes/write/")).toEqual({ kind: "write" });
    expect(match("/notes/write")).toBe("slash");
    expect(match("/notes/write/editor/")).toEqual({ kind: "editor" });
    expect(match("/notes/write/x/")).toBeNull();
  });
});

describe("ログインの目印 (ヘッダの自分)", () => {
  it("セッションがあって目印が無いときだけ、JS から読める目印を付ける", async () => {
    const { withSignedInMark } = await import("../worker/index");
    const req = (cookie: string) => new Request("https://site/notes/", { headers: { Cookie: cookie } });
    const marked = withSignedInMark(req("__Host-s=abc"), new Response("ok"));
    const set = marked.headers.get("Set-Cookie") ?? "";
    expect(set).toContain("__Host-in=1");
    expect(set).not.toContain("HttpOnly");
    expect(withSignedInMark(req("__Host-s=abc; __Host-in=1"), new Response("ok")).headers.get("Set-Cookie")).toBeNull();
    expect(withSignedInMark(req(""), new Response("ok")).headers.get("Set-Cookie")).toBeNull();
  });
});

describe("プロフィール画像", () => {
  it("/notes/avatars/ の決めた形だけを API に回し、書き手の丸は自分のオリジンの道で出す", async () => {
    const { avatarFile } = await import("../worker/index");
    const { avatarPath } = await import("../worker/render");
    expect(avatarFile("/notes/avatars/abcdefgh12345678.jpg")).toBe("abcdefgh12345678.jpg");
    expect(avatarFile("/notes/avatars/../x.jpg")).toBeNull();
    expect(avatarFile("/notes/avatars/abc.gif")).toBeNull();
    expect(avatarPath("https://idollivedb.fugaapp.site/notes/avatars/abcdefgh12345678.webp")).toBe("/notes/avatars/abcdefgh12345678.webp");
    expect(avatarPath("https://lh3.googleusercontent.com/a/xyz=s96-c")).toBe("https://lh3.googleusercontent.com/a/xyz=s96-c");
    expect(avatarPath("https://evil.example/a.jpg")).toBeNull();
    expect(avatarPath("https://lh3.googleusercontent.com/a\"onerror=x")).toBeNull();
    expect(avatarPath(null)).toBeNull();
  });
});

describe("自分のブログ (下書きと公開したもの)", () => {
  it("道は /notes/me/ (ブログの id とは取り違えない)", () => {
    expect(match("/notes/me/")).toEqual({ kind: "me" });
    expect(match("/notes/me")).toBe("slash");
  });

  it("下書きは書く画面で開き、消すボタンを持つ。公開したものはページと書き直し", () => {
    const now = new Date("2026-12-13T00:00:00Z");
    const page = minePage(
      [{ id: "d1", noteId: null, kind: "oshi", title: "", head: "## 見出し\n**太字**と::song[s1]の話", updatedAt: "2026-12-12 23:50:00" }],
      [
        { ...item({ id: "n1" }), status: "published" },
        { ...item({ id: "n2", title: "伏せ" }), status: "hidden" },
      ],
      now
    );
    expect(page.head.robots).toBe("noindex,follow");
    expect(page.main).toContain('href="/notes/write/?draft=d1"');
    expect(page.main).toContain("（題なし）");
    expect(page.main).toContain('data-draft-delete="d1"');
    expect(page.main).toContain("10分前に保存");
    expect(page.main).toContain('href="/notes/n1/"');
    expect(page.main).toContain('href="/notes/write/?note=n1"');
    // 伏せられたものはページが無いので書き直しへ。
    expect(page.main).toContain('href="/notes/write/?note=n2"');
    expect(page.main).not.toContain('href="/notes/n2/"');
    expect(page.main).toContain("通報が集まったため伏せられています");
  });

  it("どちらも無ければ空の案内", () => {
    expect(minePage([], []).main).toContain("まだブログも下書きもありません");
  });

  it("下書きの頭の Markdown を読める 1 行に", () => {
    expect(draftPreview("## 見出し\n**太字**と::song[s1]{from=1}の[リンク](/x/)")).toBe("見出し 太字と のリンク");
  });
});
