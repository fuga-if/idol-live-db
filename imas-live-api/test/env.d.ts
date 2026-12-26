// cloudflare:test の env の型 (Cloudflare.Env)。wrangler.jsonc のバインディング (Env) に、
// vitest.config.mts がテスト用に足すバインディングを加えたもの。
import type { D1Migration } from "cloudflare:test";
import type { Env as WorkerEnv } from "../src/env";

declare global {
  namespace Cloudflare {
    interface Env extends WorkerEnv {
      TEST_MIGRATIONS: D1Migration[];
      /** migrations を当てた直後の D1 を作り直す文の列 (support/d1_snapshot.mts)。 */
      TEST_D1_SNAPSHOT: string[];
      /** CloudKit のスキーマの元になるファイル (tools/cloudkit_schema.ckdb) の中身。 */
      CKDB_SCHEMA: string;
    }
  }
}
