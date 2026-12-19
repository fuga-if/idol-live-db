// cloudflare:test の env の型 (Cloudflare.Env)。wrangler.jsonc のバインディング (Env) に、
// vitest.config.mts がテスト用に足すバインディングを加えたもの。
import type { D1Migration } from "cloudflare:test";
import type { Env as WorkerEnv } from "../src/env";

declare global {
  namespace Cloudflare {
    interface Env extends WorkerEnv {
      TEST_MIGRATIONS: D1Migration[];
    }
  }
}
