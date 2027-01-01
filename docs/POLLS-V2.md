# みんなの投票 v2 (お題の種類・主役・順位を伏せる・投票者の切り口)

2026-12-01 確定。画面案: 案のページ (Artifact「みんなの投票 拡張案」)。fuga が「全部おすすめで」実装と決めた。
ここは API・コア・iOS・Android が守る取り決め (契約) の正本。

## 1. 決めたこと

| 項目 | 決定 |
|---|---|
| 新しいお題の種類 | ペア (`pair`)・ライブ (`event`)・公演 (`show`)・披露 (`performance`) を足す |
| ペアの呼び名 | 「ペア」(カップリングとは書かない) |
| ライブの単位 | お題ごとに選ぶ (`event` か `show`) |
| 主役 | お題に任意で 1 つ。種類は `idol` / `unit` / `song` / `event` / `show` |
| 順位を伏せる | 作る人が選ぶ (`hide_interim`)。開催中は票数と順位を出さない |
| 投票したら見える | 作る人が選ぶ (`reveal_on_vote`、はじめの選択)。開催中は、1 票でも入れている人にだけ票数と順位を出す (§3.6) |
| 投票者の属性 | 性別 (男性/女性/答えない。「その他」は置かない)・年代・P歴 (Pになった年)・担当ブランド (既存の端末設定)。全部任意・既定は答えない |
| 区分を伏せる線 | 投票者 10 人未満の区分は出さない (サーバで落とす) |
| 分けた結果 | 締切後だけ。候補のブランド別だけは開催中から (端末で組む) |
| ユニットの顔 | 端末のカスタム画像が最優先。無ければ 48pt 以上は「集合」(メンバーの判子を円に寄せる)、未満は「縞」(メンバー色の縦縞) |
| 画面 | 投票券の帯 (下に固定)・右に引いて投票・終了後は表彰台と掲示板・一覧の種類の印字と「担当のお題」・作る画面は種類を大きな選択で先に |

## 2. 候補の id (entity_id) の形

| 種類 | entity_id |
|---|---|
| song / idol / unit / event / show | そのものの id |
| pair | 2 人の idol id を **文字列の小さい順** に並べて `|` でつなぐ (`a|b`、a < b、a ≠ b) |
| performance | `show_id|song_id` (セトリの行 id は使わない。セトリを直すと票が宙に浮くため) |

id に `|` を含む実体は無い (2026-12-01 実測)。作り方と読み方はコア (`poll_pair_key` 等) が唯一の正。サーバは形だけ確かめる。

## 3. API (imas-live-api)

### 3.1 D1 (migration 0054_polls_v2.sql)
- `polls` に `subject_type TEXT` (NULL 可、'idol','unit','song','event','show')、`subject_id TEXT`、`hide_interim INTEGER NOT NULL DEFAULT 0`。索引 `(subject_type, subject_id, status, ends_at)`。
- `polls.target_type` は CHECK 無しの TEXT のまま。受け付けるのは song/idol/unit/pair/event/show/performance。
- `poll_votes` に `voter_gender TEXT`、`voter_age TEXT`、`voter_career TEXT`、`voter_brands TEXT` (JSON 配列)。全部 NULL 可 (= 答えない)。
- `poll_segments (poll_id, axis, segment, entity_id, count, PRIMARY KEY(poll_id, axis, segment, entity_id))`。`entity_id = ''` の行は「その区分の投票者数」。
- `poll_segments_done (poll_id PRIMARY KEY, computed_at)`。

### 3.2 古いアプリを守る
古いアプリは知らない種類を `song` と読み違える。**一覧は `kinds=v2` を付けた呼び出しにだけ新しいお題を返す**。
付けない呼び出しには `target_type IN ('song','idol','unit') AND hide_interim = 0` だけを返す (主役つきでも曲・アイドル・ユニットなら返す)。
共有キャッシュのキーに kinds を入れる。`/polls/results` と `/polls/achievements` も kinds が無ければ旧 3 種だけ。
`GET /polls/:id` も kinds が無ければ、新しい 4 種のお題と開催中で順位を伏せたお題を 404 にする (新アプリは詳細にも `kinds=v2` を付ける)。

