// ノート (ユーザーのブログ)。公開・本人だけの書き直し・一覧・差し込みからの逆引き・いいね・
// フォロー・下書き・通報で自動で伏せる・運営が戻す。
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { AUTO_HIDE_REPORTS, MAX_PUBLISH_PER_DAY } from "../src/routes/notes";
import { bearer, callJson, makeEnv } from "./support/worker";
import { createExecutionContext, env, waitOnExecutionContext } from "cloudflare:test";
import { webRead } from "../src/index";
import { exec, insertUser, row } from "./support/d1";

const A = "001094.note_a";
const B = "001094.note_b";
const C = "001094.note_c";
const D = "001094.note_d";
const ADMIN = "001094.note_admin";
const BANNED = "001094.note_banned";

let bust = 0;
const fresh = (path: string) => `${path}${path.includes("?") ? "&" : "?"}t=${++bust}`;

beforeEach(async () => {
  vi.spyOn(console, "log").mockImplementation(() => undefined);
  await insertUser(A, { displayName: "しおりP" });
  await insertUser(B, { displayName: "みなとP" });
  await insertUser(C, { displayName: "C" });
  await insertUser(D, { displayName: "D" });
  await insertUser(ADMIN, { isAdmin: true });
  await insertUser(BANNED, { isBanned: true });
});
afterEach(() => vi.restoreAllMocks());

const REPORT = {
  kind: "report",
  title: "DAY2、アンコール前の3曲で泣いた話",
  showId: "show_ml_2026_d2",
  markdown: "2日目は**2階スタンド**から。\n\n::setlist[show_ml_2026_d2]{from=19 to=21}\n\n> また会おうね\n\n[曲](song:s20)が特に。\n\n::web[https://pbs.twimg.com/media/x.jpg]",
};

async function publish(uid: string, body: Record<string, unknown> = REPORT) {
  return callJson("POST", "/notes", { headers: await bearer(uid), body });
}

