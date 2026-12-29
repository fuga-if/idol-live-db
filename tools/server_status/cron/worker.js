// サーバーの状態のページの更新を、毎時 0 分に起動する。
// GitHub の schedule は数時間遅れるので、Cloudflare の Cron から server-status.yml を動かす。
// することはそれだけ。HTTP の入口は無い。
//
// secret GITHUB_TOKEN: このリポジトリだけ、Actions の Read and write だけの fine-grained token。

const URL =
  "https://api.github.com/repos/fuga-if/idol-live-db/actions/workflows/server-status.yml/dispatches";
const WAITS_MS = [5_000, 20_000, 60_000];

export async function start(token, { fetch = globalThis.fetch, sleep = (ms) => new Promise((r) => setTimeout(r, ms)) } = {}) {
  if (!token) throw new Error("GITHUB_TOKEN が未登録");
  for (const wait of [...WAITS_MS, null]) {
    let failure = "接続失敗";
    let retry = true;
    try {
      const res = await fetch(URL, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${token}`,
          Accept: "application/vnd.github+json",
          "Content-Type": "application/json",
          "User-Agent": "server-status-cron",
        },
        body: JSON.stringify({ ref: "develop" }),
      });
      await res.body?.cancel();
      if (res.ok) return;
      // 401 は token の期限切れ、403 と 404 は権限か対象リポジトリの間違い。待っても直らない。
      failure = `HTTP ${res.status}`;
      retry = res.status === 429 || res.status >= 500;
    } catch {
      // 接続の失敗だけがここに来る
    }
    if (!retry || wait === null) throw new Error(`更新を起動できない: ${failure}`);
    await sleep(wait);
  }
}

export default {
  async scheduled(_controller, env) {
    await start(env.GITHUB_TOKEN);
    console.log("更新を起動した");
  },
};