### 3.3 応答に足すキー (一覧の行・詳細の poll・作成の応答)
`subject_type` (string|null)、`subject_id` (string|null)、`hide_interim` (bool)。
開催中で `hide_interim` のお題は: 一覧の `top_entity_id` / `top_vote_count` を null、詳細の entries は票の入った候補を **全部 `vote_count: 0`・entity_id の昇順** で (manual は指定候補だけ。候補は伏せない)、`votes_hidden: true` を足す (自分の票の `has_user_voted` は今どおり)。`total_votes` は出す。

### 3.4 エンドポイント
- `GET /polls?status&month&limit&offset&kinds=v2` — 上の通り。`sort=ends|created|votes|hot` と `order=asc|desc` で並べる。
  - `hot` (急上昇、2026-12-25) は開催中だけ。**直近 48 時間に初めて投票した人数 ÷ √(票の合計 + 30)** の大きい順。1 人で 3 票まで入れられるので伸びは人数で数え、票の少ないお題が割合だけで上がらないように票数の平方根で割る。行に `recent_voters` (その人数) が入る。ほかの並びでは null。
  - `my_first_entity_id` — 呼び出した人がそのお題で最初に入れた候補。本人にだけ返し、共有キャッシュには入れない。
- `GET /polls/subjects?keys=idol:ID,unit:ID&status=active|all&kinds=v2` — 主役で引く (keys は 20 個まで、`種類:id`)。`active` は開催中を締切の近い順、`all` は開催中→終了 (締切の新しい順) で 30 件まで。形は一覧の行と同じ (自分の票数入り)。共有部分は 30 秒キャッシュ。
- `POST /polls` — `target_type` に新しい 4 種、`subject_type`+`subject_id` (両方か両方なし、id は不透明キー 200 文字まで)、`hide_interim` (bool)。締切は `days` 日後の時刻から、次の日本時間の朝 4 時まで延ばす (短くはしない。2026-12-26 に決定、`src/poll_deadline.ts`)。それより前に作ったお題の締切は、作った時刻のちょうど N 日後のまま。
- `POST /polls/:id/votes` — entity_id の形を種類ごとに確かめる (pair は §2 の形でないと 400、performance は `|` で 2 つに割れないと 400)。本文に任意の `attrs`:
  `{ "gender": "male"|"female", "age": "10s"|"20s"|"30s"|"40s"|"50s+", "career": "lt1"|"1-3"|"3-5"|"5-10"|"10+", "brands": ["283", ...] }`
  知らない値は 400。無いキーは NULL (答えない)。brands は 16 個・各 32 文字まで。投票した時点の値を票の行に写す。
- `DELETE /polls/:id/votes/:entityId` — **締切後は 409** (結果と区分の集計が動かないように。今まで締切後も取り消せていた)。
- `GET /polls/:id/segments` — 締切後だけ (開催中は 409)。初回に poll_votes を GROUP BY して poll_segments に書き、done に印 (以後は読むだけ)。応答:
  ```json
  { "total_voters": 212, "answered_voters": 151,
    "axes": [ { "axis": "gender", "segments": [
        { "segment": "male", "voters": 88, "hidden": false, "entries": [ {"entity_id": "...", "vote_count": 41} ] },
        { "segment": "female", "voters": 7, "hidden": true, "entries": [] } ] } ] }
  ```
  axis は gender / age / career / brand。entries は票の多い順に 10 件まで。voters < 10 は hidden:true で entries 空。`Cache-Control: public, max-age=3600`。

### 3.5 Discord (#投票結果)
- 新しい種類の名前: pair は 2 人の名前を「 × 」でつなぐ、performance は「曲名 (公演名)」、event/show は名前。リンクは pair → 1 人目のアイドル、performance → 曲、event → `/events/<id>/`、show → 公演の属するライブ (分からなければ無し)。
- サムネ: 曲はジャケ (今どおり)。unit は Web の縞の判子画像 `https://idollivedb.fugaapp.site/emblems/units/<id>.png` (Web の書き出しで作る。§6)。pair は組み合わせが多すぎて先に作れないのでサムネ無し。
- 区分 (担当別) が出せるお題は、本文の最後に「担当別の 1 位」を 1 行ずつ (伏せた区分は出さない)。