describe("ノート", () => {
  it("公開すると一覧と 1 本に出て、書き手は公開 id で指される (uid は出ない)", async () => {
    const res = await publish(A);
    expect(res.status).toBe(201);
    const note = res.body.note;
    expect(note).toMatchObject({ kind: "report", title: REPORT.title, preview: "2日目は2階スタンドから。", likeCount: 0 });
    expect(note.author.name).toBe("しおりP");
    expect(note.author.publicId).toMatch(/^[a-z0-9]{10}$/);
    expect(note.markdown).toContain("::setlist[show_ml_2026_d2]{from=19 to=21}");

    const got = await callJson("GET", fresh(`/notes/${note.id}`));
    expect(got.body.note.id).toBe(note.id);
    expect(JSON.stringify(got.body)).not.toContain(A);

    const list = await callJson("GET", fresh("/notes?sort=latest"));
    expect(list.body.notes.map((n: { id: string }) => n.id)).toEqual([note.id]);
    expect(list.body.notes[0].markdown).toBeUndefined();
  });

  it("差し込んだ公演・曲から逆引きできる (外のページは結ばない)", async () => {
    const { body } = await publish(A);
    const byShow = await callJson("GET", fresh("/notes/refs/show/show_ml_2026_d2"));
    expect(byShow.body.notes.map((n: { id: string }) => n.id)).toEqual([body.note.id]);
    // アプリ内リンクは差し込みではないので結ばない (差し込みだけ)。
    const bySong = await callJson("GET", fresh("/notes/refs/song/s20"));
    expect(bySong.body.notes).toEqual([]);
    const refs = await row<{ n: number }>("SELECT COUNT(*) AS n FROM page_refs WHERE from_kind = 'note' AND from_id = ?", body.note.id);
    expect(refs?.n).toBe(1);
  });

  it("本文の形が悪いと 400。HTML は文字のまま、画像の記法と http は断る", async () => {
    expect((await publish(A, { ...REPORT, markdown: "![x](song:a)" })).status).toBe(400);
    expect((await publish(A, { ...REPORT, markdown: "::web[http://example.com]" })).status).toBe(400);
    expect((await publish(A, { ...REPORT, kind: "blog" })).status).toBe(400);
    expect((await publish(A, { ...REPORT, title: "  " })).status).toBe(400);
    const ok = await publish(A, { ...REPORT, markdown: "<script>alert(1)</script>" });
    expect(ok.status).toBe(201);
    expect(ok.body.note.markdown).toBe("<script>alert(1)</script>\n");
  });

  it("書き直しと取り下げは本人だけ", async () => {
    const { body } = await publish(A);
    const id = body.note.id;
    const other = await callJson("PUT", `/notes/${id}`, { headers: await bearer(B), body: { ...REPORT, title: "乗っ取り" } });
    expect(other.status).toBe(403);
    const mine = await callJson("PUT", `/notes/${id}`, { headers: await bearer(A), body: { ...REPORT, title: "直した題", markdown: "短く" } });
    expect(mine.status).toBe(200);
    expect(mine.body.note).toMatchObject({ title: "直した題", preview: "短く" });
    // 書き直しで差し込みが消えたが、見出しの公演は残るので公演からは引ける。
    expect((await callJson("GET", fresh("/notes/refs/show/show_ml_2026_d2"))).body.notes).toHaveLength(1);

    expect((await callJson("DELETE", `/notes/${id}`, { headers: await bearer(B) })).status).toBe(403);
    expect((await callJson("DELETE", `/notes/${id}`, { headers: await bearer(A) })).status).toBe(200);
    expect((await callJson("GET", fresh(`/notes/${id}`))).status).toBe(404);
    expect((await callJson("GET", fresh("/notes/refs/show/show_ml_2026_d2"))).body.notes).toEqual([]);
  });

  it("1 日に公開できる本数には上限がある。BAN された人は書けない", async () => {
    for (let i = 0; i < MAX_PUBLISH_PER_DAY; i++) expect((await publish(A)).status).toBe(201);
    expect((await publish(A)).status).toBe(429);
    expect((await publish(BANNED)).status).toBe(403);
    expect((await callJson("POST", "/notes", { body: REPORT })).status).toBe(401);
  });

  it("いいね・あとで読む・フォロー", async () => {
    const { body } = await publish(A);
    const id = body.note.id;
    const like = await callJson("PUT", `/notes/${id}/like`, { headers: await bearer(B) });
    expect(like.body).toEqual({ liked: true, likeCount: 1 });
    expect((await callJson("PUT", `/notes/${id}/like`, { headers: await bearer(B) })).body.likeCount).toBe(1);
    await callJson("PUT", `/notes/${id}/bookmark`, { headers: await bearer(B) });
    await callJson("PUT", `/writers/${body.note.author.publicId}/follow`, { headers: await bearer(B) });

    const me = await callJson("GET", `/notes/${id}/me`, { headers: await bearer(B) });
    expect(me.body).toEqual({ liked: true, bookmarked: true, following: true, reported: false, mine: false });
    expect((await callJson("GET", "/me/note-bookmarks", { headers: await bearer(B) })).body.notes).toHaveLength(1);
    expect((await callJson("GET", "/me/following-notes", { headers: await bearer(B) })).body.notes).toHaveLength(1);

    const writer = await callJson("GET", fresh(`/writers/${body.note.author.publicId}`));
    expect(writer.body.writer).toMatchObject({ name: "しおりP", followerCount: 1, noteCount: 1 });

    expect((await callJson("PUT", `/writers/${body.note.author.publicId}/follow`, { headers: await bearer(A) })).status).toBe(400);
    const unlike = await callJson("DELETE", `/notes/${id}/like`, { headers: await bearer(B) });
    expect(unlike.body).toEqual({ liked: false, likeCount: 0 });
  });

  it("通報が集まると自動で伏せ、運営が戻せる", async () => {
    const { body } = await publish(A);
    const id = body.note.id;
    expect((await callJson("POST", `/notes/${id}/report`, { headers: await bearer(A), body: { reason: "spam" } })).status).toBe(400);
    expect((await callJson("POST", `/notes/${id}/report`, { headers: await bearer(B), body: { reason: "nope" } })).status).toBe(400);
    const reporters = [B, C, D].slice(0, AUTO_HIDE_REPORTS);
    for (const uid of reporters) {
      expect((await callJson("POST", `/notes/${id}/report`, { headers: await bearer(uid), body: { reason: "rights" } })).status).toBe(200);
    }
    // 同じ人の 2 回目は数えない。
    await callJson("POST", `/notes/${id}/report`, { headers: await bearer(B), body: { reason: "rights" } });
    expect(await row("SELECT status, report_count FROM notes WHERE id = ?", id)).toEqual({ status: "hidden", report_count: AUTO_HIDE_REPORTS });
    expect((await callJson("GET", fresh(`/notes/${id}`))).status).toBe(410);
    expect((await callJson("GET", fresh("/notes/refs/show/show_ml_2026_d2"))).body.notes).toEqual([]);

    expect((await callJson("PUT", `/admin/notes/${id}`, { headers: await bearer(B), body: { status: "published" } })).status).toBe(403);
    expect((await callJson("PUT", `/admin/notes/${id}`, { headers: await bearer(ADMIN), body: { status: "published" } })).status).toBe(200);
    expect((await callJson("GET", fresh(`/notes/${id}`))).status).toBe(200);
    expect((await callJson("GET", fresh("/notes/refs/show/show_ml_2026_d2"))).body.notes).toHaveLength(1);
  });

  it("下書きは本人だけが読めて、公開すると消える", async () => {
    const created = await callJson("POST", "/me/note-drafts", {
      headers: await bearer(A),
      body: { kind: "report", title: "書きかけ", markdown: "::setlist[", showId: "show_ml_2026_d2" },
    });
    expect(created.status).toBe(201);
    const draftId = created.body.id;
    expect((await callJson("PUT", `/me/note-drafts/${draftId}`, { headers: await bearer(A), body: { kind: "report", title: "書きかけ2", markdown: "続き" } })).status).toBe(200);
    expect((await callJson("PUT", `/me/note-drafts/${draftId}`, { headers: await bearer(B), body: { kind: "report", markdown: "x" } })).status).toBe(404);
    expect((await callJson("GET", `/me/note-drafts/${draftId}`, { headers: await bearer(B) })).status).toBe(404);
    const mine = await callJson("GET", "/me/note-drafts", { headers: await bearer(A) });
    expect(mine.body.drafts).toEqual([expect.objectContaining({ id: draftId, title: "書きかけ2", head: "続き" })]);

    await publish(A, { ...REPORT, draftId });
    expect((await callJson("GET", "/me/note-drafts", { headers: await bearer(A) })).body.drafts).toEqual([]);
  });

  it("アプリと Web で同じ下書きを開いていたら、先に書き換えた方を上書きしない (409 conflict)", async () => {
    const created = await callJson("POST", "/me/note-drafts", { headers: await bearer(A), body: { kind: "oshi", title: "推し", markdown: "1" } });
    expect(created.body.updatedAt).toEqual(expect.any(String));
    const id = created.body.id;
    const base = created.body.updatedAt;
    // もう一方の端末が先に保存した (updated_at を進める)。
    await env.DB.prepare("UPDATE note_drafts SET body_md = '他の端末', updated_at = datetime('now', '+1 minute') WHERE id = ?").bind(id).run();
    const stale = await callJson("PUT", `/me/note-drafts/${id}`, { headers: await bearer(A), body: { kind: "oshi", title: "推し", markdown: "古い画面", baseUpdatedAt: base } });
    expect(stale.status).toBe(409);
    expect(stale.body.conflict).toBe(true);
    expect((await callJson("GET", `/me/note-drafts/${id}`, { headers: await bearer(A) })).body.draft.markdown).toBe("他の端末");
    // 読み直した updatedAt なら通り、次の base が返る。
    const now = (await callJson("GET", `/me/note-drafts/${id}`, { headers: await bearer(A) })).body.draft.updatedAt;
    const ok = await callJson("PUT", `/me/note-drafts/${id}`, { headers: await bearer(A), body: { kind: "oshi", title: "推し", markdown: "新しい", baseUpdatedAt: now } });
    expect(ok.status).toBe(200);
    expect(ok.body.updatedAt).toEqual(expect.any(String));
    // 他人の下書きは base があっても 404 (有るとは言わない)。
    expect((await callJson("PUT", `/me/note-drafts/${id}`, { headers: await bearer(B), body: { kind: "oshi", markdown: "x", baseUpdatedAt: ok.body.updatedAt } })).status).toBe(404);
  });

  it("参戦レポは同じライブの複数公演を付けられ、どの公演からも逆引きできる", async () => {
    const res = await publish(A, { ...REPORT, showId: undefined, showIds: ["show_ml_2026_d1", "show_ml_2026_d2", "show_ml_2026_d1"] });
    expect(res.status).toBe(201);
    const note = res.body.note;
    // 重なりは落とし、古いアプリ向けの showId は先頭。
    expect(note).toMatchObject({ showId: "show_ml_2026_d1", showIds: ["show_ml_2026_d1", "show_ml_2026_d2"] });
    expect((await callJson("GET", fresh("/notes/refs/show/show_ml_2026_d1"))).body.notes).toHaveLength(1);
    expect((await callJson("GET", fresh("/notes/refs/show/show_ml_2026_d2"))).body.notes).toHaveLength(1);

    // 公演を 1 つしか知らない古いアプリが先頭の公演のまま書き直しても、残りは消えない。
    const old = await callJson("PUT", `/notes/${note.id}`, { headers: await bearer(A), body: { ...REPORT, showId: "show_ml_2026_d1" } });
    expect(old.body.note.showIds).toEqual(["show_ml_2026_d1", "show_ml_2026_d2"]);
    // 古いアプリで別の公演に替えた・外したときはそのとおりに。
    const moved = await callJson("PUT", `/notes/${note.id}`, { headers: await bearer(A), body: { ...REPORT, showId: "show_ml_2026_d2" } });
    expect(moved.body.note.showIds).toEqual(["show_ml_2026_d2"]);
    const cleared = await callJson("PUT", `/notes/${note.id}`, { headers: await bearer(A), body: { ...REPORT, kind: "free", showId: null } });
    expect(cleared.body.note).toMatchObject({ showId: null, showIds: [] });
    expect((await callJson("GET", fresh("/notes/refs/show/show_ml_2026_d1"))).body.notes).toHaveLength(0);

    const tooMany = await publish(A, { ...REPORT, showIds: Array.from({ length: 9 }, (_, i) => `show_${i}`) });
    expect(tooMany.status).toBe(400);
    expect((await publish(A, { ...REPORT, showIds: "show_ml_2026_d1" })).status).toBe(400);
  });

  it("下書きにも複数公演が残る (古いアプリの 1 公演も読める)", async () => {
    const created = await callJson("POST", "/me/note-drafts", {
      headers: await bearer(A),
      body: { kind: "report", title: "両日", markdown: "", showIds: ["show_ml_2026_d1", "show_ml_2026_d2"] },
    });
    const got = await callJson("GET", `/me/note-drafts/${created.body.id}`, { headers: await bearer(A) });
    expect(got.body.draft).toMatchObject({ showId: "show_ml_2026_d1", showIds: ["show_ml_2026_d1", "show_ml_2026_d2"] });
    const legacy = await callJson("POST", "/me/note-drafts", { headers: await bearer(A), body: { kind: "report", title: "1日", markdown: "", showId: "show_ml_2026_d2" } });
    const list = await callJson("GET", "/me/note-drafts", { headers: await bearer(A) });
    expect(list.body.drafts.find((d: { id: string }) => d.id === legacy.body.id).showIds).toEqual(["show_ml_2026_d2"]);
  });

  it("注目は直近のものをいいねの多い順、種類で絞れる", async () => {
    const first = (await publish(A)).body.note.id;
    const second = (await publish(B, { kind: "free", title: "考察", markdown: "本文" })).body.note.id;
    await callJson("PUT", `/notes/${second}/like`, { headers: await bearer(C) });
    const popular = await callJson("GET", fresh("/notes?sort=popular"));
    expect(popular.body.notes.map((n: { id: string }) => n.id)).toEqual([second, first]);
    const reports = await callJson("GET", fresh("/notes?sort=latest&kind=report"));
    expect(reports.body.notes.map((n: { id: string }) => n.id)).toEqual([first]);
    await exec("UPDATE notes SET published_at = datetime('now', '-40 days') WHERE id = ?", second);
    expect((await callJson("GET", fresh("/notes?sort=popular"))).body.notes.map((n: { id: string }) => n.id)).toEqual([first]);
  });

  it("記事ページ用の HTML は札で埋め、札の無いリンクは文字だけにする", async () => {
    const master = env.MASTER_DB!;
    await master.prepare("CREATE TABLE IF NOT EXISTS docs (kind TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id))").run();
    const show = {
      kind: "show", id: "show_ml_2026_d2", title: "DAY2", eventName: "定期公演", date: "2026-11-29", venue: "会場",
      color: "#FFC30B", themeKey: "brand:ml", path: "/shows/show_ml_2026_d2/",
      setlist: [18, 19, 20, 21, 22].map((no) => ({
        no, section: null, songId: `s${no}`, title: no === 20 ? "<b>曲20</b>" : `曲${no}`, color: "#F34F6D",
        themeKey: no === 19 ? 'brand:ml" onmouseover="x' : "brand:ml", path: `/songs/s${no}/`,
      })),
    };
    await master.prepare("INSERT OR REPLACE INTO docs (kind, id, body) VALUES ('card', ?, ?)").bind("show:show_ml_2026_d2", JSON.stringify(show)).run();
    const { body } = await publish(A);
    const res = await callJson("GET", fresh(`/notes/${body.note.id}/rendered`));
    expect(res.status).toBe(200);
    const html: string = res.body.html;
    expect(html).toContain("<strong>2階スタンド</strong>");
    expect(html).toContain('<span class="setlist__no num num--small">19</span>');
    expect(html).not.toContain(">18<");
    expect(html).toContain('<div class="note-setlist__head" data-theme="brand:ml">');
    expect(html).not.toContain("onmouseover");
    expect(html).toContain("&lt;b&gt;曲20&lt;/b&gt;");
    expect(html).toContain("<blockquote><p>また会おうね</p></blockquote>");
    // song:s20 の札は無いのでリンクにしない。
    expect(html).toContain("<p>曲が特に。</p>");
    expect(html).toContain('<img src="https://pbs.twimg.com/media/x.jpg"');
    expect(res.body.note.show).toMatchObject({ title: "DAY2", date: "2026-11-29", songCount: 5 });
    expect(res.body.note.shows).toEqual([expect.objectContaining({ id: "show_ml_2026_d2", title: "DAY2" })]);
    expect(res.body.note.markdown).toBeUndefined();

    const list = await callJson("GET", fresh("/notes?sort=latest&with=show"));
    expect(list.body.notes[0].show).toMatchObject({ eventName: "定期公演" });
    expect(list.body.notes[0].shows).toHaveLength(1);
  });

  it("1 曲ずつのセトリは帯の無い曲の行、大見出しと寄せも描く", async () => {
    const master = env.MASTER_DB!;
    await master.prepare("CREATE TABLE IF NOT EXISTS docs (kind TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id))").run();
    const show = {
      kind: "show", id: "show_ml_2026_d2", title: "DAY2", eventName: "定期公演", date: "2026-11-29", venue: "会場",
      color: "#FFC30B", themeKey: "brand:ml", path: "/shows/show_ml_2026_d2/",
      setlist: [12, 13].map((no) => ({
        no, section: null, songId: `s${no}`, title: `曲${no}`, color: null, themeKey: "brand:ml", path: `/songs/s${no}/`,
        sub: no === 12 ? "春日未来" : "", artworkUrl: no === 12 ? "https://is1.mzstatic.com/a.jpg" : null,
        appleMusicId: no === 12 ? "1234567890" : "x1",
      })),
    };
    await master.prepare("INSERT OR REPLACE INTO docs (kind, id, body) VALUES ('card', ?, ?)").bind("show:show_ml_2026_d2", JSON.stringify(show)).run();
    const markdown = "# LOVE\n\n::setlist[show_ml_2026_d2]{from=12 to=12}\n\n::setlist[show_ml_2026_d2]{from=13 to=13}\n\n## MC\n\n::: center\nありがとう\n:::";
    const { body, status } = await publish(B, { kind: "free", title: "1 曲ずつ", markdown });
    expect(status).toBe(201);
    const html: string = (await callJson("GET", fresh(`/notes/${body.note.id}/rendered`))).body.html;
    expect(html).toContain('<h2 class="h-large">LOVE</h2>');
    expect(html).toContain("<h3>MC</h3>");
    expect(html).toContain('<div class="align-center"><p>ありがとう</p></div>');
    expect(html.match(/note-setlist--one/g)).toHaveLength(2);
    // 2 つ目だけが前の行につながる。
    expect(html.match(/note-setlist--joined/g)).toHaveLength(1);
    expect(html).toContain('<span class="setlist__no num num--small">13</span>');
    expect(html).not.toContain("note-setlist__head");
    // 1 曲の行はジャケ・歌った人・試聴 (id が数字の曲だけ)。試聴はその札の下に開く。
    expect(html).toContain('src="https://is1.mzstatic.com/a.jpg"');
    expect(html).toContain('<p class="note-setlist__sub">春日未来</p>');
    expect(html.match(/data-am-embed="https:\/\/embed\.music\.apple\.com\/jp\/song\/1234567890"/g)).toHaveLength(1);
    expect(html.match(/data-am-player/g)).toHaveLength(1);
    expect(html).not.toContain("x1");
    // セトリに無い番号の 1 曲は、黙って消さずに帯つきの札で出す。
    const missing = await publish(B, { kind: "free", title: "番号ずれ", markdown: "::setlist[show_ml_2026_d2]{from=99 to=99}\n\n本文" });
    const html2: string = (await callJson("GET", fresh(`/notes/${missing.body.note.id}/rendered`))).body.html;
    expect(html2).toContain("note-setlist__head");
    expect(html2).toContain("セトリ M99");
    // 書く画面の曲の一覧は公演の札から (曲順は札の番号)。
    const songs = await callJson("GET", fresh("/notes/setlist-songs/show_ml_2026_d2"));
    expect(songs.status).toBe(200);
    expect(songs.body.name).toBe("定期公演 DAY2");
    expect(songs.body.songs[0]).toEqual({
      showId: "show_ml_2026_d2", position: 12, section: "", title: "曲12", sub: "春日未来",
      artworkUrl: "https://is1.mzstatic.com/a.jpg", appleMusicId: "1234567890",
    });
    expect((await callJson("GET", fresh("/notes/setlist-songs/nope"))).status).toBe(404);
  });
});

