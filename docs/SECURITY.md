# 守るものと、変更のときの確かめ方

公開リポジトリなので、この文書には未対策の穴・攻撃の手順・内部の宛先・管理者が誰かを書かない。
穴を見つけたら、公開の Issue・PR・コミット文に書かず、オーナーに直接伝える。

## 守るもの

- 利用者の記録 (担当・参加・お気に入り・メモ) と、アカウントの ID
- 歌詞の本文と、歌詞を出すための許諾
- マスタ (CloudKit) の正しさ。1 件の誤りが差分同期で全端末に届く
- 投票・タグ・ランキングなど、集計の正しさ
- 鍵とトークン (CloudKit、セッションの署名鍵、Cloudflare、運用者トークン)
- 月 5 ドルの運用費

## 起きたら困ること (困る順)

1. CloudKit に書き込む鍵やセッションの署名鍵が漏れ、マスタやアカウントを書き換えられる
2. 歌詞をまとめて取れるようになり、許諾の条件を破る
3. 利用者の記録が消える、または別の人に見える
4. 誤ったマスタが全端末に届く
5. 票やランキングが水増しされる、荒らしの投稿が残る
6. D1 の読み書きが増え、予算を超える

## 気にしなくてよいこと (決めてある割り切り)

- マスタが誰でも読めること。`db/master.sql` と `data/` は CC BY 4.0 で公開している (`LICENSE-DATA.md`)。
- 公開データ API に認証が無いこと。読み取り専用で、費用は別の層で守る (`ARCHITECTURE-data-api.md` §1・§5)。
- 公開済みの歌詞 1 曲を、ログインなしで読めること。許諾の条件は「まとめて取れない」「回数を数えられる」の 2 つで、ログインの有無とは別の話 (`ARCHITECTURE-worker.md`「歌詞・コールの認証」)。
- `wrangler.jsonc` の `vars` が公開されること。クライアント ID や署名検証用の公開鍵など、秘密でない値だけを置いている。秘密は `wrangler secret` に入れる。
- お題の投票に 1 日の枠が無いこと。1 お題 3 票の上限で抑える (`imas-live-api/src/routes/polls.ts`)。

## 変更のときに必ず確かめること

**書き込みの口を足す・変えるとき** (`imas-live-api/src/routes/`)
- `getAuthUser` のあとに `requireActiveUser` (退会・BAN) を通し、`checkRateLimit` か `requireIpQuota` で枠を取っているか。
- 利用者の値は SQL に必ずバインドしているか。エラーの本文に内部の理由を出していないか (`request id` だけ返す)。
- 票や数は、行が実際に変わったときだけ同じ batch で動かしているか (`changes() > 0`)。上限は INSERT の条件にも入れたか。同時の投票の考え方は `specs/quint/` にある。
- 管理の操作は、サーバで `checkIsAdmin` を通しているか。アプリの自己申告やビルドの種類で判定しない。
- Web から使うなら `web/worker/auth.ts` の許可リストに要る口だけを足す。管理の口は足さない。

**読み取りの口を足すとき**
- `Cache-Control: public` の応答に、人や端末ごとに変わる値が入っていないか。入るなら共有キャッシュに載せない (`src/index.ts`)。
- 公開の応答に利用者の ID をそのまま出していないか (`src/masking.ts`)。
- 索引が効くか、`LIMIT` があるか。利用者数で月の行数を見積もったか (`imas-live-api/README.md`「料金プラン」)。

**歌詞に触るとき**
- 1 リクエスト 1 曲、`no-store`、返したときだけ `logLyricsRead`。この 3 つを崩さない。
- 本文を `db/master.sql`・同梱 DB・CloudKit・Web の JSON・公開データ API・MCP に入れない。ログにも出さない。
- 許諾の番号とマークの表示を消さない ([`JASRAC.md`](JASRAC.md) §0)。

**マスタに触るとき**
- 書くたびに `modifiedAt` を、消すときは `deletedAt` を入れる。スキーマは足すだけ。本番への反映 (`apply_data.py --push`・スキーマの昇格・D1 の migration) はオーナーだけが行う。

**GitHub Actions に触るとき** (`.github/` はオーナーの承認が要る。`.github/CODEOWNERS`)
- secret はリポジトリ直下に置かず、`main`・`develop` に絞った environment に置く。
- 外からの PR で動くジョブに secret を渡さない。`pull_request_target` は使わない。
- `permissions` は読み取りを既定にし、action はコミットの SHA で固定する。トークンは使う step にだけ渡す。

## 今ある守り

| 守り | 場所 |
|---|---|
| Apple・Google の ID トークンとセッションの検証、退会による失効 | `imas-live-api/src/auth.ts` `jwt.ts` |
| 退会・BAN・端末 ID の確認、1 日の枠と IP の枠 | `imas-live-api/src/routes/guards.ts` `rate_limit.ts` |
| 正規アプリの確認 (App Attest) | `imas-live-api/src/appattest.ts` `routes/app_attest.ts` |
| マスタ編集の検証・履歴・差し戻し | `master_validators.ts` `edits.ts` `edit_history.ts` `revert.ts` |
| 通報・禁止語 | `routes/poll_reports.ts` `routes/poll_comments.ts` `ng_words.ts` (決めは `docs/POLL-REPORTS.md`・`POLL-COMMENTS.md`) |
| Web のセッション (JS から読めない Cookie)・同じサイトからだけの中継 | `web/worker/auth.ts` |
| 歌詞・試聴 URL が外に出ないことのテスト | `imas-core/tests/web_export.rs` `imas-data-api/test` |
| CloudKit の鍵を持つジョブの分離 | `.github/workflows/refresh-data.yml` |
