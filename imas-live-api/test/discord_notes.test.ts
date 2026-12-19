// ブログの公開を #ブログ に流す (discord_digest.ts の postNoteDigest)。Discord への通信は fetchMock で返す。

import { fetchMock } from "./support/fetch_mock";
import { afterEach, describe, expect, it } from "vitest";
import { makeEnv } from "./support/worker";
import { exec, insertUser, row } from "./support/d1";
import { postNoteDigest } from "../src/discord_digest";

const DISCORD = "https://discord.com";
const CHANNEL = "1600000000000000001";
const WRITER = "001094.note_writer";
const BANNED = "001094.note_banned";

afterEach(() => {
  fetchMock.assertNoPendingInterceptors();
});

async function note(id: string, opts: { author?: string; status?: string; minutesAgo?: number; title?: string } = {}) {
  await exec(
    `INSERT INTO notes (id, author_id, kind, title, body_md, preview, char_count, status, published_at, updated_at)
     VALUES (?, ?, 'report', ?, '本文', '@everyone 最高の **公演** でした', 10, ?, datetime('now', ?), '2026-12-12 10:20:30')`,
    id, opts.author ?? WRITER, opts.title ?? `題 ${id}`, opts.status ?? "published", `-${opts.minutesAgo ?? 30} minutes`
  );
}

const noteEnv = (channel: string | null = CHANNEL) =>
  makeEnv({ DISCORD_BOT_TOKEN: "bot-token", DISCORD_NOTES_CHANNEL_ID: channel ?? undefined });

function capture(): { body: any } {
  const out: { body: any } = { body: null };
  fetchMock.get(DISCORD).intercept({ path: `/api/v10/channels/${CHANNEL}/messages`, method: "POST" })
    .reply(200, (opts) => {
      out.body = JSON.parse(String(opts.body));
      return {};
    });
  return out;
}

describe("ブログの公開を #ブログ へ", () => {
  it("初回は位置を覚えるだけ。公開から 10 分たった published だけを、共有画像つきで 1 本ずつ出す", async () => {
    await insertUser(WRITER, { displayName: "書き手P" });
    await insertUser(BANNED, { isBanned: true });
    await exec("UPDATE users SET handle = 'writer_p' WHERE id = ?", WRITER);
    await note("old");
    await postNoteDigest(noteEnv()); // 位置を覚えるだけ (interceptor が無いので、投げれば落ちる)

    await note("pub");
    await note("hidden", { status: "hidden" });
    await note("removed", { status: "removed" });
    await note("banned", { author: BANNED });
    const posted = capture();
    await postNoteDigest(noteEnv());

    const b = posted.body;
    expect(b.allowed_mentions).toEqual({ parse: [] });
    expect(b.embeds).toHaveLength(1);
    const e = b.embeds[0];
    expect(e.title).toBe("題 pub");
    expect(e.url).toBe("https://idollivedb.fugaapp.site/notes/pub/");
    expect(e.image.url).toBe("https://idollivedb.fugaapp.site/notes/pub/og.png?v=20261212102030");
    expect(e.author).toEqual({ name: "書き手P @writer_p", url: "https://idollivedb.fugaapp.site/notes/@writer_p/" });
    expect(e.footer.text).toBe("参戦レポ");
    expect(e.description).toBe("\\@everyone 最高の \\*\\*公演\\*\\* でした");

    // 書き直し (同じ行の UPDATE) では流れない。
    await exec("UPDATE notes SET title = '直した', updated_at = datetime('now') WHERE id = 'pub'");
    await postNoteDigest(noteEnv());
  });

  it("公開したばかり (10 分以内) は待ち、その間に消したものは出さない", async () => {
    await insertUser(WRITER);
    await postNoteDigest(noteEnv()); // 位置を覚えるだけ
    await note("fresh", { minutesAgo: 2 });
    await postNoteDigest(noteEnv()); // まだ出さない
    expect((await row<{ last_rowid: number }>("SELECT last_rowid FROM discord_digest_cursors WHERE source = 'notes'"))!.last_rowid).toBe(0);

    await exec("UPDATE notes SET published_at = datetime('now', '-11 minutes')");
    await note("gone", { minutesAgo: 20, status: "removed" });
    const posted = capture();
    await postNoteDigest(noteEnv());
    expect(posted.body.embeds.map((e: any) => e.url)).toEqual(["https://idollivedb.fugaapp.site/notes/fresh/"]);
  });

  it("部屋が未設定の間は読み進めず、設定したら溜まった分が出る", async () => {
    await insertUser(WRITER);
    await postNoteDigest(noteEnv(null));
    await note("waiting");
    await postNoteDigest(noteEnv(null));
    const posted = capture();
    await postNoteDigest(noteEnv());
    expect(posted.body.embeds).toHaveLength(1);
  });
});