### 3.6 投票したら見えるお題 (`reveal_on_vote`、2026-12-23)

作る画面の「票数と順位が見えるのは」は 3 つから選ぶ (fuga「投票後に周りの投票数がわかる形式も追加したいな」。画面の案: https://claude.ai/artifact/TghcCu18GdAZuP24j4jvNx)。言葉・並び・はじめの選択はコアの `poll_visibility_form`。

| 選ぶもの | `hide_interim` | `reveal_on_vote` | 開催中に票数と順位が見える人 |
|---|---|---|---|
| いつでも | 0 | 0 | 全員 |
| 投票したあと (はじめの選択) | 1 | 1 | そのお題に 1 票でも入れている人 |
| 締切のあと | 1 | 0 | なし |

- **`reveal_on_vote = 1` のお題は `hide_interim` も 1 にする** (サーバが揃える)。この列を知らない読み手 (古いアプリ・一覧・Web のページ・シェア画像・コメント) は、全部「伏せるお題」として扱う側に倒れる。D1 は migration 0075。前からあるお題は変えない。
- **票数を返すのは `GET /polls/:id?kinds=v2&reveal=voted` だけ。** ログインしていて、いま 1 票以上入れている人に限る。応答には `votes_hidden` を付けず、`Cache-Control: private, no-store`。立てた本人・運営・未ログインにも、票を入れるまでは伏せて返す。`reveal=voted` を付けない呼び出しには今までどおり伏せる。
- 投票・取消の応答の `vote_count` は伏せるお題と同じく 0 のまま。アプリと Web は投票・取消のあとに詳細を読み直す。
- 全部取り消すと伏せた形に戻る。順位を見てからの入れ直しはできる。候補を足すのも投票と同じ。
- 締切後は、どのお題とも同じく全員に見える。

画面 (iOS / Android 共通。言葉はコアの `poll_interim_notice`・`poll_my_standings`):
- 投票する前: 札「投票すると順位が見える」、見出しは「候補」、候補の下に「票数と順位は、投票した人にだけ見えます。」。
- 票を入れたあと: 画面の頭に戻り、お題の頭の下に「あなたの投票」(自分の票の順位と票数。「投票をシェア」もここ) を出す。札は「順位は投票した人だけ」。締切後も「あなたの投票」は残す。
- コメントの欄は 1 行の入口のまま置き、キーボードを出さない (順位が隠れるため)。
- 結果の画像と「画像でシェア」は締切まで出さない (投票していない人に渡るため)。文字のシェアはできる。
- マイ投票: 各行の右に、いまの順位と票数。伏せているお題には出さない。
- Web: 誰が見ても同じページでは伏せたまま「投票すると、途中の票数と順位が見えます。」と出し、投票した人には島が読み直した順位と票数を重ねる。

## 4. コア (imas-core)

`domain/poll_v2.rs` + `inbound/poll_v2.rs`。FFI を消した・改名したら `tests/ffi_surface.rs` の行も消す。

- `PollCardTarget` に `Pair, Event, Show, Performance` を足す。
- `poll_target_meta(target) -> PollTargetMeta { label, count_unit, imprint, wire }`
  - Song: 曲 / 曲 / SONG / song、Idol: アイドル / 人 / IDOL、Unit: ユニット / 組 / UNIT、Pair: ペア / 組 / PAIR、Event: ライブ / 本 / LIVE、Show: 公演 / 公演 / SHOW、Performance: 披露 / 件 / SETLIST
- `poll_target_from_wire(s) -> Option<PollCardTarget>`
- `poll_pair_key(a, b) -> Option<String>` (a==b や空は None)、`poll_pair_members(key) -> Vec<String>` (形が違えば空)
- `poll_performance_key(show_id, song_id) -> String`、`poll_performance_parts(key) -> Option<PerformanceKeyParts { show_id, song_id }>`
- `PollSubjectKind { Idol, Unit, Song, Event, Show }` と wire 変換、`poll_subject_heading(name) -> "{name}のお題"`
- 投票者の属性:
  - `VoterAttributes { gender: Option<VoterGender>, age: Option<AgeBand>, career_start_year: Option<u32>, share_brands: bool, prompted: bool }`。正はアカウント (`users.voter_attrs`、`GET`/`PUT /users/me/voter-attributes`、本文は `{"voter_attributes": {...}}`)。端末には写し (`voter_attributes_to_json` / `_from_json`) を持ち、通信できないときはそれで添える (2026-12-02 に端末保存から移した)。
  - 本文の組み立て/読み取りは `voter_attributes_account_body` / `voter_attributes_from_account`。前の版が端末に保存した値は、アカウントに無いときだけ移す (`voter_attributes_account_sync`)。聞くシート・設定のあとの保存値は `voter_attributes_settled`。
  - `voter_attrs_payload(attrs, brand_ids, current_year) -> Option<String>` — POST の `attrs` の JSON。何も答えていなければ None。P歴は `current_year - start` で lt1(0)/1-3(1-2)/3-5(3-4)/5-10(5-9)/10+(10〜)。
  - 選択肢の並びと文言: `voter_gender_options()` (男性/女性/答えない)、`age_band_options()`、`career_year_options(current_year)` (今年〜2005 と答えない)。
- 区分の見せ方: `poll_segment_view(input) -> PollSegmentView` — 入力はサーバの segments 応答 (JSON 文字列) と全体の entries・ブランドの短い名前の表。出力はタブ (全体/男女/年代/P歴/担当) ごとの区画: 区分の名前 (男性P / 女性P / 20代 / P歴 3〜5年 / シャニP)・人数・行 (順位・entity_id・票数・「全体では N 位」(全体と違うときだけ))・伏せた区分は `hidden_note = "人数が少ないので出しません"`。担当タブは各担当の 1 位を 1 行ずつ。
- 候補のブランド別: `poll_brand_breakdown(entries [(entity_id, votes, brand_id)], brand_order) -> [BrandSection]` (開催中から。伏せたお題では使わない)。
- ユニットの顔: `unit_emblem_style(size_pt) -> Gather | Stripe` (48 以上 Gather)、`unit_gather_layout(member_count) -> UnitGatherLayout { slots: [ {x, y, d} (0〜1 の比) ], overflow: u32 }` (2〜6 人を並べ、7 人以上は先頭 5 人 + 「+N」の札)、`unit_stripe_colors(member_colors) -> Vec<String>` (並び順はメンバーの sort_order のまま、色の無い人は飛ばす、最大 8)。

## 5. iOS / Android の画面 (両方同じ。iOS が先、Android は 1:1)

- 一覧 (`PollListView`): 開催中タブの頭に「担当のお題」(担当アイドル・担当のユニットが主役の開催中のお題、`/polls/subjects`)。行の題の上に種類の印字 (`imprint`、主役があれば「SONG · 花海咲季のお題」)。行の顔は主役 (アイドルの判子/写真・ユニットの顔・曲のジャケ・ライブは記号)、主役が無ければ今どおり 1 位。種類の絞り込みメニュー (端末で絞る)。一覧は `kinds=v2` で呼ぶ。
  - 開催中の並びは **ランキング / 急上昇 / 新着 / 本日締切** の切り替え (`ImasSegmented`、2026-12-25)。急上昇で開き、スクロールしても上に残す。名前・並べる順・最初の並び・行に添える言葉はコア (`poll_feed_options` / `poll_feed_default` / `poll_recent_voters_label` / `poll_deadline_badge`)。切り替えの下に件数と絞り込みを 1 行で置き、絞り込みは 4 つすべてに効く。終了タブは件数と並び替えのメニューのまま。
  - ランキングは行の頭に順位、急上昇は「2日で14人」、新着は「7時間前」、本日締切は「明日 4:00 締切」を添える (日は日本時間の日付のとおり)。本日締切は今日 (次の朝 4 時まで。毎日の画像と同じ区切り) のぶんの下に「明日以降」を締切の近い順で続け、件数は今日のぶんだけを数える。
  - 札の「本日締切」「明日締切」は残り時間ではなく朝 4 時 (日本時間) の区切りで決める (`poll_status_label`)。
  - 締切まで順位を伏せるお題の行の顔は、投票する前は選べる候補を 3 つ重ねたもの (`ImasFaceStack`)、投票した後は自分が最初に入れた候補。3 つはお題の id と候補の id だけで決め (`poll_face_ids`)、票の入った候補は見ない。ライブ・公演のお題は記号のまま。
- 詳細 (`PollDetailView`):
  - 頭に主役の名札 (押すと主役の詳細)。
  - 開催中: 投票券の帯を下に固定 (3 枚。使った分は点線の空き枠・残り N 票・「候補を足す」)。今の補足文と大きなボタンは帯にまとめる。manual (セトリ全曲などの指定候補) のときは「候補を足す」を出さない。
  - ランキングの行は右に引いて投票/取消 (`.imasSwipe`、種類 `.predict` と `.undo`)。行の投票ボタンは残す。
  - 順位を伏せたお題は見出しが「候補」・票数と順位を出さない・並びは entity_id 順。
  - 投票したら見えるお題 (`reveal_on_vote`) は §3.6 の形。
  - 終了後: 頭に掲示板 (票・候補数・締切) と表彰台 (2・1・3 位)、下に 4 位以降。切り口のタブ (全体 / 男女 / 年代 / P歴 / 担当 / 候補のブランド別)。
- 候補の行と選ぶ画面:
  - pair: 2 人の判子を重ねる。選ぶのは `IdolPickerView` を 2 人選ぶ形で (新しいピッカーは作らない)。副題は 2 人が同じユニットならユニット名。
  - event / show: 半券の行 (`ImasEventRow` / `ImasShowRow` に票と投票ボタン)。選ぶ画面は新設の `PollLivePickerView` (参加したライブ/公演が先頭、名前・会場で絞る、照合は `TextSearchCatalog`)。
  - performance: 曲の行 + 副題「2026.03.01 初星音楽祭 DAY2 · M18」。選ぶのは 曲 (`SongSearchPickerView`) → その曲の披露の一覧 の 2 段。主役が公演のときはセトリ全曲を manual の候補として作る。
- 主役の詳細: アイドル詳細にタブ「お題」、ユニット・曲・ライブ (公演) の詳細に区画「このお題」(`/polls/subjects?keys=…&status=all`)。
- 作る画面: 種類を `ImasChoiceCards` で先に (曲/アイドル/ユニット/ペア/ライブ/公演/披露)、題・説明・主役 (任意)・候補の範囲・期間・「票数と順位が見えるのは」(§3.6)。上に一覧での見え方の見本を固定 (`.imasPinnedPreview`)。見本の締切はサーバと同じ計算 (コアの `poll_ends_at_ms`)。
- 属性の設定: 設定のアカウントに「投票に添える属性」。はじめて投票したときに 1 度だけ `.prompt` のシートで聞き (アカウント単位。別の端末でも聞き直さない)、以後は聞かずにすべての票に添える。年代の見直しは聞かない (2026-12-02 に廃止)。担当ブランドは設定のまま添えるかのスイッチだけ。
- 結果画像: 新しい種類の表彰台の顔 (ペアは 2 人を重ねる・ライブ/公演は半券の日付・披露はジャケ)。区分のタブを開いているときは「女性P の 1 位」の 1 枚も作れる。

## 6. Web (判子の画像)

`web-export` が `web/data` の書き出しと一緒に `emblems/units/<unit_id>.png` (96×96、透過、メンバー色の縦縞の円。色はコアの `unit_stripe_colors`) を書く。
Astro はそのまま `public` と同じく配る。Discord のサムネ専用で、ページからは参照しない。
