# Web のお題と投票 (`/polls/*`)

Web でもアプリと同じようにお題を見て投票できるようにする。2026-12 に決めた設計。
全体の制約は [`ARCHITECTURE-web.md`](ARCHITECTURE-web.md)、お題そのものの仕様は [`POLLS-V2.md`](POLLS-V2.md)。

## 決めたこと

| 項目 | 決定 |
|---|---|
| 位置づけ | 「Web は表示専用」の例外。ノート (`/notes/*`) と同じ扱い |
| 機能の範囲 | アプリと同等 (お題を作る・投票・取り消し・まだ票の無い候補を選ぶピッカー・投票者属性とはじめての投票で聞くシート・締切後の属性別結果・コメントを読む・書く・♥・通報・非表示) |
| ページ | 一覧 `/polls/` (急上昇。ほかの並びは `/polls/?feed=ranking\|new\|today`、終了は `/polls/?status=past`)、お題ごとの `/polls/<id>/`、作る `/polls/new/` |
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
   - `GET /polls?kinds=v2` (一覧。開催中は並びごとに `sort` を付ける)、`GET /polls/<id>?kinds=v2` (お題と候補の票数)、`GET /polls/<id>/segments` (締切後の属性別)、`GET /polls/<id>/comments` (ひとこと)
   - 候補の名前・色・Web の URL は `GET /cards?keys=song:<id>,idol:<id>,…` で引く。中身は公開データ API の D1 の札 (`docs` 表、kind = `card`。ノートの差し込みと同じもの)。ペアは `idol:a` と `idol:b`、披露は `show:<show_id>` と `song:<song_id>` の 2 枚を引く。
3. `HTMLRewriter` で `<head>` と main の中身を差し込み、組んだ HTML をエッジに 60 秒置く。
4. ログインしている人 (目印 `__Host-in` がある人) だけ、ページの島が `/api/polls/<id>?kinds=v2` を読んで自分の票を重ねる。
5. コメントはいいねの多い順に 20 件まで、Worker が誰が見ても同じ節として組む (下の「コメント」)。決まった言葉 (見出し・隠したときの一行・ログインへの誘い) はコアの `poll_comment_texts` の写し (`/poll-pick/texts.json`) を Worker が静的アセットから読む。
6. 締切後の属性別の結果は「属性別の結果を見る」を押したときに島が組む。集計は `/polls/<id>/segments.json` (Worker が API の `/polls/<id>/segments` を中継し 1 時間置く)、見せ方はコアの `poll_segment_view` (wasm の `poll_segment_view_json`)、担当の区分の名前は `/poll-pick/brands.json`。

## 候補ピッカー

`candidate_scope` が `all` / `brand` のお題は、まだ票の無い候補にも投票できる。候補の一覧は Web の検索索引 (`search/*.json`) では足りない (生の id とブランドを持たず、ユニット・公演が無い) ので、imas-core の web-export がピッカー用の索引を別に出す (`imas-core/src/web_export/emit/poll_pick.rs`)。

| ファイル | 中身 |
|---|---|
| `/poll-pick/song.json` `idol.json` `unit.json` `event.json` `show.json` | 種類ごとの候補。行は `{i: 生の id, n: 名前, s: 補助表記, b: ブランド id, f: 畳んだ綴り}` |
| `/poll-pick/performances.json` | 披露の 2 段目。`bySong[i]` は `song.json` の `rows[i]` を歌った公演 (`show.json` の行の添字と曲順) |
| `/poll-pick/lives.json` `setlists.json` | 披露を「ライブから」選ぶときのライブ → 公演と、公演ごとの歌った曲 |

- 置き場所は `/poll-pick/`。`/polls/*` は Worker が先に受ける (`run_worker_first`) ので、その下に静的ファイルを置けない。
- 候補はアプリのピッカーと同じ: 曲・アイドル・ユニット・公演は全件、ライブは種別 `live` で公演のあるもの (`events_with_first_date(None, false, true, None)`)。アイドルは CV 名でも引ける (`idol_picker_search`)。
- 照合はほかの検索と同じく、畳んだ検索語 (`imas-text-fold` の wasm) の `includes` だけ。並べるのは先頭 30 件。
- ブランドで絞るお題は、Worker がページに `data-poll-brands` を置き、島が行の `b` で絞る。サーバは絞らない (アプリと同じ。`routes/polls.ts` のコメント)。
- ペアは 2 人、披露は曲 → その曲を歌った公演の 2 段で選ぶ。候補 id はコアの `poll_pair_key` / `poll_performance_key` を wasm (`imas-query-wasm`) で呼んで組む。
- 索引はピッカーを開いたときに初めて読む。選んで投票した候補は、名前を `/polls/cards.json` で引いて一覧の末尾に足す。

