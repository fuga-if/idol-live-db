# Web のお題と投票 (`/polls/*`)

Web でもアプリと同じようにお題を見て投票できるようにする。2026-12 に決めた設計。
全体の制約は [`ARCHITECTURE-web.md`](ARCHITECTURE-web.md)、お題そのものの仕様は [`POLLS-V2.md`](POLLS-V2.md)。

## 決めたこと

| 項目 | 決定 |
|---|---|
| 位置づけ | 「Web は表示専用」の例外。ノート (`/notes/*`) と同じ扱い |
| 機能の範囲 | アプリと同等 (お題を作る・投票・取り消し・まだ票の無い候補を選ぶピッカー・投票者属性・締切後の属性別結果・コメント)。コメントは今は読むだけ |
| ページ | 一覧 `/polls/`、お題ごとの `/polls/<id>/`、作る `/polls/new/` |
| 組み方 | 静的に焼かず、`web/worker/` がノートと同じ方法で組む (下記) |
| 票数の新しさ | 誰が見ても最大約 60 秒遅れ (エッジに置く HTML の寿命) |
| ログインした人だけの値 | 自分の票・残り票数は、開いたときに `/api/polls/<id>` を 1 本読んで重ねる |
| 書き込みの口 | `/api/*` (Worker の中継)。ブラウザから `imas-live-api` を直接叩かない |
| 投票者属性 | 添える。正はアカウント (`/users/me/voter-attributes`)。票に添える形はアプリと同じくコアの `voter_attrs_payload` が決める (Web は `imas-query-wasm` の `voter_attrs_payload_json` で呼ぶ)。担当は端末にしか無く Web から見えないので、**担当ブランドは添えない** (性別・年代・P 歴の区分だけ)。P 歴を数える年はビルドの `meta.todayJst` の年 |

## 焼かない理由

- お題と票数は `db/community.sql` (本番 D1 を手で書き出したスナップショット) から焼いていたが、更新は不定期で、票数は 10 日以上古くなることがある。そのあいだに立ったお題はページが無い。
- `community.sql` の `polls` には `candidate_scope`・`hide_interim`・カテゴリなど投票に要る列が無い。
- ペア・披露のお題は出面の参照 (Ref) 1 つで表せないので出していなかった。

## 組み方

ノート (`ARCHITECTURE-web.md` §2-1 の例外) と同じ:

1. 枠は Astro が焼く (`/polls-shell/`。ヘッダ・フッタ・CSS がほかのページと同じ)。
2. 中身は `imas-live-api` の Web 専用の口 (service binding `WebReader`) から読む。ログインを持ち込まない読み取りだけなので、誰が読んでも同じ中身になる。
   - `GET /polls?kinds=v2` (一覧)、`GET /polls/<id>?kinds=v2` (お題と候補の票数)、`GET /polls/<id>/segments` (締切後の属性別)、`GET /polls/<id>/comments` (ひとこと)
   - 候補の名前・色・Web の URL は `GET /cards?keys=song:<id>,idol:<id>,…` で引く。中身は公開データ API の D1 の札 (`docs` 表、kind = `card`。ノートの差し込みと同じもの)。ペアは `idol:a` と `idol:b`、披露は `show:<show_id>` と `song:<song_id>` の 2 枚を引く。
3. `HTMLRewriter` で `<head>` と main の中身を差し込み、組んだ HTML をエッジに 60 秒置く。
4. ログインしている人 (目印 `__Host-in` がある人) だけ、ページの島が `/api/polls/<id>?kinds=v2` を読んで自分の票を重ねる。
5. コメントはいいねの多い順に 20 件まで、Worker が読むだけの節として組む。決まった言葉 (見出し・隠したときの一行・「アプリから」) はコアの `poll_comment_texts` の写し (`/poll-pick/texts.json`) を Worker が静的アセットから読む。書く・いいね・通報はアプリから。
6. 締切後の属性別の結果は「属性別の結果を見る」を押したときに島が組む。集計は `/polls/<id>/segments.json` (Worker が API の `/polls/<id>/segments` を中継し 1 時間置く)、見せ方はコアの `poll_segment_view` (wasm の `poll_segment_view_json`)、担当の区分の名前は `/poll-pick/brands.json`。

