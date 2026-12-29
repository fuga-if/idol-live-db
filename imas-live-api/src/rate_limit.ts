// rate_limit.ts — D1ベースのレートリミット

export interface RateLimitResult {
  allowed: boolean;
  used: number;
  limit: number;
  reset_at: string;
}

function todayUtc(): string {
  return new Date().toISOString().slice(0, 10); // "YYYY-MM-DD"
}

function tomorrowMidnightUtc(): string {
  const d = new Date();
  d.setUTCDate(d.getUTCDate() + 1);
  d.setUTCHours(0, 0, 0, 0);
  return d.toISOString();
}

const LIMITS = {
  prediction: 30,
  // edit: 1 日あたりの編集 batch 数 (1 セトリ保存 = 1 batch なので op 数ではなく操作回数)。
  // 大量改竄の速度を抑える一次防御。根本対策は BAN + ユーザー単位 revert。
  edit: 100,
  // edit_request: マスタ修正リクエスト (GitHub issue 化)。スパム防止で控えめ。
  edit_request: 30,
  // good: 編集フィードを流し読みしながら拍手する操作。緩めに許容。
  good: 300,
  // poll: お題作成。スパム防止のため厳しめ（1日5件まで）。
  poll: 5,
  // performer_prediction: 出演者予想。1曲あたり最大8人選択できるため prediction より緩め。
  performer_prediction: 60,
  // profile: 表示名など自分のプロフィール更新。頻度は低いはず + 誤字修正の余地を見て 1日3回。
  profile: 3,
  // app_attest: アプリ証明 (/app/challenge・attest・assert) の IP 単位上限。正規端末は 1 日数回程度。
  // 証明の検証 (証明書チェーンと ECDSA) を空打ちで回させない一次防御。
  app_attest: 50,
  // transfer_create: 引き継ぎコード発行。機種変更等での利用を想定し控えめ。
  transfer_create: 5,
  // transfer_fetch: 引き継ぎコード取得 (入力ミスの再試行を考慮しやや緩め)。
  transfer_fetch: 20,
  // auth_login: 未認証で叩ける /auth/login の IP 単位上限。Apple/Google トークン検証
  // (外部 JWKS fetch・署名検証コスト) の枯渇を防ぐ一次防御。CGNAT 環境で多数ユーザーが
  // 同一 IP を共有しうるため、正当ユーザーを弾かないよう広めに確保する。
  auth_login: 500,
  // auth_refresh: 自前 JWT 検証のみで外部コストは無いが、同じ理由で下限の防御を掛ける。
  auth_refresh: 500,
  // 歌詞の読み取り (単体・検索・曲詳細の束ね) の上限はユーザー単位ではなく IP 単位で、
  // この表ではなく api_rate_limits に置く (routes/lyrics.ts の LYRICS_IP_LIMITS。分と日)。
  // lyrics_admin: PUT /admin/lyrics/:id。投入ツールが1曲1リクエストで流すため、
  // 一括投入が枠で止まらないよう十分広く取る (admin しか叩けない)。
  lyrics_admin: 5000,
  // lyrics_calls: PUT /songs/:id/calls。コール編集は 1 曲を何度も保存し直す作業なので
  // 歌詞投入より試行回数が多い。admin しか叩けないため広く取る。
  lyrics_calls: 5000,
  // discord_link: POST /discord/link (Discord の認可 URL の発行)。条件を満たしたあとの
  // 押し直しや、認可画面での戻る・やり直しを見込んで少し余裕を持たせる。
  discord_link: 20,
  // lyric_like: 歌詞行の「ここ好き」の付け外し。聴きながら何度も押すので緩め。
  lyric_like: 500,
  // playlist: みんなのプレイリストの公開・差し替え。お題より少し緩め (並べ直して出し直すので)。
  playlist: 20,
  // lyric_submission: 歌詞の投稿 (1 曲ぶんの本文)。手で打つものなので 1 日 20 曲あれば足りる。
  lyric_submission: 20,
  // credit: 公演ページの奥付に名前を載せるかの切り替え。設定を行き来する程度。
  credit: 20,
  // voter_attrs: 投票に添える属性の保存 (PUT /users/me/voter-attributes)。設定で 1 項目ずつ動かすたびに送る。
  voter_attrs: 60,
  // play_batch: 再生回数のまとめ送り (POST /plays/batch)。端末ごとに数える (鍵は `device:<id>`)。
  // 端末は 1 時間に 1 回しか送らない (imas-core play_counts::SEND_INTERVAL_SECONDS) ので普通は 24 回まで。
  play_batch: 30,
  // article: 記事 (用語辞典) の保存・戻し。書きながら保存し直す分を見て 1 日 60 回。
  article: 60,
  // article_draft: 記事の下書きの自動保存。書いている間に何度も送るので広く取る。
  article_draft: 2000,
  // note: ノートの公開と書き直し。1 日 5 本の公開 + 直しを見て 20 回 (公開の本数は notes.ts でも数える)。
  note: 20,
  // note_image: ノートに貼る画像を上げる。1 本に数枚 × 1 日 5 本 + 上げ直し。
  note_image: 60,
  // avatar: プロフィール画像の差し替え。選び直しを見ても 1 日 20 回あれば足りる。
  avatar: 20,
  // note_draft: ノートの下書きの自動保存。
  note_draft: 2000,
  // mark_sync: 自分の記録の同期 (POST /me/marks/sync)。アプリを開くたび・付けるたびに送り、
  // 多い人は 500 行ずつ分けて送るので広く取る。
  mark_sync: 2000,
  // collection_share: 回収率と未回収の一覧のリンクを作る。範囲を変えて出し直す分を見て 1 日 30 回。
  collection_share: 30,
  // note_action: いいね・あとで読む・フォローの付け外し。
  note_action: 500,
  // note_report: ノートの通報。
  note_report: 20,
  // poll_comment: お題のひとことの書き込みと書き直し (30 秒に 1 回の間は poll_comments.ts)。
  poll_comment: 20,
  // poll_comment_action: ひとことの ♥ の付け外し。
  poll_comment_action: 500,
  // poll_comment_report: ひとことの通報。
  poll_comment_report: 20,
  // handle: @ID を決める・変える (変えるのは 30 日に 1 回なので、ほぼ打ち間違いの直し分)。
  handle: 20,
  // poll_report: お題そのものの通報。
  poll_report: 20,
  // poll_rating: お題の good / bad の付け外し (押し直しで取り消せるので通報より多め)。
  poll_rating: 120,
  // gacha_draw: 称号ガチャを引く (POST /gacha/draw)。ポイントで止まるので、ここは連打の歯止め。
  gacha_draw: 200,
  // gacha_title: P名刺に付ける称号の付け替え (PUT /me/title)。
  gacha_title: 60,
  // gacha_pick: URがもう一度出たときに、好きなSSRを選ぶ (POST /gacha/pick)。
  gacha_pick: 200,
} as const satisfies Record<string, number>;

