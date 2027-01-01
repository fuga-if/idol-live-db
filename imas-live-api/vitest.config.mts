import fs from "node:fs";
import path from "node:path";
import { cloudflareTest, readD1Migrations } from "@cloudflare/vitest-plugin";
import { configDefaults, defineConfig } from "vitest/config";
import { d1Snapshot } from "./test/support/d1_snapshot.mts";

// テストは原則 Workers ランタイム上で走らせる。Request/Response/crypto 等が本番と同じ実装に
// なるので、Node の polyfill と本番で挙動が割れる事故 (署名検証・ヘッダ大小文字等) を防げる。
// D1 などのバインディングを使わないテスト (`*.node.test.ts`) だけは Node で走らせる (下の projects)。
//
// D1 は miniflare のローカル DB (本番には触らない)。各テストの前に
// test/support/apply_migrations.ts が中身を消し、migrations を当てた直後の状態に作り直す
// (vitest-plugin はテスト内の書き込みを巻き戻さないので、テストごとに空から始める)。
// 作り直す文の列は、ここで 1 回だけ Node の SQLite に migrations を当てて作る (d1_snapshot.mts)。
// PARITY=1 (npm run test:parity) のときは、同じテストを旧の実装 (Hono 移行前の src の写し、
// .parity-legacy/) にも流して、応答・D1・外への要求を比べる (test/parity/setup.ts)。
// 旧の側には別の D1 と R2 を持たせ、カバレッジは旧の写しで取る (旧の分岐のうち、比べていない所が分かる)。
const parity = process.env.PARITY === "1";

export default defineConfig(async () => {
  const migrations = (await readD1Migrations(path.join(import.meta.dirname, "migrations"))).map((m) => ({
    ...m,
    // wrangler の分割は、最後の文の後ろに残ったコメント (0010 の末尾) を中身の無い 1 文として返す。
    // D1 は文を含まない SQL を拒むので、コメントだけの断片を落としてから当てる
    // (適用済みの migration は書き換えられない)。
    queries: m.queries.filter((q) => q.replace(/--[^\n]*/g, "").trim() !== ""),
  }));
  // workerd で走らせる project と、Node で走らせる project の 2 つに分ける。
  //   workers … D1・R2・Cache API を使うテスト (index.ts の入口から通すものなど)。本番と同じランタイムで試す
  //   node    … D1 などのバインディングを使わないテスト (`*.node.test.ts`。関数を直接呼ぶものと、
  //             Hono のインスタンスに偽の D1 (support/stub_d1.ts) を渡すもの)。workerd を起こさず、
  //             各テストの前の D1 の作り直し (apply_migrations.ts) も払わない
  // バインディングを使うテストを `*.node.test.ts` にすると、env が無くて落ちる。
  return {
    test: {
      // IP の分の枠を数えるテストは 1 件で 120 回以上呼ぶので、1 本で走らせても 3〜7 秒かかり、
      // 全体を並べて走らせるとさらに延びる。旧 @cloudflare/vitest-pool-workers は既定の 5 秒で
      // 止めていなかったが、@cloudflare/vitest-plugin (vitest 4) は止めるので、余裕を持たせる。
      // parity では 1 回の呼び出しを新と旧の 2 回流すので、さらに延ばす。
      testTimeout: parity ? 60_000 : 20_000,
      // workerd 上では V8 のカバレッジ API が使えないので istanbul (ソース計装) 一択 (Node の project も同じにそろえる)。
      // enabled: true にして `npm test` が常にレポートを吐くようにしてある。別スクリプトに
      // 分けると CI でも手元でも「測り忘れた回」ができて、数値が飛び飛びになる。
      coverage: {
        enabled: true,
        provider: "istanbul",
        include: parity ? [".parity-legacy/src/**/*.ts"] : ["src/**/*.ts"],
        // json-summary: 全体の数値 / json: ファイル単位の内訳。どちらも
        // vitest-coverage-report-action が読む (前者は必須、後者が無いとファイル別が出ない)。
        reporter: ["text", "html", "json-summary", "json"],
        reportsDirectory: parity ? "./coverage-parity" : "./coverage",
        // 既定 (false) だとテストが 1 件でも落ちた回はレポートを書かない。CI は落ちた回こそ
        // 数値を見たいので、worker-guard.yml の if: always() と対にして常に書かせる。
        reportOnFailure: true,
      },
      projects: [
        {
          extends: true,
          plugins: [
            cloudflareTest({
              wrangler: { configPath: "./wrangler.jsonc" },
              miniflare: {
                // nodejs_compat は vitest-plugin の要件。本番 Worker には不要なので
                // wrangler.jsonc は触らず、テスト実行時だけ足す。
                compatibilityFlags: ["nodejs_compat"],
                bindings: {
                  TEST_MIGRATIONS: migrations,
                  TEST_D1_SNAPSHOT: d1Snapshot(migrations),
                  P_DESK_INGEST: "off",
                  // ck_schema.ts の型表が CloudKit のスキーマと食い違っていないかを ck_schema_sync.test.ts が
                  // 突き合わせる (workerd からはファイルを読めないので、ここで渡す)。
                  CKDB_SCHEMA: fs.readFileSync(path.join(import.meta.dirname, "../tools/cloudkit_schema.ckdb"), "utf8"),
                },
                ...(parity ? { d1Databases: ["DB_LEGACY"], r2Buckets: ["NOTE_IMAGES_LEGACY"] } : {}),
              },
            }),
          ],
          test: {
            name: "workers",
            // parity では、全ルートに正常でない要求を送るテスト (test/parity/*.parity.ts) も足す。
            include: parity ? ["test/**/*.test.ts", "test/parity/**/*.parity.ts"] : ["test/**/*.test.ts"],
            exclude: [
              ...configDefaults.exclude,
              "test/**/*.node.test.ts",
              // parity は呼び出しを 1 本ずつ流すので、2 本の要求をそろえて待つ反例のテストは流せない。
              ...(parity ? ["test/quint_counterexamples.test.ts"] : []),
            ],
            // vitest-plugin は既定でテストファイルごとに workerd のランタイムを起こし直し、1 ファイル 3 秒前後かかる
            // (80 ファイルで全体の半分以上)。ランタイムを同じ worker の次のファイルに使い回す。
            // ストレージは worker (ランタイム) ごとに別なので、並べて走るファイルどうしは混ざらない。
            // 同じ worker で前に走ったファイルの D1 は、各テストの前に作り直すので残らない (apply_migrations.ts)。
            isolate: false,
            setupFiles: [
              "./test/support/fresh_modules.ts",
              "./test/support/apply_migrations.ts",
              "./test/support/no_network.ts",
              ...(parity ? ["./test/parity/setup.ts"] : []),
            ],
          },
        },
        {
          extends: true,
          test: {
            name: "node",
            environment: "node",
            include: ["test/**/*.node.test.ts"],
            setupFiles: ["./test/support/no_network.ts"],
          },
        },
      ],
    },
  };
});
