# ImasLiveDB

アイドルライブのセットリストを記録・検索する非公式ファンメイドのデータベースアプリ。
iOS / Android ネイティブアプリと、それを支える Cloudflare Worker バックエンドで構成される。

> **非公式・ファンメイド** — 本プロジェクトはいかなる公式運営とも関係がありません。
> キャラクター画像・歌詞・公式ロゴは一切収録せず、ジャケット画像は Apple MusicKit API 経由でのみ表示します。

---

## ライセンス / 利用条件

- **コードは [MIT](LICENSE)、データは [CC BY 4.0](LICENSE-DATA.md)**。利用・改変・再配布は、商用も含めて自由です。データを使うときは出典を書いてください。
- JASRAC・NexTone の許諾マーク、アプリのアイコン・ロゴ、利用者の投稿はライセンスの対象外です。内訳は [NOTICE.md](NOTICE.md) にまとめています。
- コントリビューション方法は [CONTRIBUTING.md](CONTRIBUTING.md) を参照してください。

---

## 構成

| コンポーネント | ディレクトリ | スタック |
|---|---|---|
| iOS アプリ | `ImasLiveDB/` | SwiftUI (iOS 17+), GRDB, Nuke, MusicKit, xcodegen |
| Android アプリ | `ImasLiveDB-Android/` | Jetpack Compose, Room, Coil (Retrofit・Firebase は未使用。HTTP は素の `HttpURLConnection`) |
| バックエンド API | `imas-live-api/` | Cloudflare Workers, D1 (SQLite), CloudKit S2S |
| Web 出面 | `web/` | Astro (静的サイト), Cloudflare Workers Static Assets |
| データ整備ツール | `tools/` | Python (CloudKit seed・Apple Music 補完・整合性チェック) |
| LLM から引く口 | `imas-core/src/agent/` | Rust (MCP サーバ / CLI・`imas-mcp`) |
| 公開データ API (マスタ読み取り) | `imas-data-api/` | Cloudflare Workers, D1 (マスタの写し), Cache API |

iOS と Android はファイル/コンポーネント構成を意図的に揃えており、片方の変更はもう片方に 1:1 で横展開する運用です。

各コンポーネントの設計方針: [iOS](docs/ARCHITECTURE.md) / [Android](docs/ARCHITECTURE-android.md) / [Worker](docs/ARCHITECTURE-worker.md) / [Web](docs/ARCHITECTURE-web.md) / [MCP](docs/ARCHITECTURE-mcp.md) / [公開データ API](docs/ARCHITECTURE-data-api.md)。データ所在・同期・マイグレーションの共通思想は [iOS 文書のデータ節](docs/ARCHITECTURE.md) と [DATA_PIPELINE.md](docs/DATA_PIPELINE.md)。
誰の何のためのアプリかは [PRODUCT.md](docs/PRODUCT.md)、守るものと守り方は [SECURITY.md](docs/SECURITY.md)、変えたあとの確かめ方は [verify](.claude/skills/verify/SKILL.md)。

## LLM から引く (MCP サーバ / CLI)

`imas-mcp` は、このデータベースを LLM が自然言語で引けるようにする口です。同じバイナリが
MCP サーバ (stdio) としても CLI としても動きます。判断 (どの語が当たるか・何を返すか・
何件で切るか) はすべて `imas-core` の `domain` にあり、アプリ・Web と同じ規則を通ります。

```bash
cd imas-core && cargo build --release --features agent --bin imas-mcp
./target/release/imas-mcp tools                    # ツール一覧
./target/release/imas-mcp get_idol --name 春日未来   # 人の手から
```

リポジトリ直下の [`.mcp.json`](.mcp.json) があるので、上のビルドを 1 度通せば
MCP クライアント (Claude Code 等) からそのまま使えます。歌詞は扱いません
(JASRAC の許諾はアプリのストリーム配信に対するもの)。新規データの登録は `data/` への
**提案ドラフトを作るところまで**で、反映はオーナーの操作が要ります。

## 公開データ API (マスタの読み取り)

アイドル・曲・ユニットを読む公開の HTTP API (`GET /v1/idols/:id`、`/v1/songs?q=` など)。専用の
Worker + D1 で、判断は `imas-core` の `agent::tools` と同じ。エンドポイント・JSON の形・費用の守り・
同期とデプロイの手順は [docs/ARCHITECTURE-data-api.md](docs/ARCHITECTURE-data-api.md)。歌詞本文などは返さない。

