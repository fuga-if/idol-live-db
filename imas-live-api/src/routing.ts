// routing.ts — ルート表 (method + パス + ハンドラ) を Hono の app に登録する。
//
// 各 routes/*.ts はルート表 (Route[]) を export し、app.ts が ROUTES の順に登録する。
// Hono は一致したハンドラを登録順に試すので、移行前の「上から順に試し、最初に応答を
// 返したものが勝ち」と同じ順で決まる。ハンドラが null を返したら次へ回す (next())。
//
// 移行前と変えないための決めごと:
//   - パラメータはデコードしない生のセグメントで渡す。ルートの中で decodePathParam が
//     壊れた符号化を 400 にし、%2F を含む ID をそのまま引く。c.req.param() はデコード済みで、
//     壊れた符号化でも例外を投げないので使わない。
//   - method はリクエストの生の値で比べる。Hono は HEAD を GET のルートに回すが、移行前は
//     GET のルートが HEAD に応答しなかった (404)。

import type { Hono, MiddlewareHandler } from "hono";
import type { HonoOptions } from "hono/hono-base";
import type { AppEnv } from "./hono_context";
import { releaseHeldIpRateLimits } from "./rate_limit";
import type { RouteDoc } from "./route_doc";
import type { RouteContext } from "./routes/context";

export type Method = "GET" | "POST" | "PUT" | "DELETE";

/**
 * Hono の app の設定。app.ts と、ルート表を直接試すテスト (test/support/routes.ts) で揃える。
 * strict: 末尾のスラッシュを区別する (/polls/ は /polls と別のパスで 404)。既定に頼らず明示する。
 * getPath: 照合に使うパスは url.pathname をデコードせずに使う。Hono の既定は decodeURI した
 *   パスで照合するが、ルートの中では生のセグメントを decodePathParam で確かめている
 *   (壊れた符号化は 400、%2F を含む ID はそのまま引ける)。照合とルートの中で見るパスを揃える。
 */
export const HONO_OPTIONS = {
  strict: true,
  getPath: (request: Request) => new URL(request.url).pathname,
} satisfies HonoOptions<AppEnv>;

/** 生のパスパラメータ (デコードしていない)。名前はパスの `:name` の部分。 */
export type RawParams = Record<string, string>;

export type RouteHandler = (ctx: RouteContext, params: RawParams) => Promise<Response | null> | Response | null;

export interface Route {
  /** "ALL" は method を見ない (GET / の一覧だけ)。 */
  method: Method | readonly Method[] | "ALL";
  /**
   * Hono のパス。パラメータは `:name` か `:name{正規表現}`。正規表現は 1 セグメントに収める
   * (`.` ではなく `[^/]` を使う。Hono の正規表現のパラメータは / にも一致させられるため)。
   */
  path: string;
  handler: RouteHandler;
  /** API の説明 (OpenAPI の spec の元)。無いルートは spec に出ないだけで、動きは変わらない。 */
  doc?: RouteDoc;
  /** method ごとの説明。1 つの行で複数の method を受けるルート ("ALL" と method の配列) はこちらに書く。 */
  docs?: Readonly<Partial<Record<Method, RouteDoc>>>;
}

/**
 * ハンドラの前段の確認 (認証・パスの値のデコード・端末と IP の枠)。通すならハンドラに渡す値、
 * 止めるならそのまま返す応答。どれも routes/steps.ts にある。
 */
export type Step<T extends object> = ((ctx: RouteContext, params: RawParams) => Promise<T | Response> | T | Response) & {
  /** spec に書くこと (要ログイン・パスの値・ヘッダ)。test/support/openapi.ts が読む。 */
  doc?: StepDoc;
};

export type StepDoc =
  | { auth: "required" | "optional" }
  | { pathParam: string }
  | { header: string; description: string };

/** 前段の列が渡す値をまとめた型 (前から順に足す)。 */
export type StepVars<S extends readonly unknown[]> = S extends readonly [infer F, ...infer R]
  ? StepOut<F> & StepVars<R>
  : unknown;
