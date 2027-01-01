// test/support/openapi.ts — テストの応答を、ルート表の説明 (Route.doc) のスキーマに照らす。
// spec を作る側は openapi/spec.ts。

import { Hono } from "hono";
import * as v from "valibot";
import { docOf, methodsOf, type Documented } from "../../openapi/spec";
import { routeTable } from "../../src/app";
import { HONO_OPTIONS } from "../../src/routing";

let matcher: Hono | null = null;
const found = new Map<string, Documented>();

/**
 * method と path に当たる、説明のあるルート (本番と同じ照合)。無ければ null。
 * 説明の無いルートも登録する (先に当たるルートに説明が無いとき、後ろのルートの説明で照らさないため)。
 */
export async function findDoc(method: string, path: string): Promise<Documented | null> {
  if (!matcher) {
    matcher = new Hono(HONO_OPTIONS);
    routeTable.forEach((route, i) => {
      for (const m of methodsOf(route)) {
        const doc = docOf(route, m);
        // "ALL" の行は、説明の無い method では応答せずに次のルートへ回ることがある。
        if (!doc && route.method === "ALL") continue;
        if (doc) found.set(`${i} ${m}`, { route, method: m, doc });
        matcher!.on(m, route.path, (c) => c.text(`${i} ${m}`));
      }
    });
  }
  if (method === "HEAD") return null;
  const res = await matcher.request(new URL(path, "https://x").pathname, { method });
  return res.status === 200 ? found.get(await res.text()) ?? null : null;
}

/**
 * 応答の本文が、説明のスキーマに合うかを確かめる。合わなければ例外。
 * 説明に無いキーも落とす (valibot の object は知らないキーを捨てるので、捨てる前と後を比べる)。
 * 説明の無いルート・書いていないステータス・本文の形を書いていない応答は見ない。
 */
export async function checkResponse(method: string, path: string, status: number, body: unknown): Promise<void> {
  const hit = await findDoc(method, path);
  const schema = hit?.doc.responses[status]?.schema;
  if (!hit || !schema) return;
  const where = `${method} ${hit.route.path} → ${status}`;
  const result = v.safeParse(schema, body);
  if (!result.success) {
    const issues = result.issues.map((i) => `${v.getDotPath(i) ?? "(root)"}: ${i.message}`).join("\n  ");
    throw new Error(`応答が説明 (Route.doc) と合わない: ${where}\n  ${issues}\n本文: ${JSON.stringify(body)}`);
  }
  const extra = extraKeys(body, result.output);
  if (extra.length > 0) {
    throw new Error(
      `応答に説明 (Route.doc) に無いキーがある: ${where}\n  ${extra.join("\n  ")}\n本文: ${JSON.stringify(body)}`
    );
  }
}

/**
 * 本文にあって、スキーマを通した後 (知らないキーを捨てた後) に無いキーの位置。
 * キーの並びは比べない (応答とスキーマで並びが違っても同じ形)。
 */
function extraKeys(body: unknown, output: unknown, at = ""): string[] {
  if (Array.isArray(body) && Array.isArray(output)) {
    return body.flatMap((item, i) => extraKeys(item, output[i], `${at}[${i}]`));
  }
  if (body && output && typeof body === "object" && typeof output === "object") {
    const out = output as Record<string, unknown>;
    return Object.entries(body as Record<string, unknown>).flatMap(([key, value]) =>
      key in out ? extraKeys(value, out[key], at ? `${at}.${key}` : key) : [at ? `${at}.${key}` : key]
    );
  }
  return [];
}
