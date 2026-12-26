# iOS / Android の 1:1 対応

iOS (`ImasLiveDB/`, `ImasLiveDBWidget/`) と Android (`ImasLiveDB-Android/`) は、ファイル・コンポーネントの構成とデザインシステムを 1:1 で揃えてある。片方だけを変えると、同じ機能が OS ごとに違う振る舞いになる。

## 原則

- 振る舞いを変える変更は、両 OS の対応する場所に同じ意味の変更を入れる。
- 対応先は `.claude/skills/sync-ios-to-android/SKILL.md` の「ファイル対応表」で決める。表に無いときは、同じ名前・同じ責務のファイルを探し、見つけた対応をレポートに書く。
- 両 OS に共通の規則 (CloudKit レコード ↔ 行の変換など) は共有コア `imas-core/` に置き、各 OS から呼ぶ。同じ規則を Swift と Kotlin に二重に書かない。
- 片方の OS にだけ入れてよいのは、次のどれかに当たる場合だけ。理由をレポートに書く。
  - OS の機能に依存する (例: iOS の CloudKit ネイティブ API、Android の Web Services 経由の読み取り)
  - もう片方に土台が無い (iOS にあって Android に無い画面など)。この場合は土台を勝手に作らず、未対応として報告する
  - タスクが片方の OS だけを明示している

## 書き換えの規則 (SwiftUI → Compose)

- 色は `ImasTheme.derive(seed=アイドル色, brand=ブランド色)` と `DS.*` から取る。素の `Color` や `MaterialTheme.colorScheme.primary` を使わない。
- フォントサイズは `DesignTokens.swift` の値に合わせる (title2=22, headline=17, body=17, subhead=15, footnote=13, caption=12)。
- SF Symbol は近い Material `ImageVector` に置き換える。
- CloudKit のフィールドは camelCase、Worker D1 の JSON は snake_case。マッパーで取り違えない。
- Compose から `_uiState.value` を直接読む関数を呼ばない。収集した `state` から計算する。
- Room の `@Entity` / `@Database` を変えたら `version` を上げて `Migration` を書く (iOS の `DatabaseMigrations` と対にする)。
