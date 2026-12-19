# マスタデータの置き場所と検証

- 置き場所・キーの一覧・修正できるテーブルは `data/README.md` に書いてある。作業の前に読む。
- 既存レコードの id と値は `db/master.sql` で引く (`grep -n "'<id>'" db/master.sql`)。
- 自己検証は `uv run --frozen python tools/apply_data.py --check --only <ファイル名>`。リポジトリ全体の `--check` は、保留中の他の投稿の不備でも落ちるので、自分のファイルに絞る。
- 曲の日付は 3 種類ある。`release_date` は初出 (ゲーム実装・MV 公開・アニメ放送を含めて最初に世に出た日)、`cd_release_date` は最初に収録された CD の発売日、`streaming_date` は配信開始日。ライブでの初披露はセトリから出すので書かない。
