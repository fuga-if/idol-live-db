import type { APIRoute } from "astro";
import { page, routes } from "../lib/data";
import type { EventPage } from "../lib/schema/EventPage";

/**
 * ノートの書く画面 (/notes/write/) で参戦レポの公演を選ぶための表。
 *
 * 書く画面はライブを検索の索引 (`/search/events.json`、行の `k` はライブのページの key) で探し、
 * そのライブの公演をここから引いて選ぶ (同じライブの DAY1・DAY2 をまとめて 1 本に書ける)。
 * 公演の呼び名のまとめ方は imas-core (wasm の note_shows_json) で、ここは材料を並べるだけ。
 *
 *   { "<ライブの key>": { id, name, shows: [{ id, name, short, date, sung }] } }
 *     name  … 公演名そのまま (呼び名を作る材料)
 *     short … ライブの中での見分け (「DAY1」、無ければ日付)。選ぶ一覧の行に出す
 *     sung  … セトリの歌った行の数。開催前・セトリ未登録の公演を選ぶ一覧から外す材料
 *             (判定は書く画面で imas-core の note_show_reportable。今日は見る時点で決まるので外さずに渡す)
 */
export const GET: APIRoute = () => {
  const out: Record<string, { id: string; name: string; shows: { id: string; name: string; short: string; date: string; sung: number }[] }> = {};
  for (const r of routes().routes) {
    if (r.kind !== "event" || !r.key || !r.id) continue;
    const ev = page<EventPage>(r.data);
    if (!ev.shows.length) continue;
    out[r.key] = {
      id: r.id,
      name: ev.name,
      shows: ev.shows.map((s) => ({ id: s.ref.id, name: s.ref.name, short: s.title, date: s.date, sung: s.setlistCount })),
    };
  }
  return new Response(JSON.stringify(out), { headers: { "Content-Type": "application/json; charset=utf-8" } });
};
