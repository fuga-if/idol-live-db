-- Pleasure Forever... (sidem_pleasureforever) → Pleasure Forever (sidem_pleasure_forever) のコミュニティデータ統合。
-- マスタ側は tools/merge_duplicate_songs.py で統合済み。D1 (imas-live-db) の song_id も付け替える。
--
-- 2026-12-01 に D1 の song_id / entity_id を持つ全 29 表を数えた結果、消す側を参照していたのは
-- song_favorites 1 件と device_song_favorite 1 件だけ。その 1 台は残す側もお気に入り済みだった。
-- 同じ端末の 2 票を 1 票に数え直すため、集計は「消す側の数 − 両方に付けていた端末数」だけ足す
-- (2026-09 の私はアイドル統合の SQL は単純に足していて、重なりがあると 1 票多くなる)。

UPDATE song_favorites
   SET count = count + max(0,
       COALESCE((SELECT count FROM song_favorites WHERE song_id = 'sidem_pleasureforever'), 0)
       - (SELECT count(*) FROM device_song_favorite a JOIN device_song_favorite b ON a.device_id = b.device_id
           WHERE a.song_id = 'sidem_pleasureforever' AND b.song_id = 'sidem_pleasure_forever'))
 WHERE song_id = 'sidem_pleasure_forever';
DELETE FROM song_favorites WHERE song_id = 'sidem_pleasureforever';
UPDATE OR IGNORE device_song_favorite SET song_id = 'sidem_pleasure_forever' WHERE song_id = 'sidem_pleasureforever';
DELETE FROM device_song_favorite WHERE song_id = 'sidem_pleasureforever';
