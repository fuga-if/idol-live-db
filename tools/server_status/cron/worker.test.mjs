import assert from "node:assert/strict";
import { test } from "node:test";
import worker, { start } from "./worker.js";

const replies = (...codes) => {
  const calls = [];
  const fetch = async (url, init) => {
    calls.push({ url, init });
    const code = codes.shift();
    if (code === "down") throw new TypeError("down");
    return new Response(code === 204 ? null : "secret detail", { status: code });
  };
  return { calls, fetch, sleep: async () => {} };
};

test("develop の server-status.yml を 1 回だけ起動する", async () => {
  const io = replies(204);
  await start("t", io);
  assert.equal(io.calls.length, 1);
  assert.match(io.calls[0].url, /fuga-if\/idol-live-db\/actions\/workflows\/server-status\.yml\/dispatches$/);
  assert.equal(io.calls[0].init.headers.Authorization, "Bearer t");
  assert.deepEqual(JSON.parse(io.calls[0].init.body), { ref: "develop" });
});

test("一時的な失敗はやり直す", async () => {
  const io = replies("down", 502, 204);
  await start("t", io);
  assert.equal(io.calls.length, 3);
});

test("権限の失敗はやり直さず、番号だけを出す", async () => {
  const io = replies(401);
  await assert.rejects(start("t", io), { message: "更新を起動できない: HTTP 401" });
  assert.equal(io.calls.length, 1);
});

test("失敗が続いたら終わる", async () => {
  const io = replies(500, 500, 500, 500);
  await assert.rejects(start("t", io), /HTTP 500/);
  assert.equal(io.calls.length, 4);
});

test("token が無ければ失敗にする。HTTP の入口は無い", async () => {
  await assert.rejects(worker.scheduled({}, {}), /未登録/);
  assert.equal(worker.fetch, undefined);
});