### 披露をライブから選ぶ

アプリと同じ形 (`POLLS-V2.md` §5.1)。ライブ・公演・名前はコアの `poll_live_pick` を web-export が `lives.json` に写し、`src/lib/poll-live-pick.ts` が並べる。バナーは利用者の端末にだけあるので、Web は文字だけの行にする。

- 参加したライブを先頭に出す (この端末とアカウントの参加の記録)。「ライブから｜曲から」で今までの 2 段に切り替えられる。
- 候補を公演で決めたお題は、Worker が「候補の公演」を公演の切り替えつきで組み、ランキングには票の入ったものだけを出す。JavaScript が動かなければ全部の公演がそのまま並ぶ。
- 指定候補は 500 件まで (API と同じ)。以前は Worker が 300 件で切っていて、残りが見えなかった。

## お題を作る

`/polls/new/` (一覧の「お題を作る」から)。アプリの作る画面 (`PollCreateSheet`) と同じ欄を同じ順に並べる: 種類 → カテゴリ (必須) → タイトル・説明 → 主役 (任意) → 投票候補 (全て / ブランド限定 / 候補指定。種類が披露のときは候補指定が「公演を指定」) → 募集期間 → 締切まで順位を伏せる。

- ページは Worker が組む枠だけ (誰が見ても同じ。`noindex`)。ログインしていなければ「ログインしてお題を作る」だけが見え、ログインのあとはこのページに戻る。
- 選択肢と上限は imas-core の web-export が出す `/poll-pick/create.json` (`emit/poll_pick.rs` の `create_form`)。種類の並び (`POLL_TARGETS_IN_ORDER`)・種類ごとのカテゴリ (`poll_category_options`)・選べるブランド (`poll_scope_brand_selectable`)・期間の選択肢 (`POLL_DAY_OPTIONS`)・字数の上限。
- 字数はコアの `community_limits` (サーバと同じ UTF-16・前後の空白) を wasm の `poll_input_json` で数え、上限で切る。「今日あと何件作れるか」は `GET /api/polls/quota` をコアの `poll_create_quota_note` (wasm の `poll_create_quota_note_json`) で文にする。戻る時刻は日本時間。
- 指定候補と主役は候補ピッカーで選ぶ (押し手の言葉だけ「追加」「主役にする」に替える)。ペア・披露の候補 id もピッカーがコアで組む。
- 送り先は `POST /api/polls` (中継の許可リストに足した)。できたらそのお題のページへ移る。一覧はエッジに 60 秒置くので、新しいお題が一覧に出るまで最大 60 秒かかる。
- 上に一覧での見え方の見本を出す。一覧の行と同じ `pollCardHtml` (`src/lib/poll-view.ts`) で組み、締切の行は Worker がいまの時刻から募集期間ごとに組んでページに置く (`data-create-ends`。締切は API と同じで、N 日後の次の朝 4 時。src/ に `new Date` を書かないため)。
- 主役が公演で種類が披露なら、その公演で歌った曲を全部指定候補にして「候補指定」にする (アプリの `fillSetlistIfNeeded` と同じ)。歌った曲と曲順はコアの `Snapshot::sung_items_by_show` を web-export が `/poll-pick/setlists.json` に写したもの (音源再生の行は入らない)。

## コメント

Worker が組んだ節は誰が見ても同じ (いいね順に 20 件、隠したものは本文を出さない)。ログインしている人には、島 (`src/lib/poll-comments.ts`) が組み直す。

- どの行に何を出すか (♥・通報・直す・消す・非表示・畳み)、書く入口の言葉、時刻の言い方 (「2時間前」) は、アプリと同じくコアの `poll_comment_section` (wasm の `poll_comment_section_json`)。
- 書くシートの字数・送れるか・断られたときの言葉はコアの `poll_comment_draft` / `poll_comment_rejection`。どの投票先について書くかの初期値は `poll_comment_default_entity`。
- 通報の理由と決まった言葉はコアの `poll_comment_report_reasons` / `poll_comment_texts`。
- 自分で非表示にしたコメントと書き手は、アプリと同じく端末にだけ覚える (ブラウザの localStorage。読めなければそのページの間だけ)。
- 並べ替え (♥の多い順・新しい順) と「もっと見る」(20 件ずつ)。
- 中継の許可リストに足した口: `GET /polls/<id>/comments`・`GET /polls/<id>/comments/me`・`PUT|DELETE /polls/<id>/comment`・`PUT|DELETE /poll-comments/<id>/like`・`POST /poll-comments/<id>/report`。運営の口 (`/admin/poll-comments/*`) は通さない。
- 投票・取り消しのあとは「書けるか」を読み直す (投票の島が `poll:voted` を投げる)。

