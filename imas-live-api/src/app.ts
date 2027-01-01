// app.ts — Hono の app。ルートの登録と、失敗・404 の応答。
//
// 入口の共通の層 (OPTIONS・Origin の検査・エッジキャッシュ・セキュリティヘッダ) は index.ts に残す。
// ルーティングと独立したライフサイクルの処理で、移すと挙動が変わりやすいため
// (docs: Hono 移行案の第 1 節)。

import { Hono } from "hono";
import { registerDocs } from "./docs";
import { toRouteContext, type AppEnv } from "./hono_context";
import { addRequestId } from "./responders";
import type { RouteContext } from "./routes/context";
import { HONO_OPTIONS, registerGate, registerRoutes, type Gate, type Route } from "./routing";
import { gateCommunityRead, appAttestRoutes } from "./routes/app_attest";
import { appLinksRoutes } from "./routes/app_links";
import { syncManifestRoutes } from "./routes/sync_manifest";
import { minimumVersionRoutes } from "./routes/minimum_version";
import { deskRoutes, deskReadsRoutes } from "./routes/desk";
import { authRoutes } from "./routes/auth";
import { usersRoutes } from "./routes/users";
import { handlesRoutes } from "./routes/handles";
import { voterAttributesRoutes } from "./routes/voter_attributes";
import { editsRoutes } from "./routes/edits";
import { adminRoutes } from "./routes/admin";
import { setlistPredictionsRoutes } from "./routes/setlist_predictions";
import { pollsRoutes } from "./routes/polls";
import { cardsRoutes } from "./routes/cards";
import { pollCommentsRoutes } from "./routes/poll_comments";
import { pollReportsRoutes } from "./routes/poll_reports";
import { deviceAggregatesRoutes } from "./routes/device_aggregates";
import { playsRoutes } from "./routes/plays";
import { tagsRoutes } from "./routes/tags";
import { articlesRoutes } from "./routes/articles";
import { noteDraftsRoutes, notesRoutes } from "./routes/notes";
import { marksRoutes } from "./routes/marks";
import { gachaRoutes } from "./routes/gacha";
import { avatarsRoutes } from "./routes/avatars";
import { noteImagesRoutes } from "./routes/note_images";
import { lyricsRoutes } from "./routes/lyrics";
import { lyricsCallsRoutes, callsDashboardRoutes } from "./routes/calls";
import { lyricsTimingsRoutes } from "./routes/timings";
import { lyricLikesRoutes } from "./routes/lyric_likes";
import { lyricStructureRoutes } from "./routes/lyric_structure";
import { musicTokenRoutes } from "./routes/music_token";
import { musicAuthRoutes } from "./routes/music_auth";
import { lyricAnnotationsRoutes } from "./routes/lyric_annotations";
import { lyricPartsRoutes } from "./routes/parts";
import { lyricSubmissionsRoutes } from "./routes/lyric_submissions";
import { communityPlaylistsRoutes } from "./routes/community_playlists";
import { songDetailRoutes } from "./routes/song_detail";
import { transferRoutes } from "./routes/transfer";
import { discordRoutes } from "./routes/discord";
import { contributionFeedbackRoutes } from "./routes/contribution_feedback";
import { startupDocs } from "./routes/startup_doc";

// ---------------------------------------------------------------------------
// ルート
// ---------------------------------------------------------------------------

