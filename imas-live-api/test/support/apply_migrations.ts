// テストごとに、ローカルの D1 などを空にしてから、migrations を当てた直後の状態に作り直す (vitest.config.mts の setupFiles)。
//
// 旧 @cloudflare/vitest-pool-workers は、テスト内の書き込みをテストの終わりに巻き戻していた
// (isolatedStorage)。後継の @cloudflare/vitest-plugin は巻き戻さないので、テストの前に reset() で
// バインディングの中身 (D1・R2・Cache など) を消し、表を作り直す。
//
// 作り直す文の列 (TEST_D1_SNAPSHOT) は、vitest.config.mts が migrations から 1 回だけ作る
// (support/d1_snapshot.mts)。migrations を毎回 D1 に当てるより 1 テストあたり 200 ms ほど速い。
import { env, reset } from "cloudflare:test";
import { beforeEach } from "vitest";

beforeEach(async () => {
  await reset();
  await env.DB.batch(env.TEST_D1_SNAPSHOT.map((sql) => env.DB.prepare(sql)));
});
