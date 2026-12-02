# お題の通報

みんなの投票のお題 (題・説明) そのものを、利用者が通報できる仕組み。2026-12-02 に入れた。
作りはお題のコメントの通報 (docs/POLL-COMMENTS.md) に揃えてある。

## 決めたこと

- **サインインした人だけ、1 アカウント 1 お題 1 件。** 重ねて押しても数えない (表の主キーが `(poll_id, reporter_id)`)。
  端末単位にしないのは、コメントの通報と同じく「通報した人」をアカウントで数えるため。退会したら通報も消す。
- **自分のお題・消したお題は通報できない。**
- **理由は 6 つ** (rivalry / abuse / inappropriate / spoiler / spam / other)。コメントの 5 つに「性的・暴力的など不快な内容」を足した。
  題は投票の呼びかけなので、不快なお題そのものがあり得るため。並びと言葉の正本はコア `domain/poll_reports.rs`。
- **3 人の通報で自動で `hidden`。** 一覧 (アプリ・Web)・主役の区画・結果の知らせ (Discord)・実績から消え、投票もできなくなる。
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
| 表 | `imas-live-api/migrations/0060_poll_reports.sql` (`poll_reports`・`polls.report_count`・`polls.reviewed_at`) |
| API | `imas-live-api/src/routes/poll_reports.ts`。隠したお題の見せ方は `routes/polls.ts` の `GET /polls/:id` |
| 規則 | `imas-core/src/domain/poll_reports.rs` (`poll_moderation_view` が旗・帯・戻す・投票を止めるかを決める) |
| iOS | `PollDetailView` のツールバーの旗と `PollReportSheet`、一覧は `pollCards` で外す |
| Android | `PollDetailScreen` の旗と `PollReportSheet`、一覧は `PollsUiState.filtered` で外す |

プライバシーポリシー・利用規約・アカウント削除の説明 (`fuga-if/imas-live-privacy`) にも同じ日に書き足した。
