// routes/account_doc.ts — ログイン・自分のアカウント・自分の記録のルートの説明 (OpenAPI)。
// 実装は auth.ts・users.ts・handles.ts・voter_attributes.ts・avatars.ts・../contribution_feedback.ts・
// marks.ts・transfer.ts・discord.ts。

import * as v from "valibot";
import { AGES, GENDERS } from "../poll_segments";
import { ErrorBody, errors, type RouteDoc } from "../route_doc";

const ACCOUNT = ["アカウント"];
const MY_DATA = ["自分の記録"];
const DISCORD = ["Discord"];

const userGone = { description: "ユーザーの行が無い (退会済み)", schema: ErrorBody };
const notConfigured = { description: "サーバーの設定が無い", schema: ErrorBody };
const page = { description: "結果の画面 (HTML)", contentType: "text/html" };

const AvatarUrl = v.nullable(v.string());
const HandleProblem = v.picklist(["format", "reserved", "taken"]);
const Handle = v.object({ handle: v.nullable(v.string()), changeableAt: v.nullable(v.string()) });

const VoterAttributes = v.object({
  gender: v.nullable(v.picklist(GENDERS)),
  age: v.nullable(v.picklist(AGES)),
  career_start_year: v.nullable(v.number()),
  share_brands: v.boolean(),
  prompted: v.boolean(),
});

const Mark = {
  entityType: v.string(),
  entityId: v.string(),
  kind: v.string(),
  boolValue: v.boolean(),
  updatedAt: v.string(),
};

/** 奥付の 1 役割。total は名前を出さない人も含む人数。 */
const CreditRole = v.object({ names: v.array(v.string()), total: v.number() });

const Badges = v.object({
  tier: v.picklist(["none", "bronze", "silver", "gold", "platinum"]),
  editCount: v.number(),
  goodsReceived: v.number(),
  /** record_type ごとの編集件数。 */
  categories: v.record(v.string(), v.number()),
});

const imageBody = ["image/jpeg", "image/png", "image/webp"];

