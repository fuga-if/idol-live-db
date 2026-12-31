// routes/timings.ts — 歌詞行の再生位置の保存 (PUT /songs/:song_id/timings)。
//
// 読み出し口は作らない。再生位置は歌詞行の startMs として、既存の GET /songs/:id/lyrics と
// GET /songs/:id/detail の応答にそのまま乗る (buildLyricsPayload)。
//
// ⚠️ この経路で歌詞本文は書き換えられない。ボディは行 ID と startMs だけで、本文は
//    D1 の既存行が唯一の正。コール (routes/calls.ts) と同じく、ログインしていれば誰でも書ける。
//
// ⚠️ 応答に歌詞本文を返さない (行 ID と startMs だけ)。本文を返すと歌詞の読み取りとして
//    数える必要が出るうえ、クライアントは手元に本文を持っているので要らない。

import { lyricsDocs } from "./lyrics_doc";
import type { AuthUser } from "../auth";
import { checkRateLimit } from "../rate_limit";
import { validateTimingsBody } from "../lyrics_timings";
import { parseLines, NO_STORE } from "./lyrics";
import type { LyricLineRow } from "./lyrics";
import { guarded, type RawParams, type Route } from "../routing";
import type { RouteContext } from "./context";
import { authUser } from "./steps";
import { decodePathParam, requireActiveUser } from "./guards";

export const lyricsTimingsRoutes: readonly Route[] = [
  { method: "PUT", path: "/songs/:songId/timings", handler: guarded(authUser)(handleLyricsTimings), doc: lyricsDocs.putTimings },
];

async function handleLyricsTimings(ctx: RouteContext, { user: authUser }: { user: AuthUser }, p: RawParams): Promise<Response | null> {
  const { request, env, json, error, rateLimitResponse } = ctx;
  const inactive = await requireActiveUser(ctx, authUser);
  if (inactive) return inactive;

  const songId = decodePathParam(ctx, p.songId, "song_id");
  if (songId instanceof Response) return songId;
  if (!songId || songId.length > 200) return error("invalid song_id", 400);

  const header = await env.DB.prepare(
    "SELECT status, lines_json FROM song_lyrics WHERE song_id = ?"
  )
    .bind(songId)
    .first<{ status: string; lines_json: string | null }>();
  // 未公開 (draft) は歌詞の無い曲と同じ扱い (GET と同じ規則)。
  if (!header || header.status !== "published") return error("lyrics not found", 404);

  const existing = parseLines(header.lines_json);
  const body = await request.json().catch(() => null);
  const callIds = new Set(existing.flatMap((l) => (l.calls ?? []).map((c) => c.id)));
  const result = validateTimingsBody(body, new Set(existing.map((l) => l.id)), callIds);
  if (!result.ok) return error(result.error, 400);

  // コール・タグ・マスタ編集と共有の "edit" 枠。検証を済ませてから消費する。
  const rl = await checkRateLimit(env.DB, authUser.uid, "edit");
  if (!rl.allowed) return rateLimitResponse(rl.used, rl.limit, rl.reset_at);

  const nextLines: LyricLineRow[] = existing.map((line) => {
    // migration 0027 が書いた行はキーが startMs。新しい値は start_ms に寄せ、古いキーは落とす
    // (残すと buildLyricsPayload の `start_ms ?? startMs` で null に戻したつもりの値が蘇る)。
    const { startMs: _legacy, ...rest } = line;
    const calls = result.callTimings
      ? (line.calls ?? []).map((call) => {
          // ボディに無いコールは記録なしに戻す (行と同じく全置換)。
          const { startMs: _old, ...callRest } = call;
          const ms = result.callTimings!.get(call.id) ?? null;
          return ms === null ? callRest : { ...callRest, startMs: ms };
        })
      : line.calls;
    // 被せの指定はボディに layer があった行だけ書き換える (古いアプリは送らない)。
    const { layer: oldLayer, ...base } = rest;
    const layer = result.layers.has(line.id) ? result.layers.get(line.id) : oldLayer;
    return {
      ...base,
      start_ms: result.timings.get(line.id) ?? null,
      ...(layer ? { layer } : {}),
      ...(calls ? { calls } : {}),
    };
  });
  const nextJson = JSON.stringify(nextLines);
  if (nextJson !== header.lines_json) {
    // updated_at は動かさない。歌詞の更新時刻は本文・コールの変化を表す。
    // 整備状況 (タイミングがある曲の一覧) と編集の記録 (Discord の更新通知) も同じ batch で書く。
    const before = countTimings(existing);
    const after = countTimings(nextLines);
    await env.DB.batch([
      env.DB.prepare("UPDATE song_lyrics SET lines_json = ? WHERE song_id = ?").bind(nextJson, songId),
      env.DB.prepare(
        `INSERT INTO song_timing_stats (song_id, timed_lines, timed_calls, updated_at, updated_by_uid)
         VALUES (?, ?, ?, datetime('now'), ?)
         ON CONFLICT(song_id) DO UPDATE SET timed_lines = excluded.timed_lines,
           timed_calls = excluded.timed_calls, updated_at = excluded.updated_at,
           updated_by_uid = excluded.updated_by_uid`
      ).bind(songId, after.lines, after.calls, authUser.uid),
      env.DB.prepare(
        `INSERT INTO timing_edit_history (song_id, user_id, timed_lines_before, timed_lines_after)
         VALUES (?, ?, ?, ?)`
      ).bind(songId, authUser.uid, before.lines, after.lines),
    ]);
  }

  return json(
    {
      songId,
      lines: nextLines.map((l) => ({ id: l.id, startMs: l.start_ms })),
      calls: nextLines.flatMap((l) => (l.calls ?? []).map((c) => ({ id: c.id, startMs: c.startMs ?? null }))),
    },
    200,
    NO_STORE
  );
}

/** 時刻の入った行とコールの数 (整備状況)。 */
export function countTimings(lines: LyricLineRow[]): { lines: number; calls: number } {
  let timedLines = 0;
  let timedCalls = 0;
  for (const l of lines) {
    if (typeof (l.start_ms ?? l.startMs) === "number") timedLines += 1;
    for (const c of l.calls ?? []) if (typeof c.startMs === "number") timedCalls += 1;
  }
  return { lines: timedLines, calls: timedCalls };
}
