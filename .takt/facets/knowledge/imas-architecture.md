# ImasLiveDB の構成

## ディレクトリと正本

| 層 | 場所 | 設計の正本 |
|----|------|-----------|
| iOS アプリ・ウィジェット (SwiftUI, GRDB, CloudKit) | `ImasLiveDB/`, `ImasLiveDBWidget/`, `project.yml` (XcodeGen) | `docs/ARCHITECTURE.md` |
| Android アプリ (Compose, Room, CloudKit Web Services) | `ImasLiveDB-Android/` | `docs/ARCHITECTURE-android.md` |
| 共有コア (Rust, UniFFI で両 OS から呼ぶ) | `imas-core/` | `docs/SHARED_CORE_STUDY.md` |
| Worker API (Cloudflare Workers + D1, 集計系コミュニティ) | `imas-live-api/` | `docs/ARCHITECTURE-worker.md` |
| データ API | `imas-data-api/` | `docs/ARCHITECTURE-data-api.md` |
| Web | `web/` | `docs/ARCHITECTURE-web.md` |
| デザインシステム | iOS `ImasLiveDB/DesignSystem/`, Android `ui/theme/`・`ui/components/` | `docs/DESIGN_SYSTEM.md` |
| マスタデータとスキーマ | `data/`, `db/master.sql`, `tools/cloudkit_schema.ckdb` | `docs/DATA_PIPELINE.md` |

触る層の設計の正本を、計画と実装の前に読む。

## iOS → Android の対応

ファイル対応表と SwiftUI → Compose の変換規則は `.claude/skills/sync-ios-to-android/SKILL.md` にある。Android に移すときはこれを読む。

## データの流れ

- マスタ (アイドル・楽曲・ライブなど): CloudKit が正本。iOS はネイティブ API、Android は REST + public API token で読み、端末の SQLite に差分同期する。
- 集計系コミュニティ (タグ・投票・ポール): Worker (D1) の REST。
- 個人マーク (担当・お気に入り): 端末ローカルのみ。同期しない。

## 開発環境 (nix devShell)

devShell はディレクトリごとに分かれている。`.envrc` もディレクトリごとにあるので、ルートで direnv が効いていても Android の道具 (JDK・Android SDK・Kotlin) は PATH に入らない。

| devShell | 入っているもの | コマンドの実行方法 |
|----------|---------------|-------------------|
| ルート `flake.nix` | node / bun / python3 / uv / sqlite / swift / swiftlint (macOS では xcodegen も) | `nix develop . --command <cmd>` |
| `ImasLiveDB-Android/flake.nix` | JDK 17 / Android SDK 35 / kotlin-language-server / sqlite | `cd ImasLiveDB-Android && nix develop . --command ./gradlew <task>` |

- Android のビルド・テストを手で回すときは、必ず `ImasLiveDB-Android/` に移ってから、その devShell の中で実行する。shellHook が `$(pwd)/.gradle` を `GRADLE_USER_HOME` にするので、ルートから入ると `.gradle` がルートにできる。
- `java` / `./gradlew` が見つからないのは devShell に入っていないだけ。Android の検証を諦める理由にしない。
- Android の devShell には NDK と cargo-ndk が無い。共有コアの Android 向け成果物 (`app/src/main/jniLibs/`・`app/src/main/kotlin/uniffi/`、git 管理外) が無い clone では gradle のビルドが通らない。この場合は「未検証・PR の android-guard で確認」とレポートに書く。
- cargo (共有コア) は devShell ではなく各自の rustup のものを使う。

## このマシンで検証できる範囲

takt の machine check (`.takt/checks/project/`) が、変更したファイルに応じて次を実行する。

| 検査 | 実行する環境 | 実行できないとき |
|------|-------------|-----------------|
| iOS ビルド (`project/ios-build`) | macOS (Xcode) | SKIP。PR の `ios-guard` で確認 |
| Android ビルド・テスト (`project/android-build`) | `ImasLiveDB-Android/flake.nix` の devShell (自動で入る)。共有コアの成果物が無ければ NDK と cargo-ndk も要る | SKIP。PR の `android-guard` で確認 |
| Compose の静的検査・DS 使用・Domain 純粋性 | どこでも | - |
| 共有コア・Worker のテスト | どこでも (cargo / npm) | - |
| `data/` の検証・CloudKit スキーマの検査 | どこでも (uv) | - |
