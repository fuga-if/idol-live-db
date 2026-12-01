// discord_poll_results.ts — 締め切った「みんなの投票」のお題の結果を Discord の #投票結果 に出す。
//
// 5 分 cron (scheduled.ts の EVERY_RUN) から呼ぶ。どこまで出したかは discord_digest_cursors の
// source = 'poll_results' に「最後に出したお題の締切 (UNIX 秒)」として持つ (last_rowid 列を流用)。
// 位置がまだ無ければ今の時刻を入れるだけで、過去のお題は流さない。
// 投稿に成功したお題の分だけ位置を進めるので、Discord が落ちていても次の回に出る。
//
// #投票結果 はアナウンスチャンネルなので、投稿後に公開 (crosspost) してフォロー先にも届ける。
// 公開に失敗しても投稿は済んでいるので、位置は進める。
//
// ⚠️ 投票した人・お題を作った人は出さない。お題名は埋め込みの title (Markdown を解釈しない) にだけ入れ、
//    メンションは allowed_mentions で止める。

import { link, lookupNames, md } from "./discord_digest";
import type { Env } from "./env";
import { readPollSegments } from "./poll_segments";

const WEB_BASE = "https://idollivedb.fugaapp.site";
const DISCORD_API = "https://discord.com/api/v10";
const CURSOR = "poll_results";
/** 1 回に出すお題の上限。超えた分は次の回。 */
const POLL_LIMIT = 5;
/** 結果に並べる順位の数。 */
const TOP = 3;
const MEDALS = ["🥇", "🥈", "🥉"];
const RESULT_COLOR = 0xf2b035;

type PollEnv = Pick<Env, "DB"> & Partial<Env>;

interface EndedPoll {
  id: string;
  title: string;
  target_type: string;
  ends: number;
}

interface Entry {
  entity_id: string;
  vote_count: number;
}

/** 候補の id から CloudKit で名前を引く id を取り出す (pair は 2 人、performance は曲と公演)。 */
function lookupIds(targetType: string, id: string): string[] {
  if (targetType === "pair") return id.split("|");
  if (targetType === "performance") {
    const [showId, songId] = id.split("|");
    return [songId, showId].filter((x) => x);
  }
  return [id];
}

type Names = Awaited<ReturnType<typeof lookupNames>>;

/** 表示名。pair は「A × B」、performance は「曲名 (公演名)」。 */
function entityName(targetType: string, id: string, info: Names): string {
  const nameOf = (x: string) => info.get(x)?.name ?? x;
  if (targetType === "pair") return id.split("|").map(nameOf).join(" × ");
  if (targetType === "performance") {
    const [showId, songId] = id.split("|");
    return `${nameOf(songId ?? id)} (${nameOf(showId ?? id)})`;
  }
  return nameOf(id);
}

/** Web のページ。 */
function entityUrl(targetType: string, id: string): string | null {
  const enc = encodeURIComponent;
  switch (targetType) {
    case "idol": return `${WEB_BASE}/idols/${enc(id)}/`;
    case "unit": return `${WEB_BASE}/units/${enc(id)}/`;
    case "pair": return `${WEB_BASE}/idols/${enc(id.split("|")[0])}/`;
    case "performance": return `${WEB_BASE}/songs/${enc(id.split("|")[1] ?? id)}/`;
    case "event": return `${WEB_BASE}/events/${enc(id)}/`;
    case "show": return `${WEB_BASE}/shows/${enc(id)}/`;
    default: return `${WEB_BASE}/songs/${enc(id)}/`;
  }
}

/** サムネ。unit は Web の判子画像 (pair は画像を持たないので無し)、曲と披露は曲のジャケ、そのほかは CloudKit の画像。 */
function entityThumb(targetType: string, id: string, info: Names): string | undefined {
  const enc = encodeURIComponent;
  if (targetType === "unit") return `${WEB_BASE}/emblems/units/${enc(id)}.png`;
  if (targetType === "performance") return info.get(id.split("|")[1] ?? "")?.artworkUrl;
  return info.get(id)?.artworkUrl;
}

function entityLabel(targetType: string, id: string, info: Names): string {
  const name = entityName(targetType, id, info);
  const url = entityUrl(targetType, id);
  return url ? link(name, url) : md(name);
}

/** 投稿したメッセージをアナウンスチャンネルで公開する。失敗しても投げない。 */
async function crosspost(env: PollEnv, channelId: string, messageId: string): Promise<void> {
  try {
    await fetch(`${DISCORD_API}/channels/${channelId}/messages/${messageId}/crosspost`, {
      method: "POST",
      headers: { Authorization: `Bot ${env.DISCORD_BOT_TOKEN}` },
    });
  } catch {
    // 公開できなくてもチャンネルには出ている。
  }
}