## はじめての投票で聞く属性

アカウントの属性をまだ聞いていない人 (保存が無い・`prompted` が偽) には、はじめての投票の前に 1 度だけ小窓で聞く (`src/lib/poll-attrs.ts`。アプリの `VoterAttributesPromptSheet` と同じ)。

- 出すかはコアの `voter_attributes_needs_prompt`、言葉と選択肢 (性別・年代・Pになった年) はコアの `voter_attributes_prompt_texts` と各 `*_options`。
- 「あとで」でも「記録する」でも聞いたことにして投票を続ける。保存する値はコアの `voter_attributes_settled` (wasm の `voter_attrs_settled_body`) で決め、`PUT /api/users/me/voter-attributes` に送る。送れなくても投票は続ける。
- Web からは担当が見えないので「担当ブランドを添える」は出さず、保存済みの値のまま残す。

## 未決

- お題のページの e2e (Worker が API から組むので、静的ビルドの e2e では開けない)。

## 共有画像

お題 1 件の共有画像は 2 枚。どちらも Worker が組む (`web/worker/poll-og.ts`、PNG は `og-render.ts` の resvg)。見た目はアプリの結果の画像 (iOS `PollSharePoster.swift`、Android `PollSharePoster.kt`) とそろえる。fuga さんが見本で決めた形 (2027-01-02)。

- 地は 1 位の色を暗くした 1 色 (imas-core の `share_poster_colors` と同じ計算)。字は白と、票数・注釈に使う薄い色の 2 色だけ。光・グラデーション・飾りは置かない。
- 主役 (曲・アイドル・ユニット・ライブ・公演) のあるお題は、主役の名前をお題より大きく上に出す。題にその名前が入っているお題では出さない。
- 1〜3 位は上から順に小さくする。同じ順位は同じ大きさ、下の順位の名前は上の順位より大きくしない。縦長はその下に 4〜6 位を 2 列で並べる (ペアと長い名前は 1 列。入らないときは減らす)。
- アプリで写真の出る所は、アイドルとペアはメンバーカラーの四角に略称 (`/poll-pick/idol-marks.json`)。ペアの 2 人は重ねずに並べる。曲・ユニット・ライブは絵を置かず名前を大きくする。アプリの写真は端末に登録したもので、Web には無い。ジャケットは画像に焼き込まない (CONTRIBUTING.md の 2)。
- ページの一覧に顔の丸を置かない決まり (ARCHITECTURE-web.md) はそのまま。略称の四角を使うのはこの画像だけ。

| 道 | 大きさ | 使い道 |
|---|---|---|
| `/polls/<id>/og.png?v=<1 時間ごとの版>` | 1200×600 (X の `summary_large_image` は 2:1) | お題ごとのページの `og:image`。リンクだけを貼ったときのカード |
| `/polls/<id>/share.png` | 幅 900、高さは中身に合わせて 450〜1200 (2:1〜3:4) | アプリのシェアが投稿に付ける縦長。X のアプリは 1 枚の画像を 3:4 まで切らずに出す |

- 載せるもの: 主役・題・ブランド限定なら題の下に注釈 (「シャイニーカラーズ限定」、大半のブランドを選んだお題は「学マス以外」)・説明・締切・1 位 (大きく) と 2 位から下 (カードは 3 位まで、縦長は 6 位まで)・「12/22 13:05 時点」・合計・「ほか N 件」。
- 順位はページも画像も、同票を同じ順位にして次を飛ばす (1, 2, 2, 4)。アプリと同じ。
- 締切まで順位を伏せるお題 (API の `votes_hidden`) は候補を並べず「締切まで順位と票数は伏せています。」。票が無ければ「まだ票がありません。」。
- 色: 地は 1 位の候補の色 (曲・ユニットはブランド色、アイドルはメンバーカラー)。色の無い候補と、票の無いお題・伏せたお題は灰色。
- 折り返し: 1 行に入らない言葉は、途中で折る前に字を小さくする。書体に無い絵文字は落とす。
- 書体は LINE Seed JP (Regular / Bold、SIL OFL 1.1)。SVG の中では字の幅を測れないので、幅は多めに見積もって折り返す (言葉の途中では切らない)。
- 票が動くので短く置く: カードは版付きで 1 時間、縦長は 1 分。組めなければカードは `/og/default.png` へ回し、縦長は 503 (アプリは本文だけでシェアする)。
- カードの左下は X がページ名の札を重ねるので、下の行は右に寄せる。
- 共有 URL は `/polls/?poll=<id>#poll-<id>` (imas-core `poll_url`)。Worker が `?poll=` をお題ごとのページへ回す。断片はアプリの Universal Links / App Links が使う。
