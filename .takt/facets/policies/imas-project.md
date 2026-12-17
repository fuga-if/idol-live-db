# ImasLiveDB プロジェクト規約

このリポジトリで作業するときに必ず守る規約。正本は `CONTRIBUTING.md`。食い違ったら `CONTRIBUTING.md` を優先する。

## 版権 (絶対)

- キャラクター画像・歌詞・公式ロゴを、コード・リソース・テストデータのどこにも入れない。
- ジャケット画像は MusicKit API 経由でだけ表示する。画像ファイルを同梱しない。
- アプリ名や表示文字列に「アイマス」「アイドルマスター」などの固有名称を入れない。

## スキーマは足すだけ

- CloudKit (`tools/cloudkit_schema.ckdb`) の列・型を削除・改名しない。型を変えたいときは別名の列を足す。
- 新しい record type には `modifiedAt TIMESTAMP QUERYABLE SORTABLE` と `deletedAt TIMESTAMP QUERYABLE SORTABLE` を持たせる。
- 端末の SQLite (iOS `DatabaseMigrations` / Android Room `Migration`) も追加だけにする。`user_marks` (担当・お気に入り) は端末にしか無いので、破壊的な移行を書かない。
- Worker (D1) の変更は `imas-live-api/migrations/00xx_*.sql` を新しく足す。既存の migration を書き換えない。

## 変更の範囲

- タスクに関係しない整形・改名・リファクタリングをしない。
- 新しい依存を足さない。足す必要があるときは、理由を書いて止まる。
- シークレット (`.dev.vars` / `.env` / `local.properties` / `*.p12` / 鍵) を読み書きしない。値をコードやレポートに書かない。

## 検証できなかったことの扱い

- ローカルで実行できなかった検査 (Linux での iOS ビルドなど) は、通ったことにしない。「未検証・PR の CI で確認」とレポートに書く。
