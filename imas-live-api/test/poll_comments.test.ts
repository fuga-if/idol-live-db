// お題のひとこと。投票した人だけ・1 人 1 件・禁止語はその場で止める・注意語は本人だけ・
// 通報 3 件で隠す・運営が通す・新しいアカウントは待つ・順位を伏せるお題は投票先を伏せる。
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { COMMENT_AUTO_HIDE_REPORTS } from "../src/routes/poll_comments";
import { checkWords } from "../src/ng_words";
import { createExecutionContext, waitOnExecutionContext } from "cloudflare:test";
import { webRead } from "../src/index";
import { bearer, callJson, makeEnv } from "./support/worker";
import { exec, insertUser, row } from "./support/d1";

const A = "001095.pc_a";
const B = "001095.pc_b";
const C = "001095.pc_c";
const D = "001095.pc_d";
const NEWBIE = "001095.pc_new";
const ADMIN = "001095.pc_admin";
const P = "poll_c1";

let bust = 0;
const fresh = (path: string) => `${path}${path.includes("?") ? "&" : "?"}t=${++bust}`;

async function vote(uid: string, entity: string, poll = P) {
  await exec("INSERT INTO poll_votes (poll_id, entity_id, user_id) VALUES (?, ?, ?)", poll, entity, uid);
}
async function write(uid: string, body: unknown, entityId?: string, poll = P) {
  // 30 秒の間を空けたことにする
  await exec("UPDATE poll_comments SET updated_at = datetime('now', '-1 minute'), created_at = datetime('now', '-1 minute') WHERE author_id = ?", uid);
  return callJson("PUT", `/polls/${poll}/comment`, { headers: await bearer(uid), body: { body, entityId } });
}

beforeEach(async () => {
  vi.spyOn(console, "log").mockImplementation(() => undefined);
  for (const [u, n] of [[A, "はるかP"], [B, "しまむー推し"], [C, "C"], [D, "D"], [ADMIN, "運営"]] as const) {
    await insertUser(u, { displayName: n, isAdmin: u === ADMIN });
  }
  await insertUser(NEWBIE, { displayName: "新人" });
  await exec("UPDATE users SET created_at = datetime('now', '-3 days') WHERE id != ?", NEWBIE);
  await exec("INSERT INTO polls (id, title, target_type, created_by, ends_at) VALUES (?, '秋の夜に聴きたい曲', 'song', ?, datetime('now', '+1 day'))", P, A);
  await vote(A, "s_master");
  await vote(B, "s_shine");
  await vote(B, "s_thank");
  for (const u of [C, D, NEWBIE, ADMIN]) await vote(u, "s_thank");
});
afterEach(() => vi.restoreAllMocks());

describe("言葉の確かめ", () => {
  it("ふつうの感想は止めない", () => {
    for (const t of [
      "シンデレラの曲で泣いた", "推しね、ほんと最高", "ばかりじゃなく全部好き", "見えた景色がきれい",
      "こころすきとおる歌声", "負けないで歌う姿", "ありえないくらい好き", "ライブが終わった後も聴いてる", "春日未来ちゃんの声",
      "投票対象を315プロのアイドルのみに設定してください！",
      "表情がいじらしくて好き", "当日にわか雨だった", "ページをめくらないで", "夢くらい見させて",
      "公演は終わってるのにまだ余韻がすごい", "ほかのPさんの意見も聞きたい", "よそのPさんもぜひ",
      "前よりしたいことが増えた", "クイズは不正解だった", "図画工作みたいで楽しい", "アンチョビのパスタ",
    ]) {
      expect(checkWords(t), t).toEqual({ level: "ok" });
    }
  });
  it("禁止語は打った字のまま返す。伏せ字・カナ・全角も揃える", () => {
    expect(checkWords("ほかの曲はニワカ向け")).toMatchObject({ level: "block", word: "ニワカ" });
    expect(checkWords("し ね")).toEqual({ level: "ok" }); // 短いかなは入れていない
    expect(checkWords("死〇")).toMatchObject({ level: "block" });
    expect(checkWords("ｷﾓｲ")).toMatchObject({ level: "block" });
    expect(checkWords("老　害")).toMatchObject({ level: "block" });
  });
  it("URL・メール・電話番号は止める", () => {
    expect(checkWords("見て https://x.com/a")).toMatchObject({ level: "block", kind: "link" });
    expect(checkWords("a@example.com まで")).toMatchObject({ level: "block", kind: "contact" });
    expect(checkWords("090-1234-5678")).toMatchObject({ level: "block", kind: "contact" });
  });
  it("比べて下げる言い方は注意語", () => {
    expect(checkWords("Shine!!より上でしょ")).toMatchObject({ level: "review" });
    expect(checkWords("組織票っぽい")).toMatchObject({ level: "review" });
    // 絞ったあとも悪口の形は止める
    for (const t of ["このブランドもう完全に終わってる", "ほかのPは黙ってて", "アンチ乙", "工作でしょこれ", "不正してる", "A曲よりしたでしょ"]) {
      expect(checkWords(t), t).toMatchObject({ level: "review" });
    }
  });
  it("ふつうの言い方を抜いても禁止語は止める", () => {
    for (const t of ["ガイジかよ", "ガイジらは黙れ", "にわかは帰れ"]) {
      expect(checkWords(t), t).toMatchObject({ level: "block" });
    }
  });
});

