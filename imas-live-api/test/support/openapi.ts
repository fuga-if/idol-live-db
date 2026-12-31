// test/support/openapi.ts — ルート表の説明 (Route.doc) から OpenAPI の spec を作り、
// テストの応答を説明のスキーマに照らす。
//
// spec はテストの中だけで作る (本番の Worker に hono-openapi を載せないため)。
// 説明のあるルートだけを、何もしないハンドラで別の Hono に登録し、hono-openapi の
// generateSpecs に渡す。要ログイン・パスの値・ヘッダは guarded の前段の列から読む。

import { toJsonSchema } from "@valibot/to-json-schema";
import { Hono } from "hono";
import { describeRoute, generateSpecs, resolver } from "hono-openapi";
import * as v from "valibot";
import { routeTable } from "../../src/app";
import type { RouteDoc } from "../../src/route_doc";
import { HONO_OPTIONS, stripParamRegex, type GuardedHandler, type Method, type Route, type StepDoc } from "../../src/routing";

/** ルート表の 1 行の、1 つの method の説明。 */
type Documented = { route: Route; method: Method; doc: RouteDoc };

const METHODS: readonly Method[] = ["GET", "POST", "PUT", "DELETE"];

/** その行が受ける method。"ALL" は全部 (実際に受けるものはハンドラの中で決まるので、説明は docs に書く)。 */
function methodsOf(route: Route): readonly Method[] {
  if (route.method === "ALL") return METHODS;
  return typeof route.method === "string" ? [route.method] : route.method;
}

/** その行の method の説明。"ALL" の行の doc は、どの method のことか決まらないので見ない。 */
function docOf(route: Route, method: Method): RouteDoc | undefined {
  return route.docs?.[method] ?? (route.method === "ALL" ? undefined : route.doc);
}

function documented(routes: readonly Route[]): Documented[] {
  return routes.flatMap((route) =>
    methodsOf(route).flatMap((method) => {
      const doc = docOf(route, method);
      return doc ? [{ route, method, doc }] : [];
    })
  );
}

function stepDocs(route: Route): StepDoc[] {
  const steps = (route.handler as Partial<GuardedHandler>).steps ?? [];
  return steps.flatMap((s) => (s.doc ? [s.doc] : []));
}

/** パスの `:name` (正規表現の部分を除く)。 */
function pathParamNames(path: string): string[] {
  return [...stripParamRegex(path).matchAll(/:(\w+)/g)].map((m) => m[1]);
}

/** toJsonSchema の `$schema` (draft-07 の宣言) は、OpenAPI の parameter の中では要らない。 */
function withoutDialect(schema: object): object {
  const { $schema: _, ...rest } = schema as { $schema?: string };
  return rest;
}

const json = (schema: v.GenericSchema) => ({ "application/json": { schema: resolver(schema) } });
const binary = (type: string) => ({ [type]: { schema: { type: "string" as const, ...(type.startsWith("text/") ? {} : { format: "binary" }) } } });

const SECURITY: Record<NonNullable<RouteDoc["auth"]>, Record<string, string[]>[]> = {
  required: [{ session: [] }],
  optional: [{}, { session: [] }],
  operator: [{ session: [] }, { pushToken: [] }],
};

function describe({ route, doc }: Documented): Parameters<typeof describeRoute>[0] {
  const steps = stepDocs(route);
  const auth = doc.auth ?? steps.find((s): s is { auth: "required" | "optional" } => "auth" in s)?.auth;
  const parameters = [
    ...pathParamNames(route.path).map((name) => ({
      name,
      in: "path" as const,
      required: true,
      ...(doc.params?.[name]?.description ? { description: doc.params[name].description } : {}),
      schema: doc.params?.[name]?.schema ? withoutDialect(toJsonSchema(doc.params[name].schema)) : { type: "string" as const },
    })),
    ...Object.entries(doc.query ?? {}).map(([name, q]) => ({
      name,
      in: "query" as const,
      required: q.required ?? false,
      description: q.description,
      schema: withoutDialect(toJsonSchema(q.schema)),
    })),
    ...steps.flatMap((s) =>
      "header" in s
        ? [{ name: s.header, in: "header" as const, required: true, description: s.description, schema: { type: "string" as const } }]
        : []
    ),
    ...Object.entries(doc.headers ?? {}).map(([name, h]) => ({
      name,
      in: "header" as const,
      required: h.required ?? false,
      description: h.description,
      schema: { type: "string" as const },
    })),
  ];
  return {
    summary: doc.summary,
    ...(doc.description ? { description: doc.description } : {}),
    tags: [...doc.tags],
    ...(parameters.length ? { parameters } : {}),
    ...(auth ? { security: SECURITY[auth] } : {}),
    ...(doc.body ? { requestBody: { required: !doc.bodyOptional, content: json(doc.body) } } : {}),
    ...(doc.bodyContentTypes ? { requestBody: { required: true, content: Object.assign({}, ...doc.bodyContentTypes.map(binary)) } } : {}),
    responses: Object.fromEntries(
      Object.entries(doc.responses).map(([status, r]) => [
        status,
        {
          description: r.description,
          ...(r.schema ? { content: json(r.schema) } : r.contentType ? { content: binary(r.contentType) } : {}),
        },
      ])
    ),
  };
}

/** 説明のあるルートから OpenAPI 3.1 の spec を作る。 */
export async function buildSpec(routes: readonly Route[] = routeTable) {
  const app = new Hono();
  // OpenAPI は、値の名前だけが違うパス (/writers/{handle} と /writers/{id}) を同じものとみなし、並べて書けない。
  // 正規表現で振り分けているルートは先の 1 つだけを出す。説明が違えば、書き落とさないように止める。
  const seen = new Map<string, RouteDoc>();
  for (const d of documented(routes)) {
    const shape = `${d.method} ${stripParamRegex(d.route.path).replace(/:\w+/g, "{}")}`;
    const same = seen.get(shape);
    if (same && same !== d.doc) throw new Error(`同じ形のパスに違う説明がある: ${d.method} ${d.route.path}`);
    if (same) continue;
    seen.set(shape, d.doc);
    app.on(d.method, stripParamRegex(d.route.path), describeRoute(describe(d)), (c) => c.body(null));
  }
  return generateSpecs(app, {
    // 既定では、拡張子のあるパス (assetlinks.json) を静的ファイルとみなして落とす。
    excludeStaticFile: false,
    documentation: {
      info: {
        title: "imas-live-api",
        version: "1",
        description: "ImasLiveDB のコミュニティ API。test/openapi.node.test.ts がルート表の説明から作る (手で書き換えない)。",
      },
      servers: [{ url: "https://imas-live-api.tokata3011.workers.dev" }],
      components: {
        securitySchemes: {
          session: { type: "http", scheme: "bearer", description: "自前のセッション JWT (POST /auth/login で得る)" },
          pushToken: { type: "apiKey", in: "header", name: "X-Push-Token", description: "歌詞の運用者トークン" },
        },
      },
    },
  });
}

// ---- 応答をスキーマに照らす ----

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
