// 記事 (用語辞典)。書き換え・同時編集の 409・戻す・伏せる・AI の最初の記事・本文の確かめ。
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { previewOf, validateArticleBody } from "../src/routes/articles";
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

const para = (...texts: string[]) => ({ blocks: texts.map((text) => ({ type: "paragraph", runs: [{ text }] })) });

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

async function put(uid: string, body: unknown, baseRevisionId: number | null, summary?: string) {
  return callJson("PUT", `/articles/song_tag/${TAG}`, { headers: await bearer(uid), body: { body, baseRevisionId, summary } });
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
    expect(got.body.article.body.blocks).toHaveLength(2);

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
    expect(stale.body.article.body.blocks[0].runs[0].text).toBe("二");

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
      body: { targetType: "song_tag", items: [{ targetId: TAG, body: para("AI の版") }] },
    });
    expect(seeded.body).toEqual({ inserted: [TAG], skipped: [] });
    const again = await callJson("POST", "/admin/articles/seed", {
      headers: await bearer(ADMIN),
      body: { targetType: "song_tag", items: [{ targetId: TAG, body: para("上書きしない") }] },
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
    expect((await callJson("PUT", `/articles/song_tag/${TAG}`, { body: { body: para("x") } })).status).toBe(401);
    expect((await put(BANNED, para("x"), null)).status).toBe(403);
    expect((await callJson("PUT", "/articles/song_tag/missing", { headers: await bearer(A), body: { body: para("x") } })).status).toBe(404);
    expect((await callJson("PUT", "/articles/nope/x", { headers: await bearer(A), body: { body: para("x") } })).status).toBe(400);
    // タグ以外 (曲など) はマスタが D1 に無いので形だけ確かめて書ける。
    expect((await callJson("PUT", "/articles/song/sc_some", { headers: await bearer(A), body: { body: para("曲の記事") } })).status).toBe(201);
    expect((await row<{ n: number }>("SELECT COUNT(*) AS n FROM article_revisions"))!.n).toBe(1);
  });
});

describe("本文の確かめ", () => {
  it("小見出し・段落・内部リンクだけを通し、余計な項目は落とす", () => {
    const ok = validateArticleBody({
      blocks: [
        { type: "heading", text: " 概要 ", extra: 1 },
        { type: "paragraph", runs: [{ text: "UO と " }, { text: "コール曲", link: { type: "song_tag", id: "call" }, bold: true }] },
      ],
    });
    expect(ok.ok && ok.value).toEqual({
      blocks: [
        { type: "heading", text: "概要" },
        { type: "paragraph", runs: [{ text: "UO と " }, { text: "コール曲", link: { type: "song_tag", id: "call" } }] },
      ],
    });
  });

  it("空・知らない種類・外のリンク・長すぎは通さない", () => {
    expect(validateArticleBody({ blocks: [] }).ok).toBe(false);
    expect(validateArticleBody({ blocks: [{ type: "image", url: "x" }] }).ok).toBe(false);
    expect(validateArticleBody({ blocks: [{ type: "paragraph", runs: [{ text: "x", link: { type: "url", id: "https://a" } }] }] }).ok).toBe(false);
    expect(validateArticleBody({ blocks: [{ type: "paragraph", runs: [{ text: "  " }] }] }).ok).toBe(false);
    expect(validateArticleBody({ blocks: [{ type: "heading", text: "あ".repeat(61) }] }).ok).toBe(false);
    expect(validateArticleBody(para("あ".repeat(20001))).ok).toBe(false);
  });

  it("頭の文は最初の段落の 80 字まで", () => {
    const body = { blocks: [{ type: "heading" as const, text: "見出し" }, { type: "paragraph" as const, runs: [{ text: "あ".repeat(100) }] }] };
    expect(previewOf(body)).toBe(`${"あ".repeat(80)}…`);
  });
});