---

## データソースは「2系統」(重要)

データは性質ごとに保存先を分けています。混同するとデータフローを誤解します。

| データ種別 | 唯一の正 (source of truth) |
|---|---|
| **マスタ** (Brand / Idol / Event / Show / Song / Setlist / Unit) | **CloudKit Public DB** → 差分 sync でローカル GRDB へ |
| **構造化コミュニティ** (参考動画) | **CloudKit Public DB** |
| **集計系コミュニティ** (タグ / お気に入り / 投票 / ポール / 予想 / いいね / ランキング) | **Worker の D1 (SQLite)** |

- マスタを CloudKit に置くのは、アプリ更新なしで新規ライブを即時配信でき、無料枠がユーザー数連動で増えるため (ランニングコスト 0)。
- D1 は Cloudflare の **Workers Paid (月 $5、有料プラン)** の枠で動いている。込み分と従量は `imas-live-api/README.md` の「料金プラン」。$5 を超える請求は出さない。
- 集計系だけ D1 なのは、原子的カウンタ・サーバ集計・レート制限・device 重複排除が CloudKit では苦手なため。**CloudKit に寄せ直さないこと。**

---

## セットアップ

### iOS (`ImasLiveDB/`)

```bash
bash imas-core/build.sh --ios-only   # imas-core (Rust) の Swift バインディングを先に生成する。
                                      # これを飛ばすと xcodegen が失敗する
xcodegen generate                    # project.yml → .xcodeproj 生成
xcodebuild build -scheme ImasLiveDB \
  -destination "platform=iOS Simulator,name=$(python3 tools/pick_simulator.py)"
```

- iOS 17.0+ / Swift 6 Concurrency 前提。
- CloudKit コンテナ `iCloud.com.fugaif.ImasLiveDB` への参加権限が必要 (オーナーから iCloud で招待)。
- バックエンド URL・コンテナ名は `ImasLiveDB/Services/APIEndpoints.swift` に定義。
- シミュレータ名は実機構成で変わる (CI と手元でも違う) ため固定名で叩かず `tools/pick_simulator.py` で選ぶ。固定すると存在しない機種名で落ちることがある。

> **Android は iOS のコア機能サブセット (部分移植)** です。ライブ/楽曲/アイドル/セトリ閲覧・
> CloudKit 同期・編集・通知・共有・ゲームは動きます。未移植なのは予想・モデレーション・
> App Attest (Play Integrity)・歌詞・コールガイドです。

1. CloudKit 集計 API トークンを `local.properties` か環境変数で渡す:

   ```properties
   # local.properties
   cloudkit.api.token=<オーナーから受け取ったトークン>
   ```

   (`app/build.gradle.kts` がこのキーを読んで `BuildConfig.CLOUDKIT_API_TOKEN` に注入する。環境変数なら `CLOUDKIT_API_TOKEN`)
2. Android Studio でビルド、または `./gradlew assembleDebug`。

> Firebase は現状未配線です (`google-services.json` は同梱しません)。導入する場合は正しい
> `applicationId` で生成し、Google Cloud で API キー制限をかけてください。

### バックエンド (`imas-live-api/`)

```bash
cd imas-live-api
npm install
cp .dev.vars.example .dev.vars   # シークレットを記入 (コミット厳禁)
npm run dev                      # wrangler dev でローカル起動
npm run deploy                   # 本番デプロイ (オーナーのみ)
```

- 非秘密の設定は `wrangler.jsonc` の `vars` (APPLE_BUNDLE_ID / ALLOWED_ORIGINS) と D1 binding に定義。
- 本番シークレット (`CLOUDKIT_KEY_ID` / `CLOUDKIT_PRIVATE_KEY` / `SESSION_JWT_SECRET` / `ADMIN_USER_IDS`) は `wrangler secret put` で登録する。

### Web (`web/`)

```bash
cd web
npm ci
npm run build:all   # db/master.sql → JSON 生成 (cargo) → 検索 wasm ビルド → astro build
npm run preview     # wrangler dev (Cloudflare Workers Static Assets と同じ配信)
```