/** / — 名前と主なエンドポイントの一覧 (ヘルスチェック)。method は見ない (どれでも 200)。 */
function handleRoot(ctx: RouteContext): Response {
  return ctx.json({
    name: "imas-live-api",
    description: "THE IDOLM@STER Live Database API",
    endpoints: [
      "POST /auth/login",
      "GET /auth/me",
      "GET /sync/manifest",
      "GET /minimum-version",
      "GET /desk?days=14",
      "GET|PUT /me/desk-reads",
      "POST /edits",
      "GET /edits?brand_id=&record_type=&editor_id=&page=1&limit=20",
      "GET /me/edits?page=1&limit=20",
      "POST /edits/:batchId/good",
      "DELETE /edits/:batchId/good",
      "POST /edits/:batchId/revert",
      "GET /master/:recordType/:recordName/history",
      "GET /users/me/badges",
      "GET /users/:user_id/badges",
      "POST /users/me/credit",
      "GET /users/me/voter-attributes",
      "PUT /users/me/voter-attributes",
      "GET /me/feedback?since=",
      "POST /shows/views",
      "GET /shows/:id/credits",
      "POST /admin/ban",
      "POST /admin/revert-user",
      "GET /admin/users/:id/edits",
      "GET /shows/:id/predictions",
      "POST /shows/:id/predictions",
      "DELETE /shows/:id/predictions/:songId",
      "GET /shows/:id/songs/:songId/performers",
      "POST /shows/:id/songs/:songId/performers",
      "DELETE /shows/:id/songs/:songId/performers/:idolId",
      "GET /shows/:id/likes",
      "POST /shows/:id/songs/:songId/like",
      "DELETE /shows/:id/songs/:songId/like",
      "GET /polls",
      "GET /polls/quota",
      "GET /polls/:id",
      "POST /polls",
      "POST /polls/:id/votes",
      "DELETE /polls/:id/votes/:entityId",
      "DELETE /polls/:id",
      "GET /cards?keys=",
      "GET /polls/:id/comments",
      "GET /polls/:id/comments/me",
      "GET /polls/:id/comments/top",
      "PUT /polls/:id/comment",
      "DELETE /polls/:id/comment",
      "PUT /poll-comments/:id/like",
      "DELETE /poll-comments/:id/like",
      "POST /poll-comments/:id/report",
      "DELETE /poll-comments/:id/report",
      "PUT /admin/poll-comments/:id",
      "GET /articles?type=",
      "GET /articles/:type/:id",
      "GET /articles/:type/:id/history",
      "GET /articles/:type/:id/revisions/:rev",
      "PUT /articles/:type/:id",
      "POST /articles/:type/:id/revert",
      "GET /articles/:type/:id/draft",
      "PUT /articles/:type/:id/draft",
      "DELETE /articles/:type/:id/draft",
      "GET /me/article-drafts",
      "PUT /admin/article-revisions/:rev",
      "POST /admin/articles/seed",
      "GET /notes",
      "GET /notes/refs/:kind/:id",
      "GET /notes/:id",
      "GET /notes/:id/rendered",
      "GET /notes/:id/me",
      "POST /notes",
      "PUT /notes/:id",
      "DELETE /notes/:id",
      "PUT /notes/:id/like",
      "DELETE /notes/:id/like",
      "PUT /notes/:id/bookmark",
      "DELETE /notes/:id/bookmark",
      "POST /notes/:id/report",
      "GET /writers/:publicId",
      "PUT /writers/:publicId/follow",
      "DELETE /writers/:publicId/follow",
      "GET /me/notes",
      "GET /me/note-bookmarks",
      "GET /me/following-notes",
      "GET /me/note-drafts",
      "POST /me/note-drafts",
      "GET /me/note-drafts/:id",
      "PUT /me/note-drafts/:id",
      "DELETE /me/note-drafts/:id",
      "PUT /admin/notes/:id",
      // 曲詳細の集計束ね (tags + similar + penlight、認証時のみ lyrics も同梱)。
      "GET /songs/:song_id/detail",
      // 歌詞は 1 リクエスト 1 曲・認証必須 (JASRAC 許諾の「一括ダウンロード不可」)。
      "GET /songs/:song_id/lyrics",
      // 歌詞検索。返すのは song_id と一致箇所まわりのスニペットだけ。
      "GET /lyrics/search",
      // 歌詞クイズの出題母集団。公開中の曲 id だけ (本文は含まない)。
      "GET /lyrics/published",
      "PUT /admin/lyrics/:song_id",
      "PUT /songs/:song_id/calls",
      "PUT /songs/:song_id/timings",
      "PUT /songs/:song_id/parts",
      "POST /songs/:song_id/lyric-submissions",
      "PUT /songs/:song_id/lyric-lines/:line_id",
      "POST /songs/:song_id/lyrics-report",
      "POST /admin/lyrics/:song_id/restore",
      "POST /admin/lyrics/:song_id/restore-annotations",
      "PUT /songs/:song_id/lyric-likes/:line_id",
      "DELETE /songs/:song_id/lyric-likes/:line_id",
      "POST /songs/:song_id/lyric-structure",
      "GET /music-token",
      "GET /lyrics/annotations",
      "POST /music-auth/start",
      "GET /music-auth",
      "POST /music-auth/deposit",
      "GET /music-auth/take",
      "POST /discord/link",
      "POST /discord/interactions",
    ],
  });
}

