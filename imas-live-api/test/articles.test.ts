// 記事 (用語辞典)。書き換え・同時編集の 409・戻す・伏せる・AI の最初の記事・本文の確かめ。
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { checkArticleMarkdown } from "../src/article_markdown";
import { bearer, callJson } from "./support/worker";
import { exec, insertUser, row } from "./support/d1";

const A = "001094.article_a";
const B = "001094.article_b";
const ADMIN = "001094.article_admin";
const BANNED = "001094.article_banned";
const TAG = "uo";

let bust = 0;
/** 公開キャッシュを避けて読み直す (同じ URL の 2 回目はキャッシュから返るため)。 */
const fresh = (path: string) => `${path}${path.includes("?") ? "&" : "?"}t=${++bust}`;

const para = (...texts: string[]) => texts.join("\n\n");

beforeEach(async () => {
  vi.spyOn(console, "log").mockImplementation(() => undefined);
  await insertUser(A, { displayName: "Aさん" });
  await insertUser(B, { displayName: "Bさん" });
  await insertUser(ADMIN, { isAdmin: true });
  await insertUser(BANNED, { isBanned: true });
  await exec(
    "INSERT INTO tags (id, name, created_by, created_at, updated_at, is_official, status) VALUES (?, 'UO曲', 'x', 0, 0, 0, 'active')",
    TAG
  );
});
afterEach(() => vi.restoreAllMocks());

async function put(uid: string, markdown: string, baseRevisionId: number | null, summary?: string) {
  return callJson("PUT", `/articles/song_tag/${TAG}`, { headers: await bearer(uid), body: { markdown, baseRevisionId, summary } });
}

describe("記事", () => {
  it("書くと今の版になり、次の人は前の版を土台に書き換えられる", async () => {
    expect((await callJson("GET", fresh(`/articles/song_tag/${TAG}`))).body).toEqual({ article: null });

    const first = await put(A, para("UO は折ると光る。"), null, "書き始め");
    expect(first.status).toBe(201);
    expect(first.body.article).toMatchObject({ preview: "UO は折ると光る。", isInitialAi: false, revisionCount: 1, editorCount: 1 });

    const second = await put(B, para("UO は折るとオレンジに光る。", "二段落目"), first.body.article.revisionId);
    expect(second.status).toBe(201);
    expect(second.body.article).toMatchObject({ revisionCount: 2, editorCount: 2 });

    const got = await callJson("GET", fresh(`/articles/song_tag/${TAG}`));
    expect(got.body.article.markdown).toBe("UO は折るとオレンジに光る。\n\n二段落目\n");

    const history = await callJson("GET", fresh(`/articles/song_tag/${TAG}/history`));
    expect(history.body.revisions.map((r: { editorName: string }) => r.editorName)).toEqual(["Bさん", "Aさん"]);
    expect(history.body.revisions[1]).toMatchObject({ summary: "書き始め", charDelta: 10 });
    expect(JSON.stringify(history.body)).not.toContain(A);

    const list = await callJson("GET", fresh("/articles?type=song_tag"));
    expect(list.body.articles).toEqual([expect.objectContaining({ targetId: TAG, preview: "UO は折るとオレンジに光る。" })]);
  });

  it("古い版を土台にした保存は 409 で今の版を返す。同じ本文は版を積まない", async () => {
    const first = await put(A, para("一"), null);
    const base = first.body.article.revisionId;
    expect((await put(B, para("二"), base)).status).toBe(201);
    const stale = await put(A, para("三"), base);
    expect(stale.status).toBe(409);
    expect(stale.body.article.markdown).toBe("二\n");

    const same = await put(A, para("二"), stale.body.article.revisionId);
    expect(same.status).toBe(200);
    expect(same.body.article.revisionCount).toBe(2);
  });

  it("前の版に戻すと、その本文が新しい版として積まれる", async () => {
    const first = await put(A, para("正しい説明"), null);
    const vandal = await put(B, para("荒らし"), first.body.article.revisionId);
    const reverted = await callJson("POST", `/articles/song_tag/${TAG}/revert`, {
      headers: await bearer(A),
      body: { revisionId: first.body.article.revisionId, baseRevisionId: vandal.body.article.revisionId },
    });
    expect(reverted.status).toBe(201);
    expect(reverted.body.article).toMatchObject({ preview: "正しい説明", revisionCount: 3 });
    const history = await callJson("GET", fresh(`/articles/song_tag/${TAG}/history`));
    expect(history.body.revisions[0].revertedFrom).toBe(first.body.article.revisionId);
  });

  it("伏せた版は今の版から外れ、本文は 410。モデレーターだけが伏せられる", async () => {
    const first = await put(A, para("元"), null);
    const bad = await put(B, para("他サイトの写し"), first.body.article.revisionId);
    const badId = bad.body.article.revisionId;
    expect((await callJson("PUT", `/admin/article-revisions/${badId}`, { headers: await bearer(A), body: { hidden: true } })).status).toBe(403);
    const hidden = await callJson("PUT", `/admin/article-revisions/${badId}`, { headers: await bearer(ADMIN), body: { hidden: true } });
    expect(hidden.body.article).toMatchObject({ preview: "元", revisionCount: 1 });
    expect((await callJson("GET", fresh(`/articles/song_tag/${TAG}/revisions/${badId}`))).status).toBe(410);
    const history = await callJson("GET", fresh(`/articles/song_tag/${TAG}/history`));
    expect(history.body.revisions[0]).toMatchObject({ hidden: true, summary: null });
  });

  it("AI の最初の記事は記事の無い対象だけに入り、人が直すと案内が消える", async () => {
    const seeded = await callJson("POST", "/admin/articles/seed", {
      headers: await bearer(ADMIN),
      body: { targetType: "song_tag", items: [{ targetId: TAG, markdown: para("AI の版") }] },
    });
    expect(seeded.body).toEqual({ inserted: [TAG], skipped: [] });
    const again = await callJson("POST", "/admin/articles/seed", {
      headers: await bearer(ADMIN),
      body: { targetType: "song_tag", items: [{ targetId: TAG, markdown: para("上書きしない") }] },
    });
    expect(again.body).toEqual({ inserted: [], skipped: [TAG] });

    const got = await callJson("GET", fresh(`/articles/song_tag/${TAG}`));
    expect(got.body.article).toMatchObject({ isInitialAi: true, preview: "AI の版" });
    const history = await callJson("GET", fresh(`/articles/song_tag/${TAG}/history`));
    expect(history.body.revisions[0]).toMatchObject({ isAi: true, editorName: null });

    const edited = await put(A, para("人が直した"), got.body.article.revisionId);
    expect(edited.body.article.isInitialAi).toBe(false);
  });

  it("書くにはログインが要り、BAN と消えたタグは書けない", async () => {
    expect((await callJson("PUT", `/articles/song_tag/${TAG}`, { body: { markdown: para("x") } })).status).toBe(401);
    expect((await put(BANNED, para("x"), null)).status).toBe(403);
    expect((await callJson("PUT", "/articles/song_tag/missing", { headers: await bearer(A), body: { markdown: para("x") } })).status).toBe(404);
    expect((await callJson("PUT", "/articles/nope/x", { headers: await bearer(A), body: { markdown: para("x") } })).status).toBe(400);
    // タグ以外 (曲など) はマスタが D1 に無いので形だけ確かめて書ける。
    expect((await callJson("PUT", "/articles/song/sc_some", { headers: await bearer(A), body: { markdown: para("曲の記事") } })).status).toBe(201);
    expect((await row<{ n: number }>("SELECT COUNT(*) AS n FROM article_revisions"))!.n).toBe(1);
  });
});

