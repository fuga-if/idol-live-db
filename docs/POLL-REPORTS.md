# お題の Good / Bad (通報)

みんなの投票のお題 (題・説明) そのものに、利用者が Good / Bad を付けられる仕組み。
2026-12-02 に理由つきの通報として入れ、2026-12-07 に Good / Bad のボタンへ作り替えた
(fuga「低評価と通報同じ」「3件低評価で見えなくするにしてね。good,badのボタンつけて」。運営の事前審査はせず、仕組みで自浄させる)。
**Bad は通報と同じもの** で、`poll_reports` に `reason='bad'` で入り、同じ数え方で数える。
隠れる条件は「Bad − Good ≥ 3 ＋ ⌊投票した人数 ÷ 20⌋」(2026-12-17 から。下の「自動で隠す判定」)。
作りはお題のコメントの通報 (docs/POLL-COMMENTS.md) に揃えてある。

## Good / Bad (2026-12-07)

- **詳細の頭の下に Good / Bad の 2 つ。** 理由は聞かない。同じほうを押すと外れ、違うほうを押すと付け替わる (どちらか片方。規則はコア `poll_rating_after_tap`)。
  `PUT /polls/:id/rating {"rating":"good"|"bad"|null}`。自分のお題・隠した・消したお題には出さない。
- **数は出さない** (SNS っぽさを避ける)。押した人には押した状態だけ。運営にだけ詳細で `good_count` を返し、
  アプリは「Good 4」の一行を出す (公式 X で紹介する前の確認にも使う)。
- **Bad の件数は運営にも出さない** (2026-12-11、fuga「Bad数は見れない方がよさそう」)。API は `bad_count` を返さない。
  件数は Discord の運営チャンネルへの知らせ (「N 件目」) で分かる。コアの `PollModerationInput.bad_count` は FFI の形を変えないために残し、使っていない。
- **Good は `poll_goods` (migration 0069)。** 今は数を貯めるだけ (並びなどには使っていない)。退会で消す。
- **Bad を外すと数え直す** (隠れる前なら)。隠れたあとは運営が戻すまで隠れたまま。
- 旗の記号と理由のシートはやめた (`POST /polls/:id/report` は残してあり、数え方は Bad と同じ)。

## 決めたこと

- **サインインした人だけ、1 アカウント 1 お題 1 件。** 重ねて押しても数えない (表の主キーが `(poll_id, reporter_id)`)。
  端末単位にしないのは、コメントの通報と同じく「通報した人」をアカウントで数えるため。退会したら通報も消す。
- **自分のお題・消したお題は通報できない。**
- **理由は 6 つ** (rivalry / abuse / inappropriate / spoiler / spam / other)。コメントの 5 つに「性的・暴力的など不快な内容」を足した。
  題は投票の呼びかけなので、不快なお題そのものがあり得るため。並びと言葉の正本はコア `domain/poll_reports.rs`。
- **自動で隠す判定 (2026-12-17、fuga「Bad3票で非表示だとユーザー増えたら荒らしで消されそう」「差と人数の両方で」)。**
  「Bad (通報) − Good ≥ 3 ＋ ⌊投票した人数 ÷ 20⌋」で自動で `hidden`。投票が多いお題ほど猶予が増え、Good が付いた分を差し引く。
  Bad は運営が最後に見た (`reviewed_at`) あとの分だけ、Good と投票した人数 (`poll_votes` の `user_id` の種類) はいつの分も数える。
  例: 投票 10 人・Bad 3 で隠す / 投票 90 人・Bad 3 は残す (要る差 7) / 投票 40 人・Good 10・Bad 5 は残す / 投票 40 人・Good 2・Bad 8 で隠す。
  決めたときの本番は、自動で隠れた 11 件のうち 5 件が投票 31〜90 人のお題で、Bad 76 件のうち 62 件が 4 アカウントからだった。
  式は API の `shouldAutoHidePoll` (`routes/poll_reports.ts`) と `addBad` の SQL。コメントとブログは 3 件のまま。
- **自動で `hidden` になったら** 一覧 (アプリ・Web)・主役の区画・結果の知らせ (Discord)・実績から消え、投票もできなくなる。
  詳細は立てた本人と運営にだけ見え、頭に「このお題は隠しています」の帯を出す。ほかの人には 404。
- **通報した人の画面からはすぐ消える。** サーバーは一覧の行に `reported_by_me` を付けて返し、アプリが出すときに外す
  (ページ送りは「受け取った件数」で進めるので、サーバーで外すと続きがずれる)。詳細は「通報しました」の帯と塗った旗。
- **通報のたびに Discord の運営チャンネルへ知らせる** (題・説明・立てた人の表示名・理由・件数・アプリで開く URL・戻すコマンド)。
  通報した人の名前は送らない。
- **運営が戻す** は 2 通り。アプリで隠したお題を開くと、運営には帯に「戻す」が出る。API なら
  `PUT /admin/polls/:id {"status":"active"|"hidden"|"removed"}`。
  どの操作でも `reviewed_at` を今にし、それより前の通報は数え直さない (戻したそばから隠れ直さない)。

## 置き場

| 層 | 場所 |
|---|---|
| 表 | `imas-live-api/migrations/0060_poll_reports.sql` (`poll_reports`・`polls.report_count`・`polls.reviewed_at`)・`0069_poll_goods.sql` (`poll_goods`) |
| API | `imas-live-api/src/routes/poll_reports.ts`。隠したお題の見せ方は `routes/polls.ts` の `GET /polls/:id` |
| 規則 | `imas-core/src/domain/poll_reports.rs` (`poll_moderation_view` が Good / Bad・帯・戻す・運営の件数・投票を止めるかを決める) |
| iOS | `PollDetailView` の頭の `ratingRow`、一覧は `pollCards` で外す |
| Android | `PollDetailScreen` の頭の `PollRatingRow`、一覧は `PollsUiState.filtered` で外す |

プライバシーポリシー・利用規約・アカウント削除の説明 (`fuga-if/imas-live-privacy`) にも同じ日に書き足した。
