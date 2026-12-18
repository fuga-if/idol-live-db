// test/support/openapi.ts — ルート表の説明 (Route.doc) から OpenAPI の spec を作り、
// テストの応答を説明のスキーマに照らす (imas-live-api の同名のファイルと同じ作り)。
//
// spec はテストの中だけで作る (本番の Worker に hono-openapi を載せないため)。
// 説明のあるルートだけを、何もしないハンドラで別の Hono に登録し、hono-openapi の
// generateSpecs に渡す。パスの値は guarded の前段の列から読む。

import { toJsonSchema } from "@valibot/to-json-schema";
import { Hono } from "hono";
import { describeRoute, generateSpecs, resolver } from "hono-openapi";
import * as v from "valibot";
import { routeTable } from "../../src/app";
import type { RouteDoc } from "../../src/route_doc";
import { HONO_OPTIONS, type GuardedHandler, type Route, type StepDoc } from "../../src/routing";

type Documented = Route & { doc: RouteDoc };

function documented(routes: readonly Route[]): Documented[] {
  return routes.filter((r): r is Documented => r.doc !== undefined);
}

function stepDocs(route: Route): StepDoc[] {
  const steps = (route.handler as Partial<GuardedHandler>).steps ?? [];
  return steps.flatMap((s) => (s.doc ? [s.doc] : []));
}

/** toJsonSchema の `$schema` (draft-07 の宣言) は、OpenAPI の parameter の中では要らない。 */
function withoutDialect(schema: object): object {
  const { $schema: _, ...rest } = schema as { $schema?: string };
  return rest;
}

const json = (schema: v.GenericSchema) => ({ "application/json": { schema: resolver(schema) } });

function describe(route: Documented): Parameters<typeof describeRoute>[0] {
  const { doc } = route;
  const parameters = [
    ...stepDocs(route).map((s) => ({
      name: s.pathParam,
      in: "path" as const,
      required: true,
      description: "percent-encode した id (gakuen_有村麻央 → gakuen_%E6%9C%89…)",
      schema: { type: "string" as const, minLength: 1 },
    })),
    ...Object.entries(doc.query ?? {}).map(([name, q]) => ({
      name,
      in: "query" as const,
      required: q.required ?? false,
      description: q.description,
      schema: withoutDialect(toJsonSchema(q.schema)),
    })),
  ];
  return {
    summary: doc.summary,
    ...(doc.description ? { description: doc.description } : {}),
    tags: [...doc.tags],
    ...(parameters.length ? { parameters } : {}),
    responses: Object.fromEntries(
      Object.entries(doc.responses).map(([status, r]) => [
        status,
        { description: r.description, ...(r.schema ? { content: json(r.schema) } : {}) },
      ])
    ),
  };
}

/** 説明のあるルートから OpenAPI 3.1 の spec を作る。 */
export async function buildSpec(routes: readonly Route[] = routeTable) {
  const app = new Hono();
  for (const route of documented(routes)) {
    app.get(route.path, describeRoute(describe(route)), (c) => c.body(null));
  }
  return generateSpecs(app, {
    documentation: {
      info: {
        title: "imas-data-api",
        version: "1",
        description:
          "ImasLiveDB の公開データ API (マスタの読み取り専用・認証なし)。" +
          "test/openapi.test.ts がルート表の説明から作る (手で書き換えない)。docs/ARCHITECTURE-data-api.md",
      },
      servers: [{ url: "https://idollivedb-api.fugaapp.site" }],
    },
  });
}

// ---- 応答をスキーマに照らす ----

let matcher: Hono | null = null;
const found = new Map<number, Documented>();

/** path に当たる、説明のあるルート (本番と同じ照合)。無ければ null。 */
export async function findDoc(path: string): Promise<Documented | null> {
  if (!matcher) {
    matcher = new Hono(HONO_OPTIONS);
    documented(routeTable).forEach((route, i) => {
      found.set(i, route);
      matcher!.get(route.path, (c) => c.text(String(i)));
    });
  }
  const res = await matcher.request(new URL(path, "https://x").pathname);
  return res.status === 200 ? found.get(Number(await res.text())) ?? null : null;
}

/**
 * 応答の本文が、説明のスキーマに合うかを確かめる。合わなければ例外。
 * 説明に無いキーも落とす (valibot の object は知らないキーを捨て、looseObject は残すので、
 * 捨てる前と後を比べると v.object の宣言に無いキーだけが拾える)。
 * 説明の無いルート・書いていないステータス・本文の形を書いていない応答は見ない。
 */
export async function checkResponse(path: string, status: number, body: unknown): Promise<void> {
  const route = await findDoc(path);
  const schema = route?.doc.responses[status]?.schema;
  if (!route || !schema) return;
  const where = `GET ${route.path} → ${status}`;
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

/** GET の JSON の応答を説明に照らしてから、そのまま返す (本文は clone で読む)。 */
export async function checked(request: Request, response: Response): Promise<Response> {
  if (request.method === "GET" && response.headers.get("Content-Type")?.startsWith("application/json")) {
    await checkResponse(new URL(request.url).pathname, response.status, await response.clone().json());
  }
  return response;
}
