// routes/edits.ts — オープン編集 (マスタの編集・フィード・Good・差し戻し・修正リクエスト) の入口。
//
//   GET    /edits                                 — 最近の編集のフィード (feed.ts)
//   GET    /me/edits                              — 自分の編集 (feed.ts)
//   POST   /edits/:batchId/good・DELETE 同         — 編集への Good (edit_good.ts)
//   POST   /edits/:batchId/revert                 — 1 batch の差し戻し (revert.ts)
//   POST   /edits                                 — マスタの編集 (edits.ts)
//   POST   /edit-requests                         — マスタの修正リクエスト (edit_requests.ts)
//   GET    /master/:recordType/:recordName/history — レコードの編集履歴 (edits.ts)
// 本体はそれぞれのモジュール。ここは道順だけ。

import { editsDocs } from "./edits_doc";
import { handleGetRecordHistory, handlePostEdits } from "../edits";
import { handleDeleteGood, handlePostGood } from "../edit_good";
import { handlePostEditRequests } from "../edit_requests";
import { handleGetFeed, handleGetMyEdits } from "../feed";
import { commitIpRateLimit } from "../rate_limit";
import { handlePostRevertBatch } from "../revert";
import { guarded, type RawParams, type Route } from "../routing";
import type { RouteContext } from "./context";
import { pathParam } from "./steps";
import { requireIpQuota } from "./guards";

/** 編集まわりのルート。 */
export const editsRoutes: readonly Route[] = [
  { method: "GET", path: "/edits", handler: (ctx) => getFeed(ctx), doc: editsDocs.feed },
  { method: "GET", path: "/me/edits", handler: (ctx) => getMyEdits(ctx), doc: editsDocs.mine },
  { method: "POST", path: "/edits/:batchId{[0-9]+}/good", handler: (ctx, p) => postGood(ctx, p), doc: editsDocs.good },
  { method: "DELETE", path: "/edits/:batchId{[0-9]+}/good", handler: (ctx, p) => deleteGood(ctx, p), doc: editsDocs.ungood },
  { method: "POST", path: "/edits/:batchId{[0-9]+}/revert", handler: (ctx, p) => postRevert(ctx, p), doc: editsDocs.revert },
  { method: "POST", path: "/edits", handler: (ctx) => postEdits(ctx), doc: editsDocs.create },
  { method: "POST", path: "/edit-requests", handler: (ctx) => postEditRequests(ctx), doc: editsDocs.request },
  { method: "GET", path: "/master/:recordType/:recordName/history", handler: guarded(pathParam("recordType", "record_type"), pathParam("recordName", "record_name"))(getRecordHistory), doc: editsDocs.history },
];

// ================================================================
// 編集フィード + Good API (即時オープン編集の貢献可視化)
//
// 旧 submission/votes (承認投票) システムは即時オープン編集 (POST /edits) への
// 移行と 0014 のテーブル DROP により完全撤去済み。Good は「承認」と切り離した
// 感謝/人気指標として編集 batch 単位に付ける。
// ================================================================
// ----------------------------------------------------------------
// GET /edits — 最近の編集フィード (匿名可。auth あれば has_user_good 付与)
// ----------------------------------------------------------------
async function getFeed(ctx: RouteContext): Promise<Response | null> {
  const { env } = ctx;
  // 読み取りのみ。/search と同様 IP rate-limit (枠を取る → 成功で commit)。
  const feedRl = await requireIpQuota(ctx, "feed");
  if (feedRl instanceof Response) return feedRl;
  const res = await handleGetFeed(ctx);
  await commitIpRateLimit(env.DB, feedRl);
  return res;
}

// ----------------------------------------------------------------
// GET /me/edits — 自分の編集 batch 一覧 (本人 revert 用, auth 必須)
// ----------------------------------------------------------------
async function getMyEdits(ctx: RouteContext): Promise<Response | null> {
  return handleGetMyEdits(ctx);
}

// ----------------------------------------------------------------
// POST | DELETE /edits/:batchId/good — 編集への Good トグル (auth 必須)
// ----------------------------------------------------------------
async function postGood(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  return handlePostGood(ctx, p.batchId);
}

async function deleteGood(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  return handleDeleteGood(ctx, p.batchId);
}

// ----------------------------------------------------------------
// POST /edits/:batchId/revert — 本人 (自分の batch) または admin が 1 batch を revert
// ----------------------------------------------------------------
async function postRevert(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  return handlePostRevertBatch(ctx, p.batchId);
}

// ----------------------------------------------------------------
// POST /edits — マスタ create/update/delete (オープン編集, 1 リクエスト = 1 edit_batch)
// ----------------------------------------------------------------
async function postEdits(ctx: RouteContext): Promise<Response | null> {
  return handlePostEdits(ctx);
}

// ----------------------------------------------------------------
// POST /edit-requests — マスタ修正リクエスト (GitHub issue 化, CloudKit に書かない)
// ----------------------------------------------------------------
async function postEditRequests(ctx: RouteContext): Promise<Response | null> {
  return handlePostEditRequests(ctx);
}

// ----------------------------------------------------------------
// GET /master/:recordType/:recordName/history — レコードの編集履歴
// ----------------------------------------------------------------
async function getRecordHistory(ctx: RouteContext, { recordType, recordName }: { recordType: string; recordName: string }): Promise<Response | null> {
  return handleGetRecordHistory(ctx, recordType, recordName);
}
