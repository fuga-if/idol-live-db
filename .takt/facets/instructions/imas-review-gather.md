## このリポジトリでの補足

- ベースブランチは `develop` です (`main` ではありません)。ブランチモードと現在の差分モードでは `develop` と比べてください。
- 機械検査は、いまチェックアウトしている作業ツリーに対して走ります。PR モードで対象の PR の head と現在の `HEAD` が違う場合は、レポートの概要に「機械検査は PR の head ではなく現在の作業ツリーで回る」と書いてください。
- 変更ファイルを、iOS (`ImasLiveDB/`, `ImasLiveDBWidget/`)・Android (`ImasLiveDB-Android/`)・共有コア (`imas-core/`)・Worker (`imas-live-api/`)・Web (`web/`)・データ (`data/`)・スキーマ (`tools/cloudkit_schema.ckdb`, `db/`)・その他に分けて書いてください。
