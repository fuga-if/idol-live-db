// points.ts — Pポイント (P活動でたまり、称号ガチャで使う)。
//
// 2026-12-18 fuga「Goodつける旨みが欲しいな。なんかPポイント的なもの作って、P活動すればどんどん溜まってく
// ような仕組み」。Good だけにつけると押し方が偏るので、Good でも Bad でも「評価した」ことにつける。
// ポイントは買えない (アプリは課金なし)。表は migrations/0071_p_points_gacha.sql。
//
// 規則:
//   - 1 つの操作につく点と、その種類の 1 日の上限は POINT_RULES。全部合わせて 1 日 DAILY_CAP まで。
//   - 同じ対象 (お題・公演・ノート…) でつくのは 1 回だけ (point_events の主キー)。
//     取り消して付け直しても、2 回目はつかない。
//   - 上限に当たって 0 点になった回は行を残さない (次の日に同じ対象でつけ直せる)。
//   - 1 日は日本時間で区切る (日付が変わるのは 0 時)。
//   - ポイントをつけるのは本来の書き込みが通った後。ここで失敗しても本来の応答は変えない
//     (queuePoints がログに残して飲み込む)。

import type { RouteContext } from "./routes/context";

export interface PointRule {
  points: number;
  /** この種類で 1 日につく点の上限。無ければ全体の上限だけ。 */
  dailyCap?: number;
}

export const POINT_RULES = {
  // お題に投票 (1 お題 1 回)。
  vote: { points: 2 },
  // お題に Good / Bad (投票したお題だけ。1 お題 1 回)。
  rate: { points: 3 },
  // 自分のお題に Good が付く (付けた人ごとに 1 回)。
  good_received: { points: 3, dailyCap: 15 },
  // お題にひとこと (1 お題 1 回)。
  comment: { points: 3 },
  // セトリ予想 (1 公演 1 回)。
  prediction: { points: 3 },
  // 参加記録 (1 公演 1 回)。
  attended: { points: 5, dailyCap: 15 },
  // 編集が反映された (1 回の保存ごと)。
  edit: { points: 5, dailyCap: 25 },
  // お題を作る。
  poll_create: { points: 10, dailyCap: 20 },
  // ノート (ブログ) を公開。
  note: { points: 20, dailyCap: 20 },
} as const satisfies Record<string, PointRule>;

export type PointKind = keyof typeof POINT_RULES;

/** 全部合わせた 1 日の上限。 */
export const DAILY_CAP = 100;

/** 日本時間の日付 ("2026-12-20")。 */
export function jstDay(ms: number = Date.now()): string {
  return new Date(ms + 9 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

/** ポイントを 1 回分つける。ついた点を返す (同じ対象で 2 回目・上限に当たったときは 0)。 */
export async function awardPoints(db: D1Database, uid: string, kind: PointKind, target: string, now: number = Date.now()): Promise<number> {
  const rule: PointRule = POINT_RULES[kind];
  const day = jstDay(now);
  const used = await db
    .prepare(
      `SELECT COALESCE(SUM(CASE WHEN points > 0 THEN points END), 0) AS total,
              COALESCE(SUM(CASE WHEN points > 0 AND kind = ?2 THEN points END), 0) AS kind_total
         FROM point_events WHERE uid = ?1 AND jst_day = ?3`
    )
    .bind(uid, kind, day)
    .first<{ total: number; kind_total: number }>();
  const room = Math.min(DAILY_CAP - (used?.total ?? 0), (rule.dailyCap ?? Number.POSITIVE_INFINITY) - (used?.kind_total ?? 0));
  const points = Math.max(0, Math.min(rule.points, room));
  if (points === 0) return 0;
  const res = await db
    .prepare("INSERT OR IGNORE INTO point_events (uid, kind, target, points, jst_day, created_at) VALUES (?, ?, ?, ?, ?, ?)")
    .bind(uid, kind, target, points, day, new Date(now).toISOString())
    .run();
  return res.meta.changes ? points : 0;
}

/**
 * 本来の書き込みの後にポイントをつける。失敗しても例外を外に出さない。
 * waitUntil があれば応答を待たせない。
 */
export async function queuePoints(ctx: Pick<RouteContext, "env" | "waitUntil">, uid: string, kind: PointKind, target: string): Promise<void> {
  const p = awardPoints(ctx.env.DB, uid, kind, target).catch((e: unknown) => {
    console.error(`[points] award failed kind=${kind}: ${String((e as Error)?.message ?? e)}`);
  });
  if (ctx.waitUntil) ctx.waitUntil(p);
  else await p;
}

/**
 * 複数の対象に続けてつける (参加記録をまとめて同期したとき等)。上限を正しく数えるため 1 件ずつ順に。
 * 1 日の上限より多くは付かないので、先頭の limit 件だけ見る。
 */
export async function queuePointsMany(
  ctx: Pick<RouteContext, "env" | "waitUntil">,
  uid: string,
  kind: PointKind,
  targets: string[],
  limit = 10
): Promise<void> {
  if (targets.length === 0) return;
  const p = (async () => {
    for (const t of targets.slice(0, limit)) await awardPoints(ctx.env.DB, uid, kind, t);
  })().catch((e: unknown) => {
    console.error(`[points] award failed kind=${kind}: ${String((e as Error)?.message ?? e)}`);
  });
  if (ctx.waitUntil) ctx.waitUntil(p);
  else await p;
}

/** 運営 (admin) の残高がこれを下回ったら、ここまで戻す。 */
export const ADMIN_BALANCE = 10_000;

/**
 * 運営 (admin) はポイントが尽きない (2026-12-25 fuga「adminはポイント無限に稼げるようにしておいて。テスト用にね」)。
 * 残高が ADMIN_BALANCE 未満なら、足りない分を 1 行足して戻す。値段や引いた記録は一般の人と同じ。
 * jst_day は日付にしない ("admin")。今日ついた点と 1 日の上限に数えないため。
 * 呼ぶ側が admin だと確かめてから呼ぶこと。
 */
export async function refillAdminPoints(db: D1Database, uid: string, now: number = Date.now()): Promise<void> {
  await db
    .prepare(
      `INSERT INTO point_events (uid, kind, target, points, jst_day, created_at)
       SELECT ?1, 'admin_grant', ?2, ?3 - b, 'admin', ?4
         FROM (SELECT COALESCE(SUM(points), 0) AS b FROM point_events WHERE uid = ?1) WHERE b < ?3`
    )
    .bind(uid, crypto.randomUUID(), ADMIN_BALANCE, new Date(now).toISOString())
    .run();
}

/** 残高 (今までについた点から使った点を引いたもの)。 */
export async function pointBalance(db: D1Database, uid: string): Promise<number> {
  const row = await db.prepare("SELECT COALESCE(SUM(points), 0) AS b FROM point_events WHERE uid = ?").bind(uid).first<{ b: number }>();
  return row?.b ?? 0;
}

/** 今日 (日本時間) についた点。 */
export async function pointsToday(db: D1Database, uid: string, now: number = Date.now()): Promise<number> {
  const row = await db
    .prepare("SELECT COALESCE(SUM(points), 0) AS t FROM point_events WHERE uid = ? AND jst_day = ? AND points > 0")
    .bind(uid, jstDay(now))
    .first<{ t: number }>();
  return row?.t ?? 0;
}
