---
name: verify
description: アイドルライブDB の変更が正しいかを確かめる。コード・データ・ワークフローを変えたあと、commit・push・PR の前、「確認して」「テストして」と言われたときに使う。変えた場所から、回すコマンドと同じことをする CI を選ぶ。
---

# 確かめ方

`CLAUDE.md` は clone に入らない。はじめてなら先に `docs/PRODUCT.md` の「作業を始める前に」を読む
(文書の順、枝の決まり、`develop` への push が Web を自動で公開すること、API のデプロイ)。

## 変えた場所 → コマンド → CI

コマンドはリポジトリの直下から。ワークフローは `.github/workflows/`。

| 変えた場所 | 手元 | CI |
|---|---|---|
| `imas-core/` `imas-text-fold/` `db/master.sql` | `bash tools/build_db.sh` → `cd imas-core && cargo check --locked --all-targets`、`cargo test --locked --features agent` (既定のテストを全部含む)、`cargo test --locked --manifest-path ../imas-text-fold/Cargo.toml` | `core-guard`。iOS・Android・Web の CI も動く |
| `imas-core/src/web_export/` | 上に加えて `cargo test --locked --features web-export`。`web/src/lib/schema/` と `web/wasm/imas-sync-wasm/types/` に差分が出たら一緒に commit | `web-deploy` の build |
| `web/wasm/imas-query-wasm` `imas-sync-wasm` | `cargo test --locked --manifest-path web/wasm/<名前>/Cargo.toml` | `core-guard` |
| `imas-live-api/` `imas-article/` | `cd imas-live-api && npm ci && npm run typecheck && npm test` (`npm run test:quick` はカバレッジなし) → `npx wrangler deploy --dry-run` | `worker-guard` |
| `imas-data-api/` `imas-core/src/agent/` | `cd imas-core && cargo test --locked --lib --features web-export data_api && cargo test --locked --lib publish` → `cd ../imas-data-api && npm ci && npm run wasm && npm run check && npm test` | `data-api-guard` |
| `web/` | `cd web && npm ci && npm run export && npm run wasm && npm run check && npm run build && npm test` (`npm test` は build のあと。前だと `dist` を読むテストが飛ばされる) | `web-deploy` の build |
| `web/` の画面・操作 | 上に加えて `npm run e2e:ledger`、`npm run e2e:changed` (初回は `npm run e2e:install`) | なし。手元だけ (`web/e2e/README.md`) |
| `ImasLiveDB/` `ImasLiveDBWidget/` `project.yml` とテスト | Mac でだけビルドできる (README「セットアップ」) | `ios-guard` |
| iOS・Android の画面 | `bash tools/check_ds_usage.sh` | `ds-guard` |
| `ImasLiveDB/Domain/` | `bash tools/check_domain_purity.sh` | `architecture-guard` |
| `ImasLiveDB-Android/` | `bash tools/check_compose_local_fn_refs.sh` → `bash imas-core/build.sh --android-only` → `cd ImasLiveDB-Android && ./gradlew --no-daemon assembleDebug assembleRelease test` | `android-guard` |
| `tools/` | `uv sync --frozen` → `uv run --frozen python tools/check_python_syntax.py` → `uv run --frozen python -m unittest discover -s <test_*.py のある場所> -p 'test_*.py'` | `tools-guard` |
| `tools/cloudkit_schema.ckdb` | `python3 tools/check_ckdb_schema.py --base origin/develop` | `schema-guard` |
| `data/` | `python3 tools/apply_data.py --check --only <ファイル名>.json` | なし。必ず手元で回す |
| `infra/` | `cd infra && terraform fmt -check -recursive && terraform init -backend=false && terraform validate` → `tflint --init && tflint` | `terraform` の check |

変えたファイルから検査を選ぶ短いスクリプトが `.takt/scripts/` にある (`core-test.sh`・`worker-test.sh`・`data-check.sh`・`ui-static.sh`)。
道具が足りないと `SKIP` を出して成功で終わるものがあるので、出力を読む。

## クラウドで確かめられる範囲

- Rust・Worker・Web・`tools/`・静的な検査。`build_db.sh` には `sqlite3`、wasm には `wasm-pack` が要る。
- Android は SDK・NDK・`cargo-ndk` があるときだけ。無ければ `android-guard` に任せる。
- クラウドの作業場から npm や crates.io につながらないことがある (2026-12-24 に npm で 403)。
  そのときと、iOS・Android を変えたときは、枝の名前を `ci/` で始めて push する。develop に入れる前に、変えた場所の CI が同じ条件で動く (`web-deploy` と `schema-guard` は除く)。
  結果は `gh api 'repos/fuga-if/idol-live-db/actions/runs?branch=ci/<名前>'` で読む。手動起動 (`workflow_dispatch`) はクラウドから呼べない (403)。
- iOS のコンパイルはクラウドの Linux ではできない。
- Mac なら `gh workflow run ios-guard.yml --ref <枝>` → `gh run watch <id>` でも動く。Android は `android-guard.yml`。
- Swift を読んで「通るはず」と言わない。iOS Guard が緑になるまで「iOS は未確認」と書く。

## Mac が要る範囲

- iOS のビルドとテスト。最初に `bash imas-core/build.sh --ios-only`、次に `bash tools/build_db.sh` と `xcodegen generate`。
- 画面の崩れの検査: `xcodebuild test … -only-testing:ImasLiveDBUITests`。`LAYOUT_AUDIT=1` でアプリを起動して画面を巡回し、面のくっつき・重なり・はみ出しが 1 件でもあれば落ちる。iOS Guard の「Layout audit」と同じ。
- この検査は `ImasPage` で組んだ画面だけを見る。OS の `List` の画面は目で見る (`docs/DESIGN_SYSTEM.md` §15「崩れの検知」)。

## 実機が要る範囲

- App Attest、MusicKit の再生、共有・カメラ、CloudKit の本番との同期、触った感じ。
- 確かめていない項目は「未確認」として報告に並べる。

## 通ったと言ってよい条件

- 表の行がすべて通った。または、同じコミットで対応する CI が緑になった。
- iOS か Android の片方だけを変えたなら、もう片方をどうするかを書いた (`CONTRIBUTING.md` §3)。
- 飛ばした検査 (`SKIP`・CI の path フィルタで動かなかったもの) を報告に書いた。
- アプリやサーバーの動きが変わるコミットなら、入れる前に `takt -w imas-review` か `/code-review medium` を 1 回かけ、指摘を直すか、直さない理由を報告に書いた。

## 消す・速くする・安くする変更をするとき

1. 先に今の数字を測る (時間、読む行数、落ちた回数、件数)。測れないものは直さない。
2. 直す前に、別のエージェントに「その案は誤り」「そのコードは要る」と示させる。呼び出し元だけでなく、設定・ビルドの手順・CI・公開済みのアプリも見させる。示せなかったものだけを直す。
3. コミットの文に、前と後の数字と測り方を書く。

## やってはいけないこと

- `npm run deploy`・`--dry-run` の無い `wrangler deploy`・`--remote` の付いた D1 の操作・`apply_data.py --push`・`sync_master_d1.py --yes`
- `terraform apply`、ストアへの提出 (`tools/play_release.py` の upload・promote)
- 落ちた検査を通すために、`tools/ds_usage_baseline.tsv` や e2e の `pending-baseline.json` を増やすこと
- 手元の道具が無いことを理由に、検査を飛ばして「確認済み」と書くこと