describe("つながり (page_refs)", () => {
  it("本文のリンクが表に入り、リンク元と同じ先へのリンクが返る。伏せると外れる", async () => {
    await exec(
      "INSERT INTO tags (id, name, created_by, created_at, updated_at, is_official, status) VALUES ('call', 'コール曲', 'x', 0, 0, 0, 'active'), ('towel', 'タオル曲', 'x', 0, 0, 0, 'active')"
    );
    const call = (uid: string, md: string, base: number | null, tag: string) =>
      bearer(uid).then((headers) => callJson("PUT", `/articles/song_tag/${tag}`, { headers, body: { markdown: md, baseRevisionId: base } }));
    await call(A, "[コール曲](song_tag:call)と同じく習わし", null, TAG);
    const towel = await call(B, "[コール曲](song_tag:call)と[UO曲](song_tag:uo)の仲間", null, "towel");

    const refs = await callJson("GET", fresh("/articles/song_tag/call/links"));
    expect(refs.body.linkedFrom.map((r: { targetId: string }) => r.targetId).sort()).toEqual(["towel", TAG]);
    const uo = await callJson("GET", fresh(`/articles/song_tag/${TAG}/links`));
    expect(uo.body.linkedFrom).toEqual([expect.objectContaining({ targetId: "towel" })]);
    expect(uo.body.related).toEqual([expect.objectContaining({ targetId: "towel", shared: 1 })]);

    await callJson("PUT", `/admin/article-revisions/${towel.body.article.revisionId}`, { headers: await bearer(ADMIN), body: { hidden: true } });
    expect((await callJson("GET", fresh("/articles/song_tag/call/links"))).body.linkedFrom.map((r: { targetId: string }) => r.targetId)).toEqual([TAG]);
    expect((await row<{ n: number }>("SELECT COUNT(*) AS n FROM page_refs WHERE from_id = 'towel'"))!.n).toBe(0);
  });
});

