// routes/community_doc.ts — プレイリスト・お気に入り・ペンライト・再生回数・曲詳細・札・
// お題のひとことと評価・ガチャ・Apple Music のルートの説明 (OpenAPI)。
// 実装は community_playlists.ts・device_aggregates.ts・plays.ts・song_detail.ts・cards.ts・
// poll_comments.ts・poll_reports.ts・gacha.ts・music_token.ts・music_auth.ts。

import * as v from "valibot";
import { ErrorBody, errors, type RouteDoc } from "../route_doc";
import { Lyrics } from "./lyrics_doc";
import { EntityTags, SimilarSongRow } from "./tags_doc";

const PLAYLISTS = ["プレイリスト"];
const SONGS = ["曲"];
const PENLIGHT = ["ペンライト"];
const POLLS = ["お題のひとこと・評価"];
const GACHA = ["ポイント・ガチャ"];
const MUSIC = ["Apple Music"];
const ADMIN = ["運営"];

const nullableString = v.nullable(v.string());
const deviceHeader = { "X-Device-Id": { description: "端末 ID。付けると、この端末の分も返す" } };

// ---- プレイリスト ----

const playlist = {
  id: v.string(),
  title: v.string(),
  description: nullableString,
  songIds: v.array(v.string()),
  songCount: v.number(),
  createdAt: v.string(),
  updatedAt: v.string(),
};
const MyPlaylist = v.object({ ...playlist, isOwn: v.boolean() });
const PlaylistInput = v.object({
  title: v.pipe(v.string(), v.maxLength(40)),
  description: v.optional(v.nullable(v.pipe(v.string(), v.maxLength(200)))),
  songIds: v.pipe(v.array(v.string()), v.minLength(1), v.maxLength(200)),
});
const noPlaylist = { description: "プレイリストが無い", schema: ErrorBody };

// ---- ペンライト ----

const PenlightVotes = v.object({
  top_sets: v.array(v.object({ key: v.string(), colors: v.array(v.string()), count: v.number() })),
  total_votes: v.number(),
  my_vote: v.nullable(v.object({ color_set_key: v.string(), colors: v.array(v.string()) })),
});

// ---- お題のひとこと・評価 ----

const Comment = v.object({
  id: v.string(),
  body: v.string(),
  /** 途中の順位を伏せるお題の受付中は null。 */
  entityId: nullableString,
  author: v.object({ name: v.string(), publicId: nullableString }),
  likeCount: v.number(),
  status: v.picklist(["published", "pending", "hidden", "withdrawn", "removed"]),
  createdAt: v.number(),
  edited: v.boolean(),
});
const noPoll = { description: "お題が無い", schema: ErrorBody };
const noComment = { description: "ひとことが無い", schema: ErrorBody };
const commentLike = { description: "今の状態と人数", schema: v.object({ liked: v.boolean(), likeCount: v.number() }) };
const commentLikeErrors = {
  400: { description: "自分のひとことには付けられない", schema: ErrorBody },
  401: errors.unauthorized,
  403: errors.banned,
  404: noComment,
  429: errors.rateLimited,
};
const CommentStatus = v.picklist(["published", "hidden", "removed"]);
const PollStatus = v.picklist(["active", "hidden", "removed"]);

// ---- ガチャ ----

const ItemKind = v.picklist(["song", "idol", "unit", "event"]);
const Rarity = v.picklist(["N", "R", "SR", "SSR", "UR"]);
const Stage = v.picklist(["white", "gold", "rainbow"]);
const GachaPool = v.picklist(["765as", "876", "961", "cg", "ml", "sidem", "sc", "gakuen", "song"]);
const DrawnItem = v.object({
  kind: ItemKind,
  id: v.string(),
  title: v.string(),
  brand: nullableString,
  brandId: nullableString,
  color: nullableString,
  rarity: Rarity,
  from: v.nullable(Rarity),
  isNew: v.boolean(),
  count: v.number(),
  promotedFrom: v.nullable(Rarity),
  pickId: nullableString,
  previewSongId: nullableString,
});
const Pick = v.object({ id: v.string(), brand: nullableString, kind: ItemKind, itemId: v.string(), title: v.string() });
const Title = v.object({
  kind: ItemKind,
  id: v.string(),
  rarity: Rarity,
  title: v.string(),
  brandId: nullableString,
  color: nullableString,
  count: v.number(),
  firstDrawnAt: v.string(),
});
const gachaUnavailable = { description: "ガチャが使えない、または混み合っている", schema: ErrorBody };