describe("Web の Worker からの読み取り (WebReader → webRead)", () => {
  async function read(path: string, init: RequestInit = {}) {
    const ctx = createExecutionContext();
    const res = await webRead(new Request(`https://api.internal${path}`, init), makeEnv({ APP_ATTEST_MODE: "enforce" }), ctx);
    await waitOnExecutionContext(ctx);
    return res;
  }

  it("アプリ証明が enforce でも、一覧・記事・書き手は読める", async () => {
    await env.MASTER_DB!.prepare("CREATE TABLE IF NOT EXISTS docs (kind TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id))").run();
    const { body } = await publish(A);
    expect((await callJson("GET", fresh("/notes"), { env: makeEnv({ APP_ATTEST_MODE: "enforce" }) })).status).toBe(401);
    expect((await read(fresh("/notes"))).status).toBe(200);
    expect((await read(fresh(`/notes/${body.note.id}/rendered`))).status).toBe(200);
    const writer = body.note.author.publicId as string;
    expect((await read(fresh(`/writers/${writer}`))).status).toBe(200);
  });

  it("書き込みや本人向けの読み取りは通さない。ログインも持ち込めない", async () => {
    const { body } = await publish(A);
    expect((await read(`/notes/${body.note.id}/like`, { method: "PUT" })).status).toBe(404);
    expect((await read(`/notes/${body.note.id}/me`)).status).toBe(404);
    expect((await read("/me/notes", { headers: await bearer(A) })).status).toBe(404);
    expect((await read(`/notes/${body.note.id}`)).status).toBe(404);
  });
});