/** 日次枠の種類。LIMITS に無い名前は型で弾く (知らない名前に黙って既定値を当てない)。 */
export type RateLimitAction = keyof typeof LIMITS;

/**
 * 原子的 UPSERT でカウントを増加し、増加後の値でレート制限を判定する。
 * TOCTOU を排除するため check と increment を一体化している。
 * 呼び出し側は戻り値の allowed が false の場合は処理を中断すること。
 */
export async function checkRateLimit(
  db: D1Database,
  userId: string,
  action: RateLimitAction
): Promise<RateLimitResult> {
  const limit = LIMITS[action];
  const date = todayUtc();

  const row = await db
    .prepare(
      `INSERT INTO rate_limits (user_id, date, action, count)
       VALUES (?, ?, ?, 1)
       ON CONFLICT(user_id, date, action) DO UPDATE SET count = count + 1
       RETURNING count`
    )
    .bind(userId, date, action)
    .first<{ count: number }>();

  const used = row?.count ?? 1;
  return {
    allowed: used <= limit,
    used,
    limit,
    reset_at: tomorrowMidnightUtc(),
  };
}

export interface RateLimitQuota {
  used: number;
  limit: number;
  /** あと何回使えるか (0 未満にはしない。429 で弾いた分も used に数えているため)。 */
  remaining: number;
  reset_at: string;
}