export async function postPollResults(env: PollEnv): Promise<void> {
  const channelId = env.DISCORD_POLL_RESULTS_CHANNEL_ID;
  if (!env.DISCORD_BOT_TOKEN || !channelId) return;

  const cursorRow = await env.DB.prepare("SELECT last_rowid FROM discord_digest_cursors WHERE source = ?")
    .bind(CURSOR)
    .first<{ last_rowid: number }>();
  if (!cursorRow) {
    await env.DB.prepare(
      "INSERT OR IGNORE INTO discord_digest_cursors (source, last_rowid) VALUES (?, CAST(strftime('%s', 'now') AS INTEGER))"
    )
      .bind(CURSOR)
      .run();
    return;
  }

  const ended = await env.DB.prepare(
    `SELECT id, title, target_type, CAST(strftime('%s', ends_at) AS INTEGER) AS ends
       FROM polls
      WHERE status = 'active' AND ends_at <= datetime('now') AND ends_at > datetime(?, 'unixepoch')
      ORDER BY ends_at ASC, id ASC
      LIMIT ${POLL_LIMIT}`
  )
    .bind(Number(cursorRow.last_rowid))
    .all<EndedPoll>();
  const polls = ended.results ?? [];
  if (polls.length === 0) return;

  const entryResults = await env.DB.batch(
    polls.map((p) =>
      env.DB.prepare(
        `SELECT entity_id, vote_count FROM poll_entries
          WHERE poll_id = ? AND vote_count > 0
          ORDER BY vote_count DESC, first_voted_at ASC
          LIMIT ${TOP}`
      ).bind(p.id)
    )
  );
  const totals = await env.DB.batch(
    polls.map((p) => env.DB.prepare("SELECT COALESCE(SUM(vote_count), 0) AS total FROM poll_entries WHERE poll_id = ?").bind(p.id))
  );
  const entriesOf = polls.map((_, i) => (entryResults[i].results ?? []) as Entry[]);

  // 担当別の 1 位 (axis brand で伏せていない区分の先頭)。票があるお題だけ集計する。
  const brandWinners = polls.map(() => [] as Array<{ brand: string; entity_ids: string[] }>);
  for (let i = 0; i < polls.length; i++) {
    if (entriesOf[i].length === 0) continue;
    try {
      const segs = await readPollSegments(env.DB, polls[i].id);
      const brandAxis = segs.axes.find((a) => a.axis === "brand");
      for (const seg of brandAxis?.segments ?? []) {
        if (seg.hidden || !seg.entries[0]) continue;
        // 同票の 1 位は全員並べる。
        const top = seg.entries[0].vote_count;
        brandWinners[i].push({
          brand: seg.segment,
          entity_ids: seg.entries.filter((e) => e.vote_count === top).map((e) => e.entity_id),
        });
      }
    } catch {
      // 集計できなくても結果は出す。
    }
  }
  const brandIds = [...new Set(brandWinners.flat().map((w) => w.brand))];
  const brandNames = new Map<string, string>();
  if (brandIds.length > 0) {
    const { results } = await env.DB.prepare(
      `SELECT id, short_name FROM brands WHERE id IN (${brandIds.map(() => "?").join(",")})`
    )
      .bind(...brandIds)
      .all<{ id: string; short_name: string }>();
    for (const r of results ?? []) brandNames.set(r.id, r.short_name);
  }

  const info = await lookupNames(env, [
    ...new Set([
      ...entriesOf.flatMap((es, i) => es.flatMap((e) => lookupIds(polls[i].target_type, e.entity_id))),
      ...brandWinners.flatMap((ws, i) => ws.flatMap((w) => w.entity_ids.flatMap((id) => lookupIds(polls[i].target_type, id)))),
    ]),
  ]);

  let advanceTo: number | null = null;
  for (let i = 0; i < polls.length; i++) {
    const poll = polls[i];
    const entries = entriesOf[i];
    // 1 票も入らなかったお題は出さない (位置だけ進める)。
    if (entries.length > 0) {
      const total = Number((totals[i].results?.[0] as { total?: number } | undefined)?.total ?? 0);
      const ranking = entries
        .map((e, rank) => {
          return `${MEDALS[rank]} ${entityLabel(poll.target_type, e.entity_id, info)}　${e.vote_count}票`;
        })
        .join("\n");
      const byBrand = brandWinners[i]
        .map((w) => `${md(brandNames.get(w.brand) ?? w.brand)}P: ${w.entity_ids.map((id) => entityLabel(poll.target_type, id, info)).join("・")}`)
        .join("\n");
      const winnerArt = entityThumb(poll.target_type, entries[0].entity_id, info);
      const res = await fetch(`${DISCORD_API}/channels/${channelId}/messages`, {
        method: "POST",
        headers: { Authorization: `Bot ${env.DISCORD_BOT_TOKEN}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          allowed_mentions: { parse: [] },
          embeds: [
            {
              title: `🗳️ 「${poll.title}」の結果`.slice(0, 256),
              url: `${WEB_BASE}/polls/`,
              description: `${ranking}\n\n合計 ${total}票${byBrand ? `\n\n担当別の 1 位\n${byBrand}` : ""}`,
              color: RESULT_COLOR,
              ...(winnerArt ? { thumbnail: { url: winnerArt } } : {}),
            },
          ],
        }),
      });
      if (!res.ok) break; // ここで止めて、次の回にこのお題から出し直す
      const posted = (await res.json().catch(() => ({}))) as { id?: string };
      if (posted.id) await crosspost(env, channelId, posted.id);
    }
    advanceTo = poll.ends;
  }

  if (advanceTo !== null) {
    await env.DB.prepare("UPDATE discord_digest_cursors SET last_rowid = ? WHERE source = ?").bind(advanceTo, CURSOR).run();
  }
}
