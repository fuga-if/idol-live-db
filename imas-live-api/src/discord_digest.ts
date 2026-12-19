// discord_digest.ts — アプリでの動き (編集・コールガイド・タグ・お題) を Discord の #更新通知 にまとめて投稿する。
//
// 5 分 cron (scheduled.ts の EVERY_RUN) から呼ぶ。1 件ごとに流すとタグ付けなどでチャンネルが
// 埋まるので、前回から増えた分を 1 通にまとめる。何も増えていなければ投稿しない。
//
// 読み進め位置は source ごとの rowid (discord_digest_cursors)。rowid の範囲で引くので、
// 1 回に読むのは新しく増えた行だけ (D1 の rows_read を食わない。0036 の事象参照)。
// 投稿に成功したときだけ位置を進めるので、Discord が落ちていても次の回にまとめて出る。
//
// ⚠️ 編集者は出さない (編集者匿名性: feed.ts の契約 §1)。編集の要約もクライアントが書いた
//    文字列 (edit_batch.summary の " — " 以降) は使わず、機械生成の部分だけを数える。
//    タグ名・お題名は利用者が書いた文字列なので、メンションは allowed_mentions で全部止め、
//    Markdown の記号は md() で無効にする。
//
// 曲へのタグ付けは、曲ごとに埋め込み (ジャケ写つき) で出す。本文のリンクは <URL> で包んで
// プレビューを出さない (埋め込みを使うので SUPPRESS_EMBEDS は付けられない)。

import { cloudKitLookup } from "./cloudkit";
import { postChannelMessage } from "./discord";
import { buildChanges, referencedIds, RECORD_LABELS as EDIT_RECORD_LABELS, type Change, type ChangeField, type HistoryRow } from "./discord_edit_diff";
import type { Env } from "./env";
import { OFFICIAL_DEVICE_PREFIX } from "./routes/guards";

const WEB_BASE = "https://idollivedb.fugaapp.site";
/** 1 回に読む行数の上限 (source ごと)。超えた分は次の回に回る。 */
const BATCH_LIMIT = 200;
/** 本文に名前を並べる上限。超えた分は「ほか N 件」にする。 */
const LIST_LIMIT = 8;
/** 埋め込みの上限 (Discord は 1 通 10 個まで)。編集を先に、残りを曲のタグ付けに使う。 */
const EMBED_LIMIT = 10;
/** 中身 (差分) を出す編集の上限。超えた分は件数だけ。 */
const EDIT_EMBED_LIMIT = 5;
/** 1 つの編集の中で並べる変更の上限。 */
const CHANGE_LIMIT = 8;
const TAG_EMBED_COLOR = 0xe85a9b;
const EDIT_EMBED_COLOR = 0x4a8fe7;

type DigestEnv = Pick<Env, "DB"> & Partial<Env>;

interface Source<Row> {
  name: string;
  /** rowid > ? を BATCH_LIMIT 件まで。rid 列 (rowid) を必ず含める。 */
  sql: string;
  table: string;
  rows?: Array<Row & { rid: number }>;
}

const RECORD_LABELS = EDIT_RECORD_LABELS;

function source<Row>(name: string, table: string, columns: string, where = ""): Source<Row> {
  return {
    name,
    table,
    sql: `SELECT rowid AS rid, ${columns} FROM ${table} WHERE rowid > ?${where ? ` AND ${where}` : ""} ORDER BY rowid LIMIT ${BATCH_LIMIT}`,
  };
}