/**
 * 今日の枠の使用量を読むだけ (+1 しない)。作成画面に「今日あと N 件」を出すために使う。
 * 数え方は checkRateLimit と同じ行 (user_id, 今日の UTC 日付, action)。
 */
export async function peekRateLimit(
  db: D1Database,
  userId: string,
  action: RateLimitAction
): Promise<RateLimitQuota> {
  const limit = LIMITS[action];
  const row = await db
    .prepare("SELECT count FROM rate_limits WHERE user_id = ? AND date = ? AND action = ?")
    .bind(userId, todayUtc(), action)
    .first<{ count: number }>();
  const used = row?.count ?? 0;
  return { used, limit, remaining: Math.max(limit - used, 0), reset_at: tomorrowMidnightUtc() };
}

/**
 * IP 単位の割り当て。未認証エンドポイント (auth/login 等) や device 集計の
 * 一次防御に使う。user/device 単位の checkRateLimit とは別枠。
 *
 * 既定は 1 分 30 回。歌詞・コールガイドの GET は会場で大勢が同じ IP (キャリアの NAT)
 * から同じ 1 分に開くので、呼び出し側が別の上限を渡す (routes/lyrics.ts の
 * LYRICS_IP_LIMITS)。1 日の上限は、分の上限を上げたぶんの「まとめ取り」の歯止め。
 * 日のバケットは同じ表に**負の鍵**で置く (分のバケットは正の整数なので衝突しない)。
 * 5 分ごとの掃除は分の行 (正の鍵) だけを消し、前の日の日の行は日次の cron が消す (scheduled.ts)。
 */
export interface IpRateLimits {
  perMinute: number;
  /** 未指定なら日の上限を見ない (既定の呼び出し側)。 */
  perDay?: number;
}
const IP_RATE_LIMIT_PER_MINUTE = 30;
const DEFAULT_IP_LIMITS: IpRateLimits = { perMinute: IP_RATE_LIMIT_PER_MINUTE };

/**
 * IP の枠の用途。同じ IP でも用途ごとに別の枠で数える (api_rate_limits の鍵は `用途:IP`)。
 * 会場の NAT で大勢が同じ IP から歌詞を開いても、同じ IP のお気に入り・タグ・フィードを
 * 巻き込んで 429 にしないため。
 *   lyrics    … 歌詞の本文と検索 (GET /songs/:id/lyrics・曲詳細の束ね・GET /lyrics/search)
 *   feed      … 編集フィード (GET /edits)
 *   community … 端末集計の書き込み (お気に入り・ペンライト・タグ)
 */
export type IpRateScope = "lyrics" | "feed" | "community" | "music_token" | "music_auth";

export interface IpRateCheck {
  allowed: boolean;
  /** api_rate_limits の鍵 (`用途:IP`)。 */
  key: string;
  bucket: number;
  /** 日の上限を見たときだけ入る (分と一緒に枠を取る)。 */
  dayBucket: number | null;
  /** 枠を取ったまま、まだ成功として確かめていない (要求の終わりまでに確かめなければ返す)。 */
  held: boolean;
}

/** 分の枠を取る: 上限未満なら 1 足す。上限に達していれば何も書かない (meta.changes が 0)。 */
const RESERVE_MINUTE_SQL = `INSERT INTO api_rate_limits (ip, minute_bucket, count)
  VALUES (?, ?, 1)
  ON CONFLICT(ip, minute_bucket) DO UPDATE SET count = count + 1 WHERE count < ?`;

/**
 * 日の上限もある枠を取る (2 文の batch。1 トランザクション)。
 *   1. 日の行が上限未満なら、分の行を上限未満のときだけ 1 足す
 *   2. 1 が書いたとき (changes() > 0) だけ、日の行に 1 足す
 * どちらかの上限に達していれば何も書かない。
 */
const RESERVE_MINUTE_IF_DAY_SQL = `INSERT INTO api_rate_limits (ip, minute_bucket, count)
  SELECT ?, ?, 1
  WHERE COALESCE((SELECT count FROM api_rate_limits WHERE ip = ? AND minute_bucket = ?), 0) < ?
  ON CONFLICT(ip, minute_bucket) DO UPDATE SET count = count + 1 WHERE count < ?`;