describe("お題のひとこと", () => {
  it("書くと一覧に出る。書き手は公開 id で、uid は出ない", async () => {
    const res = await write(A, "劇場版のエンドロールを思い出す");
    expect(res.status).toBe(201);
    expect(res.body.comment).toMatchObject({ body: "劇場版のエンドロールを思い出す", entityId: "s_master", status: "published", likeCount: 0 });
    const list = await callJson("GET", fresh(`/polls/${P}/comments`));
    expect(list.body.total).toBe(1);
    expect(list.body.comments[0].author.name).toBe("はるかP");
    expect(list.body.comments[0].author.publicId).toMatch(/^[a-z0-9]{10}$/);
    expect(JSON.stringify(list.body)).not.toContain(A);
  });

  it("投票していない・投票先でない候補・新しいアカウントは書けない", async () => {
    await exec("INSERT INTO users (id, display_name, created_at) VALUES ('001095.pc_novote', 'x', datetime('now','-3 days'))");
    expect((await write("001095.pc_novote", "いい曲")).body.code).toBe("not_voted");
    expect((await write(A, "いい曲", "s_shine")).body.code).toBe("entity_not_voted");
    const newbie = await write(NEWBIE, "いい曲");
    expect(newbie.status).toBe(409);
    expect(newbie.body.code).toBe("new_account");
    // 2 つ投票した人は投票先を選ぶ
    expect((await write(B, "いい曲")).body.code).toBe("entity_not_voted");
    expect((await write(B, "いい曲", "s_shine")).status).toBe(201);
  });

  it("1 お題 1 人 1 件。書き直すと同じ行が変わる。30 秒は空ける", async () => {
    const first = await write(A, "一つめ");
    const second = await write(A, "二つめ");
    expect(second.status).toBe(200);
    expect(second.body.comment.id).toBe(first.body.comment.id);
    expect(second.body.comment.edited).toBe(true);
    const tooSoon = await callJson("PUT", `/polls/${P}/comment`, { headers: await bearer(A), body: { body: "三つめ" } });
    expect(tooSoon.status).toBe(429);
    expect(tooSoon.body.code).toBe("cooldown");
    expect((await row<{ n: number }>("SELECT COUNT(*) AS n FROM poll_comments WHERE poll_id = ?", P))?.n).toBe(1);
  });

  it("長すぎ・空・行が多すぎは断る", async () => {
    expect((await write(A, "あ".repeat(141))).body.code).toBe("too_long");
    expect((await write(A, "   \n  ")).body.code).toBe("empty");
    expect((await write(A, "1\n2\n3\n4\n5")).body.code).toBe("too_many_lines");
    // 字数は書記素で数える (絵文字の組み合わせは 1 字)。
    expect((await write(A, "👨‍👩‍👧".repeat(140))).status).toBe(201);
  });

  it("禁止語は 422 で語を返し、何も残さない", async () => {
    const res = await write(A, "秋はこれ一択。ほかの曲はにわか向け");
    expect(res.status).toBe(422);
    expect(res.body).toMatchObject({ code: "ng_word", word: "にわか" });
    expect(await row("SELECT id FROM poll_comments WHERE author_id = ?", A)).toBeNull();
  });

  it("注意語は本人にだけ見え、運営が通すと一覧に出る", async () => {
    const res = await write(A, "Shine!!より上なのは当然");
    expect(res.body.comment.status).toBe("pending");
    expect((await callJson("GET", fresh(`/polls/${P}/comments`))).body.comments).toEqual([]);
    const me = await callJson("GET", `/polls/${P}/comments/me`, { headers: await bearer(A) });
    expect(me.body.comment.status).toBe("pending");
    const id = res.body.comment.id;
    expect((await callJson("PUT", `/admin/poll-comments/${id}`, { headers: await bearer(B), body: { status: "published" } })).status).toBe(403);
    expect((await callJson("PUT", `/admin/poll-comments/${id}`, { headers: await bearer(ADMIN), body: { status: "published" } })).status).toBe(200);
    expect((await callJson("GET", fresh(`/polls/${P}/comments`))).body.comments.map((c: { id: string }) => c.id)).toEqual([id]);
  });

  it("♥ は自分以外に 1 回。並びは ♥ の多い順", async () => {
    const a = (await write(A, "エンドロール")).body.comment.id;
    const b = (await write(B, "イントロのピアノ", "s_shine")).body.comment.id;
    expect((await callJson("PUT", `/poll-comments/${a}/like`, { headers: await bearer(A) })).status).toBe(400);
    await callJson("PUT", `/poll-comments/${b}/like`, { headers: await bearer(C) });
    const again = await callJson("PUT", `/poll-comments/${b}/like`, { headers: await bearer(C) });
    expect(again.body.likeCount).toBe(1);
    const list = await callJson("GET", fresh(`/polls/${P}/comments?sort=popular`));
    expect(list.body.comments.map((c: { id: string }) => c.id)).toEqual([b, a]);
    const me = await callJson("GET", `/polls/${P}/comments/me`, { headers: await bearer(C) });
    expect(me.body.likedIds).toEqual([b]);
    expect(me.body.canWrite).toBe("ok");
  });

  it(`通報 ${COMMENT_AUTO_HIDE_REPORTS} 人で隠し、本人は書き直せない`, async () => {
    const id = (await write(A, "エンドロール")).body.comment.id;
    expect((await callJson("POST", `/poll-comments/${id}/report`, { headers: await bearer(A), body: { reason: "abuse" } })).status).toBe(400);
    expect((await callJson("POST", `/poll-comments/${id}/report`, { headers: await bearer(B), body: { reason: "nope" } })).status).toBe(400);
    for (const u of [B, C, D]) {
      expect((await callJson("POST", `/poll-comments/${id}/report`, { headers: await bearer(u), body: { reason: "rivalry" } })).status).toBe(200);
    }
    const list = await callJson("GET", fresh(`/polls/${P}/comments`));
    expect(list.body.comments[0].status).toBe("hidden");
    expect(list.body.total).toBe(0);
    expect((await write(A, "書き直し")).body.code).toBe("removed");
  });

  it("Bad は ♥ を差し引いて数え、投票した人数が多いほど隠すのに要る数が増える。自分の Bad は取り消せる", async () => {
    const id = (await write(A, "エンドロール")).body.comment.id;
    // ♥ 1 つ。Bad が 3 では差が 2 なので隠れない (投票した人は 6 人で、要る差は 3)
    await callJson("PUT", `/poll-comments/${id}/like`, { headers: await bearer(ADMIN) });
    for (const u of [B, C, D]) {
      expect((await callJson("POST", `/poll-comments/${id}/report`, { headers: await bearer(u), body: { reason: "bad" } })).status).toBe(200);
    }
    expect(await row("SELECT status FROM poll_comments WHERE id = ?", id)).toMatchObject({ status: "published" });
    const me = await callJson("GET", `/polls/${P}/comments/me`, { headers: await bearer(B) });
    expect(me.body.badIds).toEqual([id]);
    expect(me.body.reportedIds).toEqual([id]);
    // 取り消すと数から外れる
    expect((await callJson("DELETE", `/poll-comments/${id}/report`, { headers: await bearer(B) })).body.reported).toBe(false);
    expect((await callJson("GET", `/polls/${P}/comments/me`, { headers: await bearer(B) })).body.badIds).toEqual([]);
    // ♥ を外すと差が 3 になり、次の Bad で隠れる
    await callJson("DELETE", `/poll-comments/${id}/like`, { headers: await bearer(ADMIN) });
    await callJson("POST", `/poll-comments/${id}/report`, { headers: await bearer(B), body: { reason: "bad" } });
    expect(await row("SELECT status FROM poll_comments WHERE id = ?", id)).toMatchObject({ status: "hidden" });
  });

  it("取り下げたらまた書ける", async () => {
    await write(A, "一つめ");
    expect((await callJson("DELETE", `/polls/${P}/comment`, { headers: await bearer(A) })).body.withdrawn).toBe(true);
    expect((await callJson("GET", fresh(`/polls/${P}/comments`))).body.comments).toEqual([]);
    const again = await write(A, "もう一度");
    expect(again.body.comment).toMatchObject({ body: "もう一度", status: "published", likeCount: 0 });
  });

  it("順位を伏せるお題は、開催中は投票先を伏せる (本人の分は見える)", async () => {
    await exec("UPDATE polls SET hide_interim = 1 WHERE id = ?", P);
    await write(A, "エンドロール");
    const list = await callJson("GET", fresh(`/polls/${P}/comments?kinds=v2`));
    expect(list.body.comments[0].entityId).toBeNull();
    const me = await callJson("GET", `/polls/${P}/comments/me`, { headers: await bearer(A) });
    expect(me.body.comment.entityId).toBe("s_master");
  });

  it("投票先ごとに ♥ の多い数件と件数を返し、一覧も投票先で絞れる", async () => {
    const a = (await write(A, "エンドロール")).body.comment.id;
    const b = (await write(B, "イントロのピアノ", "s_shine")).body.comment.id;
    const c = (await write(C, "全員で歌うサビ")).body.comment.id;
    const d = (await write(D, "秋の終わりに合う")).body.comment.id;
    await callJson("PUT", `/poll-comments/${d}/like`, { headers: await bearer(A) });
    // 通報で隠したものは行の下に出さず、件数にも入れない
    await exec("UPDATE poll_comments SET status = 'hidden' WHERE id = ?", c);

    const top = await callJson("GET", fresh(`/polls/${P}/comments/top`));
    expect(top.body.hidden).toBe(false);
    const byEntity = Object.fromEntries(
      top.body.groups.map((g: { entityId: string; total: number; comments: { id: string }[] }) => [g.entityId, g])
    );
    expect(byEntity.s_master).toMatchObject({ total: 1, comments: [{ id: a, entityId: "s_master" }] });
    expect(byEntity.s_shine.comments.map((x: { id: string }) => x.id)).toEqual([b]);
    expect(byEntity.s_thank).toMatchObject({ total: 1, comments: [{ id: d }] });
    expect(JSON.stringify(top.body)).not.toContain(A);

    const only = await callJson("GET", fresh(`/polls/${P}/comments?entityId=s_thank`));
    expect(only.body.total).toBe(1);
    expect(only.body.comments.map((x: { id: string }) => x.id)).toEqual([d, c]);
  });

  it("投票先ごとの分は、順位を伏せるお題の開催中は返さない", async () => {
    await exec("UPDATE polls SET hide_interim = 1 WHERE id = ?", P);
    await write(A, "エンドロール");
    const top = await callJson("GET", fresh(`/polls/${P}/comments/top`));
    expect(top.body).toEqual({ hidden: true, groups: [] });
    const only = await callJson("GET", fresh(`/polls/${P}/comments?entityId=s_master`));
    expect(only.body).toEqual({ comments: [], total: 0, nextOffset: null });
  });

  it("締切から 30 日過ぎると書けない", async () => {
    await exec("UPDATE polls SET ends_at = datetime('now', '-31 days') WHERE id = ?", P);
    expect((await write(A, "いい曲")).body.code).toBe("closed");
  });

  it("退会するとひとこと・♥ が消え、♥ の数は数え直される", async () => {
    const a = (await write(A, "エンドロール")).body.comment.id;
    await write(C, "全員で歌うサビ");
    await callJson("PUT", `/poll-comments/${a}/like`, { headers: await bearer(C) });
    expect((await callJson("DELETE", "/users/me", { headers: await bearer(C) })).status).toBe(200);
    expect((await row<{ like_count: number }>("SELECT like_count FROM poll_comments WHERE id = ?", a))?.like_count).toBe(0);
    expect(await row("SELECT id FROM poll_comments WHERE author_id = ?", C)).toBeNull();
  });
});

describe("Web の Worker からの読み取り", () => {
  it("一覧だけ読める。本人向けと書き込みは通さない", async () => {
    await write(A, "劇場版のエンドロールを思い出す");
    const read = async (path: string, init: RequestInit = {}) => {
      const ctx = createExecutionContext();
      const res = await webRead(new Request(`https://api.internal${path}`, init), makeEnv({ APP_ATTEST_MODE: "enforce" }), ctx);
      await waitOnExecutionContext(ctx);
      return res;
    };
    const list = await read(fresh(`/polls/${P}/comments`));
    expect(list.status).toBe(200);
    expect(((await list.json()) as { comments: unknown[] }).comments).toHaveLength(1);
    // 通報で隠したものは、本文を渡さない。
    await exec("UPDATE poll_comments SET status = 'hidden' WHERE author_id = ?", A);
    const hidden = (await (await read(fresh(`/polls/${P}/comments`))).json()) as { comments: { body: string; status: string }[] };
    expect(hidden.comments[0]).toMatchObject({ status: "hidden", body: "" });
    expect((await read(`/polls/${P}/comments/me`)).status).toBe(404);
    expect((await read(`/polls/${P}/comment`, { method: "PUT" })).status).toBe(404);
  });
});