/** 利用者が書いた文字列を Markdown として解釈させない。 */
export function md(text: string): string {
  return text.replace(/[\\*_~`|[\]()<>#@:]/g, (c) => `\\${c}`);
}

export function link(label: string, url: string): string {
  return `[${md(label)}](<${url}>)`;
}

interface CkInfo {
  name?: string;
  artworkUrl?: string;
}

/** CloudKit から名前 (曲は title、アイドル・ユニットは name) とジャケ写を引く。引けなければ空。 */
export async function lookupNames(env: DigestEnv, ids: string[]): Promise<Map<string, CkInfo>> {
  const out = new Map<string, CkInfo>();
  if (ids.length === 0 || !env.CLOUDKIT_KEY_ID || !env.CLOUDKIT_PRIVATE_KEY) return out;
  try {
    const res = await cloudKitLookup(ids, env.CLOUDKIT_KEY_ID, env.CLOUDKIT_PRIVATE_KEY);
    for (const id of ids) {
      const f = res.records?.get(id)?.fields;
      if (!f) continue;
      const name = f.title?.value ?? f.name?.value;
      const art = f.artworkUrl?.value;
      out.set(id, {
        name: typeof name === "string" ? name : undefined,
        artworkUrl: typeof art === "string" && art.startsWith("https://") ? art : undefined,
      });
    }
  } catch {
    // 名前が引けなくても通知は出す (ID のまま)。
  }
  return out;
}

/** タグ ID → 表示名 (公開中のものだけ)。 */
async function tagNames(env: DigestEnv, table: string, ids: string[]): Promise<Map<string, string>> {
  if (ids.length === 0) return new Map();
  const res = await env.DB.prepare(
    `SELECT id, name FROM ${table} WHERE status = 'active' AND id IN (${ids.map(() => "?").join(",")})`
  )
    .bind(...ids)
    .all<{ id: string; name: string }>();
  return new Map((res.results ?? []).map((r) => [r.id, r.name]));
}

/** 対象ごとに付いたタグ名をまとめる (同じタグは 1 回、見つからないタグは出さない)。 */
function groupTags(rows: Array<{ target: string; tag_id: string }>, names: Map<string, string>): Map<string, string[]> {
  const out = new Map<string, string[]>();
  for (const r of rows) {
    const name = names.get(r.tag_id);
    if (!name) continue;
    const list = out.get(r.target) ?? [];
    if (!list.includes(name)) list.push(name);
    out.set(r.target, list);
  }
  return out;
}

function tagList(names: string[]): string {
  return names.map((n) => `#${md(n)}`).join(" ");
}

function short(text: string, max = 60): string {
  return text.length > max ? `${text.slice(0, max)}…` : text;
}

/** 編集 1 つぶん (1 batch) の埋め込み。 */
function editEmbed(changes: Change[], nameOf: (id: string) => string): unknown {
  const header = (c: Change) => `${c.label}「${c.name ?? nameOf(c.nameId)}」`;
  const value = (v: string | null, ref: boolean) => (v === null ? "（なし）" : md(short(ref ? nameOf(v) : v)));
  // 参考動画などは値をリンクにする (タイトルが無ければ URL をそのまま出して Discord にリンクさせる)。
  const itemText = (f: ChangeField, v: string | null) => {
    if (v === null || !f.url) return value(v, f.ref);
    const url = f.url.replace(/\)/g, "%29");
    return v === f.url ? url : `[${md(short(v))}](${url})`;
  };
  const body = (c: Change): string[] => {
    const lines: string[] = [];
    for (const f of c.fields) {
      if (f.mark && (f.before === null || f.after === null)) {
        lines.push(`・${f.label}：${f.after !== null ? "＋" : "－"} ${itemText(f, f.after ?? f.before)}`);
      } else {
        lines.push(`・${f.label}：${value(f.before, f.ref)} → ${value(f.after, f.ref)}`);
      }
    }
    const songs = (ids: string[]) => ids.slice(0, LIST_LIMIT).map((id) => `♪${md(short(nameOf(id), 40))}`).join("、") + moreSuffix(ids.length);
    if (c.addedSongs.length) lines.push(`・追加：${songs(c.addedSongs)}`);
    if (c.removedSongs.length) lines.push(`・削除：${songs(c.removedSongs)}`);
    if (c.reordered) lines.push("・曲順を入れ替え");
    const { added, removed } = c.performerDelta;
    if (added || removed) lines.push(`・出演者：＋${added} －${removed}`);
    if (!lines.length && c.label === "セトリ") lines.push("・曲の内容を修正");
    return lines;
  };
  /** 「曲 X に参考動画を追加」のように、紐付けの追加 (または削除) だけの編集の見出し。 */
  const markTitle = (c: Change): string | null => {
    if (!c.fields.length || !c.fields.every((f) => f.mark && f.label === c.fields[0].label)) return null;
    if (c.fields.every((f) => f.before === null)) return `${header(c)}に${c.fields[0].label}を追加`;
    if (c.fields.every((f) => f.after === null)) return `${header(c)}から${c.fields[0].label}を削除`;
    return null;
  };
  const thumbnail = changes.find((c) => c.thumbnail)?.thumbnail;

  if (changes.length === 1) {
    const c = changes[0];
    const title =
      markTitle(c) ?? (c.verb && c.verb !== "更新" && !c.fields.length ? `${header(c)}を${c.verb}` : `${header(c)}の編集`);
    return {
      title: `📝 ${title}`.slice(0, 256),
      ...(c.url ? { url: c.url } : {}),
      ...(body(c).length ? { description: body(c).join("\n").slice(0, 4000) } : {}),
      color: EDIT_EMBED_COLOR,
      ...(thumbnail ? { thumbnail: { url: thumbnail } } : {}),
    };
  }
  const blocks = changes.slice(0, CHANGE_LIMIT).map((c) => {
    const head = c.url ? link(header(c), c.url) : `**${md(header(c))}**`;
    const verb = c.verb && !c.fields.length ? ` を${c.verb}` : "";
    return [head + verb, ...body(c)].join("\n");
  });
  const more = changes.length > CHANGE_LIMIT ? `\nほか${changes.length - CHANGE_LIMIT}件` : "";
  return {
    title: `📝 データの編集（${changes.length}件）`,
    description: (blocks.join("\n") + more).slice(0, 4000),
    color: EDIT_EMBED_COLOR,
    ...(thumbnail ? { thumbnail: { url: thumbnail } } : {}),
  };
}

function moreSuffix(total: number): string {
  return total > LIST_LIMIT ? ` ほか${total - LIST_LIMIT}件` : "";
}

/** 1 回ぶん。設定が無ければ何もしない。 */
export async function postDiscordDigest(env: DigestEnv): Promise<void> {
  if (!env.DISCORD_BOT_TOKEN || !env.DISCORD_UPDATES_CHANNEL_ID) return;

  const edits = source<{ summary: string | null }>(
    "edits", "edit_batch", "summary", "source = 'app' AND cloudkit_ok = 1"
  );
  const calls = source<{ song_id: string }>("calls", "call_edit_history", "song_id");
  const timings = source<{ song_id: string }>("timings", "timing_edit_history", "song_id");
  const songTags = source<{ target: string; tag_id: string }>("song_tags", "device_song_tag", "song_id AS target, tag_id");
  // 運営が入れた票 (公式タグの初期値) は利用者の動きではないので知らせない。
  const idolTags = source<{ target: string; tag_id: string }>(
    "idol_tags", "device_idol_tag", "idol_id AS target, tag_id", `device_id NOT LIKE '${OFFICIAL_DEVICE_PREFIX}%'`
  );
  const unitTags = source<{ target: string; tag_id: string }>("unit_tags", "device_unit_tag", "unit_id AS target, tag_id");
  const newSongTags = source<{ name: string }>("tag_master", "tags", "name", "status = 'active'");
  const newIdolTags = source<{ name: string }>("idol_tag_master", "idol_tag_master", "name", "status = 'active'");
  const newUnitTags = source<{ name: string }>("unit_tag_master", "unit_tag_master", "name", "status = 'active'");
  const polls = source<{ title: string }>("polls", "polls", "title", "status = 'active'");
  // 歌詞の投稿: 曲と、新規 / 直し / 保留 (公開しなかった) だけ。本文と投稿者は出さない。
  // 公開 (published_at) は投稿と同じリクエストの中で付くので、1 分たったものから読む。
  const lyrics = source<{ song_id: string; published: number; replaced: number }>(
    "lyrics", "lyric_submissions",
    `song_id, published_at IS NOT NULL AS published,
     EXISTS (SELECT 1 FROM song_lyrics_versions v WHERE v.replaced_by = lyric_submissions.id) AS replaced`,
    "created_at <= datetime('now', '-1 minute')"
  );
  const sources: Source<any>[] = [edits, calls, timings, lyrics, songTags, idolTags, unitTags, newSongTags, newIdolTags, newUnitTags, polls];

  const cursorRows = await env.DB.prepare("SELECT source, last_rowid FROM discord_digest_cursors").all<{
    source: string;
    last_rowid: number;
  }>();
  const cursors = new Map((cursorRows.results ?? []).map((r) => [r.source, Number(r.last_rowid)]));

  // 位置がまだ無い source は、今の末尾を入れるだけ (過去の全件を流さない)。
  const fresh = sources.filter((s) => !cursors.has(s.name));
  if (fresh.length > 0) {
    await env.DB.batch(
      fresh.map((s) =>
        env.DB.prepare(
          `INSERT OR IGNORE INTO discord_digest_cursors (source, last_rowid)
           SELECT ?, COALESCE(MAX(rowid), 0) FROM ${s.table}`
        ).bind(s.name)
      )
    );
  }
  const active = sources.filter((s) => cursors.has(s.name));
  if (active.length === 0) return;

  const results = await env.DB.batch(active.map((s) => env.DB.prepare(s.sql).bind(cursors.get(s.name)!)));
  active.forEach((s, i) => {
    s.rows = (results[i].results ?? []) as any[];
  });

  const lines: string[] = [];

  // 編集: 件数と、種類ごとの op 数 (機械生成の要約 "Song.update x1, SetlistItem.create x3" を数える)。
  if (edits.rows?.length) {
    const byType: Record<string, number> = {};
    for (const row of edits.rows) {
      const machine = (row.summary ?? "").split(" — ")[0];
      for (const part of machine.split(",")) {
        const m = part.trim().match(/^([A-Za-z]+)\.[a-z]+ x(\d+)$/);
        if (!m) continue;
        const label = RECORD_LABELS[m[1]] ?? m[1];
        byType[label] = (byType[label] ?? 0) + Number(m[2]);
      }
    }
    const detail = Object.entries(byType)
      .sort((a, b) => b[1] - a[1])
      .map(([label, n]) => `${label} ×${n}`)
      .join("、");
    lines.push(`📝 **データの編集** ${edits.rows.length}件${detail ? `（${detail}）` : ""}`);
  }

  // タグ付け: 対象ごとに付いたタグ名 (曲は tags、アイドル・ユニットはそれぞれのマスタ)。
  const [songTagNames, idolTagNames, unitTagNames] = await Promise.all([
    tagNames(env, "tags", [...new Set((songTags.rows ?? []).map((r) => r.tag_id))]),
    tagNames(env, "idol_tag_master", [...new Set((idolTags.rows ?? []).map((r) => r.tag_id))]),
    tagNames(env, "unit_tag_master", [...new Set((unitTags.rows ?? []).map((r) => r.tag_id))]),
  ]);
  const songTagged = groupTags(songTags.rows ?? [], songTagNames);
  const idolTagged = groupTags(idolTags.rows ?? [], idolTagNames);
  const unitTagged = groupTags(unitTags.rows ?? [], unitTagNames);

  // 編集の中身: 先頭の数件だけ edit_history を読んで差分を組む (batch_id の索引で引く)。
  const diffBatchIds = (edits.rows ?? []).slice(0, EDIT_EMBED_LIMIT).map((r) => r.rid);
  let changesByBatch = new Map<number, Change[]>();
  if (diffBatchIds.length) {
    const hist = await env.DB.prepare(
      `SELECT batch_id, record_type, record_name, op, before_json, after_json FROM edit_history
        WHERE batch_id IN (${diffBatchIds.map(() => "?").join(",")}) ORDER BY id`
    )
      .bind(...diffBatchIds)
      .all<HistoryRow>();
    changesByBatch = buildChanges(hist.results ?? []);
  }

  // 名前とジャケ写は CloudKit から 1 回でまとめて引く。
  const callSongIds = [...new Set((calls.rows ?? []).map((r) => r.song_id))];
  const timingSongIds = [...new Set((timings.rows ?? []).map((r) => r.song_id))];
  const lyricGroups: Array<[string, string[]]> = [["新規", []], ["直し", []], ["保留", []]];
  for (const r of lyrics.rows ?? []) {
    const group = lyricGroups[!r.published ? 2 : r.replaced ? 1 : 0][1];
    if (!group.includes(r.song_id)) group.push(r.song_id);
  }
  const taggedSongIds = [...songTagged.keys()];
  const idolIds = [...idolTagged.keys()];
  const unitIds = [...unitTagged.keys()];
  const info = await lookupNames(env, [
    ...new Set([
      ...callSongIds.slice(0, LIST_LIMIT),
      ...timingSongIds.slice(0, LIST_LIMIT),
      ...lyricGroups.flatMap(([, ids]) => ids.slice(0, LIST_LIMIT)),
      ...taggedSongIds.slice(0, EMBED_LIMIT + LIST_LIMIT),
      ...idolIds.slice(0, LIST_LIMIT),
      ...unitIds.slice(0, LIST_LIMIT),
      ...referencedIds(changesByBatch.values()),
    ]),
  ]);
  const nameOf = (id: string) => info.get(id)?.name ?? id;

  // コールガイド: 曲名と Web の曲ページ。
  if (callSongIds.length) {
    const names = callSongIds
      .slice(0, LIST_LIMIT)
      .map((id) => link(nameOf(id), `${WEB_BASE}/songs/${encodeURIComponent(id)}/`));
    lines.push(`🎤 **コールガイド** ${names.join("、")}${moreSuffix(callSongIds.length)}`);
  }

  // 歌詞のタイミング (行・コールの再生位置): 曲名と Web の曲ページ。
  if (timingSongIds.length) {
    const names = timingSongIds
      .slice(0, LIST_LIMIT)
      .map((id) => link(nameOf(id), `${WEB_BASE}/songs/${encodeURIComponent(id)}/`));
    lines.push(`⏱️ **歌詞のタイミング** ${names.join("、")}${moreSuffix(timingSongIds.length)}`);
  }

  // 歌詞の投稿: 新規 / 直し / 保留 ごとに曲名と Web の曲ページ。
  const lyricParts = lyricGroups
    .filter(([, ids]) => ids.length)
    .map(([label, ids]) =>
      `${label} ${ids
        .slice(0, LIST_LIMIT)
        .map((id) => link(nameOf(id), `${WEB_BASE}/songs/${encodeURIComponent(id)}/`))
        .join("、")}${moreSuffix(ids.length)}`
    );
  if (lyricParts.length) lines.push(`📜 **歌詞の投稿** ${lyricParts.join(" ／ ")}`);

  // 曲のタグ付け: 曲ごとに埋め込み (曲名・付いたタグ・ジャケ写)。入りきらない分は本文に名前だけ。
  const embeds: unknown[] = [];
  for (const id of diffBatchIds) {
    const changes = changesByBatch.get(id);
    if (changes?.length) embeds.push(editEmbed(changes, nameOf));
  }
  const tagEmbedLimit = EMBED_LIMIT - embeds.length;
  if (taggedSongIds.length) {
    for (const id of taggedSongIds.slice(0, tagEmbedLimit)) {
      const art = info.get(id)?.artworkUrl;
      embeds.push({
        title: nameOf(id).slice(0, 256),
        url: `${WEB_BASE}/songs/${encodeURIComponent(id)}/`,
        description: tagList(songTagged.get(id)!).slice(0, 1000),
        color: TAG_EMBED_COLOR,
        ...(art ? { thumbnail: { url: art } } : {}),
      });
    }
    const rest = taggedSongIds.slice(tagEmbedLimit);
    const restText = rest.length
      ? `（ほかに ${rest
          .slice(0, LIST_LIMIT)
          .map((id) => link(nameOf(id), `${WEB_BASE}/songs/${encodeURIComponent(id)}/`))
          .join("、")}${moreSuffix(rest.length)}）`
      : "";
    lines.push(`🏷️ **曲にタグ** ${taggedSongIds.length}曲${restText}`);
  }

  // アイドル・ユニットのタグ付け: 「名前 #タグ #タグ」を並べる。
  const targetLine = (label: string, path: string, tagged: Map<string, string[]>) => {
    const ids = [...tagged.keys()];
    if (!ids.length) return;
    const items = ids
      .slice(0, LIST_LIMIT)
      .map((id) => `${link(nameOf(id), `${WEB_BASE}/${path}/${encodeURIComponent(id)}/`)} ${tagList(tagged.get(id)!)}`);
    lines.push(`🏷️ **${label}にタグ** ${items.join("、")}${moreSuffix(ids.length)}`);
  };
  targetLine("アイドル", "idols", idolTagged);
  targetLine("ユニット", "units", unitTagged);

  const newTagNames = [...(newSongTags.rows ?? []), ...(newIdolTags.rows ?? []), ...(newUnitTags.rows ?? [])].map(
    (r) => `「${md(r.name)}」`
  );
  if (newTagNames.length) {
    lines.push(`✨ **新しいタグ** ${newTagNames.slice(0, LIST_LIMIT).join("")}${moreSuffix(newTagNames.length)}`);
  }

  if (polls.rows?.length) {
    const titles = polls.rows.map((r) => `「${md(r.title)}」`);
    lines.push(`🗳️ **新しいお題** ${titles.slice(0, LIST_LIMIT).join("")}${moreSuffix(titles.length)}`);
  }


  if (lines.length > 0) {
    const ok = await postChannelMessage(env as Env, env.DISCORD_UPDATES_CHANNEL_ID, {
      content: lines.join("\n").slice(0, 2000),
      allowed_mentions: { parse: [] },
      ...(embeds.length ? { embeds } : {}),
    });
    if (!ok) throw new Error("discord digest post failed");
  }

  // 読んだところまで進める (何も無かった source は据え置き)。
  const advance = active.filter((s) => s.rows && s.rows.length > 0);
  if (advance.length > 0) {
    await env.DB.batch(
      advance.map((s) =>
        env.DB.prepare("UPDATE discord_digest_cursors SET last_rowid = ? WHERE source = ?").bind(
          s.rows![s.rows!.length - 1].rid,
          s.name
        )
      )
    );
  }
}

const PLAYLIST_EMBED_COLOR = 0x2fb67c;

/**
 * みんなのプレイリストの公開を、#更新通知 とは別の部屋 (DISCORD_PLAYLISTS_CHANNEL_ID) に 1 つずつ埋め込みで出す。
 * 部屋がまだ無い (未設定) 間は読み進めない (設定したときに、それまでの公開分がまとめて出る)。
 * タイトル・ひとことは利用者が書いた文字列なので md() で記号を無効にし、メンションは止める。作者は出さない。
 */
export async function postPlaylistDigest(env: DigestEnv): Promise<void> {
  if (!env.DISCORD_BOT_TOKEN) return;
  const name = "playlists";
  const cursor = await env.DB.prepare("SELECT last_rowid FROM discord_digest_cursors WHERE source = ?")
    .bind(name)
    .first<{ last_rowid: number }>();
  if (!cursor) {
    // 初回は今の末尾から (過去の全件を流さない)。
    await env.DB.prepare(
      `INSERT OR IGNORE INTO discord_digest_cursors (source, last_rowid)
       SELECT ?, COALESCE(MAX(rowid), 0) FROM community_playlists`
    ).bind(name).run();
    return;
  }
  if (!env.DISCORD_PLAYLISTS_CHANNEL_ID) return;
  const { results } = await env.DB.prepare(
    `SELECT rowid AS rid, title, description, song_count FROM community_playlists
     WHERE rowid > ? AND status = 'active' ORDER BY rowid LIMIT ${EMBED_LIMIT}`
  ).bind(Number(cursor.last_rowid)).all<{ rid: number; title: string; description: string | null; song_count: number }>();
  const rows = results ?? [];
  if (rows.length === 0) return;
  const ok = await postChannelMessage(env as Env, env.DISCORD_PLAYLISTS_CHANNEL_ID, {
    content: `🎶 **新しいプレイリスト** ${rows.length} 件`,
    allowed_mentions: { parse: [] },
    embeds: rows.map((r) => ({
      title: r.title.slice(0, 256),
      description: [r.description ? md(r.description) : null, `${r.song_count} 曲`].filter(Boolean).join("\n").slice(0, 1000),
      color: PLAYLIST_EMBED_COLOR,
    })),
  });
  if (!ok) throw new Error("discord playlist digest post failed");
  await env.DB.prepare("UPDATE discord_digest_cursors SET last_rowid = ? WHERE source = ?")
    .bind(rows[rows.length - 1].rid, name)
    .run();
}

const NOTE_EMBED_COLOR = 0xf08a24;
/** 公開してからこの分だけ待ってから知らせる (すぐ消した・誤字に気づいて直した、を拾わないため)。 */
const NOTE_SETTLE_MINUTES = 10;
const NOTE_KIND_LABEL: Record<string, string> = {
  report: "参戦レポ",
  oshi: "推し語り",
  songs: "曲の話",
  ranking: "ランキング",
  free: "自由に",
};

/**
 * ブログ (notes) の公開を、専用の部屋 (DISCORD_NOTES_CHANNEL_ID) に 1 本ずつ埋め込みで出す。
 *
 * - 公開は INSERT (新しい rowid)、書き直しは同じ行の UPDATE なので、rowid の位置で読めば
 *   書き直しでもう一度流れることはない。
 * - 公開から NOTE_SETTLE_MINUTES たったもので、その時点で published のものだけ。待つ間に本人が消した
 *   (removed)・通報で伏せた (hidden)・書き手が BAN されたものは出さない。
 * - 共有画像 (/notes/<id>/og.png) を大きな画像で付ける。?v= は Web と同じく更新日時。
 * - 部屋がまだ無い (未設定) 間は読み進めない (設定したときに、それまでの公開分が 10 本ずつ出る)。
 * タイトル・書き出し・書き手の名前は利用者が書いた文字列なので md() で記号を無効にし、メンションは止める。
 */
export async function postNoteDigest(env: DigestEnv): Promise<void> {
  if (!env.DISCORD_BOT_TOKEN) return;
  const name = "notes";
  const cursor = await env.DB.prepare("SELECT last_rowid FROM discord_digest_cursors WHERE source = ?")
    .bind(name)
    .first<{ last_rowid: number }>();
  if (!cursor) {
    // 初回は今の末尾から (過去の全件を流さない)。
    await env.DB.prepare(
      `INSERT OR IGNORE INTO discord_digest_cursors (source, last_rowid)
       SELECT ?, COALESCE(MAX(rowid), 0) FROM notes`
    ).bind(name).run();
    return;
  }
  if (!env.DISCORD_NOTES_CHANNEL_ID) return;
  // 公開は rowid の順に起きるので、待ち時間の条件で切れた行より後ろも全部まだ若い (飛ばして位置を進めることはない)。
  const { results } = await env.DB.prepare(
    `SELECT n.rowid AS rid, n.id, n.kind, n.title, n.preview, n.updated_at, u.display_name AS author_name, u.handle AS author_handle
       FROM notes n LEFT JOIN users u ON u.id = n.author_id
      WHERE n.rowid > ? AND n.status = 'published' AND COALESCE(u.is_banned, 0) = 0
        AND n.published_at <= datetime('now', '-${NOTE_SETTLE_MINUTES} minutes')
      ORDER BY n.rowid LIMIT ${EMBED_LIMIT}`
  ).bind(Number(cursor.last_rowid)).all<{
    rid: number;
    id: string;
    kind: string;
    title: string;
    preview: string | null;
    updated_at: string;
    author_name: string | null;
    author_handle: string | null;
  }>();
  const rows = results ?? [];
  if (rows.length === 0) return;
  const ok = await postChannelMessage(env as Env, env.DISCORD_NOTES_CHANNEL_ID, {
    content: `✍️ **新しいブログ** ${rows.length} 本`,
    allowed_mentions: { parse: [] },
    embeds: rows.map((r) => {
      const page = `${WEB_BASE}/notes/${encodeURIComponent(r.id)}/`;
      const v = r.updated_at.replace(/\D/g, "");
      const author = [r.author_name ?? "匿名", r.author_handle ? `@${r.author_handle}` : null].filter(Boolean).join(" ");
      return {
        title: r.title.slice(0, 256),
        url: page,
        ...(r.preview ? { description: md(short(r.preview, 200)) } : {}),
        author: {
          name: author.slice(0, 256),
          ...(r.author_handle ? { url: `${WEB_BASE}/notes/@${encodeURIComponent(r.author_handle)}/` } : {}),
        },
        image: { url: `${WEB_BASE}/notes/${encodeURIComponent(r.id)}/og.png${v ? `?v=${v}` : ""}` },
        footer: { text: NOTE_KIND_LABEL[r.kind] ?? "ブログ" },
        color: NOTE_EMBED_COLOR,
      };
    }),
  });
  if (!ok) throw new Error("discord note digest post failed");
  await env.DB.prepare("UPDATE discord_digest_cursors SET last_rowid = ? WHERE source = ?")
    .bind(rows[rows.length - 1].rid, name)
    .run();
}
