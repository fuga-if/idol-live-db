import path from "node:path";
import { cloudflareTest, readD1Migrations } from "@cloudflare/vitest-plugin";
import { defineConfig } from "vitest/config";

// テストは Workers ランタイム上で走らせる。Request/Response/crypto 等が本番と同じ実装に
// なるので、Node の polyfill と本番で挙動が割れる事故 (署名検証・ヘッダ大小文字等) を防げる。
//
// D1 は miniflare のローカル DB (本番には触らない)。各テストの前に
// test/support/apply_migrations.ts が中身を消して migrations/ を番号順に当てる
// (vitest-plugin はテスト内の書き込みを巻き戻さないので、テストごとに空から始める)。
export default defineConfig(async () => {
  const migrations = (await readD1Migrations(path.join(import.meta.dirname, "migrations"))).map((m) => ({
    ...m,
    // wrangler の分割は、最後の文の後ろに残ったコメント (0010 の末尾) を中身の無い 1 文として返す。
    // D1 は文を含まない SQL を拒むので、コメントだけの断片を落としてから当てる
    // (適用済みの migration は書き換えられない)。
    queries: m.queries.filter((q) => q.replace(/--[^\n]*/g, "").trim() !== ""),
  }));
  return {
    plugins: [
      cloudflareTest({
        wrangler: { configPath: "./wrangler.jsonc" },
        miniflare: {
          // nodejs_compat は vitest-plugin の要件。本番 Worker には不要なので
          // wrangler.jsonc は触らず、テスト実行時だけ足す。
          compatibilityFlags: ["nodejs_compat"],
          bindings: { TEST_MIGRATIONS: migrations, P_DESK_INGEST: "off" },
        },
      }),
    ],
    test: {
      include: ["test/**/*.test.ts"],
      // IP の分の枠を数えるテストは 1 件で 120 回以上呼ぶので、1 本で走らせても 3〜7 秒かかり、
      // 全体を並べて走らせるとさらに延びる。旧 @cloudflare/vitest-pool-workers は既定の 5 秒で
      // 止めていなかったが、@cloudflare/vitest-plugin (vitest 4) は止めるので、余裕を持たせる。
      testTimeout: 20_000,
      // workerd 上では V8 のカバレッジ API が使えないので istanbul (ソース計装) 一択。
      // enabled: true にして `npm test` が常にレポートを吐くようにしてある。別スクリプトに
      // 分けると CI でも手元でも「測り忘れた回」ができて、数値が飛び飛びになる。
      coverage: {
        enabled: true,
        provider: "istanbul",
        include: ["src/**/*.ts"],
        // json-summary: 全体の数値 / json: ファイル単位の内訳。どちらも
        // vitest-coverage-report-action が読む (前者は必須、後者が無いとファイル別が出ない)。
        reporter: ["text", "html", "json-summary", "json"],
        reportsDirectory: "./coverage",
        // 既定 (false) だとテストが 1 件でも落ちた回はレポートを書かない。CI は落ちた回こそ
        // 数値を見たいので、worker-guard.yml の if: always() と対にして常に書かせる。
        reportOnFailure: true,
      },
      setupFiles: ["./test/support/apply_migrations.ts", "./test/support/no_network.ts"],
    },
  };
});
