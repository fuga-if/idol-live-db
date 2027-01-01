// routes/lyrics_doc.ts — 歌詞・コールガイドのルートの説明 (OpenAPI)。
// 実装は lyrics.ts・calls.ts・timings.ts・parts.ts・lyric_likes.ts・lyric_structure.ts・
// lyric_submissions.ts・lyric_annotations.ts。位置 (start・end・at) は Unicode スカラー単位。

import * as v from "valibot";
import { ErrorBody, errors, type RouteDoc } from "../route_doc";

const TAGS = ["歌詞・コール"];
const ADMIN = ["歌詞の運営"];

const nullableNumber = v.nullable(v.number());
const nullableString = v.nullable(v.string());
const Status = v.picklist(["draft", "published"]);
const LineKind = v.picklist(["lyric", "marker", "blank"]);
const Clap = v.picklist(["back_beat", "four_on_floor", "ppph", "none"]);
const Emphasis = v.picklist(["normal", "optional", "performer_request"]);
const Timing = v.picklist(["over", "after"]);
const Penlight = v.object({ color: nullableString, note: v.optional(v.string()) });
const PartBreak = v.object({ at: v.number(), singers: v.array(v.string()) });

const Call = v.object({
  id: v.string(),
  start: v.number(),
  end: v.number(),
  anchorText: v.string(),
  text: v.string(),
  emphasis: Emphasis,
  timing: Timing,
  /** 歌詞が変わって位置がずれた印。ずれていなければ無い。 */
  stale: v.optional(v.boolean()),
  startMs: v.optional(nullableNumber),
  kind: v.optional(v.literal("penlight")),
  penlight: v.optional(Penlight),
});

const payload = {
  songId: v.string(),
  source: nullableString,
  /** epoch 秒。 */
  updatedAt: v.number(),
  lines: v.array(
    v.object({
      id: v.string(),
      ord: v.number(),
      kind: LineKind,
      text: v.string(),
      section: nullableString,
      startMs: nullableNumber,
      clap: v.nullable(Clap),
      calls: v.array(Call),
      likeCount: v.number(),
      layer: v.nullable(v.picklist(["overlay", "main"])),
      singers: v.array(v.string()),
      partBreaks: v.array(PartBreak),
    })
  ),
  status: Status,
};
/** 書き込みの応答 (保存したあとの歌詞)。 */
const Saved = v.object(payload);
/** 読み取りの応答。submittedBy は歌詞を入力した人の奥付。 */
export const Lyrics = v.object({ ...payload, submittedBy: v.object({ names: v.array(v.string()), total: v.number() }) });

const noLyrics = { description: "歌詞が無い (未公開を含む)", schema: ErrorBody };
const lineLikes = {
  description: "今の状態と人数",
  schema: v.object({ songId: v.string(), lineId: v.string(), liked: v.boolean(), likeCount: v.number() }),
};
const writeErrors = {
  400: errors.badRequest,
  401: errors.unauthorized,
  403: errors.banned,
  404: noLyrics,
  429: errors.rateLimited,
};
const operatorOnly = { description: "運営でも運用者トークンでもない", schema: ErrorBody };
const pageBody = { after: v.optional(v.string()), limit: v.optional(v.number()) };
const Submission = v.object({ agreed_to_guideline: v.literal(true), text: v.string() });