describe("ノートの絵と楽曲の札", () => {
  it("差し込んだ曲は試聴つきの札になり、一覧と記事に絵 (ジャケ) が付く", async () => {
    const master = env.MASTER_DB!;
    await master.prepare("CREATE TABLE IF NOT EXISTS docs (kind TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id))").run();
    const song = { kind: "song", id: "s99", title: "Thank You!", brand: "ミリオン", themeKey: "brand:ml", artworkUrl: "https://is1-ssl.mzstatic.com/a.jpg", singer: "765MILLION ALLSTARS", appleMusicId: "1451234567", path: "/songs/s99/" };
    const idol = { kind: "idol", id: "i9", title: "春日未来", brand: "ミリオン", themeKey: "idol:i9", path: "/idols/i9/" };
    await master.batch([
      master.prepare("INSERT OR REPLACE INTO docs (kind, id, body) VALUES ('card', ?, ?)").bind("song:s99", JSON.stringify(song)),
      master.prepare("INSERT OR REPLACE INTO docs (kind, id, body) VALUES ('card', ?, ?)").bind("idol:i9", JSON.stringify({ ...idol, appleMusicId: undefined })),
    ]);
    const { body } = await publish(A, { kind: "songs", title: "好きな曲", markdown: "まずはこれ。\n\n::song[s99]\n\n::idol[i9]" });
    const res = await callJson("GET", fresh(`/notes/${body.note.id}/rendered`));
    expect(res.body.html).toContain('data-am-embed="https://embed.music.apple.com/jp/song/1451234567"');
    expect(res.body.html).toContain("765MILLION ALLSTARS");
    expect(res.body.note.cover).toMatchObject({
      brand: "ミリオン",
      themeKey: "brand:ml",
      tiles: [{ kind: "song", artworkUrl: "https://is1-ssl.mzstatic.com/a.jpg" }, { kind: "idol", title: "春日未来" }],
    });
    const list = await callJson("GET", fresh("/notes?with=show"));
    expect(list.body.notes[0].cover.tiles).toHaveLength(2);
  });

  it("書く画面の曲の差し込みは曲の札からカードの中身を返す (見つからない曲は飛ばす)", async () => {
    const master = env.MASTER_DB!;
    await master.prepare("CREATE TABLE IF NOT EXISTS docs (kind TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id))").run();
    const song = { kind: "song", id: "s98", title: "THE IDOLM@STER", artworkUrl: "https://is1-ssl.mzstatic.com/b.jpg", singer: "765PRO ALLSTARS", appleMusicId: "1451234568", path: "/songs/s98/" };
    await master.prepare("INSERT OR REPLACE INTO docs (kind, id, body) VALUES ('card', ?, ?)").bind("song:s98", JSON.stringify(song)).run();
    const res = await callJson("GET", fresh("/notes/song-cards?ids=s98,nope,s98"));
    expect(res.status).toBe(200);
    expect(res.body.songs).toEqual([
      { songId: "s98", title: "THE IDOLM@STER", sub: "765PRO ALLSTARS", artworkUrl: "https://is1-ssl.mzstatic.com/b.jpg", appleMusicId: "1451234568", detail: "" },
    ]);
    expect((await callJson("GET", fresh("/notes/song-cards"))).body.songs).toEqual([]);
  });

  it("曲の差し込みは大きさで描き分ける (小は一覧の行・大は作詞作曲まで)", async () => {
    const master = env.MASTER_DB!;
    await master.prepare("CREATE TABLE IF NOT EXISTS docs (kind TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id))").run();
    const song = { kind: "song", id: "s97", title: "自分REST@RT", brand: "765", themeKey: "brand:765", singer: "765PRO ALLSTARS", detail: "作詞 A ／ 作曲 B", appleMusicId: "1451234569", path: "/songs/s97/" };
    await master.prepare("INSERT OR REPLACE INTO docs (kind, id, body) VALUES ('card', ?, ?)").bind("song:s97", JSON.stringify(song)).run();
    const render = async (md: string) => {
      const { body } = await publish(A, { kind: "songs", title: "大きさ", markdown: md });
      return (await callJson("GET", fresh(`/notes/${body.note.id}/rendered`))).body.html as string;
    };
    const small = await render("小さく\n\n::song[s97]{size=small}");
    expect(small).toContain("list-row--song");
    expect(small).toContain("765PRO ALLSTARS");
    expect(small).not.toContain("data-am-embed");
    const normal = await render("ふつう\n\n::song[s97]");
    expect(normal).toContain("note-song card");
    expect(normal).not.toContain("作詞 A");
    const large = await render("大きく\n\n::song[s97]{size=large}");
    expect(large).toContain("note-song--large");
    expect(large).toContain("作詞 A ／ 作曲 B");
    expect(large).toContain("data-am-embed");
  });
});