const RESERVE_DAY_SQL = `INSERT INTO api_rate_limits (ip, minute_bucket, count)
  SELECT ?, ?, 1 WHERE changes() > 0
  ON CONFLICT(ip, minute_bucket) DO UPDATE SET count = count + 1`;

/** 取った枠を 1 つ返す。0 になった行は消す (枠を取る前に行が無かったときと同じ状態に戻す)。 */
async function giveBack(db: D1Database, key: string, bucket: number): Promise<void> {
  await db.batch([
    db.prepare("UPDATE api_rate_limits SET count = count - 1 WHERE ip = ? AND minute_bucket = ? AND count > 0").bind(key, bucket),
    db.prepare("DELETE FROM api_rate_limits WHERE ip = ? AND minute_bucket = ? AND count <= 0").bind(key, bucket),
  ]);
}

/**
 * 枠が残っていれば 1 つ取る。数えるのと上限の判定を 1 文 (日の上限もあれば 1 つの batch) で行うので、
 * 同時に来た要求が同じ数を読んで両方とも通ることはない (quint/rate_limit.qnt の ipLimitHolds)。
 *
 * 取った枠は、成功の地点で commitIpRateLimit を呼んで確かめる。確かめずに要求が終わったら
 * (断った・何もしなかった・例外) releaseIpRateLimit で返すので、数えるのは今までどおり
 * 成功した要求だけになる。ルート表を通る要求は routing.ts が要求の終わりに返す
 * (holdIpRateLimit で要求に結び付けたもの)。
 */
export async function reserveIpRateLimit(
  db: D1Database,
  scope: IpRateScope,
  ip: string,
  limits: IpRateLimits = DEFAULT_IP_LIMITS
): Promise<IpRateCheck> {
  const key = `${scope}:${ip}`;
  const nowSec = Math.floor(Date.now() / 1000);
  const bucket = Math.floor(nowSec / 60);
  const dayBucket = limits.perDay === undefined ? null : -Math.floor(nowSec / 86400);
  let taken: boolean;
  if (dayBucket === null) {
    const r = await db.prepare(RESERVE_MINUTE_SQL).bind(key, bucket, limits.perMinute).run();
    taken = r.meta.changes > 0;
  } else {
    const [r] = await db.batch([
      db.prepare(RESERVE_MINUTE_IF_DAY_SQL).bind(key, bucket, key, dayBucket, limits.perDay!, limits.perMinute),
      db.prepare(RESERVE_DAY_SQL).bind(key, dayBucket),
    ]);
    taken = r.meta.changes > 0;
  }
  return { allowed: taken, key, bucket, dayBucket, held: taken };
}

/** 成功の地点で呼ぶ。取った枠をそのまま使ったことにする (もう返さない)。 */
export async function commitIpRateLimit(_db: D1Database, check: IpRateCheck): Promise<void> {
  check.held = false;
}

/** 確かめていない枠を返す。確かめた枠や、取れなかった枠では何もしない。 */
export async function releaseIpRateLimit(db: D1Database, check: IpRateCheck): Promise<void> {
  if (!check.held) return;
  check.held = false;
  await giveBack(db, check.key, check.bucket);
  if (check.dayBucket !== null) await giveBack(db, check.key, check.dayBucket);
}

const heldByRequest = new WeakMap<Request, IpRateCheck[]>();

/** 取った枠を要求に結び付ける。要求の終わりに releaseHeldIpRateLimits で、確かめていなければ返す。 */
export function holdIpRateLimit(request: Request, check: IpRateCheck): void {
  if (!check.held) return;
  const list = heldByRequest.get(request);
  if (list) list.push(check);
  else heldByRequest.set(request, [check]);
}

export async function releaseHeldIpRateLimits(db: D1Database, request: Request): Promise<void> {
  const list = heldByRequest.get(request);
  if (!list) return;
  heldByRequest.delete(request);
  for (const check of list) await releaseIpRateLimit(db, check);
}

/**
 * コミュニティ投票の 1人あたり票数上限。
 * 「みんなの投票」(お題1件) と「セトリ予想」(公演1件) で同じ 3票に揃えている
 * (iOS の CommunityVoteLimit.perTarget と同値)。
 */
export const VOTE_LIMIT = 3;