- マスタ DB (ライブ/公演/セトリ/楽曲/アイドル/ユニット/会場/ブランド) を閲覧・検索・共有できる静的サイト。**閲覧専用**で、担当/投票/歌詞/コール等の状態を持つ機能は持たない (すべてアプリへ誘導)。
- 表示ルールの正は `imas-core` (Rust)。`web/src` には業務ルールを書かない。詳細は [docs/ARCHITECTURE-web.md](docs/ARCHITECTURE-web.md)。
- 公開 URL: https://idollivedb.fugaapp.site/ (独自ドメイン。`wrangler.jsonc` は `workers_dev: false` のため `*.workers.dev` では到達できない。Cloudflare secret 未登録時は CI がビルド検証のみ行い、デプロイはスキップされる)。

---

## 開発上の注意 (ハマりどころ)

- **`modifiedAt` の bump 忘れ**: iOS の差分同期は CloudKit のカスタム `modifiedAt` フィールド (システムの `___modTime` ではない) を見る。CloudKit に書く全パスで `modifiedAt = now` を必ず一緒に入れる。忘れると更新が永遠に取りこぼされる。
- **CloudKit スキーマ変更**: 新フィールドは Dashboard で Indexable 設定 → Dev→Production を Deploy しないと反映されない。スキーマは `tools/cloudkit_schema.ckdb` を正として `cktool` 経由で管理。
- **集計系 D1 はホットパス**: 集計系コミュニティ読みは D1 の固定無料枠 (ユーザー数で増えない) に乗る唯一のホットパス。コスト/性能のボトルネックになりうる (TTL キャッシュで緩和済み)。
- **master データの所在**: CloudKit が source of truth。git には `db/master.sql` (テキスト dump) が日次自動更新で載る。binary `master.sqlite` は gitignore で各自 `tools/build_db.sh` 生成 (apply ツールは自動生成)。詳細は [`docs/DATA_PIPELINE.md`](docs/DATA_PIPELINE.md)。
- **Web は表示専用**: インタラクティブ要素は全部アプリに寄せる。表示ルールの正は `imas-core` であり、`web/src` に SQL や業務ルール (何を出す/隠す・並び・色導出・検索の畳み込み等) を書かない。詳細は [`docs/ARCHITECTURE-web.md`](docs/ARCHITECTURE-web.md)。

## データに協力する

- 新規データ追加 → [`data/<種類>/`](data/README.md)、既存レコード修正 → [`data/fixes/`](data/README.md)。出典付き JSON を PR。
- 検証・反映ツールは [`tools/apply_data.py`](tools/apply_data.py) 一本 (`--check` / `--apply` / `--push`)。
- パイプライン全体・鮮度の仕組みは [`docs/DATA_PIPELINE.md`](docs/DATA_PIPELINE.md)。

詳細な設計規約は各プラットフォームの `docs/ARCHITECTURE*.md` を参照 (`CLAUDE.md` はオーナー/メンテナ向けの内部メモで `.gitignore` により追跡外。コントリビューターには配布されない)。

## 開発フロー / ブランチ戦略

| ブランチ | 役割 | 保護 |
|---|---|---|
| **`main`** | 公開・安定版（リリース基準）。アプリのリリースはこの状態から | 保護: PR + オーナー承認必須 |
| **`develop`** | 統合ブランチ。日常の開発はここに入れる | 保護: PR + オーナー承認必須（オーナー/メンテナは直接マージ可） |
| **`bot/data-refresh`** | 日次データ更新 bot 専用。CloudKit から最新の `db/master.sql` が自動 push される | 保護なし（bot 用） |

フロー:
- **作業ブランチは `feature/<topic>` で切る**（`develop` 起点）。修正・雑務は `fix/<topic>` / `chore/<topic>` でも可。`main`/`develop` で直接作業しない。
- **メンテナ/オーナー**: `feature/...` → `develop` にマージしながら開発 → **リリース時に `develop` → `main`** をマージ。
- **外部コントリビューター**: fork → `feature/...` → `develop` への PR（オーナー承認でマージ）。
- **データ更新 bot**: `bot/data-refresh` に毎日 `db/master.sql` を出力 → オーナーが `bot/data-refresh` → `develop` の PR でレビュー&マージ。
- 公開リポなので main/develop は保護。詳細は [`docs/DATA_PIPELINE.md`](docs/DATA_PIPELINE.md)。

## ライセンス / 権利

コードは [MIT](LICENSE)、データ (`db/master.sql`・`data/` など) は [CC BY 4.0](LICENSE-DATA.md)。フォントなど別のライセンスのものと、対象外のもの (許諾マーク・アイコン・ロゴ・利用者の投稿) は [NOTICE.md](NOTICE.md) に書いています。版権物 (キャラ画像・歌詞・公式ロゴ) は含みません。
