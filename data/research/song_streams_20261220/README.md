# song_streams の初回分 (2026-12-20、未反映)

`tools/fill_streamable.py` で全曲を確かめた結果。聴ける 2,407 曲 / 聴けない (iTunes で買える) 89 曲 / lookup に無い 0 曲。

**2026-12-22 に入れた** (本番 SongStream 2,585 件・ファイルと全件一致、master.sqlite の data_version を 152 に)。以下は当時の手順の控え。

**(当時) まだ入れていない。** CloudKit Production に `SongStream` のレコード型が無いので、push できない。
`data/song_streams/` に置くと `apply_data.py --apply` が「song_streams 表が無い」で止まり、
日次の取り込みまで止まるので、ここに置いてある。

入れる手順 (CloudKit のスキーマを本番に出した後):

1. master.sqlite に `db/master.sql` の `CREATE TABLE song_streams` と索引を当てる
2. このファイルを `data/song_streams/` に移し、`python3 tools/apply_data.py --check --only <ファイル名>`
3. `--apply --push --production --only <ファイル名>` (曲 id で絞って push される)
4. 入れたら `data/_applied/song_streams/` へ移し、master.sqlite の data_version を上げる

`fill_streamable_report.txt` は聴けない曲の差し替え候補 (先頭 15 曲ぶん)。自動では書き換えない。
