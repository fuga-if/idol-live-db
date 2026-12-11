import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { defineWorkersConfig, readD1Migrations } from "@cloudflare/vitest-pool-workers/config";

// pool-workers の isolated storage は、テストの開始時と終了時に workerd から Node 側の
// loopback サーバへ HTTP で要求を送る。このサーバを立てる miniflare は keepAliveTimeout を
// 設定しておらず、Node の既定 (5 秒) のままになる。開始から終了まで 5 秒を超えたテストでは、
// 開始時に使った接続を Node が先に閉じ、workerd がそれを使い回して Network connection lost で
// 巻き戻しが落ちる。上流の miniflare が新しい版で入れたのと同じ値 (0 = 無期限) を当てて止める。
const createServer = http.createServer;
http.createServer = ((...args: Parameters<typeof http.createServer>) => {
  const server = createServer(...args);
  server.keepAliveTimeout = 0;
  return server;
}) as typeof http.createServer;

// テストは Workers ランタイム上で走らせる。Request/Response/crypto 等が本番と同じ実装に
// なるので、Node の polyfill と本番で挙動が割れる事故 (署名検証・ヘッダ大小文字等) を防げる。
//
// D1 は miniflare のローカル DB (本番には触らない)。各テストファイルの前に
// test/support/apply_migrations.ts が migrations/ を番号順に当てる。
// isolatedStorage (既定で有効) により、テスト内の書き込みはテストの終わりに巻き戻る。
export default defineWorkersConfig(async () => {
  const migrations = (await readD1Migrations(path.join(__dirname, "migrations"))).map((m) => ({
    ...m,
    // wrangler の分割は、最後の文の後ろに残ったコメント (0010 の末尾) を中身の無い 1 文として返す。
    // D1 は文を含まない SQL を拒むので、コメントだけの断片を落としてから当てる
    // (適用済みの migration は書き換えられない)。
    queries: m.queries.filter((q) => q.replace(/--[^\n]*/g, "").trim() !== ""),
  }));
  return {
    test: {
      include: ["test/**/*.test.ts"],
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
      poolOptions: {
        workers: {
          wrangler: { configPath: "./wrangler.jsonc" },
          miniflare: {
            // nodejs_compat は vitest-pool-workers の要件。本番 Worker には不要なので
            // wrangler.jsonc は触らず、テスト実行時だけ足す。
            compatibilityFlags: ["nodejs_compat"],
            // CKDB_SCHEMA: CloudKit スキーマの正本。ck_schema.ts の型表と食い違っていないかを
            // test/ck_schema_sync.test.ts が突き合わせる (workerd からは fs が読めないのでここで渡す)。
            bindings: {
              TEST_MIGRATIONS: migrations,
              P_DESK_INGEST: "off",
              CKDB_SCHEMA: fs.readFileSync(path.join(__dirname, "../tools/cloudkit_schema.ckdb"), "utf8"),
            },
          },
        },
      },
    },
  };
});
