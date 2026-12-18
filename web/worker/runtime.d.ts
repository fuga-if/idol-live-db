// Workers ランタイムの型のうち、このディレクトリが使う分だけ (web は @cloudflare/workers-types を入れていない)。

interface Fetcher {
  fetch(input: Request | string | URL, init?: RequestInit): Promise<Response>;
}

interface ExecutionContext {
  waitUntil(promise: Promise<unknown>): void;
}

interface HTMLRewriterElement {
  setAttribute(name: string, value: string): HTMLRewriterElement;
  setInnerContent(content: string, options?: { html?: boolean }): HTMLRewriterElement;
  append(content: string, options?: { html?: boolean }): HTMLRewriterElement;
}

declare class HTMLRewriter {
  on(selector: string, handlers: { element?(element: HTMLRewriterElement): void }): HTMLRewriter;
  transform(response: Response): Response;
}

interface CacheStorage {
  readonly default: Cache;
}

declare module "*.wasm" {
  const module: WebAssembly.Module;
  export default module;
}