const rootRoutes: readonly Route[] = [{ method: "ALL", path: "/", handler: handleRoot, docs: { GET: startupDocs.root } }];

/**
 * ルートを上から順に試す。最初に応答を返したものがそのまま応答になり、どれも応答しなければ 404。
 * 並びは Hono への登録順になる (Hono は一致したハンドラを登録順に試す)。
 * 要素はルート表 (Route[]) か関所 ({ gate })。
 * 失敗は onError で request id 付きの 500 になる。
 *
 * マスタの読み取り API (旧 Web アプリ用の /brands /idols /songs /events /shows /units /search 等)
 * は持たない。アプリはマスタを CloudKit から直接同期し、D1 のマスタのミラーは撤去済み。
 */
type Entry = readonly Route[] | { gate: Gate };

const ROUTES: readonly Entry[] = [
  // アプリ証明の口 (IP の日次上限つき) と、集計の読み取りのゲート。ゲートはルートではなく
  // 関所 (通すなら null) なので、集計の読み取りより前のここに置く。
  appAttestRoutes,
  { gate: gateCommunityRead },
  rootRoutes,
  appLinksRoutes,
  // 同期の目録 (型ごとの最新 modifiedAt)。公開キャッシュ 60 秒。
  syncManifestRoutes,
  // 古いアプリを締め出す下限 (wrangler.jsonc の vars)。公開キャッシュ 5 分。
  minimumVersionRoutes,
  // Pデスクの材料 (公式ニュース・アプリの更新・開催中のお題)。公開キャッシュ 5 分。
  deskRoutes,
  // Pデスクの既読 (ログイン中だけ端末をまたいで揃える)。
  deskReadsRoutes,
  authRoutes,
  // 手応え (Good の新着・セトリの閲覧数) と公演の奥付。/users/me/credit は usersRoutes より前。
  contributionFeedbackRoutes,
  // 書き手の @ID (/users/me/handle と /handles/:handle)。/users/me より前。
  handlesRoutes,
  // 投票に添える属性 (/users/me/voter-attributes)。/users/me より前。
  voterAttributesRoutes,
  // Pポイントと称号ガチャ (/me/points・/gacha/draw・/me/titles・/me/title)。本人だけ・キャッシュしない。
  gachaRoutes,
  usersRoutes,
  editsRoutes,
  adminRoutes,
  setlistPredictionsRoutes,
  // お題のひとこと (公開コメント。返信・DM は無い)。一覧は公開キャッシュ。
  pollCommentsRoutes,
  // お題そのものの通報と、運営が隠す・戻す口 (/polls/:id/report・/admin/polls/:id)。
  pollReportsRoutes,
  pollsRoutes,
  // 札 (曲・アイドルなどの名前・色・Web の URL) をまとめて引く (GET /cards?keys=)。公開キャッシュ 5 分。
  cardsRoutes,
  // みんなのプレイリスト (曲 id の並び・タイトル・ひとこと)。一覧と 1 つ取りは公開キャッシュ。
  communityPlaylistsRoutes,
  deviceAggregatesRoutes,
  // 再生回数 (POST /plays/batch) と全曲の数 (GET /community/song-stats。公開キャッシュ 30 分)。
  playsRoutes,
  tagsRoutes,
  // 記事 (用語辞典)。読み取りは公開キャッシュ、書き込みは要ログイン (routes/articles.ts 冒頭)。
  articlesRoutes,
  // ノート (ユーザーのブログ)。読み取りは公開キャッシュ、書き込みは要ログイン (routes/notes.ts 冒頭)。
  noteImagesRoutes,
  // プロフィール画像 (PUT/DELETE /me/avatar・GET /avatars/:file・運営の削除)。
  avatarsRoutes,
  notesRoutes,
  // ノートの下書き (/me/note-drafts・/me/note-drafts/:id)。
  noteDraftsRoutes,
  // 自分の記録 (参加・お気に入り…) のアカウント同期 (POST /me/marks/sync)。本人だけ・キャッシュしない。
  marksRoutes,
  // 歌詞 (GET /songs/:id/lyrics・/lyrics/search・/admin/lyrics/*)。
  // ⚠️ ゲートの対象 (isCommunityRead) には足さないこと。歌詞は下の isLyricsRead で
  //    edgeCacheEligible から明示的に外してあり、共有キャッシュに載らない。
  //    エッジで返すと Worker に届かず、リクエスト回数が数えられなくなる。
  lyricsRoutes,
  // コールガイドの保存 (PUT /songs/:id/calls)。コール本文の読み出しは専用の口を作らず、
  // 歌詞の応答 (GET と /detail) に clap / calls を含める。waitUntil は保存後に
  // /calls/dashboard のエッジキャッシュを捨てるのに使う。
  lyricsCallsRoutes,
  // 歌詞行の再生位置の保存 (PUT /songs/:id/timings)。行 ID と startMs だけを受け、本文は返さない。
  lyricsTimingsRoutes,
  // 歌詞行のパート分け (誰が歌うか)。行 ID とアイドル id だけを受け、本文は返さない。
  lyricPartsRoutes,
  // 歌詞の投稿 (確認待ちで預かる。公開はモデレーターの確認後)。
  lyricSubmissionsRoutes,
  // 歌詞行の「ここ好き」(PUT/DELETE /songs/:id/lyric-likes/:line_id)。人数は歌詞の応答の likeCount。
  lyricLikesRoutes,
  // 歌詞の行のくっつけ / 切り離し (POST /songs/:id/lyric-structure)。文字は書き換えない。
  lyricStructureRoutes,
  // Apple Music のデベロッパトークン (Android の MusicKit 再生用、GET /music-token)。
  musicTokenRoutes,
  // Android の Apple Music サインイン (ブラウザで取ったトークンの受け渡し)。
  musicAuthRoutes,
  // コールガイド・タイミングがある曲の id を全件ページで (端末が印として覚える)。本文は含まない。
  lyricAnnotationsRoutes,
  // GET /calls/dashboard — 整備状況 (件数・日時・表示名だけ)。
  // ⚠️ 歌詞本文もコール本文もアンカー文字列も含めない。含めた瞬間に、認証不要 =
  //    edgeCacheEligible の公開キャッシュに歌詞の断片が載る (routes/calls.ts 冒頭)。
  callsDashboardRoutes,
  // GET /songs/:song_id/detail — 曲詳細の集計の束ね (認証時は歌詞も同梱)。
  // ⚠️ 認証ありの応答は歌詞を含む。edgeCacheEligible が Authorization の有無で false に
  //    なることに依存して、歌詞がエッジキャッシュに載らないことを構造的に担保している
  //    (routes/song_detail.ts 冒頭のコメント参照)。
  songDetailRoutes,
  transferRoutes,
  // Discord のロール受け取り (/discord/link・/discord/callback・/discord/interactions・/github/callback)。
  discordRoutes,
];

