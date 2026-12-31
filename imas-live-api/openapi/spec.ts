// openapi/spec.ts — ルート表の説明 (Route.doc) から OpenAPI の spec を作る。
//
// `npm run openapi` が結果を openapi.json に書き出し、Worker はそれを同梱して配る (src/docs.ts)。
// 本番では spec を作らないので、src/ からこのファイルを import しない
// (hono-openapi と @valibot/to-json-schema は devDependencies で、バンドルに入れない)。
//
// 説明のあるルートだけを、何もしないハンドラで別の Hono に登録し、hono-openapi の
// generateSpecs に渡す。要ログイン・パスの値・ヘッダは guarded の前段の列から読む。

import { toJsonSchema } from "@valibot/to-json-schema";
import { Hono } from "hono";
import { describeRoute, generateSpecs, resolver } from "hono-openapi";
import type * as v from "valibot";
import { routeTable } from "../src/app";
import type { RouteDoc } from "../src/route_doc";
import { stripParamRegex, type GuardedHandler, type Method, type Route, type StepDoc } from "../src/routing";

/** ルート表の 1 行の、1 つの method の説明。 */
export type Documented = { route: Route; method: Method; doc: RouteDoc };

const METHODS: readonly Method[] = ["GET", "POST", "PUT", "DELETE"];

/** その行が受ける method。"ALL" は全部 (実際に受けるものはハンドラの中で決まるので、説明は docs に書く)。 */
export function methodsOf(route: Route): readonly Method[] {
  if (route.method === "ALL") return METHODS;
  return typeof route.method === "string" ? [route.method] : route.method;
}

/** その行の method の説明。"ALL" の行の doc は、どの method のことか決まらないので見ない。 */
export function docOf(route: Route, method: Method): RouteDoc | undefined {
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

/** 公開する spec に出すか。運営だけの操作は出さない。 */
function isPublic({ route, doc }: Documented): boolean {
  return !doc.adminOnly && !route.path.startsWith("/admin/");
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

/** 説明のあるルートから OpenAPI 3.1 の spec を作る (運営だけの操作は除く)。 */
export async function buildSpec(routes: readonly Route[] = routeTable) {
  const app = new Hono();
  // OpenAPI は、値の名前だけが違うパス (/writers/{handle} と /writers/{id}) を同じものとみなし、並べて書けない。
  // 正規表現で振り分けているルートは先の 1 つだけを出す。説明が違えば、書き落とさないように止める。
  const seen = new Map<string, RouteDoc>();
  for (const d of documented(routes).filter(isPublic)) {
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
        description:
          "ImasLiveDB のコミュニティ機能 (予想セトリ・お題・タグ・ブログ・歌詞・編集など) の API。" +
          "ログインが要る操作には、POST /auth/login で得たセッション JWT を Bearer トークンとして付ける。",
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