## 候補ピッカー

`candidate_scope` が `all` / `brand` のお題は、まだ票の無い候補にも投票できる。候補の一覧は Web の検索索引 (`search/*.json`) では足りない (生の id とブランドを持たず、ユニット・公演が無い) ので、imas-core の web-export がピッカー用の索引を別に出す (`imas-core/src/web_export/emit/poll_pick.rs`)。

| ファイル | 中身 |
|---|---|
| `/poll-pick/song.json` `idol.json` `unit.json` `event.json` `show.json` | 種類ごとの候補。行は `{i: 生の id, n: 名前, s: 補助表記, b: ブランド id, f: 畳んだ綴り}` |
| `/poll-pick/performances.json` | 披露の 2 段目。`bySong[i]` は `song.json` の `rows[i]` を歌った公演 (`show.json` の行の添字と曲順) |

- 置き場所は `/poll-pick/`。`/polls/*` は Worker が先に受ける (`run_worker_first`) ので、その下に静的ファイルを置けない。
- 候補はアプリのピッカーと同じ: 曲・アイドル・ユニット・公演は全件、ライブは種別 `live` で公演のあるもの (`events_with_first_date(None, false, true, None)`)。アイドルは CV 名でも引ける (`idol_picker_search`)。
- 照合はほかの検索と同じく、畳んだ検索語 (`imas-text-fold` の wasm) の `includes` だけ。並べるのは先頭 30 件。
- ブランドで絞るお題は、Worker がページに `data-poll-brands` を置き、島が行の `b` で絞る。サーバは絞らない (アプリと同じ。`routes/polls.ts` のコメント)。
- ペアは 2 人、披露は曲 → その曲を歌った公演の 2 段で選ぶ。候補 id はコアの `poll_pair_key` / `poll_performance_key` を wasm (`imas-query-wasm`) で呼んで組む。
- 索引はピッカーを開いたときに初めて読む。選んで投票した候補は、名前を `/polls/cards.json` で引いて一覧の末尾に足す。

## お題を作る

`/polls/new/` (一覧の「お題を作る」から)。アプリの作る画面 (`PollCreateSheet`) と同じ欄を同じ順に並べる: 種類 → カテゴリ (必須) → タイトル・説明 → 主役 (任意) → 投票候補 (全て / ブランド限定 / 候補指定) → 募集期間 → 締切まで順位を伏せる。

- ページは Worker が組む枠だけ (誰が見ても同じ。`noindex`)。ログインしていなければ「ログインしてお題を作る」だけが見え、ログインのあとはこのページに戻る。
- 選択肢と上限は imas-core の web-export が出す `/poll-pick/create.json` (`emit/poll_pick.rs` の `create_form`)。種類の並び (`POLL_TARGETS_IN_ORDER`)・種類ごとのカテゴリ (`poll_category_options`)・選べるブランド (`poll_scope_brand_selectable`)・期間の選択肢 (`POLL_DAY_OPTIONS`)・字数の上限。
- 字数はコアの `community_limits` (サーバと同じ UTF-16・前後の空白) を wasm の `poll_input_json` で数え、上限で切る。「今日あと何件作れるか」は `GET /api/polls/quota` をコアの `poll_create_quota_note` (wasm の `poll_create_quota_note_json`) で文にする。戻る時刻は日本時間。
- 指定候補と主役は候補ピッカーで選ぶ (押し手の言葉だけ「追加」「主役にする」に替える)。ペア・披露の候補 id もピッカーがコアで組む。
- 送り先は `POST /api/polls` (中継の許可リストに足した)。できたらそのお題のページへ移る。一覧はエッジに 60 秒置くので、新しいお題が一覧に出るまで最大 60 秒かかる。
- アプリにあって Web に無いもの: 一覧での見え方の見本、主役が公演で種類が披露のときにセトリ全曲を指定候補に入れる動き。

## 未決

- ひとことを書く・いいね・通報を Web に入れるか (入れるなら `/api/*` の許可リストに足す)。
- 作る画面に、一覧での見え方の見本と、主役の公演のセトリから披露の候補を埋める動きを入れるか。
- 属性をまだ保存していない人に、アプリのように初回の投票で聞くシートを Web でも出すか (今は聞かず、保存してある値だけを添える)。
