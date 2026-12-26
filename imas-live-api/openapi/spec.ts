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
import type { GuardedHandler, Method, Route, StepDoc } from "../src/routing";

/** 説明 (Route.doc) のあるルート。 */
export type Documented = Route & { doc: RouteDoc; method: Method | readonly Method[] };

export function documented(routes: readonly Route[]): Documented[] {
  return routes.filter((r): r is Documented => r.doc !== undefined && r.method !== "ALL");
}

/** 公開する spec に出すか。運営だけの操作は出さない。 */
function isPublic(route: Documented): boolean {
  return !route.doc.adminOnly && !route.path.startsWith("/admin/");
}

export function methodsOf(route: Documented): Method[] {
  const m: Method | readonly Method[] = route.method;
  return typeof m === "string" ? [m] : [...m];
}

function stepDocs(route: Route): StepDoc[] {
  const steps = (route.handler as Partial<GuardedHandler>).steps ?? [];
  return steps.flatMap((s) => (s.doc ? [s.doc] : []));
}

/** パスの `:name` (正規表現の部分を除く)。 */
function pathParamNames(path: string): string[] {
  return [...path.replace(/\{[^}]*\}/g, "").matchAll(/:(\w+)/g)].map((m) => m[1]);
}

/** toJsonSchema の `$schema` (draft-07 の宣言) は、OpenAPI の parameter の中では要らない。 */
function withoutDialect(schema: object): object {
  const { $schema: _, ...rest } = schema as { $schema?: string };
  return rest;
}

const json = (schema: v.GenericSchema) => ({ "application/json": { schema: resolver(schema) } });

function describe(route: Documented): Parameters<typeof describeRoute>[0] {
  const { doc } = route;
  const steps = stepDocs(route);
  const auth = steps.find((s): s is { auth: "required" | "optional" } => "auth" in s)?.auth;
  const parameters = [
    ...pathParamNames(route.path).map((name) => ({
      name,
      in: "path" as const,
      required: true,
      schema: { type: "string" as const },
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
  ];
  return {
    summary: doc.summary,
    ...(doc.description ? { description: doc.description } : {}),
    tags: [...doc.tags],
    ...(parameters.length ? { parameters } : {}),
    ...(auth === "required" ? { security: [{ session: [] }] } : auth === "optional" ? { security: [{}, { session: [] }] } : {}),
    ...(doc.body ? { requestBody: { required: true, content: json(doc.body) } } : {}),
    responses: Object.fromEntries(
      Object.entries(doc.responses).map(([status, r]) => [
        status,
        { description: r.description, ...(r.schema ? { content: json(r.schema) } : {}) },
      ])
    ),
  };
}

/** 説明のあるルートから OpenAPI 3.1 の spec を作る (運営だけの操作は除く)。 */
export async function buildSpec(routes: readonly Route[] = routeTable) {
  const app = new Hono();
  for (const route of documented(routes).filter(isPublic)) {
    app.on(methodsOf(route), route.path, describeRoute(describe(route)), (c) => c.body(null));
  }
  return generateSpecs(app, {
    documentation: {
      info: {
        title: "imas-live-api",
        version: "1",
        description:
          "ImasLiveDB のコミュニティ機能 (予想セトリ・お題・タグ) の API。" +
          "ログインが要る操作には、POST /auth/login で得たセッション JWT を Bearer トークンとして付ける。",
      },
      servers: [{ url: "https://imas-live-api.tokata3011.workers.dev" }],
      components: {
        securitySchemes: {
          session: { type: "http", scheme: "bearer", description: "自前のセッション JWT (POST /auth/login で得る)" },
        },
      },
    },
  });
}
