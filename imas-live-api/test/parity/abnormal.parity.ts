// test/parity/abnormal.parity.ts — ルート表の全ルートに、正常でない要求を機械的に送る (npm run test:parity のときだけ走る)。
//
// 期待値は書かない。setup.ts が同じ要求を旧の実装にも流して、応答・D1・外への要求・ログを比べる。
// 既存のテストが試していない組み合わせ (認証の欠け・壊れたパスの値・壊れた本文・クエリの境界・
// 末尾スラッシュ・違う method) で、新と旧の答えが同じかを見る。
//
// 枠 (IP・端末の 1 分の上限) で途中から 429 ばかりにならないよう、要求ごとに IP と端末 ID を変える。
// ルートごとに 1 テストにするので、D1 はルートごとに空から始まる (apply_migrations.ts)。

import { describe, it } from "vitest";
import { routeTable } from "../../src/app";
import type { Method, Route } from "../../src/routing";
import { insertUser } from "../support/d1";
import { bearer, call } from "../support/worker";

const USER = "parity-user";
const BANNED = "parity-banned";

let seq = 0;
function client(): Record<string, string> {
  seq++;
  return { "CF-Connecting-IP": `198.51.${(seq >> 8) & 255}.${seq & 255}`, "X-Device-Id": `parity-dev-${seq}` };
}

/** パスのパラメータ (`:name` と `:name{正規表現}`) を value で埋める。 */
function fill(path: string, value: string): string {
  return path.replace(/:(\w+)(\{[^}]*\})?/g, () => value);
}

function methodsOf(route: Route): Method[] {
  if (route.method === "ALL") return ["GET", "POST"];
  return typeof route.method === "string" ? [route.method] : [...route.method];
}

interface Variant {
  name: string;
  method: string;
  path: string;
  auth?: "user" | "banned" | "bad";
  body?: unknown;
  contentType?: string;
}

function variants(route: Route, method: Method): Variant[] {
  const ok = fill(route.path, "p1");
  const hasParam = ok !== route.path;
  const out: Variant[] = [
    { name: "認証なし", method, path: ok },
    { name: "壊れたトークン", method, path: ok, auth: "bad" },
    { name: "ログイン", method, path: ok, auth: "user" },
    { name: "BAN", method, path: ok, auth: "banned" },
    { name: "末尾スラッシュ", method, path: `${ok}/`, auth: "user" },
    { name: "違う method", method: "PATCH", path: ok, auth: "user" },
  ];
  if (hasParam) {
    out.push(
      { name: "壊れた符号化 (ログイン)", method, path: fill(route.path, "%E0%A4%A"), auth: "user" },
      { name: "壊れた符号化 (認証なし)", method, path: fill(route.path, "%E0%A4%A") },
      { name: "%2F を含む値", method, path: fill(route.path, "a%2Fb"), auth: "user" },
      { name: "長い値", method, path: fill(route.path, "x".repeat(300)), auth: "user" }
    );
  }
  if (method === "GET") {
    out.push(
      { name: "HEAD", method: "HEAD", path: ok, auth: "user" },
      { name: "不正なクエリ", method, path: `${ok}?limit=-1&offset=abc&before=%E0&kinds=,,`, auth: "user" },
      { name: "大きすぎる limit", method, path: `${ok}?limit=100000&offset=99999999`, auth: "user" }
    );
  } else {
    out.push(
      { name: "本文なし", method, path: ok, auth: "user" },
      { name: "壊れた JSON", method, path: ok, auth: "user", body: "{not json" },
      { name: "JSON の配列", method, path: ok, auth: "user", body: [] },
      { name: "空のオブジェクト", method, path: ok, auth: "user", body: {} },
      { name: "型の違う値", method, path: ok, auth: "user", body: { id: 1, name: 2, title: [], tag_ids: "x", ops: {}, items: null } },
      { name: "大きすぎる本文", method, path: ok, auth: "user", body: { text: "あ".repeat(200_000) } },
      { name: "JSON 以外の Content-Type", method, path: ok, auth: "user", body: "a=1", contentType: "application/x-www-form-urlencoded" }
    );
  }
  return out;
}

async function send(v: Variant): Promise<void> {
  const headers: Record<string, string> = client();
  if (v.auth === "user") Object.assign(headers, await bearer(USER));
  if (v.auth === "banned") Object.assign(headers, await bearer(BANNED));
  if (v.auth === "bad") headers.Authorization = "Bearer not-a-jwt";
  if (v.contentType) headers["Content-Type"] = v.contentType;
  const res = await call(v.method, v.path, { headers, body: v.body });
  await res.arrayBuffer();
}

describe("全ルートの正常でない要求 (旧の実装と比べる)", () => {
  const seen = new Set<string>();
  for (const route of routeTable) {
    for (const method of methodsOf(route)) {
      const key = `${method} ${route.path}`;
      if (seen.has(key)) continue;
      seen.add(key);
      it(key, async () => {
        await insertUser(USER, { displayName: "比べる人" });
        await insertUser(BANNED, { displayName: "BAN の人", isBanned: true });
        for (const v of variants(route, method)) await send(v);
      });
    }
  }
});