describe("歌詞の引用 (歌詞ウィジェット)", () => {
  it("本文に歌詞の文字は焼かず、曲の id と行の範囲だけを置く", async () => {
    const master = env.MASTER_DB!;
    await master.prepare("CREATE TABLE IF NOT EXISTS docs (kind TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id))").run();
    const song = { kind: "song", id: "s_lyr", title: "曲<i>", singer: "春日未来", themeKey: "brand:ml", path: "/songs/s_lyr/" };
    await master.prepare("INSERT OR REPLACE INTO docs (kind, id, body) VALUES ('card', ?, ?)").bind("song:s_lyr", JSON.stringify(song)).run();
    const { status, body } = await publish(A, { kind: "songs", title: "好きな一節", markdown: "ここ。\n\n::lyrics[s_lyr]{from=3 to=4}" });
    expect(status).toBe(201);
    const html: string = (await callJson("GET", fresh(`/notes/${body.note.id}/rendered`))).body.html;
    expect(html).toContain('data-note-lyrics="s_lyr" data-from="3" data-to="4"');
    expect(html).toContain("曲&lt;i&gt;");
    expect((await callJson("GET", fresh("/notes/refs/song/s_lyr"))).body.notes.length).toBe(1);
    expect((await publish(A, { kind: "songs", title: "長い", markdown: "::lyrics[s_lyr]{from=1 to=9}" })).status).toBe(400);
  });
});