export const accountDocs = {
  login: {
    summary: "ログインする",
    description:
      "Apple の identity_token か Google の google_id_token を確かめ、1 年有効のセッション JWT を返す。どちらかが要る (両方あれば Google)。camelCase のキーも受ける。",
    tags: ACCOUNT,
    body: v.object({
      identity_token: v.optional(v.string()),
      google_id_token: v.optional(v.string()),
      display_name: v.optional(v.string()),
    }),
    responses: {
      200: {
        description: "ログインした",
        schema: v.object({
          sessionToken: v.string(),
          uid: v.string(),
          email: v.optional(v.string()),
          isAdmin: v.boolean(),
          displayName: v.nullable(v.string()),
          handle: v.nullable(v.string()),
          avatarUrl: AvatarUrl,
          /** 秒。 */
          expiresIn: v.number(),
        }),
      },
      400: { description: "トークンが無い", schema: ErrorBody },
      401: { description: "トークンが不正", schema: ErrorBody },
      429: errors.rateLimited,
      500: notConfigured,
    },
  },
  refresh: {
    summary: "セッションを再発行する",
    description: "今のセッション JWT を Authorization に付ける。期限が切れてから 90 日までは再発行できる。",
    tags: ACCOUNT,
    auth: "required",
    responses: {
      200: {
        description: "再発行した",
        schema: v.object({ sessionToken: v.string(), uid: v.string(), isAdmin: v.boolean(), expiresIn: v.number() }),
      },
      401: errors.unauthorized,
      429: errors.rateLimited,
      500: notConfigured,
    },
  },
  me: {
    summary: "自分の表示名・権限・貢献の数",
    tags: ACCOUNT,
    responses: {
      200: {
        description: "自分のアカウント",
        schema: v.object({
          uid: v.string(),
          displayName: v.nullable(v.string()),
          handle: v.nullable(v.string()),
          avatarUrl: AvatarUrl,
          isAdmin: v.boolean(),
          isBanned: v.boolean(),
          editCount: v.number(),
          goodsReceived: v.number(),
          creditOptIn: v.boolean(),
        }),
      },
      401: errors.unauthorized,
    },
  },
  rename: {
    summary: "表示名を変える",
    description: "40 文字まで。メールアドレスは使えない。",
    tags: ACCOUNT,
    body: v.object({ display_name: v.string() }),
    responses: {
      200: { description: "変えた", schema: v.object({ displayName: v.string() }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: userGone,
      429: errors.rateLimited,
    },
  },
  leave: {
    summary: "退会する",
    description: "アカウントに紐づく個人データを消す。みんなの共有データに残る uid は置き換える。BAN 中でもできる。",
    tags: ACCOUNT,
    responses: {
      200: { description: "退会した", schema: v.object({ deleted: v.literal(true) }) },
      401: errors.unauthorized,
    },
  },
  myBadges: {
    summary: "自分の貢献バッジ",
    tags: ACCOUNT,
    responses: {
      200: { description: "バッジと件数。categories は record_type ごとの編集件数", schema: Badges },
      401: errors.unauthorized,
    },
  },
  userBadges: {
    summary: "ユーザーの貢献バッジ",
    tags: ACCOUNT,
    responses: {
      200: { description: "バッジと件数。categories は record_type ごとの編集件数", schema: Badges },
      400: errors.badRequest,
    },
  },
  checkHandle: {
    summary: "@ID が使えるか",
    description: "ログインしていれば、自分が持っている・手放した @ID は使えると返す。",
    tags: ACCOUNT,
    auth: "optional",
    responses: {
      200: {
        description: "使えるか。使えなければ reason に理由",
        schema: v.object({ handle: v.string(), available: v.boolean(), reason: v.optional(HandleProblem) }),
      },
    },
  },
  myHandle: {
    summary: "自分の @ID と、次に変えられる日時",
    description: "changeableAt が null なら今すぐ変えられる。",
    tags: ACCOUNT,
    responses: { 200: { description: "自分の @ID", schema: Handle }, 401: errors.unauthorized },
  },
  setHandle: {
    summary: "@ID を決める・変える",
    description: "決めたあと最初の 1 回は待たずに変えられ、以後は 30 日に 1 回。",
    tags: ACCOUNT,
    body: v.object({ handle: v.string() }),
    responses: {
      200: { description: "決めた (今と同じなら何もしない)", schema: Handle },
      400: { description: "形が不正、または使えない言葉", schema: v.object({ error: v.string(), reason: v.optional(HandleProblem) }) },
      401: errors.unauthorized,
      403: errors.banned,
      409: { description: "ほかの人が使っている", schema: v.object({ error: v.string(), reason: v.literal("taken") }) },
      429: {
        description: "前に変えてから 30 日たっていない (changeableAt つき)、または日次の枠が尽きた",
        schema: v.union([errors.rateLimited.schema, v.object({ error: v.string(), changeableAt: v.string() })]),
      },
    },
  },
  voterAttributes: {
    summary: "投票に添える属性を読む",
    tags: ACCOUNT,
    auth: "required",
    responses: {
      200: {
        description: "保存した属性 (まだ無ければ null)",
        schema: v.object({ voter_attributes: v.nullable(VoterAttributes) }),
      },
      401: errors.unauthorized,
      404: userGone,
    },
  },
  setVoterAttributes: {
    summary: "投票に添える属性を保存する",
    description: "どの項目も任意。送らない項目は未回答として保存する。",
    tags: ACCOUNT,
    auth: "required",
    body: v.object({ voter_attributes: v.partial(VoterAttributes) }),
    responses: {
      200: { description: "保存した", schema: v.object({ voter_attributes: VoterAttributes }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: userGone,
      429: errors.rateLimited,
    },
  },
  setAvatar: {
    summary: "プロフィール画像を上げる・差し替える",
    description: "本文は画像のバイト列。1 MB まで。種類は中身で決め、付帯情報は外す。",
    tags: ACCOUNT,
    bodyContentTypes: imageBody,
    responses: {
      200: { description: "上げた", schema: v.object({ avatarUrl: AvatarUrl }) },
      400: { description: "画像が壊れている", schema: ErrorBody },
      401: errors.unauthorized,
      403: errors.banned,
      404: userGone,
      413: { description: "大きすぎる", schema: ErrorBody },
      415: { description: "JPEG・PNG・WebP ではない", schema: ErrorBody },
      429: errors.rateLimited,
      503: { description: "画像の置き場が使えない", schema: ErrorBody },
    },
  },
  removeAvatar: {
    summary: "プロフィール画像を外す",
    description: "上げた画像があれば消す (Google の写真があればそれに戻る)。無ければ Google の写真を隠す。",
    tags: ACCOUNT,
    responses: {
      200: { description: "外したあとに出す画像 (無ければ null)", schema: v.object({ avatarUrl: AvatarUrl }) },
      401: errors.unauthorized,
    },
  },
  avatarFile: {
    summary: "プロフィール画像の中身",
    description: "いま誰かが使っている画像だけ返す。Content-Type は image/jpeg・image/png・image/webp。",
    tags: ACCOUNT,
    params: { file: { description: "16 文字の名前と拡張子 (jpg・png・webp)" } },
    responses: {
      200: { description: "画像", contentType: "image/*" },
      404: { description: "画像が無い", schema: ErrorBody },
    },
  },
  removeUserAvatar: {
    summary: "ユーザーのプロフィール画像を消す (運営だけ)",
    description: "上げた画像を消し、Google の写真も隠す。",
    tags: ["運営"],
    responses: {
      200: { description: "消したか、隠したか", schema: v.object({ removed: v.boolean() }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.adminOnly,
    },
  },
  feedback: {
    summary: "自分の編集・投稿への手応え",
    description: "編集への Good、公開された歌詞、自分が入れたセトリの先週の閲覧数。時刻は epoch ミリ秒。",
    tags: ACCOUNT,
    auth: "required",
    query: { since: { description: "この時刻 (epoch ミリ秒) より後を新着と数える", schema: v.string() } },
    responses: {
      200: {
        description: "手応え",
        schema: v.object({
          goods: v.array(
            v.object({
              batchId: v.number(),
              summary: v.nullable(v.string()),
              recordType: v.nullable(v.string()),
              recordName: v.nullable(v.string()),
              goodCount: v.number(),
              newGoodCount: v.number(),
              latestGoodAt: v.number(),
            })
          ),
          newGoodTotal: v.number(),
          lyrics: v.object({
            published: v.array(
              v.object({ songId: v.string(), publishedAt: v.number(), isNew: v.boolean(), likeCount: v.number() })
            ),
            newPublishedCount: v.number(),
            likeTotal: v.number(),
          }),
          setlistReach: v.object({ week: v.string(), viewers: v.number(), shows: v.number() }),
        }),
      },
      401: errors.unauthorized,
    },
  },
  creditOptIn: {
    summary: "公演の奥付に名前を載せるかを決める",
    tags: ACCOUNT,
    auth: "required",
    body: v.object({ credit_opt_in: v.boolean() }),
    responses: {
      200: { description: "決めた", schema: v.object({ creditOptIn: v.boolean() }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: userGone,
      429: errors.rateLimited,
    },
  },
  showViews: {
    summary: "公演ページを見たことを送る",
    description: "同じ端末・同じ週の重複は端末が畳む。",
    tags: ["公演"],
    headers: { "X-Device-Id": { description: "端末 ID", required: true } },
    body: v.object({ show_ids: v.pipe(v.array(v.string()), v.minLength(1), v.maxLength(3)) }),
    responses: {
      200: { description: "数えた", schema: v.object({ ok: v.literal(true), week: v.string(), counted: v.number() }) },
      400: errors.badRequest,
      429: errors.ipLimited,
    },
  },
  showCredits: {
    summary: "公演の奥付 (セトリ・歌唱者を入れた人)",
    description: "名前は載せると選んだ人だけ (役割ごとに 12 人まで)。10 分キャッシュする。",
    tags: ["公演"],
    responses: {
      200: {
        description: "奥付",
        schema: v.object({ showId: v.string(), setlist: CreditRole, performers: CreditRole }),
      },
      400: errors.badRequest,
    },
  },
  syncMarks: {
    summary: "自分の記録 (参加・お気に入り・担当など) を同期する",
    description:
      "changes を入れ (同じ鍵は updatedAt の新しい方が勝つ)、since より後に変わった行を返す。next があれば同じ since と page=next でもう一度呼び、無くなったら cursor を次の since にする。",
    tags: MY_DATA,
    auth: "required",
    body: v.object({
      since: v.optional(v.nullable(v.number())),
      page: v.optional(v.nullable(v.string())),
      changes: v.optional(
        v.nullable(
          v.pipe(v.array(v.object({ ...Mark, textValue: v.optional(v.nullable(v.pipe(v.string(), v.maxLength(4000)))) })), v.maxLength(500))
        )
      ),
    }),
    responses: {
      200: {
        description: "変わった行",
        schema: v.object({
          account: v.string(),
          marks: v.array(v.object({ ...Mark, textValue: v.optional(v.string()) })),
          next: v.nullable(v.string()),
          cursor: v.nullable(v.number()),
        }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      429: errors.rateLimited,
    },
  },
  createTransfer: {
    summary: "引き継ぎコードを発行する",
    description: "端末のデータ (文字列、200,000 文字まで) を 24 時間預かる。",
    tags: MY_DATA,
    body: v.object({ payload: v.pipe(v.string(), v.maxLength(200_000)) }),
    responses: {
      201: { description: "発行した", schema: v.object({ code: v.string(), expiresAt: v.string() }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      429: errors.rateLimited,
      500: { description: "コードを作れなかった", schema: ErrorBody },
    },
  },
  fetchTransfer: {
    summary: "引き継ぎコードでデータを受け取る",
    description: "受け取ると同時にサーバーから消す (1 回だけ)。",
    tags: MY_DATA,
    auth: "required",
    responses: {
      200: { description: "預けたデータ", schema: v.object({ payload: v.string(), createdAt: v.string() }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: { description: "コードが無い、または期限切れ", schema: ErrorBody },
      429: errors.rateLimited,
    },
  },
  discordLink: {
    summary: "Discord との連携を始める",
    description: "ブラウザで開く Discord の認可画面の URL を返す (10 分有効)。",
    tags: DISCORD,
    responses: {
      200: { description: "認可画面の URL", schema: v.object({ url: v.string() }) },
      401: errors.unauthorized,
      403: errors.banned,
      429: errors.rateLimited,
      503: notConfigured,
    },
  },
  discordCallback: {
    summary: "Discord の認可からの戻り (ブラウザ)",
    description: "サーバーに参加させ、条件を満たしていればロールを付ける。code が無ければキャンセルの画面。",
    tags: DISCORD,
    query: {
      state: { description: "連携を始めたときの印", schema: v.string() },
      code: { description: "Discord の認可コード", schema: v.string() },
    },
    responses: {
      200: page,
      400: { ...page, description: "期限切れの画面 (HTML)" },
      502: { ...page, description: "Discord につながらない・参加かロールの付与に失敗した画面 (HTML)" },
      503: { ...page, description: "受け付けていない画面 (HTML)" },
    },
  },
  discordInteractions: {
    summary: "Discord のスラッシュコマンドを受ける (Discord が呼ぶ)",
    description: "PING (type 1) には type 1、コマンドには本人だけに見える返事 (type 4) を返す。",
    tags: DISCORD,
    headers: {
      "X-Signature-Ed25519": { description: "Discord の署名", required: true },
      "X-Signature-Timestamp": { description: "署名の時刻", required: true },
    },
    body: v.looseObject({ type: v.number() }),
    responses: {
      200: {
        description: "返事",
        schema: v.object({
          type: v.picklist([1, 4]),
          data: v.optional(
            v.object({ content: v.string(), flags: v.number(), components: v.optional(v.array(v.looseObject({}))) })
          ),
        }),
      },
      400: errors.badRequest,
      401: { description: "署名が不正", schema: ErrorBody },
      503: notConfigured,
    },
  },
  githubCallback: {
    summary: "GitHub の認可からの戻り (ブラウザ)",
    description: "マージされた PR があれば、Discord の「コントリビューター」ロールを付ける。",
    tags: DISCORD,
    query: {
      state: { description: "申請したときの印", schema: v.string() },
      code: { description: "GitHub の認可コード", schema: v.string() },
    },
    responses: {
      200: page,
      400: { ...page, description: "期限切れの画面 (HTML)" },
      502: { ...page, description: "GitHub で確かめられない・ロールの付与に失敗した画面 (HTML)" },
      503: { ...page, description: "受け付けていない画面 (HTML)" },
    },
  },
} satisfies Record<string, RouteDoc>;
