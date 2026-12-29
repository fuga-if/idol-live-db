# ImasLiveDB Web 出面 (`web/`) アーキテクチャ方針

> iOS は [`ARCHITECTURE.md`](ARCHITECTURE.md)、Android は [`ARCHITECTURE-android.md`](ARCHITECTURE-android.md)、
> バックエンド Worker (`imas-live-api/`) は [`ARCHITECTURE-worker.md`](ARCHITECTURE-worker.md)。
> データ所在・同期の全体像は [`ARCHITECTURE.md` のデータ節](ARCHITECTURE.md#データの所在同期マイグレーション-ios--android-共通の思想) と
> [`DATA_PIPELINE.md`](DATA_PIPELINE.md)。表示ルールの写経禁止・単一の真実の源の考え方は [`SHARED_CORE_STUDY.md`](SHARED_CORE_STUDY.md)。

> 状態: **設計確定・実装中**。本書は `web/BRIEF.md`（リーダー方針）と Planner の詳細設計を、実装後の恒久ドキュメントとして固定したもの。数値 (ページ数・サイズ) のうち「見積り」と明記したものは実データでのビルド前の試算であり、§10 の実測値で随時更新する。

---

## 1. これは何か / 何をしないか

`web/` は ImasLiveDB (iOS/Android アプリ) の **Web 上の出面**。マスタ DB (ライブ・公演・セトリ・楽曲・アイドル・ユニット・会場・ブランド) を誰でもブラウザで閲覧・検索・共有できる、SEO と OGP 共有を主目的にした**静的サイト**。アプリと同じ無限色テーマエンジンを持つが、実装・技術スタックはアプリと独立している (Astro + TypeScript、Cloudflare Workers Static Assets)。

**Web は閲覧専用**。以下は一切 Web に作らない (すべてアプリ側に寄せる):

- 状態を持つ・書き込む機能全般 — 担当/お気に入り、回収記録、タグ付け、ペンライト、出演者予想、コール、編集。
  - **例外: ノート (`/notes/*`) とお題の投票 (`/polls/`)。** どちらもアプリと同じアカウントでログインし、書き込みは `web/worker/` が Cookie のセッションを Bearer にして `imas-live-api` へ中継する (§2-1 の例外)。
- 歌詞の掲載 (§2 で詳述)。
- ブラウザ側 JS を使うインタラクション。例外は `/search/` のページ内検索 (フィルタ目的のナビゲーション補助) と `/p/` (P名刺。中身が URL の fragment にしか無く、ビルド時に静的 HTML へ焼けないため。§8.5 参照)。テーマ切替 UI も作らず `prefers-color-scheme` 追従のみ。
- 一覧のクライアントサイドフィルタ (ブランド切替等)。フィルタ結果は必ず別 URL の静的ページにする。

各詳細ページには「アプリで開く」導線 (App Store リンク + `imaslivedb://` カスタムスキーム) を置き、参加記録・投票・歌詞・コールはアプリへ誘導する。

---

## 2. 絶対制約

1. **ランニングコスト 0**。従量課金・有料 SaaS・常駐サーバは禁止。→ 静的サイトを Cloudflare **Workers Static Assets** (assets-only Worker。`main` を持たない) にデプロイする。静的アセット配信は無料・リクエスト無制限・Worker 呼び出し 0 回。Pages は保守モードのため使わない。
   - **例外 (2026-12): ノート (`/notes/*`)。** 利用者がいつでも書き足すので日次ビルドでは焼けない。`web/worker/` の Worker が `run_worker_first` で `/notes/*` だけを受け、Astro が焼いた枠 (`/notes-shell/`) に、imas-live-api の Web 専用の口 (service binding `WebReader`) から読んだ中身を HTMLRewriter で差し込む。組んだ HTML はエッジに 60 秒置く。ほかのパスは今まで通り Worker を起動しない。
   - **例外 (2026-12): お題 (`/polls/*`) と書き込みの中継 (`/api/*`)。** お題もノートと同じ組み方 (枠 `/polls-shell/` + `WebReader` + HTMLRewriter + エッジ 60 秒)。設計は [`WEB-POLLS.md`](WEB-POLLS.md)。
2. **表示ルールの唯一の正は imas-core (Rust)**。TypeScript に SQL や業務ルール (何を出す/隠す・並び・年グルーピング・クレジット分割・披露回数・色導出・検索の畳み込み) を一切書かない。imas-core に Web 専用の export バイナリ (`web-export`) を足し、既存の `domain::*` を呼んで JSON を吐く。Astro は JSON を HTML に置くだけ。
3. **検索の照合規則もコア一本**。畳み込み (fold) 規則は `imas-text-fold` crate (imas-core から抽出した依存ゼロの独立 crate) が唯一の実体。ブラウザ側は wasm でその crate を直接呼ぶ (§8)。
4. **版権物ゼロ**。キャラ画像・公式ロゴ・歌詞は掲載しない。ジャケ画像は `songs.artwork_url` (Apple Music CDN) のみ。アイドルは名前だけで出す (顔の丸も置かない)。
5. **歌詞は Web v1 の対象外**。JASRAC の許諾条件が「一括ダウンロードできない配信形式・ストリーム形式・認証必須・1曲/リクエスト」であり (`docs/JASRAC.md`)、静的サイトの配信モデルとは相容れない。歌詞本文・プレビュー音源 URL は **出力 JSON に一切含めない** (imas-core 側テスト `T12` で機械的に固定)。曲詳細ページには次の固定文を出す:

   > 歌詞はアプリ『アイドルライブDB』でご覧いただけます（アプリは JASRAC 許諾番号 J260943703 のもとで歌詞を配信しています）。本サイトでは歌詞を掲載していません。

   主語は「アプリ」。歌詞配信の許諾はアプリのストリーム形式に対して取得したものであり、Web には及ばない。
6. コミュニティ集計機能 (タグ/ペンライト) も v1 対象外。**お題の投票は例外** (2026-12〜。§1 の例外)。Worker (`imas-live-api/`) の無料枠 (10万 req/日) のホットパスに Web を乗せない。
7. **既存 Worker `imas-live-api/` には一切触れない**。共有リンクの Worker 着地ページ (`/app/{events,shows,polls}/<id>`) を Web へ向けるのは後続タスク (§12 O1)。

---

## 3. 依存方向と不変条件

```
          ┌──────────────────────────── 唯一の正 (business rules) ────────────────────────────┐
          │                        imas-core (Rust) / imas-text-fold (Rust)                   │
          │   domain/*  … 何を出す・隠す / 並び / 年グループ / クレジット分割 / 披露回数 /      │
          │                色導出 / 検索の畳み込み / JST の今日                                │
          └───────────────▲───────────────────────────┬───────────────────────────────────────┘
                          │ 呼ぶだけ                   │ 呼ぶだけ
   ┌──────────────────────┴────────┐        ┌──────────┴──────────────┐        ┌───────────────┐
   │ inbound/ (#[uniffi::export])  │        │ bin: web-export         │        │ imas-fold-wasm│
   │  → iOS / Android              │        │  (driving adapter)      │        │ (wasm-bindgen)│
   └───────────────────────────────┘        └──────────┬──────────────┘        └───────┬───────┘
                                                        │ 書く                          │ 出す
                                                        ▼                               ▼
                                            web/data/**.json (ページ形)          web/src/lib/fold/*.wasm
                                                        │                               │
                                                        ▼                               ▼
                                            ┌───────────────────────────────────────────────┐
                                            │ Astro (TypeScript, 描画のみ)                   │
                                            │  ・JSON を読んで HTML にする以外の判断をしない  │
                                            │  ・ブラウザ JS は探す/絞るための島だけ         │
                                            └───────────────────┬───────────────────────────┘
                                                                ▼ dist/ (静的ファイル)
                                            ┌───────────────────────────────────────────────┐
                                            │ Cloudflare Workers Static Assets (assets-only) │
                                            └───────────────────────────────────────────────┘
```

**不変条件 (レビューの判定基準):**

- **INV-1** `web/src/**/*.ts|astro` に「どのレコードを出すか / どう並べるか / どう畳むか / どんな色にするか」を決める式が 1 つも無い。TS がやってよいのは *JSON のフィールドを HTML の要素に置く* ことだけ。
- **INV-2** `web-export` bin にもビジネスルールを書かない。bin がやってよいのは (a) domain 関数を呼ぶ / (b) 返り値を serde 構造体に詰め替える / (c) 文字列整形 (hex 化・URL セグメント化) の 3 つだけ。判断が要るものは domain に `pub fn` を足してから呼ぶ。
- **INV-3** Web のために新しい `#[uniffi::export]` を追加しない。
- **INV-4** `imas-core/Cargo.toml` の rusqlite の `target cfg` 2 ブロック (Apple = system / それ以外 = bundled) は 1 文字も触らない。
- **INV-5** `imas-live-api/`, `ImasLiveDB/`, `ImasLiveDB-Android/` のファイルを変更しない (`imas-text-fold/**` を CI の `paths` に加える 3 ワークフローの 1 行だけが例外)。
  - **例外 (2026-12):** ノートとお題のために `imas-live-api/` の Web 向けの口 (`WebReader` で読める道 `WEB_READABLE` と、それが読む読み取り専用の口) を足すこと。アプリが使う口の形は変えない。

---

## 4. データフロー

```
db/master.sql  (git の正・日次 bot 更新)
   │  ① sqlite3 restore (web-export bin が rusqlite で自前に行う)
   ▼
web/.cache/master-web.sqlite  (gitignore)
   │  ② load_snapshot()
   ▼
Snapshot (in-memory)
   │  ③ domain::* を呼び、ページ 1 枚 = JSON 1 個 に落とす
   ▼
web/data/**.json  (gitignore)  +  web/data/search/*.json
   │  ④ astro build (fs で読む。public/ には置かない = dist に出ない)
   ▼
web/dist/  (HTML + CSS/font/wasm/search JSON/sitemap)
   │  ⑤ wrangler deploy (assets-only)
   ▼
https://imas-live-web.tokata3011.workers.dev/
```

「今日」(JST) は **③ の時点で 1 回だけ**確定する (`jst_day::jst_today`)。Astro とブラウザは今日を知らず、`new Date()` を使わない。

### `web/data/` の内訳

| パス | 内容 |
|---|---|
| `meta.json` | サイト全体のメタ (schemaVersion / todayJst / dataVersion / counts / アプリリンク) |
| `themes.json` | テーマトークン表 (`idol:<id>` / `brand:<id>` / `neutral` → light/dark) |
| `routes.json` | 全ルート一覧 (`getStaticPaths` / sitemap / 到達性テストの入力) |
| `index/**.json` | 一覧ページ (トップ・ライブ一覧・楽曲一覧・アイドル一覧・ユニット・会場・ブランド・About) |
| `events/`, `shows/`, `songs/`, `idols/`, `units/`, `venues/`, `brands/` | 詳細ページ (1 レコード = 1 JSON) |
| `search/*.json` | 検索索引シャード (曲/アイドル/ライブ/会場)。`dist` に出る唯一の `data/` サブセット |
| `parity/fold.json` | 検索畳み込みのパリティフィクスチャ (Rust ↔ wasm/TS の一致を検証) |

`web/data-fixture/` はこれと同じ形の**手書き最小データ**で commit 対象。web-coder は `IMAS_WEB_DATA=./data-fixture` で実データ (cargo) を待たずに開発できる。

---

## 5. JSON スキーマの所在

- **正**: `imas-core/src/web_export/dto/**` の serde 構造体 (`imas-core/src/bin/web-export/main.rs` はごく薄い CLI 解析のみ)。
- **生成物**: `web/src/lib/schema/**` — `ts-rs` が `cargo test --features web-export` の実行時に生成する TypeScript 型。**commit 対象**であり、web-coder はこれを import するだけで自分では編集しない。
- **ドリフト検知**: CI (`web-deploy.yml`) が `cargo test --locked --features web-export` の後に `git add -A -- web/src/lib/schema && git diff --cached --exit-code -- web/src/lib/schema` を実行し、コミット済みの生成物と実際の生成結果がずれていれば落とす (`git diff --exit-code` 単体だと追跡済みファイルの変更しか見えず、新しい DTO が増えて *未追跡* の `.ts` が生えたケースを素通ししてしまうため、一旦 `add` してからステージ済み差分を見る)。
- **schemaVersion**: 現在 `1`。正は `imas-core/src/web_export/dto/common.rs` の `SiteMeta.schema_version`。Node 側の参照は `web/scripts/data-root.mjs` の `SCHEMA_VERSION` 定数 1 箇所に集約してあり、`web/src/lib/data.ts` / `web/scripts/require-data.mjs` / `web/wasm/imas-fold-wasm/check-parity.mjs` / テスト群はすべてそこから import する (Node 側で裸のリテラルを持たない)。破壊的にスキーマを変える場合は Rust 側の値と `data-root.mjs` の値を同時に上げる — 手動同期が要るのは Rust ⇄ Node の境界を跨ぐこの 1 箇所だけで、ずれれば `require-data.mjs` (prebuild) と `check-parity.mjs` の両方がビルドを止める。

---

## 6. URL 規約

| URL | 内容 |
|---|---|
| `/` | トップ (今後のライブ・最近の公演・検索入口・アプリ紹介) |
| `/events/` `/events/upcoming/` `/events/past/` `/events/past/<year>/` `/events/brand/<brandId>/` `/events/<eventId>/` | ライブ |
| `/shows/<showId>/` | 公演 (セトリ) |
| `/songs/` `/songs/brand/<brandId>/` `/songs/<songId>/` | 楽曲 |
| `/idols/` `/idols/brand/<brandId>/` `/idols/birth-month/<1..12>/` `/idols/<idolId>/` | アイドル |
| `/units/` `/units/brand/<brandId>/` `/units/<unitId>/` | ユニット |
| `/tags/` `/tags/<tagId>/` | 曲に付いたコミュニティのタグ (曲の多い順) と、タグごとの曲一覧 (付けた人の多い順)。タグの付いた曲が無ければ作らない |
| `/calendar/` `/calendar/<YYYY-MM>/` | 月のカレンダー (公演・リリース・誕生日・記念日・チケット)。`/calendar/` は今月の写しで正規 URL は月のページ。範囲は最初の公演の月から最後の公演か今日の月まで連続 |
| `/venues/` `/venues/pref/<prefecture>/` `/venues/<venueId>/` | 会場 |
| `/brands/` `/brands/<brandId>/` | ブランド |
| `/search/` | 検索 (唯一のクライアント island) |
| `/about/` | 非公式表記・権利・ライセンス・アプリ導線・データ貢献 |
| `/404.html` | 404 |

- `trailingSlash: "always"` (Astro) と `html_handling: "force-trailing-slash"` (`wrangler.jsonc`) を対にする。
- **id は生のまま (percent-encode のみ) を使う**。`domain/share_text.rs::escaped_id` は使わない — これは Swift の `URL(string:)` が「1 文字でも不正なら既存 `%` ごと再エンコードする」という癖を意図的に再現した関数で (`@` が `%2540` になる)、静的アセットのパス照合とは前提が異なる。
- 危険文字・長すぎる id (`MAX_SEGMENT_BYTES` = **240 バイト**超) だけ `<安全な先頭 N 文字>-<fnv1a64 の先頭 8 hex>` にフォールバックする部分適用。**現在値は 2 件** (venues の `/` を含む id のみ・`unsafe=2 tooLong=0`)。上限を 200 から 240 に上げたのは、実データ最長 206 バイトのライブ 3 本を読める URL に戻すため (206 バイトの id が Astro のビルドと Cloudflare の配信の両方を通ることは実測済み)。フォールバック件数は**理由別に** Rust テストで固定してあり、危険 id が増えたら CI が気付く。
- **`other` ブランド (ラブライブ等の合同ライブ楽曲・アイドル)** はページとしては掲載するが検索エンジンには載せない: `/brands/other/`・`/idols/brand/other/`・`other` 所属のアイドル/ユニット/曲の詳細ページは `<meta name="robots" content="noindex,follow">`。それ以外は `index,follow`。非公式ファンサイトが他フランチャイズ名で検索流入を取りに行かないための判断で、`SeoBlock.robots` として Rust 側が決め、Astro は `<meta>` と sitemap のフィルタに写すだけ (INV-1 のとおり判断は TS に置かない)。
- `/songs/brand/other/` の一覧ページ自体は作らない (`SongListFilter` の既定 `include_other_brand=false` と矛盾するため)。`other` の曲は検索と個別ページからのみ到達する。

### Universal Links (現状と今後)

現行 AASA (`imas-live-api/` が返す `apple-app-site-association`) は `/app/{events,shows,polls}/*` のみを対象にしており、iOS 側 `DeeplinkRouter.parse` はパスコンポーネント数 (`== 3`) と Worker ホスト固定を前提に判定している。Web の `/events/<id>/` `/shows/<id>/` は将来 Universal Links を受けられる URL 形にしてあるが、**実際に受けるには iOS 側の改修 (`DeeplinkRouter.parse` の拡張 + `associated-domains` エンタイトルメントへの Web ドメイン追加) が別途必要**であり、本タスクの対象外 (§12 O4)。

---

## 7. テーマの当て方

- Rust (`imas-core::web_export::theme`) が `color_engine::derive(seed, brand, dark)` と `theme_hex` を呼び、`web/public/themes.css` を単一ファイルとして出力する。キーは `idol:<idolId>` / `brand:<brandId>` / `tag:<tagId>` / `neutral` の 4 種 (394 idols + 9 brands + 色を持つコミュニティタグ + neutral)。
- CSS は `[data-theme="idol:xxx"]{--accent:…}` を light と `@media (prefers-color-scheme: dark)` の 2 系統で出す。HTML 側は要素に `data-theme` 属性を 1 個持たせるだけで、インライン `style` 配布はしない。
- **インライン `style` は本番で効かない** (`web/public/_headers` の CSP が `style-src 'self'`、`unsafe-inline` 無し)。色も寸法も `data-*` 属性 + CSS で渡す。ローカルの静的サーバはヘッダを付けないので、**インライン style は本番でだけ黙って落ちる** (2026-09-07 まで、コミュニティタグの色がこれで出ていなかった)。
- コミュニティタグの色も同じ仕組み: 自分の色を持つタグは `theme::tag_key` の `tag:<tagId>`、色の無いタグは `theme_key` が `None` で、囲む要素のテーマ (曲・アイドルの色) を継ぐ。DTO (`TagBadge` / `TagChipDto`) は hex を渡さない。生の hex を文字色にしていた頃は白地で読めない色があったが、`--accent-ink` を通るのでコントラストも担保される。
- 優先順位 (アイドル色→ブランド色→ニュートラル) は `color_engine::first_valid_hex` が決める。**ブランド ID そのものを seed に渡してはいけない** (`"876"` が `#887766` として通ってしまう既知の罠)。渡すのは `brands.color` の値のみ — これは Rust 側の既存契約であり Web もそれに従う。
- **hex はどのファイルにも直書きしない。** ニュートラル (DS トークン) は `web/src/styles/tokens.css` 1 箇所、エンティティ色は `themes.css` 1 箇所のみが正。レビュー時 `grep -rnE "#[0-9a-fA-F]{6}" web/src --include=*.astro --include=*.ts` が 0 件であることを確認する。
- テーマ切替 UI は作らない。`color-scheme: light dark` を `:root` に設定し、`prefers-color-scheme` にのみ追従する。

---

## 8. 検索の照合規則

- **`imas-text-fold`** (リポジトリ直下、依存ゼロの独立 crate) が畳み込み規則 (`fold` / `fold_kana` / `contains` / `find` / `fold_with_offsets`) の唯一の実体。`imas-core` はこの crate を `use` するだけで、`text_search_index.rs` の公開シグネチャ (`TextSearchIndex` / `FoldedNeedle` / `prepare_needle` / `match_range` / `matching_indices`) は変えない。
- ブラウザ側は **`imas-text-fold` を `wasm-bindgen` で直接公開した `web/wasm/imas-fold-wasm/`** を `/search/` の island からのみ動的 import する。畳み込みロジックを TypeScript に手で移植する経路 (Plan F) は、wasm ビルドサイズやツールチェーンの都合で不成立になった場合の代替であり、採用可否は `imas-core` 側の spike ログと `web/tests/fold.parity.test.ts` の結果で確定する (実装後にどちらを採ったかをここに追記する — 実装完了時点で本節を更新すること)。
- 索引 JSON (`web/data/search/*.json`) の `f` フィールドは、`TextSearchIndex` が持つ畳み済みフィールドをそのまま `U+0001` 区切りで連結したもの。ブラウザ側の照合は **`r.f.includes(fold(query))` の 1 行だけ**であり、スコアリングや前方一致優先などの独自ロジックを足さない。
- 検索対象は v1 では **曲・アイドル・ライブ・会場の 4 種**。公演 (show) とユニット (unit) は対象外 (`Snapshot` に単独の検索索引が無いため。ユニット検索を足す場合は `Snapshot::unit_search` を imas-core に追加するのが筋であり、Web 都合の実装ではなく imas-core の改善として起票する — §12 O2)。
- パリティ検証: `web/data/parity/fold.json` (実 DB の代表テキスト + 境界ケース) を `web/tests/fold.parity.test.ts` が全件流し、Rust 側の畳み込みとブラウザ側の畳み込みが一致することを固定する。

### 8.5. P名刺 (`/p/`) — 2 つ目の島

アプリ (iOS/Android) の P名刺を QR で交換する機能の、アプリが無い人向けの着地ページ。QR の中身は `https://idollivedb.fugaapp.site/p/#<base64url>` で、**名刺の中身 (名前・ひとこと・担当・リンク・公演数) は URL の `#` の後ろにしか無く、サーバには一切置かない** (`imas_core::domain::producer_card`。`WEB_ORIGIN` + `CARD_PATH` は同モジュールが持つ)。fragment はリクエストにすら載らないので、ビルド時の `web-export` にも Cloudflare にも見えない — つまり他の全ページと違って**この 1 ページだけは静的に焼けない**。これが `/search/` に次ぐ 2 つ目の JS 例外になっている理由。

データの流れ:

1. `web/src/pages/p/index.astro` はビルド時に静的な骨組み (「読み取っています…」のプレースホルダと `<noscript>` のアプリ誘導) だけを出す。
2. ブラウザで island (`web/src/lib/card/island.ts`) が起動し、`location.hash` の `#` の後ろ (保存してある形そのもの) を wasm に渡す。
3. 読み解き自体は `imas_core::domain::producer_card::{decode_producer_card, card_link_view}` を `wasm-bindgen` でそのまま公開した `web/wasm/imas-query-wasm` の `decode_producer_card_json` を呼ぶだけで、**TypeScript 側に URL の形・base64url・版の判断を一切書かない** (INV-1)。既存の `Query` (生テーブル 10MB を組み直す側) は経由しない — 名刺の読み解きに Snapshot は要らないので、wasm モジュールだけを取りに行く。
4. 担当アイドル・次の現場の名前・色・URL は、名刺に入っている **id** を `p/catalog.json` (`web-export` が出す小さな台帳。全アイドルの `Ref` + 今日以降の公演の `Ref` + 「アプリで開く」の固定文字列) と突き合わせて解決する。台帳に無い id (アイドルが消えた/公演が過去になった) は欄ごと出さない。
5. 読み解きに失敗した (版が違う・URL が壊れている) ときは `catalog.unreadableText` を出す。JS が無効なときは `<noscript>` のアプリ誘導 (App Store リンクのみ) だけが見える。

`/p/` は個人の名刺なので常に `noindex` (`CardCatalog.seo.robots = NoindexFollow`。どこにも位置しないページとして `404.html` と同じ扱いでパンくず・JSON-LD を持たない)。`p/catalog.json` 自体も `_headers` で `X-Robots-Tag: noindex`。

Universal Links (`web/public/.well-known/apple-app-site-association`) は `/p/*` とお題の共有 URL (`/polls/#poll-*`) を対象にした、このサイト専用の AASA (`imas-live-api/` が返す既存の AASA とは別ファイル・別ドメイン)。`appID` は `imas-live-api/src/appattest.ts` の `APP_ID` と同じ値を手で合わせてある (機械的な同期の仕組みは無い)。Android App Links の `web/public/.well-known/assetlinks.json` は Play App Signing の鍵と debug 鍵の SHA-256 を載せる (Play の鍵は androidpublisher `generatedapks.list` の `certificateSha256Hash` で取れる)。`imas-live-api` の `/.well-known/assetlinks.json` も同じ値で、旧いお題の共有 URL (`/app/polls/*`) を受ける。

---

## 9. ビルド / デプロイ手順

### ローカル

```bash
# 初回だけ
cd web && npm ci
cargo install wasm-pack     # wasm 経路を採る場合

# フルビルド (1 コマンド。cargo export → wasm → astro build)
cd web && npm run build:all

# データを再生成せず HTML だけ作り直す (cargo を呼ばない)
cd web && npm run build

# フィクスチャで UI 開発 (core-coder の出力を待たない)
cd web && npm run dev:fixture

# 本番と同じ配信 (assets-only Worker) で確認
cd web && npm run preview
```

**`npm run build` は cargo を呼ばない。** `prebuild` (`scripts/require-data.mjs`) が `web/data/meta.json` の存在と `schemaVersion` を検査するだけで、無ければ「`npm run export` を先に」と言って失敗する。npm から cargo を暗黙に走らせると「cargo を回すのは core-coder だけ・並列ビルド禁止」という運用ルールを壊しやすいため、cargo が走るのは明示の `npm run export` / `npm run build:all` のときだけにしてある。

### CI (`.github/workflows/web-deploy.yml`)

`develop` への push (`web/**` / `imas-core/**` / `imas-text-fold/**` / `db/master.sql` の変更)、PR (ビルド検証のみ)、毎日 20:00 UTC (= JST 05:00) の schedule、`workflow_dispatch` で起動する。手順:

1. `bash tools/build_db.sh` (同梱 `master.sqlite` を作る。imas-core の既存テスト流儀に合わせる)
2. `cargo test --locked --features web-export` (web-export の DTO・URL・テーマ・検索索引アクセサのテスト一式)
3. `web/src/lib/schema/*.ts` が存在することの確認 → `git diff --exit-code -- web/src/lib/schema` (スキーマのドリフト検査)
4. `cargo run --release --locked --features web-export --bin web-export -- --sql ../db/master.sql --out ../web/data` (JSON 生成)
5. `wasm-pack build` (`web/wasm/imas-fold-wasm/`)
6. `npm ci` → `npm run check` (型検査) → `npm test` (fold パリティ・フィクスチャ型検査) → `npm run build` (astro build + `check-limits.mjs`)
7. `deploy` ジョブ (environment `cloudflare`) が `web/dist` を受け取り、secrets (`CLOUDFLARE_DEPLOY_TOKEN` / `CLOUDFLARE_ACCOUNT_ID`) が両方あれば `npx wrangler deploy`。無ければ `::notice::` を出してスキップする (PR では deploy ジョブ自体が走らない)。

`concurrency` で同一 ref の重複実行をキャンセルし、`timeout-minutes: 45` で長時間化を打ち切る。cargo キャッシュは `imas-core/target` と `web/wasm/imas-fold-wasm/target` の両方を対象にする。

既存の 3 ワークフロー (`core-guard.yml` / `ios-guard.yml` / `android-guard.yml`) は **`paths` に `imas-text-fold/**` を 1 行足しただけ**で、それ以外の変更は一切していない (`imas-text-fold` 抽出がアプリ側のビルドに波及していないかを既存 CI でも検知するため)。

### Cloudflare secret の登録手順 (オーナー作業)

1. Cloudflare ダッシュボード → **My Profile → API Tokens → Create Token**。
   - テンプレート **"Edit Cloudflare Workers"** を使うか、最小権限で **Account → Workers Scripts: Edit** のみを付与したカスタムトークンを作る。
2. 発行されたトークンをコピー。
3. GitHub リポジトリ → **Settings → Environments → `cloudflare`** に environment secret を 2 つ登録 (リポジトリ直下の secret には置かない。ブランチを push できる人なら誰でもワークフローから読めてしまうため):
   - `CLOUDFLARE_DEPLOY_TOKEN` = 上記トークン
   - `CLOUDFLARE_ACCOUNT_ID` = `0baf14f22a0bffdbb33931ce7edebb20`
   - 同じ environment の `CLOUDFLARE_API_TOKEN` は D1 を読む別の鍵 (`community` ジョブと `refresh-data.yml` が使う)。Workers の編集権限が無いので、deploy には使わない。
4. 登録後の次回 `web-deploy.yml` 実行 (push / schedule / workflow_dispatch) から自動で deploy step が有効になる。未登録の間はビルド検証のみ行われ、サイトは公開されない。

`imas-live-api/` の Worker とは別デプロイ・別 `wrangler.jsonc` (`web/wrangler.jsonc`)・別 Worker 名 (`imas-live-web`) であり、既存の secret やルート設定には影響しない。

---

## 10. Cloudflare 制限と現在値

Cloudflare Workers Static Assets の上限は **20,000 ファイル / 1 ファイル 25 MiB**。`web/scripts/check-limits.mjs` が `dist/` を毎ビルド走査し、ファイル数 18,000 超または単一ファイル 20 MiB 超で exit 1 する (総サイズは根拠となる公式上限が無いため警告のみ)。

| 指標 | 見積り (設計時点) | 実測 |
|---|---|---|
| ページ数 | 約 7,650 | **7,631** |
| ファイル数 (`dist/`) | 約 7,690 | **約 7,665** |
| 最大ファイルサイズ | 1 MiB 未満 | **957 KB** (`/songs/` の一覧 JSON。HTML は 1 MiB 未満) |
| 総サイズ | 130–160 MB | **約 166 MB** (`web/data` は 160 MB) |
| 検索索引 (brotli 後) | 約 250KB (4 シャード) | **141 KB** (raw 785 KB) |
| URL フォールバック slug | 2 件 (venues の `/`) | **2 件** (`unsafe=2 tooLong=0`) |
| 上限に対する余裕 | ファイル数で 38% 程度 | 20,000 に対して 38%。songs 5,000 / units 2,500 / shows 2,000 まで増えても半分以下 |

実測値は `web-export` の stderr 統計 (`pages=… files=… bytes=… fallbackSlugs=…`)、`npm run build` の `[check-limits]` ログ、`npx wrangler deploy --dry-run` から埋めてある。

---

## 11. やってはいけないこと集

- `web/src/**` に業務ルール (何を出す/隠す・並び・年グループ・クレジット分割・披露回数・色導出・検索の畳み込み) を書く。
- `web/src/**` で `new Date()` を使う。「今日」は imas-core がビルド時に 1 回だけ確定した `meta.todayJst` のみを使う。
- CSS 変数を経由せず hex カラーを直書きする。
- `web/data/` (JSON 全量) を丸ごと `public/` に置く。dist に出してよいのは `search/*.json` と `parity/fold.json` だけ。
- 一覧ページにクライアントサイドフィルタ (ブランド切替・年切替など) を足す。フィルタ結果は別 URL の静的ページにする。
- 歌詞本文・プレビュー音源 URL・キャラクター画像・公式ロゴを出力 JSON や HTML に含める。
- `imas-live-api/` の `wrangler.jsonc` / ルート / cron / secret を変更する。
- `src/pages/**` の `<script>` に、`src/lib/**` の島の import と起動以外の処理を書く。
- **データが行の集合や値を決める**文面 (何件出すか・どの順で並べるか・値によって出し分けるラベル、SEO 文・版権表記を含む) を `.astro` に直書きする。文言の正は imas-core の `SeoBlock` / 各 DTO のフィールドであり、Astro は受け取った文字列を置くだけ。
  - **例外 (レイアウト側の定型文として許容)**: レコードに依存しない見出し (「原唱者」「クレジット」「披露履歴」「よく歌うアイドル」等のセクション見出し) と空状態 (`EmptyState`) の文言。全ページ共通のテンプレート構造テキストであり、どのレコードを読んでも変わらないため。`/search/` と `/404` の案内文 (imas-core が持たない画面)、ヘッダ/フッタの固定ナビ表記と版権表記も同様に扱う。
  - 全部を Rust の DTO に持たせて見出しの入れ物にするのは割に合わないため、この例外は意図的な線引き。**データによって集合や値が変わるもの** (件数タイル・一覧行・プロフィール行など) は例外にせず Rust 側に置く。

---

## 12. 未決事項 (リーダー判断が必要)

| ID | 未決 | 選択肢 | 現時点の推し |
|---|---|---|---|
| O1 | Worker の `/app/{events,shows}/<id>` 着地ページを Web に向け替えるか | (a) 今回はやらない (b) 後続タスクで 302 (c) Worker が Web を fetch して返す | (a) → 後続で (b)。今回は `imas-live-api/` に触らない |
| O2 | ユニット検索 (1,539 件) を Web 検索に含めるか | (a) v1 は除外 (b) `Snapshot::unit_search` を imas-core に追加 | v1 は (a)。(b) は imas-core の改善として別起票 |
| O3 | venues の壊れ id 2 件 (`/` を含む) をデータ側で直すか | (a) フォールバック slug のまま (b) `db/master.sql` を直して CloudKit にも反映 | 別タスクで (b)。id 変更は CloudKit の PK 変更を伴うため慎重に。それまで (a) で正しく動く |
| O4 | songs/idols/units/venues への deeplink 対応 (iOS `DeeplinkRouter` 拡張) と Universal Links 化 | (a) やらない (b) アプリ側タスクとして起票 | (b)。本タスクでは iOS に触らない |
| O5 | TypeScript 7 (Go 実装) への追随 | (a) 5.x に pin (b) 7 を試す | (a)。`@astrojs/check` の対応が確認できるまで `~5.9` で固定 |
| O6 | 独自ドメイン | (a) `workers.dev` のまま (b) ドメイン取得 | 2026-09 に (b) `idollivedb.fugaapp.site` へ移行済み。ドメインを変えるときに揃える箇所は「3 箇所」ではなく以下 6 箇所 (2026-09 の fugalabs.uk → fugaapp.site 移行で実際に洗い出した数。~/dev/fugaapp/docs/subdomain-migration-plan.md §4-1): `imas-core/src/web_export/content.rs` の `SITE_ORIGIN`、`web/astro.config.mjs` の `site`、`web/public/robots.txt` の `Sitemap:`、`web/wrangler.jsonc` の `routes`、`imas-live-api/wrangler.jsonc` の `ALLOWED_ORIGINS`、`web/tests/no-api-exposure.test.ts` の `ALLOWED_HOSTS`。JSON 側 (`web/data-fixture/**`) は絶対 URL を含むが `SITE_ORIGIN` から `cargo run --bin web-export -- --emit-fixture` で再生成されるだけなので手で直す対象ではない |
| O7 | `idol_profile_input` (iOS のプロフィール整形規則を imas-core に移送したもの) を iOS/Android 側にも適用し 3 プラットフォーム統一するか | (a) Web だけが使う (b) 3 プラットフォーム統一 | (b) を後続タスクで。(a) のままだと整形ロジックが 3 実装になる |

---

## 実装に最も重要なファイル

- `imas-core/src/domain/snapshot.rs` — 全 DTO の供給源。索引の並び順規約が各フィールドの doc に書かれており、`web_export::emit` はそれを写すだけでよい。
- `imas-core/src/domain/text_search_index.rs` / `imas-text-fold/src/lib.rs` — 検索の畳み込み規則の唯一の実体。
- `imas-core/Cargo.toml` — `[features] web-export` / `[[bin]] required-features` / `imas-text-fold` の path 依存を足す唯一の場所 (rusqlite の target cfg ブロックは不可触)。
- `imas-core/build.sh` — `cargo build --release --target … --lib` 無しで叩いているため、web-export bin を iOS/Android クロスビルドから外すには `required-features` が必須という制約の根拠。
- `imas-core/src/domain/color_engine.rs` — `derive(seed, brand, dark)` と `theme_hex`。Web のテーマ CSS 変数はすべてここから出る。
- `ImasLiveDB/DesignSystem/DesignTokens.swift` — `web/src/styles/tokens.css` に写すニュートラル・スペーシング・角丸・タイポの値の正。
- `web/src/lib/data.ts` — JSON 読み込みの唯一の入口 (`join`/`filter`/`sort` を書かない場所)。
- `web/wrangler.jsonc` / `.github/workflows/web-deploy.yml` — デプロイ設定の正。

## 歌詞・コールガイド (2026-09-06 追記)

「閲覧時に API を呼ばない」の例外は歌詞だけで、**押されたときに 1 曲**、または**検索で「歌詞」を
選んで打ったとき**に限る (どちらも Worker `imas-live-api`。CSP `connect-src` はこの Worker だけ)。
D1 の読み取りは 1 曲 = 数行、検索 1 回 = 数百行 (Paid の枠に対して無視できる)。

- 曲ページ `SongLyrics.astro`: `LyricsBlock.sourceUrl` (Rust) を data 属性で受け、
  「歌詞とコールガイドを読む」で `GET /songs/:id/lyrics`。本文は静的 HTML に無い。
- 検索ページ: `meta.lyricsSearchUrl` (Rust) があるときだけ「名前 / 歌詞」の切替が並ぶ。
  歌詞は `GET /lyrics/search?q=` (未認証可)。返るのは曲 id と一致箇所の窓だけで、曲名は
  楽曲の索引 (`search/songs.json`、`i` = 生 id が鍵と違う行だけ) から引く。
- `/calls/` コールガイドの進捗: Worker の公開エンドポイント `GET /calls/dashboard` を
  `tools/export_calls_dashboard.py` で `db/calls_dashboard.json` に写し、`web-export --calls`
  が焼く (写しが無ければページごと出さない。お題と同じ)。iOS のダッシュボードと同じ 3 区画で、
  編集の言い方 (`emit/calls.rs`) も同じ規則。
  鮮度は `web-deploy.yml` が持つ: 日次ビルド (JST 05:00) の export 直前に写しを取り直す
  (秘密不要の GET 1 回)。取れなければ git 管理の写しのまま焼いて警告する。git 管理分は
  テストとローカルビルドの素材で、`community.sql` と同じくリリース時に手で更新する。
- タグ・お気に入り・お題の集計 (`db/community.sql`) も同じく `web-deploy.yml` の `community` ジョブが
  毎ビルド本番 D1 から取り直す (`tools/export_community_snapshot.py --remote`、environment `cloudflare`)。
  PR と取れなかった日は git 管理分のまま焼いて警告する。git 管理分はリリース時に手で撮る記録。
- 出す/出さないの唯一の判断は `content::LYRICS_ON_WEB`。許諾の掲示 (フッタのマークと番号) と
  文言も Rust (`content.rs`) が持つ。詳細は docs/JASRAC.md §6.5。

## 批判的レビュー 1 巡目の反映 (2026-09-06 追記)

IA / ビジュアル / アクセシビリティ / 文言の 4 観点で 40 件の指摘を受け、データ起因を除いて反映した。
規則として残るもの:

- **文字にアクセント色をそのまま使わない。** `--accent` はブランド色そのもので、ミリオンの黄・
  シャニマスの水色は白地で 1.7:1 しか無い。文字は `--accent-ink` (地に対して AA 4.5 を満たすまで
  寄せた側) を使う。`--chip-text` も同じ保証を通してある (チップの地とヒーローの地の両方に対して)。
  保証は出面だけの都合なので `web_export/theme.rs` で掛け、色の**式**はアプリと共通の
  `color_engine` から動かさない (`ensure_contrast` もエンジンのもの)。数の列 (`.metric`・順位) は
  1 色 (`--ds-ink`): 行ごとに色が変わると赤い「3票」が警告に見える。
- **ライブ一覧の URL は年だけ** (`/events/past/2019/`)。表示ラベル (`2019年`) を URL にしない。
  旧 URL は `web/public/_redirects` で 301。`/events/` は入口 (今後の予定 + 開催済みの最新の年 +
  「すべて見る」) で、`/events/upcoming/` の写しにしない。年の束の下には 1 つ前の年への送り
  (`YearGroup.more`)。日付の無い予定の見出しは「日程未定」(年度不明ではない)。
- **公演に「いた」人 = 登録分 ∪ 歌唱メンバー** (`event_detail_queries::show_presence`)。出演者の登録が
  歌唱メンバーに追い付いていない公演が 189 あり、登録分だけで見ると「全員」が付かず人数も欠ける。
  公演ページ・ライブの数の帯 (`event_stats`)・出席表が全部この 1 つを見る (アプリも同じ数になる)。
- **初披露・何回目**は Snapshot 構築時に 1 パスで決める (`Snapshot.ordinal_by_item`、
  `PerformanceHistoryEntry.ordinal`)。「この DB に載っている範囲で」の意味。時系列の鍵は
  (日付, 公演の並び, 曲順) で、同日の昼夜も正しく数える。語 (「初披露」「N 回目」) も
  `song_detail_queries` が持つ (アプリも同じ語)。
- 披露履歴の行は歌唱メンバー (3 人 + ほか N 人) を持ち、公演ページの**その曲の行** (`#setlist-N`) へ
  飛ぶ。「いつ誰が歌ったか」をセトリを目で探さずに答えられるように。
- ナビは「コールガイド」(「コール」だけではアプリの外で意味が取れない)。上部バーの現在地は
  **ページのパンくずにそのリンクの path が居るか**で決まる (`SiteHeader`)。所属の判断 (公演は
  ライブの下、`/songs/brand/ml/` は楽曲の下) はパンくずを組む Rust の 1 箇所。
- ライブ一覧の年 URL の鍵は `event_grouping::year_key` (日付から)。ラベル (「2019年」) を
  逆解析しない。入口の構造は `EventListPage.{recent_past, recent_past_title, next}` で明示。
- 一覧の説明文は `ListLayout` の `lede` スロット (本文と同じ間隔で離すと 1 行ごとに節に見える)。
- 支援技術: 日付ブロックは `DateBadge.spoken` を読み上げに渡す。歌詞の本文は読み込み後に
  フォーカスを移し `role=status` で告げる。右クリック・selectstart は止めない (読み上げ・辞書を
  殺すだけで、まとめ取りの抑止にならない)。箱の中の行はフォーカスの輪郭を内側に描く。

**データ側の宿題 (Web では直せない)** — 2026-09-06 に `db/master.sql`・CloudKit Production・
D1 (コミュニティ表) のすべてに反映済み (経緯は git 履歴 `2281879` / `659fb41` / `259b9d6`)。
同日に見つかった「私はアイドル♡ / ♥」の二重登録も統合した。
1. SideM 11th STAGE の重複 4 件 → slug 版 (`ev_the_idolmster_sidem_11th_stage_ever_everfter`, DAY1/DAY2)
   だけ残して 3 イベント + 2 公演を master.sql から除去し、CloudKit からも物理削除した。
2. 765AS の全体曲 4 曲 + Thank You! の春香・律子・真美 13 行を `song_artists.role='original'` に。
   裏取り: コロムビア COCX-38070 / COCC-16516 / COCC-16883 / COCX-38437 (歌：765PRO ALLSTARS)、
   ランティス LACM-14080 (765 MILLIONSTARS)。
3. セトリ注記 651 件を素の形に (`（M＠STER VERSION）` → `M@STER VERSION`、空文字 → NULL)。
   アプリは notes をそのまま出すので、データ側で揃えるのが本筋。加えてコアのセトリ取得
   (`event_detail_queries::setlist`) が `domain/setlist_notes.rs` の `display_notes` で同じ畳み込みを
   掛けるので、投稿で再発しても iOS / Android / Web のどれも見た目は割れない。
   反映済みのため当時の投入 JSON はリポジトリに残っていない (反映後は `data/_applied/` へ
   移すか削除する運用。監査したい場合は git 履歴のコミット `2281879` / `659fb41` / `259b9d6` を参照)。
4. 会場欄と配信欄が同文だった 10 公演 (`sh_L0004` 含む) を、配信の実体は配信欄・物理会場は
   都内某所か NULL に分けた。
   **NULL にした列は既定の push (forceUpdate) では CloudKit に伝わらない**ので
   `seed_cloudkit.py --replace` (forceReplace) で送った。

## 2 巡目 (2026-09-06 追記): 楽曲表・語・アプリの部品との形合わせ

- **語**: 曲の「原唱者」は出面の見える文字列から消し、アプリと同じ**「歌唱アイドル」**にした
  (曲ページの帯・一覧の列・絞り込み・meta description)。カバー等で歌った側は「ほかに歌ったアイドル」。
  内部の変数名・コメントの「原唱者 / オリメン」はそのまま (セトリ行の「オリメン 4/5」札も同じ)。
- **楽曲一覧は表ではなく行** (同日夜に差し替え): 7 列の表は `table-layout: fixed` で補助列に
  割合幅を配り、曲名が「余り」を取る形だったので、幅によっては曲名が 1 文字ずつ縦に潰れた。
  ライブ・公演と同じ `.row` (`SongRow`) に積む — [ジャケ] [曲名 + 曲種別の札 / ユニット・歌唱アイドル /
  作曲・収録 (62rem 以上のカードだけ)] [初出 (30rem 以下では落とす) ・ 披露回数 ›]。
  素材は `SongListItem.{song_type_label, composer_credit, cd_credit}` で、「作曲 …」「収録 …」の語は
  Rust (`content::composer_credit` / `cd_credit`)。作詞・編曲は絞り込みの「作家名」で引ける。
  行は `.card > li` なので `content-visibility` も効く (表の行には効かなかった)。
- **コールガイドは位置で示す** (同日夜): 歌詞 1 曲は押されたときに Worker から取り、行内のアンカー
  (Unicode スカラー単位の start/end) と突き合わせて置く。同時 (歌に被せる) は語の**真下**、追っかけは
  語の**後ろ**、行末に足したものは行末。本文は普通に折り返し、コールは本文の流れに影響しない
  重ね書きの層 (絶対配置) に置く。位置は描画後に語の矩形から測る (`SongLyrics.astro` の
  `layoutCalls`): 右端に入らなければ左へ寄せ、行幅より長ければ行頭から折り返し、重なれば右へ
  ずらすか 1 段下げ、折り返した段落の途中の行で次の行に食い込むなら、その深さぶん行送りを広げて
  置き直す (`--band`、1 回で収まる)。読み (矩形) と書き (スタイル) は段落ごとにまとめる。
  幅が変われば `ResizeObserver` で測り直す (幅が同じなら何もしない)。語とコールを 1 塊 (inline-flex) にする組み方は、
  狭い画面でコールの長さぶん語だけが次の行に落ちて読めなくなったので捨てた。コールの字は歌詞より
  一段小さく薄く (主役は歌詞)。アプリの ↳ ①② » の印と「同時」札は位置で表せるので持たない。置き方の説明 (「語の真下 = 同時に叫ぶ」) も出さない — 見れば分かる
  ものに注釈を付けると雑音になる。凡例はその曲で使っている手拍子記号 (★■♠♥) と強調度だけ。
  語彙は Rust (`content::call_guide_vocabulary` → `LyricsBlock.callGuide`)。歌詞本文は静的な出力に
  入らない (固定テストが許可キーを見ている)。
- **タグごとの曲一覧** (同日夜): `/tags/` (曲に付いたタグを曲の多い順) と `/tags/<tagId>/` (そのタグの曲を
  付けた人の多い順、`RankingRow`)。曲ページの「みんなの記録」の札は `TagChipDto.path` を持つものだけ
  押せる (曲のタグ)。アイドル・ユニットのタグは一覧が無いので `path` 無し = 押せない札。入口は
  `/songs/` の「タグから探す」(`SongListPage.tags_link`) と曲ページの札。タグの付いた曲が 1 曲も
  無ければ一覧も入口も出さない (お題と同じ判断、`Ctx::tags_link`)。並びの規則 (曲の多い順 /
  付けた人の多い順) は `domain/song_tag_queries.rs` で、`Ctx::tag_ranking` に 1 回だけ組む。
  どの札が押せるかは `context::TagScope` の 1 箇所。パンくずは [ホーム, 楽曲, タグ, …]
  なので上部バーの現在地は「楽曲」。語 (見出し・説明・「公式」) は `content::TAG_*`。
- **カレンダー** (2026-09-07): `/calendar/` と `/calendar/<YYYY-MM>/`。中身の規則はアプリと同じ
  `domain::calendar_queries` (公演・同日リリースのまとめ・アイドル/スタッフの誕生日・記念日 (N周年)・
  チケットの締切/当落/受付期間)。`emit/calendar.rs` が週 × 7 日の枠 (日曜始まり) に流し込み、枠には
  先頭 3 件と `+N`、下の一覧に全部を出す。受付期間は日を跨ぐ帯。ナビは「ライブ」の隣、ライブ一覧の
  切替 (今後 / 開催済み / カレンダー) からも入れる。語は `content::CALENDAR_*`。
- **合同曲は参加ブランド全部の一覧に出す** (2026-09-07): VOY@GER・なんどでも笑おう・POPLINKS TUNE!!!!!
  のようなシリーズ横断の曲は `songs.joint_brand_ids` (カンマ区切り、events と同じ形) と
  `songs.is_collab` を持ち、`Song::belongs_to_brand` が `brand_id` と合わせて見る。
  シリーズ全体の合同曲は主ブランドを持たない (`brand_id = 'joint'`、`snapshot::JOINT_BRAND_ID`)。色はニュートラルで、参加ブランドは 765AS も含めて `joint_brand_ids` に書く。
  行と曲ページには「合同曲」の札 (`content::SONG_COLLAB_LABEL`)、曲ページには参加ブランドの札。
  **原唱者のブランドが割れていても合同とは限らない** — ML の曲に 765AS の面々が居るのも、
  876 の曲に秋月涼が居るのも在籍の重なりで、合同ではない (機械的に導くと取り違える)。
- **アイドル一覧は表** (2026-09-07): 属性を見比べるのが目的の一覧なので、行に積まず表で出す
  (曲一覧とは逆の判断。曲は名前が主で属性が従)。**列と値は Rust が 1 箇所で決める**:
  `IdolListPage.columns` (`IdolColumn { label, numeric }`) と `IdolListItem.cells` が同じ並びで、
  `emit::lists::drop_empty_columns` が**その一覧で値が 1 種類しかない列を落とす** (誰も値を持たない列も、
  全行同じ値の列も、そこでは見分けに使えない)。Astro は見出しと値を順に置くだけ。
  絞り込みの島は `tbody[data-idol-table]` の中の `tr` を入れ替える。狭い幅では枠 (`.table-wrap`) の
  中だけ横に流し、名前の列は左に貼り付ける (ページごと横スクロールさせない)。見出しは縦に貼り付けない
  (枠が自前のスクロール面なので sticky の基準がページにならず、行に重なる)。
- **アイドルに顔の丸は置かない** (2026-09-07): 顔写真は版権物で持てない。無地の丸も、名前を入れた丸も
  置かず、色はタイル (ブランド・ユニットのメンバー) の上辺の線と、表の名前列の縦線で示す
  (アプリの `ImasLeadBar` と同じ役割)。
- **一覧の頭に札を並べない** (2026-09-07): 切替の軸は Rust が `FilterAxis { label, links }` で出す
  (`*ListPage.filters` / `CalendarPage.filters`、軸名は `content::FILTER_AXIS_*`、ライブ一覧の帯は
  `scope`)。どの軸をどの順で出すか (年の軸は開催済みの側だけ) も Rust。Astro は `FilterMenu`
  (= `details` の畳んだメニュー、`.fmenu`) を軸の数だけ置くだけで、閉じた札に「軸 いまの値」だけを
  出し、開くと件数つきの一覧。2〜3 択の切替 (今後 / 開催済み) だけ帯 (`SegmentedLinks`、`.segmented`)。
  よみの目次と検索の逃げ道は文字だけの列 (`.link-row`)。チップ列 (`.link-chips`) と `KanaSection.count`
  (読み手が無くなった) は撤去。カレンダーの頭も題 + 件数の 1 行 (`summary`、`content::calendar_summary`、
  数え方は `emit::calendar::month_counts`) + 前後ページャ + 年/月のメニューだけにして、説明文と件数の帯は
  出さない。
- **並べ替えは絞り込みバーの札**: 列見出しが無くなったので、島 (`listfilter/island.ts`) が Rust の
  `sorts` から札 (`button.song-filter__sort`) を描く。押すと「その並びに → もう一度押すと向きを反転」
  (表の見出しと同じ一押し)。状態は向きボタンと同じ 1 つで、URL (`?sort=&dir=`) にも同じく写る。
  `aria-pressed` と `data-dir` (矢印) を札に立てる。select は撤去 (仕組みを 2 つ置かない)。
- **アプリの部品との形合わせ** (`ImasComponents.swift`): セグメント (角丸 10 / 内側 8 / 余白 2 / 影なし)、
  数 (`ImasMetricBadge`) と上位 3 位の順位はエンティティ色。ただし文字は `--accent-ink`
  (アプリは生の accent。白地で 1.7:1 の色があるので出面では読める側に寄せる)。`--ds-ink2` の
  ライトの透過率もアプリ (0.62) より濃い (0.78) のは同じ理由。

### 外部データ源の候補: ふじわらはじめ API (v4)

https://api.fujiwarahaji.me/doc/v4 。**CC BY-NC 4.0** (表示・非営利。API ページ記載)。楽曲ごとに
作詞/作曲/編曲 (作家の分類 id つき)・歌唱メンバー (所属と CV)・収録 CD の一覧・歌詞サイトの URL・
配信有無・ライブ出演 (日付と会場)・リミックス関係を返す。手元の master と突き合わせた欠け
(2026-09-06、`other` 以外 2,884 曲): 作曲/作詞/編曲が無い曲 517 (うちミリオン 484)、収録 CD が無い曲 2,507、
歌詞 URL が無い曲 804、配信 id が無い曲 470。取り込むなら: (1) 表示に「データ: ふじわらはじめ」の
クレジット (About とフッタ)、(2) 独自 UA + 早朝帯 (3〜6 時 JST) の日次バッチ、(3) 経路は
CloudKit 正 → `db/master.sql` の既存パイプライン (`tools/apply_data.py` の補完ジョブ) で、出面は
焼き込みのまま (閲覧時に外部 API を叩かない)。実施はユーザー判断。

## 回収率と未回収の一覧 (`/collection/`、2026-12-30)

- `/collection/` は自分の回収率 (静的ページ + 島 `src/lib/collection/island.ts`)。ログインの目印があるときだけ、
  アカウントの記録の写し (`lib/marks/store.ts`) と生テーブル (`/snapshot/`) からコアの wasm が数える。
- `/collection/<id>/` はシェアされた一覧。Worker (`worker/collection.ts`) が API の `GET /collection-shares/<id>` から描き、
  エッジに 60 秒置く (本人が消したら最長 1 分で見られなくなる)。どちらも noindex。
- 置くのは作った時の未回収の曲・披露回数・数だけ。参加した公演と担当のアイドルは送らない。名前は本人が選んだときだけ出す。
- 画像はブラウザの canvas で描く。割り付けはアプリと同じコアの `collection_share_layout`。見本は canvas をそのまま置く
  (`blob:` の画像は CSP の img-src で止まる)。
- 「配信参加も回収に含める」は `user_marks` の 1 行 (`setting` / `collection` / `includeStream`) に写してアカウントで同期する。
- 本番に出す順: D1 の `0074_collection_shares.sql` → API → Web (develop への push で自動公開) → アプリ。
