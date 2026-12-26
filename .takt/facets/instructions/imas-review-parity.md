今回の変更で、iOS と Android の振る舞いが揃っているかをレビューしてください。

1. 変更ファイル一覧 ({review_scope}) を iOS / Android / 共有部分に分ける。
2. 変更された iOS ファイルごとに、対応する Android ファイルを `.claude/skills/sync-ios-to-android/SKILL.md` の対応表で特定し、同じ意味の変更が入っているか確かめる。Android 側から iOS 側への逆向きも確かめる。
3. 表示文言・分岐条件・エラー処理・空状態・並び順・データの取り出し方 (CloudKit の camelCase / D1 の snake_case) を比べる。
4. 片方だけの変更は、規約 (imas-parity) で認めた理由に当たるか判定する。
5. 共有コアに置くべき規則が Swift と Kotlin に二重に書かれていないか確かめる。

食い違いがあれば、両 OS の `file:line`、利用者から見える違い、直し方を書いてください。