// ---- Apple Music ----

const Code = { description: "受け渡しのコード", schema: v.string(), required: true };
const ownDevice = { "X-Device-Id": { description: "端末 ID (始めた端末だけが受け取れる)", required: true } };
const expired = { description: "コードの期限 (10 分) が切れた", schema: ErrorBody };
const unknownCode = { description: "知らないコード", schema: ErrorBody };

export const communityDocs = {
  playlists: {
    summary: "公開されたプレイリストの一覧",
    description: "新しい順。songIds は先頭の 4 曲だけ。5 分キャッシュする。",
    tags: PLAYLISTS,
    query: {
      limit: { description: "件数 (既定 30、上限 50)", schema: v.string() },
      before: { description: "続きの位置 (直前の応答の next)", schema: v.string() },
    },
    responses: {
      200: { description: "一覧", schema: v.object({ playlists: v.array(v.object(playlist)), next: nullableString }) },
    },
  },
  myPlaylists: {
    summary: "自分が公開したプレイリスト",
    tags: PLAYLISTS,
    responses: {
      200: { description: "一覧 (全曲つき)", schema: v.object({ playlists: v.array(MyPlaylist) }) },
      401: errors.unauthorized,
    },
  },
  createPlaylist: {
    summary: "プレイリストを公開する",
    tags: PLAYLISTS,
    body: PlaylistInput,
    responses: {
      201: { description: "公開した", schema: MyPlaylist },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      429: errors.rateLimited,
    },
  },
  playlist: {
    summary: "プレイリストを 1 つ読む",
    description: "5 分キャッシュする。",
    tags: PLAYLISTS,
    responses: { 200: { description: "全曲つき", schema: v.object(playlist) }, 400: errors.badRequest, 404: noPlaylist },
  },
  updatePlaylist: {
    summary: "自分のプレイリストを直す",
    tags: PLAYLISTS,
    auth: "required",
    body: PlaylistInput,
    responses: {
      200: { description: "直した", schema: MyPlaylist },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: { description: "プレイリストが無い、または自分のものではない", schema: ErrorBody },
      429: errors.rateLimited,
    },
  },
  removePlaylist: {
    summary: "プレイリストを取り下げる (本人か運営)",
    tags: PLAYLISTS,
    auth: "required",
    responses: {
      200: { description: "取り下げた", schema: v.object({ id: v.string(), status: v.literal("removed") }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: { description: "本人でも運営でもない", schema: ErrorBody },
      404: noPlaylist,
    },
  },
  toggleFavorite: {
    summary: "曲のお気に入りを数に入れる・外す",
    tags: SONGS,
    body: v.object({ song_id: v.string(), value: v.boolean() }),
    responses: {
      200: { description: "今の数", schema: v.object({ song_id: v.string(), count: v.number() }) },
      400: errors.badRequest,
      429: errors.ipLimited,
    },
  },
  favoriteRanking: {
    summary: "お気に入りの多い曲",
    description: "60 秒キャッシュする。",
    tags: SONGS,
    query: {
      limit: { description: "件数 (既定 200、上限 1000)", schema: v.string() },
      offset: { description: "読み飛ばす件数", schema: v.string() },
    },
    responses: {
      200: { description: "多い順", schema: v.array(v.object({ song_id: v.string(), count: v.number() })) },
    },
  },
  songStats: {
    summary: "全曲のお気に入り・再生回数",
    description: "week は集計中の週の月曜 (日本時間)。再生の無い曲に週の数は付かない。30 分キャッシュする。",
    tags: SONGS,
    responses: {
      200: {
        description: "曲ごとの数",
        schema: v.object({
          generated_at: v.number(),
          plays_since: v.string(),
          songs: v.array(
            v.object({
              song_id: v.string(),
              favorites: v.number(),
              preview: v.number(),
              full: v.number(),
              week: v.optional(v.string()),
              week_preview: v.optional(v.number()),
              week_full: v.optional(v.number()),
              prev_week_preview: v.optional(v.number()),
              prev_week_full: v.optional(v.number()),
            })
          ),
        }),
      },
    },
  },
  addPlays: {
    summary: "端末が貯めた再生回数を足す",
    tags: SONGS,
    body: v.object({
      plays: v.pipe(
        v.array(v.object({ song_id: v.string(), preview: v.optional(v.number()), full: v.optional(v.number()) })),
        v.minLength(1),
        v.maxLength(500)
      ),
    }),
    responses: {
      200: { description: "足した曲の数", schema: v.object({ accepted: v.number() }) },
      400: errors.badRequest,
      429: { description: "IP の枠か、端末の日次の枠が尽きた", schema: errors.limited.schema },
    },
  },
  songDetail: {
    summary: "曲詳細をまとめて読む (タグ・似ている曲・ペンライト・数・歌詞)",
    description:
      "引けなかった部分は null。歌詞はログインしているときだけ返し、IP の枠が尽きていれば null。",
    tags: SONGS,
    auth: "optional",
    headers: deviceHeader,
    query: { similar_limit: { description: "似ている曲の件数 (既定 50、上限 50)", schema: v.string() } },
    responses: {
      200: {
        description: "曲詳細",
        schema: v.object({
          songId: v.string(),
          tags: v.nullable(EntityTags),
          similar: v.nullable(v.object({ song_id: v.string(), songs: v.array(SimilarSongRow) })),
          penlight: v.nullable(PenlightVotes),
          counts: v.nullable(
            v.object({ favorites: v.number(), preview: v.number(), full: v.number(), plays_since: v.string() })
          ),
          lyrics: v.nullable(Lyrics),
        }),
      },
      400: errors.badRequest,
    },
  },
  cards: {
    summary: "曲・アイドル・ユニット・ライブ・公演の札",
    description: "見つからないものは返さない。中身は種類ごとに違う。5 分キャッシュする。",
    tags: ["札"],
    query: {
      keys: {
        description: "「種類:id」をカンマ区切りで 100 件まで。種類は song・idol・unit・event・show",
        schema: v.string(),
        required: true,
      },
    },
    responses: {
      200: {
        description: "「種類:id」ごとの札",
        schema: v.object({
          cards: v.record(
            v.string(),
            v.looseObject({
              kind: v.string(),
              id: v.string(),
              title: v.string(),
              path: v.string(),
              brand: v.optional(nullableString),
              color: v.optional(nullableString),
              themeKey: v.optional(v.string()),
              artworkUrl: v.optional(nullableString),
            })
          ),
        }),
      },
      400: errors.badRequest,
    },
  },
  penlightPalette: {
    summary: "ペンライトの色の一覧",
    description: "1 時間キャッシュする。",
    tags: PENLIGHT,
    responses: {
      200: {
        description: "色",
        schema: v.array(
          v.object({ color_hex: v.string(), name: v.string(), sort_order: v.number(), note: nullableString })
        ),
      },
    },
  },
  penlightVotes: {
    summary: "曲のペンライトの色の集計",
    description: "多い順に 5 組まで。",
    tags: PENLIGHT,
    headers: deviceHeader,
    responses: { 200: { description: "集計", schema: PenlightVotes }, 400: errors.badRequest },
  },
  votePenlight: {
    summary: "曲のペンライトの色に投票する",
    description: "1 端末 1 曲に 1 組。前の投票は置き換える。",
    tags: PENLIGHT,
    body: v.object({ song_id: v.string(), colors: v.pipe(v.array(v.string()), v.minLength(1)) }),
    responses: {
      200: {
        description: "投票した組と、その票数",
        schema: v.object({ song_id: v.string(), color_set_key: v.string(), count: v.number() }),
      },
      400: errors.badRequest,
      429: errors.ipLimited,
    },
  },
  unvotePenlight: {
    summary: "ペンライトの色の投票を取り消す",
    tags: PENLIGHT,
    query: { song_id: { description: "曲の id", schema: v.string(), required: true } },
    responses: {
      200: {
        description: "取り消した (投票していなければ cancelled: false)",
        schema: v.object({ song_id: v.string(), cancelled: v.boolean() }),
      },
      400: errors.badRequest,
      429: errors.ipLimited,
    },
  },
  comments: {
    summary: "お題のひとことの一覧",
    description: "通報で隠したものも status: hidden で返す。60 秒キャッシュする。",
    tags: POLLS,
    query: {
      sort: { description: "popular (♥ の多い順、既定)・latest (新しい順)", schema: v.string() },
      limit: { description: "件数 (既定 20、上限 50)", schema: v.string() },
      offset: { description: "読み飛ばす件数", schema: v.string() },
      entityId: { description: "投票先で絞る。途中の順位を伏せるお題の受付中は空を返す", schema: v.string() },
    },
    responses: {
      200: {
        description: "一覧。total は隠したものを除く数",
        schema: v.object({ comments: v.array(Comment), total: v.number(), nextOffset: v.nullable(v.number()) }),
      },
      400: errors.badRequest,
      404: noPoll,
    },
  },
  topComments: {
    summary: "投票先ごとの ♥ の多いひとこと",
    description: "投票先ごとに 3 件までと件数。途中の順位を伏せるお題の受付中は hidden: true で空。60 秒キャッシュする。",
    tags: POLLS,
    responses: {
      200: {
        description: "投票先ごとのひとこと",
        schema: v.object({
          hidden: v.boolean(),
          groups: v.array(v.object({ entityId: v.string(), total: v.number(), comments: v.array(Comment) })),
        }),
      },
      400: errors.badRequest,
      404: noPoll,
    },
  },
  myComment: {
    summary: "お題のひとことに対する自分の状態",
    tags: POLLS,
    auth: "required",
    responses: {
      200: {
        description: "自分のひとこと・♥・通報・投票先・書けるか",
        schema: v.object({
          comment: v.nullable(Comment),
          likedIds: v.array(v.string()),
          reportedIds: v.array(v.string()),
          /** Bad ボタンで付けたもの (reportedIds にも入る)。 */
          badIds: v.array(v.string()),
          votedEntityIds: v.array(v.string()),
          canWrite: v.picklist(["ok", "not_voted", "new_account", "closed", "removed"]),
        }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      404: noPoll,
    },
  },
  putComment: {
    summary: "お題にひとことを書く・直す",
    description: "1 つのお題に 1 つ。140 文字・4 行まで。注意語があれば確認待ち (status: pending) になる。",
    tags: POLLS,
    auth: "required",
    body: v.object({ body: v.string(), entityId: v.optional(v.string()) }),
    responses: {
      200: { description: "直した", schema: v.object({ comment: v.nullable(Comment) }) },
      201: { description: "書いた", schema: v.object({ comment: v.nullable(Comment) }) },
      400: { description: "本文か投票先が不正", schema: v.object({ error: v.string(), code: v.optional(v.string()) }) },
      401: errors.unauthorized,
      403: errors.banned,
      404: noPoll,
      409: {
        description: "書けない (code に理由)",
        schema: v.object({ error: v.string(), code: v.picklist(["not_voted", "new_account", "closed", "removed"]) }),
      },
      422: {
        description: "使えない言葉がある",
        schema: v.object({ error: v.string(), code: v.string(), word: v.string() }),
      },
      429: {
        description: "続けて書くまで 30 秒待つ (retryAfter は残りの秒)、または日次の枠が尽きた",
        schema: v.union([
          errors.rateLimited.schema,
          v.object({ error: v.string(), code: v.literal("cooldown"), retryAfter: v.number() }),
        ]),
      },
    },
  },
  withdrawComment: {
    summary: "自分のひとことを取り下げる",
    tags: POLLS,
    auth: "required",
    responses: {
      200: { description: "取り下げた (無ければ withdrawn: false)", schema: v.object({ withdrawn: v.boolean() }) },
      400: errors.badRequest,
      401: errors.unauthorized,
    },
  },
  likeComment: {
    summary: "ひとことに ♥ を付ける",
    tags: POLLS,
    auth: "required",
    responses: { 200: commentLike, ...commentLikeErrors },
  },
  unlikeComment: {
    summary: "ひとことの ♥ を外す",
    tags: POLLS,
    auth: "required",
    responses: { 200: commentLike, ...commentLikeErrors },
  },
  reportComment: {
    summary: "ひとことを通報する",
    description:
      "通報と ♥ の差が 3 + (投票した人数 ÷ 20) 以上で自動で隠す。アプリの Bad は reason: bad。2 回目からは数えない。detail は 300 文字で切る。",
    tags: POLLS,
    auth: "required",
    body: v.object({
      reason: v.picklist(["rivalry", "abuse", "spoiler", "spam", "other", "bad"]),
      detail: v.optional(v.string()),
    }),
    responses: {
      200: { description: "通報した", schema: v.object({ reported: v.literal(true) }) },
      ...commentLikeErrors,
      400: { description: "理由が不正、または自分のひとこと", schema: ErrorBody },
    },
  },
  undoBadComment: {
    summary: "ひとことに付けた自分の Bad を取り消す",
    description: "理由つきの通報は取り消さない。自動で隠れたものは戻らない。",
    tags: POLLS,
    auth: "required",
    responses: {
      200: { description: "取り消した", schema: v.object({ reported: v.literal(false) }) },
      ...commentLikeErrors,
    },
  },
  moderateComment: {
    summary: "ひとことを通す・隠す・消す (運営だけ)",
    tags: ADMIN,
    auth: "required",
    body: v.object({ status: CommentStatus }),
    responses: {
      200: { description: "変えた", schema: v.object({ id: v.string(), status: CommentStatus }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.adminOnly,
      404: noComment,
    },
  },
  reportPoll: {
    summary: "お題を通報する",
    description: "通報が 3 件以上で、投票した人数の 10% 以上なら自動で隠す。detail は 300 文字で切る。",
    tags: POLLS,
    auth: "required",
    body: v.object({
      reason: v.picklist(["rivalry", "abuse", "inappropriate", "spoiler", "spam", "other"]),
      detail: v.optional(v.string()),
    }),
    responses: {
      200: {
        description: "通報した。hidden はお題が隠れているか",
        schema: v.object({ reported: v.literal(true), hidden: v.boolean() }),
      },
      400: { description: "理由が不正、または自分のお題", schema: ErrorBody },
      401: errors.unauthorized,
      403: errors.banned,
      404: noPoll,
      429: errors.rateLimited,
    },
  },
  ratePoll: {
    summary: "お題に Good / Bad を付ける・外す",
    description: "どちらか片方。null で外す。Bad は通報 1 件と数える。",
    tags: POLLS,
    auth: "required",
    body: v.object({ rating: v.nullable(v.picklist(["good", "bad"])) }),
    responses: {
      200: {
        description: "今の評価。hidden はお題が隠れたか",
        schema: v.object({ rating: v.nullable(v.picklist(["good", "bad"])), hidden: v.boolean() }),
      },
      400: { description: "値が不正、または自分のお題", schema: ErrorBody },
      401: errors.unauthorized,
      403: errors.banned,
      404: noPoll,
      429: errors.rateLimited,
    },
  },
  moderatePoll: {
    summary: "お題を戻す・隠す・消す (運営だけ)",
    tags: ADMIN,
    auth: "required",
    body: v.object({ status: PollStatus }),
    responses: {
      200: { description: "変えた", schema: v.object({ id: v.string(), status: PollStatus }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.adminOnly,
      404: noPoll,
    },
  },
  markPollXPosted: {
    summary: "お題の結果を X に投稿した印を付ける・外す (運営だけ)",
    tags: ADMIN,
    auth: "required",
    body: v.object({ posted: v.boolean() }),
    responses: {
      200: {
        description: "今の印。x_posted_at は投稿済みにした日時 (epoch 秒)、外したら null",
        schema: v.object({ id: v.string(), x_posted_at: v.nullable(v.number()) }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.adminOnly,
      404: noPoll,
    },
  },
  points: {
    summary: "自分の P ポイントと、ポイントのつき方",
    tags: GACHA,
    auth: "required",
    responses: {
      200: {
        description: "残高・今日の分・ガチャの値段・まだ選んでいない SSR",
        schema: v.object({
          balance: v.number(),
          today: v.number(),
          dailyCap: v.number(),
          /** 前の版のアプリ向け。いつも false。 */
          firstDrawFree: v.boolean(),
          cost: v.object({ all: v.number(), brand: v.number(), song: v.number() }),
          dailyFree: v.object({ count: v.number(), available: v.boolean() }),
          picks: v.array(Pick),
          rules: v.array(v.object({ kind: v.string(), points: v.number(), dailyCap: v.nullable(v.number()) })),
        }),
      },
      401: errors.unauthorized,
    },
  },
  draw: {
    summary: "称号ガチャを引く",
    description: "brand を省くと全ブランド。song は全ブランドの曲だけ。全ブランドの 10 連は 1 日 1 回無料。",
    tags: GACHA,
    auth: "required",
    body: v.object({ count: v.picklist([1, 10]), brand: v.optional(v.nullable(GachaPool)) }),
    responses: {
      201: {
        description: "引いた",
        schema: v.object({
          draw: v.object({ id: v.string(), cost: v.number(), balance: v.number() }),
          effect: v.object({
            cue: Stage,
            closeups: v.array(Stage),
            puchun: v.boolean(),
            urBrand: nullableString,
          }),
          items: v.array(DrawnItem),
        }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      409: {
        description: "ポイントが足りない、または全部 UR になった",
        schema: v.object({ error: v.picklist(["not_enough_points", "all_ur"]), balance: v.number(), cost: v.number() }),
      },
      429: errors.rateLimited,
      503: gachaUnavailable,
    },
  },
  pick: {
    summary: "好きな SSR を 1 つもらう",
    description: "UR がもう一度出たときの pickId を使う。",
    tags: GACHA,
    auth: "required",
    body: v.object({ pickId: v.string(), kind: ItemKind, id: v.string() }),
    responses: {
      201: { description: "もらった称号と、残りの選べる SSR", schema: v.object({ item: DrawnItem, picks: v.array(Pick) }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: { description: "pickId が無い、またはこのガチャに入っていない", schema: ErrorBody },
      409: { description: "もう SSR 以上を持っている", schema: v.object({ error: v.literal("already_ssr") }) },
      429: errors.rateLimited,
      503: gachaUnavailable,
    },
  },
  titles: {
    summary: "持っている称号と、付けている称号",
    tags: GACHA,
    auth: "required",
    responses: {
      200: { description: "称号", schema: v.object({ titles: v.array(Title), worn: v.nullable(Title) }) },
      401: errors.unauthorized,
    },
  },
  wearTitle: {
    summary: "P 名刺に称号を付ける・外す",
    description: "kind を null にすると外す。",
    tags: GACHA,
    auth: "required",
    body: v.union([v.object({ kind: ItemKind, id: v.string(), rarity: Rarity }), v.object({ kind: v.null() })]),
    responses: {
      200: { description: "付けている称号", schema: v.object({ worn: v.nullable(Title) }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: { description: "持っていない称号", schema: ErrorBody },
      429: errors.rateLimited,
    },
  },
  musicToken: {
    summary: "Apple Music の開発者トークン",
    description: "expiresIn は残りの秒。60 秒キャッシュする。",
    tags: MUSIC,
    responses: {
      200: { description: "トークン", schema: v.object({ token: v.string(), expiresIn: v.number() }) },
      429: errors.ipLimited,
      503: { description: "サーバーの設定が無い", schema: ErrorBody },
    },
  },
  musicAuthPage: {
    summary: "Apple Music のサインインの画面 (ブラウザ)",
    tags: MUSIC,
    query: { code: Code },
    responses: { 200: { description: "画面 (HTML)", contentType: "text/html" }, 400: errors.badRequest },
  },
  musicAuthStart: {
    summary: "Apple Music のサインインを始める",
    description: "返した code を付けて GET /music-auth をブラウザで開く。",
    tags: MUSIC,
    headers: ownDevice,
    responses: {
      200: { description: "受け渡しのコード", schema: v.object({ code: v.string() }) },
      400: errors.badRequest,
      429: errors.ipLimited,
    },
  },
  musicAuthDeposit: {
    summary: "サインインで得たトークンを預ける (サインインの画面が呼ぶ)",
    tags: MUSIC,
    body: v.object({ code: v.string(), token: v.string() }),
    responses: {
      200: { description: "預けた", schema: v.object({ ok: v.literal(true) }) },
      400: errors.badRequest,
      404: unknownCode,
      409: { description: "別のトークンが預けてある", schema: ErrorBody },
      410: expired,
      429: errors.ipLimited,
    },
  },
  musicAuthTake: {
    summary: "預けたトークンを受け取る",
    description: "受け取るとサーバーから消える。まだ預けられていなければ ready: false。",
    tags: MUSIC,
    headers: ownDevice,
    query: { code: Code },
    responses: {
      200: { description: "トークン", schema: v.object({ ready: v.boolean(), token: v.optional(v.string()) }) },
      400: errors.badRequest,
      404: unknownCode,
      410: expired,
      429: errors.ipLimited,
    },
  },
} satisfies Record<string, RouteDoc>;