describe("言葉のページ (term)", () => {
  it("タグでない言葉にも記事が書け、[[言葉]] のリンクはまだ無い記事として並ぶ", async () => {
    const headers = await bearer(A);
    await callJson("PUT", `/articles/song_tag/${TAG}`, { headers, body: { markdown: "[[幕間]]で折ることもある" } });
    const wanted = await callJson("GET", fresh("/articles/wanted?type=term"));
    expect(wanted.body.wanted).toEqual([{ targetId: "幕間", refs: 1 }]);

    const term = await callJson("PUT", `/articles/term/${encodeURIComponent("幕間")}`, { headers, body: { markdown: "ライブの合間の映像や MC" } });
    expect(term.status).toBe(201);
    expect((await callJson("GET", fresh("/articles/wanted?type=term"))).body.wanted).toEqual([]);
    expect((await callJson("GET", fresh(`/articles/term/${encodeURIComponent("幕間")}/links`))).body.linkedFrom).toEqual([
      expect.objectContaining({ targetType: "song_tag", targetId: TAG }),
    ]);
  });

  it("そろえていない言葉・長すぎる言葉は書けない", async () => {
    const headers = await bearer(A);
    expect((await callJson("PUT", `/articles/term/${encodeURIComponent(" 幕間")}`, { headers, body: { markdown: "x" } })).status).toBe(400);
    expect((await callJson("PUT", `/articles/term/${encodeURIComponent("あ".repeat(41))}`, { headers, body: { markdown: "x" } })).status).toBe(400);
  });
});

describe("下書き", () => {
  async function draft(uid: string, method: string, body?: unknown) {
    return callJson(method, `/articles/song_tag/${TAG}/draft`, { headers: await bearer(uid), body });
  }

  it("書きかけは本人だけが読め、確かめずに預かる。公開すると消える", async () => {
    const saved = await draft(A, "PUT", { markdown: "# 途中 ![まだ](x)", baseRevisionId: null });
    expect(saved.status).toBe(200);
    expect(saved.res.headers.get("Cache-Control")).toBe("private, no-store");
    expect((await draft(A, "GET")).body.draft).toMatchObject({ markdown: "# 途中 ![まだ](x)", baseRevisionId: null });
    expect((await draft(B, "GET")).body.draft).toBeNull();
    expect((await callJson("GET", `/articles/song_tag/${TAG}/draft`)).status).toBe(401);

    const mine = await callJson("GET", "/me/article-drafts", { headers: await bearer(A) });
    expect(mine.body.drafts).toEqual([expect.objectContaining({ targetType: "song_tag", targetId: TAG, head: "# 途中 ![まだ](x)" })]);
    // 記事にはまだ何も出ない。
    expect((await callJson("GET", fresh(`/articles/song_tag/${TAG}`))).body.article).toBeNull();

    expect((await put(A, para("公開した"), null)).status).toBe(201);
    expect((await draft(A, "GET")).body.draft).toBeNull();
  });

  it("409 のときは下書きを残す。消すこともできる", async () => {
    const first = await put(B, para("先に公開"), null);
    await draft(A, "PUT", { markdown: "後から", baseRevisionId: null });
    expect((await put(A, para("後から"), null)).status).toBe(409);
    expect((await draft(A, "GET")).body.draft.markdown).toBe("後から");
    expect((await draft(A, "DELETE")).status).toBe(200);
    expect((await draft(A, "GET")).body.draft).toBeNull();
    expect(first.status).toBe(201);
  });

  it("BAN は書けない", async () => {
    expect((await draft(BANNED, "PUT", { markdown: "x" })).status).toBe(403);
  });
});

describe("本文の確かめ (imas-article の wasm)", () => {
  it("決まった形にそろえ、頭の文と文字数を返す", () => {
    expect(checkArticleMarkdown("## 概要  \r\n\r\n\r\nUO と[コール曲](song_tag:call)\n")).toEqual({
      ok: true,
      markdown: "## 概要\n\nUO と[コール曲](song_tag:call)\n",
      preview: "UO とコール曲",
      charCount: 10,
      links: [{ kind: "song_tag", id: "call" }],
    });
  });

  it("画像・外のリンク・# の見出しは行つきで断り、API は 400", async () => {
    expect(checkArticleMarkdown("a\n![x](song:a)")).toEqual({ ok: false, error: "images are not allowed", line: 2 });
    expect(checkArticleMarkdown("[x](https://example.com)")).toMatchObject({ ok: false, error: "only in-app links are allowed" });
    const res = await put(A, "# 大見出し", null);
    expect(res.status).toBe(400);
    expect(res.body.error).toBe("only ## headings are allowed (line 1)");
  });

  it("2 回目の呼び出しも同じ結果 (wasm のメモリを返し忘れていない)", () => {
    for (let i = 0; i < 200; i++) expect(checkArticleMarkdown("あ".repeat(1000)).ok).toBe(true);
  });
});
