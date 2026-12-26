// test/support/fetch_mock.ts — 外への fetch を差し替える (旧 cloudflare:test の fetchMock の代わり)。
//
// @cloudflare/vitest-pool-workers は fetchMock (undici の MockAgent) を持っていたが、後継の
// @cloudflare/vitest-plugin には無い。テストが使っていた範囲だけを、同じ呼び方で用意する:
//
//   fetchMock.get(origin).intercept({ path, method }).reply(status, body)   // 1 回だけ
//     .persist()   // 何度でも
//     .times(n)    // n 回
//   fetchMock.get(origin).intercept({ path }).replyWithError(error)   // 通信そのものの失敗 (fetch が投げる)
//   fetchMock.assertNoPendingInterceptors()   // 使われていない待ち受けがあれば落とす
//
// 決めごとは MockAgent と同じ:
//   - path はパス + クエリ (`/a?b=1`) と完全一致で比べる。正規表現・関数ならそれで試す。
//   - method を省くと GET。
//   - 一致する待ち受けを登録順に探し、使い切ったものは飛ばす。
//   - どれにも一致しない要求は例外 (disableNetConnect。外へは出さない)。
//   - body がオブジェクトなら JSON にする。関数なら要求 ({ path, method, body, headers, origin }) を渡して呼ぶ。
//   - reply(fn) の 1 引数の形は { statusCode, data, responseOptions } を返させる。
//   - 待ち受けが残っている = persist でないのに回数を使い切っていない、または persist で一度も使われていない。
//
// Worker のコードはテストと同じ isolate で動くので、globalThis.fetch を差し替えれば Worker の fetch にも効く。
// 待ち受けはテストファイルごとに消す (no_network.ts の beforeAll)。旧 fetchMock もファイルごとに作り直されていた。

type PathMatcher = string | RegExp | ((path: string) => boolean);

interface MockRequest {
  path: string;
  method: string;
  body: string | undefined;
  headers: Record<string, string>;
  origin: string;
}

type ReplyData = unknown;
interface ReplyOptions {
  headers?: Record<string, string>;
}
interface ReplyResult {
  statusCode: number;
  data?: ReplyData;
  responseOptions?: ReplyOptions;
}

interface Interceptor {
  origin: string;
  path: PathMatcher;
  method: string;
  reply: (req: MockRequest) => ReplyResult | Promise<ReplyResult>;
  times: number;
  timesInvoked: number;
  persist: boolean;
}

const interceptors: Interceptor[] = [];
const realFetch = globalThis.fetch;

function normalizeOrigin(origin: string): string {
  return new URL(origin).origin;
}

function matches(i: Interceptor, req: MockRequest): boolean {
  if (i.origin !== req.origin || i.method !== req.method) return false;
  if (!i.persist && i.timesInvoked >= i.times) return false;
  if (typeof i.path === "string") return i.path === req.path;
  return i.path instanceof RegExp ? i.path.test(req.path) : i.path(req.path);
}

function toBody(data: ReplyData): BodyInit | null {
  if (data === undefined || data === null) return null;
  if (typeof data === "string" || data instanceof ArrayBuffer || ArrayBuffer.isView(data)) return data as BodyInit;
  return JSON.stringify(data);
}

async function mockedFetch(input: RequestInfo | URL, init?: RequestInit): Promise<Response> {
  const request = new Request(input, init);
  const url = new URL(request.url);
  const req: MockRequest = {
    path: url.pathname + url.search,
    method: request.method,
    body: request.body ? await request.text() : undefined,
    headers: Object.fromEntries(request.headers),
    origin: url.origin,
  };
  const hit = interceptors.find((i) => matches(i, req));
  if (!hit) {
    throw new Error(`fetchMock: 待ち受けの無い要求 (外へは出さない): ${req.method} ${req.origin}${req.path}`);
  }
  hit.timesInvoked++;
  const { statusCode, data, responseOptions } = await hit.reply(req);
  // 204 / 304 などは本文を持てない。
  const body = [101, 204, 205, 304].includes(statusCode) ? null : toBody(data);
  return new Response(body, { status: statusCode, headers: responseOptions?.headers });
}

class Scope {
  constructor(private readonly i: Interceptor) {}
  /** 何度でも使える。 */
  persist(): this {
    this.i.persist = true;
    return this;
  }
  /** n 回使える。 */
  times(n: number): this {
    this.i.times = n;
    return this;
  }
}

class PendingInterceptor {
  constructor(
    private readonly origin: string,
    private readonly path: PathMatcher,
    private readonly method: string
  ) {}

  reply(fn: (req: MockRequest) => ReplyResult | Promise<ReplyResult>): Scope;
  reply(status: number, data: (req: MockRequest) => ReplyData, options?: ReplyOptions): Scope;
  reply(status: number, data?: ReplyData, options?: ReplyOptions): Scope;
  reply(
    statusOrFn: number | ((req: MockRequest) => ReplyResult | Promise<ReplyResult>),
    data?: ReplyData | ((req: MockRequest) => ReplyData),
    options?: ReplyOptions
  ): Scope {
    const reply =
      typeof statusOrFn === "function"
        ? statusOrFn
        : async (req: MockRequest): Promise<ReplyResult> => ({
            statusCode: statusOrFn,
            data: typeof data === "function" ? await (data as (r: MockRequest) => ReplyData)(req) : data,
            responseOptions: options,
          });
    const i: Interceptor = { origin: this.origin, path: this.path, method: this.method, reply, times: 1, timesInvoked: 0, persist: false };
    interceptors.push(i);
    return new Scope(i);
  }

  /** 応答を返さず、通信が失敗したことにする (fetch が error を投げる)。 */
  replyWithError(error: Error): Scope {
    return this.reply(() => {
      throw error;
    });
  }
}

class MockPool {
  constructor(private readonly origin: string) {}
  intercept({ path, method = "GET" }: { path: PathMatcher; method?: string }): PendingInterceptor {
    return new PendingInterceptor(this.origin, path, method.toUpperCase());
  }
}

export const fetchMock = {
  get(origin: string): MockPool {
    return new MockPool(normalizeOrigin(origin));
  },
  /** 待ち受けを消して、fetch を差し替える (外へは出さない)。 */
  activate(): void {
    interceptors.length = 0;
    globalThis.fetch = mockedFetch as typeof fetch;
  },
  /** 元の fetch に戻す。 */
  deactivate(): void {
    interceptors.length = 0;
    globalThis.fetch = realFetch;
  },
  /** 使われていない待ち受けがあれば例外。 */
  assertNoPendingInterceptors(): void {
    const pending = interceptors.filter((i) => (i.persist ? i.timesInvoked === 0 : i.timesInvoked < i.times));
    if (pending.length > 0) {
      const list = pending.map((i) => `  ${i.method} ${i.origin}${typeof i.path === "function" ? "(関数)" : String(i.path)}`).join("\n");
      throw new Error(`fetchMock: 使われていない待ち受けがある:\n${list}`);
    }
  },
};
