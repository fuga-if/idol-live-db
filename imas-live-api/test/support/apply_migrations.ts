// テストごとに、ローカルの D1 などを空にしてから migrations/ を番号順に当てる (vitest.config.mts の setupFiles)。
//
// 旧 @cloudflare/vitest-pool-workers は、テスト内の書き込みをテストの終わりに巻き戻していた
// (isolatedStorage)。後継の @cloudflare/vitest-plugin は巻き戻さないので、テストの前に reset() で
// バインディングの中身 (D1・R2・Cache など) を消し、表を作り直す。migrations には初期データ
// (brands など) も入っているので、行を消すだけでなく当て直す。
import { applyD1Migrations, env, reset } from "cloudflare:test";
import { beforeEach } from "vitest";

beforeEach(async () => {
  await reset();
  await applyD1Migrations(env.DB, env.TEST_MIGRATIONS);
});