export const lyricsDocs = {
  search: {
    summary: "歌詞を検索する",
    description: "一致した曲ごとに、一致した所の前後だけを返す。空白は AND。IP の枠を使う。",
    tags: TAGS,
    query: { q: { description: "検索の言葉", schema: v.string(), required: true } },
    responses: {
      200: {
        description: "一致した曲",
        schema: v.object({
          query: v.string(),
          hits: v.array(
            v.object({
              songId: v.string(),
              snippets: v.array(v.object({ snippet: v.string(), matchStart: v.number(), matchLength: v.number() })),
            })
          ),
        }),
      },
      400: errors.badRequest,
      429: errors.ipLimited,
    },
  },
  published: {
    summary: "歌詞を公開している曲の id",
    description: "30 分キャッシュする。",
    tags: TAGS,
    responses: { 200: { description: "曲の id", schema: v.object({ songIds: v.array(v.string()) }) } },
  },
  annotations: {
    summary: "コール・タイミング・パート分けのある曲",
    description: "曲の id の順。10 分キャッシュする。",
    tags: TAGS,
    query: {
      after: { description: "続きの位置 (直前の応答の next)", schema: v.string() },
      limit: { description: "件数 (既定 1000、上限 2000)", schema: v.string() },
    },
    responses: {
      200: {
        description: "曲ごとの有無",
        schema: v.object({
          songs: v.array(
            v.object({ songId: v.string(), calls: v.boolean(), timings: v.boolean(), parts: v.boolean() })
          ),
          next: nullableString,
        }),
      },
      400: errors.badRequest,
    },
  },
  get: {
    summary: "曲の歌詞とコールガイド",
    description: "キャッシュしない。IP の枠を使う。未公開の歌詞は運営にだけ返す。",
    tags: TAGS,
    auth: "optional",
    responses: { 200: { description: "歌詞", schema: Lyrics }, 400: errors.badRequest, 404: noLyrics, 429: errors.ipLimited },
  },
  putCalls: {
    summary: "コールガイドを保存する",
    description: "曲全体を置き換える (送らない行のコールは消える)。snake_case のキーも受ける。",
    tags: TAGS,
    auth: "operator",
    body: v.object({
      lines: v.array(
        v.object({
          id: v.string(),
          clap: v.optional(v.nullable(Clap)),
          calls: v.optional(
            v.nullable(
              v.pipe(
                v.array(
                  v.object({
                    id: v.optional(v.string()),
                    start: v.number(),
                    end: v.number(),
                    anchorText: v.optional(v.string()),
                    text: v.optional(v.string()),
                    emphasis: v.optional(v.nullable(Emphasis)),
                    timing: v.optional(v.nullable(Timing)),
                    kind: v.optional(v.nullable(v.picklist(["call", "penlight"]))),
                    penlight: v.optional(v.partial(v.object({ color: nullableString, note: nullableString }))),
                  })
                ),
                v.maxLength(20)
              )
            )
          ),
        })
      ),
    }),
    responses: { 200: { description: "保存したあとの歌詞", schema: Saved }, ...writeErrors },
  },
  callsDashboard: {
    summary: "コールガイドの整備状況",
    description: "時刻は epoch 秒。30 分キャッシュする。",
    tags: TAGS,
    responses: {
      200: {
        description: "整備状況",
        schema: v.object({
          generatedAt: v.number(),
          songsWithCalls: v.array(
            v.object({
              songId: v.string(),
              callLines: v.number(),
              callCount: v.number(),
              updatedAt: v.number(),
              updatedBy: v.string(),
            })
          ),
          recentEdits: v.array(
            v.object({
              id: v.number(),
              songId: v.string(),
              at: v.number(),
              by: v.string(),
              callLinesBefore: v.number(),
              callLinesAfter: v.number(),
              callCountBefore: v.number(),
              callCountAfter: v.number(),
              summary: v.string(),
            })
          ),
          songsWithTimings: v.array(
            v.object({
              songId: v.string(),
              timedLines: v.number(),
              timedCalls: v.number(),
              updatedAt: v.number(),
              updatedBy: v.string(),
            })
          ),
          taggedWithoutCalls: v.array(v.string()),
          callTag: v.nullable(
            v.object({
              tagId: v.string(),
              tagName: v.string(),
              tagged: v.number(),
              withCalls: v.number(),
              withoutLyrics: v.number(),
            })
          ),
        }),
      },
    },
  },
  putTimings: {
    summary: "歌詞の行・コールの再生位置を保存する",
    description:
      "行は曲全体を置き換える (送らない行は記録なしに戻る)。calls を送らなければコールの位置は変えない。start_ms でも受ける。",
    tags: TAGS,
    body: v.object({
      lines: v.array(
        v.object({
          id: v.string(),
          startMs: v.optional(nullableNumber),
          layer: v.optional(v.nullable(v.picklist(["overlay", "main"]))),
        })
      ),
      calls: v.optional(v.nullable(v.array(v.object({ id: v.string(), startMs: v.optional(nullableNumber) })))),
    }),
    responses: {
      200: {
        description: "保存したあとの位置",
        schema: v.object({
          songId: v.string(),
          lines: v.array(v.object({ id: v.string(), startMs: nullableNumber })),
          calls: v.array(v.object({ id: v.string(), startMs: nullableNumber })),
        }),
      },
      ...writeErrors,
    },
  },
  putParts: {
    summary: "パート分け (誰が歌うか) を保存する",
    description: "曲全体を置き換える。breaks を送らない行は、今の区切りを残す。",
    tags: TAGS,
    body: v.object({
      lines: v.array(
        v.object({
          id: v.string(),
          singers: v.pipe(v.array(v.string()), v.maxLength(60)),
          breaks: v.optional(v.nullable(v.pipe(v.array(PartBreak), v.maxLength(30)))),
        })
      ),
    }),
    responses: {
      200: {
        description: "保存したあとのパート",
        schema: v.object({
          songId: v.string(),
          lines: v.array(v.object({ id: v.string(), singers: v.array(v.string()), partBreaks: v.array(PartBreak) })),
        }),
      },
      ...writeErrors,
    },
  },
  likeLine: { summary: "歌詞の行に「ここ好き」を付ける", tags: TAGS, responses: { 200: lineLikes, ...writeErrors } },
  unlikeLine: { summary: "歌詞の行の「ここ好き」を外す", tags: TAGS, responses: { 200: lineLikes, ...writeErrors } },
  structure: {
    summary: "歌詞の行をつなぐ・分ける、ルビを付ける・外す",
    description: "merge は次の行とつなぐ。split・ruby・unruby・rubyBase は at が要る。rubyBase は base も要る。",
    tags: TAGS,
    body: v.object({
      op: v.picklist(["merge", "split", "ruby", "unruby", "rubyBase"]),
      lineId: v.string(),
      joiner: v.optional(v.picklist(["", " ", "　"])),
      at: v.optional(v.number()),
      base: v.optional(nullableNumber),
    }),
    responses: {
      200: { description: "変えた", schema: v.object({ songId: v.string(), lineCount: v.number() }) },
      ...writeErrors,
    },
  },
  submit: {
    summary: "歌詞を投稿する",
    description: "すぐ公開する。歌詞を出せない曲や形の合わないものは預かるだけ (published: false)。8000 文字・400 行まで。",
    tags: TAGS,
    auth: "required",
    body: Submission,
    responses: {
      201: {
        description: "預かった",
        schema: v.object({ id: v.string(), song_id: v.string(), status: v.literal("pending"), published: v.boolean() }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      429: errors.rateLimited,
    },
  },
  editLine: {
    summary: "公開中の歌詞を 1 行だけ直す",
    description: "今と同じ本文なら何もしない (id は null)。",
    tags: TAGS,
    auth: "required",
    body: Submission,
    responses: {
      200: {
        description: "直した",
        schema: v.object({ id: nullableString, song_id: v.string(), line_id: v.string(), published: v.boolean() }),
      },
      ...writeErrors,
      404: { description: "行が無い", schema: ErrorBody },
    },
  },
  report: {
    summary: "歌詞を報告する (転載・誤り・削除の求め)",
    description: "note は 300 文字で切る。",
    tags: TAGS,
    auth: "required",
    body: v.object({ reason: v.picklist(["copied", "wrong", "rights", "other"]), note: v.optional(v.string()) }),
    responses: {
      201: { description: "報告した", schema: v.object({ ok: v.literal(true) }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      429: errors.rateLimited,
      502: { description: "GitHub に書けなかった", schema: ErrorBody },
      503: { description: "サーバーの設定が無い", schema: ErrorBody },
    },
  },
  put: {
    summary: "歌詞を入れる・差し替える",
    description: "コールは受け取らない。続きにあたる行のコールは引き継ぐ。",
    tags: ADMIN,
    auth: "operator",
    body: v.object({
      source: v.optional(nullableString),
      status: Status,
      lines: v.pipe(
        v.array(
          v.object({ kind: v.optional(LineKind), text: v.optional(nullableString), section: v.optional(nullableString) })
        ),
        v.minLength(1),
        v.maxLength(400)
      ),
    }),
    responses: {
      200: { description: "入れたあとの歌詞", schema: Saved },
      400: errors.badRequest,
      401: operatorOnly,
      429: errors.rateLimited,
    },
  },
  setStatus: {
    summary: "歌詞の公開・非公開をまとめて変える",
    tags: ADMIN,
    auth: "operator",
    body: v.object({ song_ids: v.pipe(v.array(v.string()), v.minLength(1), v.maxLength(90)), status: Status }),
    responses: {
      200: {
        description: "変えた数",
        schema: v.object({ status: Status, requested: v.number(), updated: v.number() }),
      },
      400: errors.badRequest,
      401: operatorOnly,
      429: errors.rateLimited,
    },
  },
  quota: {
    summary: "歌詞を掲載している曲の数",
    tags: ADMIN,
    auth: "operator",
    responses: {
      200: {
        description: "許諾番号と曲数",
        schema: v.object({ license: v.string(), published: v.number(), draft: v.number() }),
      },
      401: operatorOnly,
    },
  },
  restore: {
    summary: "歌詞を前の版に戻す",
    tags: ADMIN,
    auth: "operator",
    responses: {
      200: { description: "戻した曲の id", schema: v.object({ restored: v.string() }) },
      400: errors.badRequest,
      401: operatorOnly,
      404: { description: "前の版が無い", schema: ErrorBody },
    },
  },
  restoreAnnotations: {
    summary: "退避したコール・タイミングを付け直す",
    tags: ADMIN,
    auth: "operator",
    responses: {
      200: { description: "付け直したか", schema: v.object({ songId: v.string(), restored: v.boolean() }) },
      400: errors.badRequest,
      401: operatorOnly,
      404: noLyrics,
    },
  },
  rubyNotation: {
    summary: "かっこの読みをルビの書き方に直す",
    description: "曲の id の順に limit 曲ずつ (既定 100、上限 200)。dryRun なら数えるだけ。",
    tags: ADMIN,
    auth: "operator",
    body: v.object({ ...pageBody, dryRun: v.optional(v.boolean()) }),
    bodyOptional: true,
    responses: {
      200: {
        description: "直した数",
        schema: v.object({
          dryRun: v.boolean(),
          scanned: v.number(),
          changedSongs: v.number(),
          changedLines: v.number(),
          next: nullableString,
        }),
      },
      401: operatorOnly,
    },
  },
  rubyList: {
    summary: "ルビの一覧",
    description: "曲の id の順に limit 曲ずつ (既定 100、上限 200)。",
    tags: ADMIN,
    auth: "operator",
    body: v.object(pageBody),
    bodyOptional: true,
    responses: {
      200: {
        description: "ルビ",
        schema: v.object({
          items: v.array(
            v.object({ songId: v.string(), ord: v.number(), at: v.number(), base: v.string(), ruby: v.string() })
          ),
          next: nullableString,
        }),
      },
      401: operatorOnly,
    },
  },
  rubyRevert: {
    summary: "ルビをまとめて外す・範囲を直す",
    description: "base があれば親文字の長さを直し、toRuby ならかっこをルビにする。どちらも無ければルビをかっこに戻す。",
    tags: ADMIN,
    auth: "operator",
    body: v.object({
      items: v.pipe(
        v.array(
          v.object({
            songId: v.string(),
            ord: v.number(),
            at: v.number(),
            base: v.optional(v.number()),
            toRuby: v.optional(v.boolean()),
          })
        ),
        v.minLength(1),
        v.maxLength(500)
      ),
    }),
    responses: {
      200: { description: "直した数", schema: v.object({ requested: v.number(), reverted: v.number() }) },
      400: errors.badRequest,
      401: operatorOnly,
    },
  },
} satisfies Record<string, RouteDoc>;
