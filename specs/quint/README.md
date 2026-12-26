# お題の Quint モデル

お題 (Web の投票・作成と、それを受ける `imas-live-api`) の動きを [Quint](https://quint-lang.org/) で書いたもの。
コードそのものではなく、コードから写したモデルを調べる。写した箇所は各ファイルの冒頭とコメントにある。

| ファイル | 写したもの | 確かめること |
|---|---|---|
| `poll_votes.qnt` | `routes/polls.ts` の投票・取り消し (D1 の問い合わせ 1 本 = 1 段) と、`web/src/lib/poll-vote.ts` の押し手 | 1 人 3 票まで・集計 (`poll_entries`) が票の行数と同じ・0 票の行が残らない |
| `poll_create.qnt` | `web/src/lib/poll-create.ts` の入力と `blocker`、`POST /polls` の検証 | 島が送れるとした下書きはサーバが受ける |
| `poll_quota.qnt` | `rate_limit.ts` の `checkRateLimit` と `POST /polls` | 1 日に作れるお題は 5 件まで |

## 動かし方

```sh
npx -y @informalsystems/quint@0.35.0 typecheck poll_votes.qnt
# 乱択のシミュレーション (--seed を付けると 1 本だけ再生するので付けない)
npx -y @informalsystems/quint@0.35.0 run poll_votes.qnt --invariant tallyMatches --max-steps 30 --max-samples 10000
npx -y @informalsystems/quint@0.35.0 run poll_votes.qnt --step stepOneTab --invariant voteLimit --max-steps 30
npx -y @informalsystems/quint@0.35.0 run poll_votes.qnt --step stepFixed --invariant allProperties --max-steps 30
# 違反の最短の手順
npx -y @informalsystems/quint@0.35.0 test poll_votes.qnt
# 全探索 (Apalache。Java が要る)
nix shell nixpkgs#jre_headless -c npx -y @informalsystems/quint@0.35.0 verify poll_create.qnt --invariant submittableIsAccepted --max-steps 8
```

`--step` は `step` (同じ人がタブを 2 つ開く)、`stepOneTab` (1 人 1 タブ)、`stepFixed` (直す案) を選ぶ。

## 結果 (2026-12-19)

| 性質 | 直す前の実装 (`step`) | 1 人 1 タブ (`stepOneTab`) | 直した実装 (`stepFixed`) |
|---|---|---|---|
| `voteLimit` (1 人 3 票まで) | 破れる | 守られる | 守られる |
| `tallyMatches` (集計 = 票の行数) | 破れる | 破れる | 守られる |
| `noEmptyRows` (0 票の行が残らない) | 破れる | 破れる | 守られる |
| `tabUsedWithinLimit` (タブの「入れた票」が 3 以下) | 破れる | 守られる | 守られる |
| `submittableIsAccepted` (作成) | 守られる (Apalache で 8 手まで全探索も) | | |
| `createdWithinLimit` (作成枠) | 守られる | | |

`stepFixed` は乱択 2 万本 × 40 手で確かめた。Apalache の全探索は、取り消しを「数え直し」で直した途中の版を 10 手まで (違反なし) で、
いまの形 (-1 と、票の無くなった候補の行を消す) は全探索していない。

直す前の実装で破れる 3 つの最短の手順は `poll_votes.qnt` の `run` (`tallyDriftsTest`・`emptyRowRemainsTest`・`overLimitWithTwoTabsTest`) にある。
手元の API (wrangler dev + 手元の D1) に同時に要求を投げると、直す前は次の 2 つが実際に起きた:

- 同じ人が別々の候補へ同時に 8 票 → 8 票とも入った (`poll_votes` に 8 行)
- 別の人の取り消しが重なる → 票が 0 なのに `poll_entries` に `vote_count = 0` の行が残った

直したあとは、同じ要求で 3 票だけが入り (5 票は 409)、0 票の行も残らない。

## 直した形 (`imas-live-api/src/routes/polls.ts`)

- 投票: 先に数えて 409 を返す早道は残し、batch の INSERT にも `WHERE (SELECT COUNT(*) FROM poll_votes WHERE poll_id = ? AND user_id = ?) < 3` を付ける。
  応答の票数と自分の票数は、書いたあとの値を同じ batch で読む。
- 取り消し: 事前に集計を読まない。batch で票を消し、`changes() > 0` かつ 2 票以上なら集計を -1、その候補の票がもう無ければ集計の行を消す。

D1 の行数 (`test/poll_votes_atomic.test.ts` の実測): 投票の読み取りが 1 回 3〜7 行増えた。書き込みは変わらない。取り消しは事前の読みが 1 本減り、行数は同じ。