/** 失敗は request id 付きの 500 にする (エラー文は応答に出さない)。 */
function internalError(ctx: RouteContext, e: unknown): Response {
  const { request, requestId, error } = ctx;
  console.error("route_failed", {
    requestId,
    path: ctx.path,
    method: request.method,
    origin: request.headers.get("Origin"),
    ip: request.headers.get("CF-Connecting-IP"),
    error: e instanceof Error ? { message: e.message, stack: e.stack } : String(e),
  });
  // クライアントに D1 / Workers runtime のエラーメッセージ (schema 情報含む) を
  // 露出させない。 詳細は console.error 経由で運営側のみ確認できる。
  return addRequestId(error(`Internal error (request id: ${requestId})`, 500), requestId);
}

/** 登録する全ルート (関所を除く、登録の順)。OpenAPI の spec はここから作る (openapi/spec.ts)。 */
export const routeTable: readonly Route[] = ROUTES.flatMap((entry) => ("gate" in entry ? [] : entry));

export const app = new Hono<AppEnv>(HONO_OPTIONS);

app.use("*", async (c, next) => {
  c.set("route", toRouteContext(c));
  await next();
});

for (const entry of ROUTES) {
  if ("gate" in entry) registerGate(app, entry.gate);
  else registerRoutes(app, entry);
}

registerDocs(app);

app.notFound((c) => {
  const ctx = c.get("route");
  return addRequestId(ctx.error("Not found", 404), ctx.requestId);
});

app.onError((e, c) => internalError(c.get("route"), e));