type StepOut<F> = F extends (...args: never[]) => infer R ? Exclude<Awaited<R>, Response> : never;

/**
 * 前段の確認を、書いた順に走らせてからハンドラを呼ぶ。どれかが応答を返したらそこで止める。
 * 401 と 400 のどちらを先に返すかはルートごとに違う (パスの値を先に確かめるルートと、
 * 認証を先にするルートがある) ので、順は全ルートで揃えず、ルートごとに書く。
 *
 *   handler: guarded(pathParam("id", "poll_id"), authUser)(deletePoll)
 *
 * 2 段に分けてあるのは、前段の列とハンドラを 1 回の呼び出しで渡すと、TypeScript が
 * pathParam("id", ...) の名前を "id" と推論できず、ハンドラに渡す値の型が崩れるため。
 */
export function guarded<const S extends readonly Step<object>[]>(...steps: S) {
  return (
    handler: (ctx: RouteContext, vars: StepVars<S>, params: RawParams) => Promise<Response | null> | Response | null
  ): GuardedHandler =>
    Object.assign(
      async (ctx: RouteContext, params: RawParams) => {
        const vars: Record<string, unknown> = {};
        for (const step of steps) {
          const out = await step(ctx, params);
          if (out instanceof Response) return out;
          Object.assign(vars, out);
        }
        return handler(ctx, vars as StepVars<S>, params);
      },
      { steps }
    );
}

/** guarded が返すハンドラ。前段の列を spec のために持っている。 */
export type GuardedHandler = RouteHandler & { steps: readonly Step<object>[] };

/** 通すなら null、止めるなら応答を返す関所 (アプリ証明のゲート)。 */
export type Gate = (ctx: RouteContext) => Promise<Response | null>;

/** パターンから `{正規表現}` を取り除く (中の `[^/]` や `{1,40}` で区切りを誤らないように)。 */
export function stripParamRegex(pattern: string): string {
  let out = "";
  let depth = 0;
  for (const ch of pattern) {
    if (ch === "{") depth++;
    else if (ch === "}") depth--;
    else if (depth === 0) out += ch;
  }
  return out;
}

/**
 * パスのパターンと実際のパスをセグメントごとに突き合わせて、生のパラメータを取り出す。
 * パラメータは 1 セグメントに収まる (正規表現は / に一致させない) ので、位置で対応する。
 */
export function rawParams(pattern: string, path: string): RawParams {
  const names = stripParamRegex(pattern).split("/");
  const values = path.split("/");
  const params: RawParams = {};
  for (let i = 0; i < names.length; i++) {
    const seg = names[i];
    if (!seg.startsWith(":")) continue;
    params[seg.slice(1)] = values[i];
  }
  return params;
}

export function registerRoutes(app: Hono<AppEnv>, routes: readonly Route[]): void {
  for (const route of routes) {
    const methods: readonly Method[] | null =
      route.method === "ALL" ? null : typeof route.method === "string" ? [route.method] : route.method;
    const handler: MiddlewareHandler<AppEnv> = async (c, next) => {
      const ctx = c.get("route");
      if (methods && !(methods as readonly string[]).includes(ctx.request.method)) return next();
      let res: Response | null;
      try {
        res = await route.handler(ctx, rawParams(route.path, ctx.path));
      } finally {
        // IP の枠を取ったまま成功にしなかった分 (断った・何もしなかった・例外) を返す (rate_limit.ts)。
        await releaseHeldIpRateLimits(ctx.env.DB, ctx.request);
      }
      if (res) return res;
      return next();
    };
    if (methods) app.on([...methods], route.path, handler);
    else app.all(route.path, handler);
  }
}

/** 関所をすべてのパスに掛ける。止めなければ次へ。 */
export function registerGate(app: Hono<AppEnv>, gate: Gate): void {
  app.use("*", async (c, next) => {
    const res = await gate(c.get("route"));
    if (res) return res;
    return next();
  });
}
