-- 参戦レポに複数の公演 (同じライブの DAY1・DAY2 など) を付ける。
-- show_ids: 付けた公演の id の JSON 配列 (古い順、8 つまで)。無ければ NULL。
-- show_id は残し、先頭の公演を入れ続ける (show_ids を知らない古いアプリが 1 公演として読めるように)。
-- 「この公演のレポ」の逆引きは page_refs (公演ごとに 1 行) で引くので、ここに索引は要らない。
ALTER TABLE notes ADD COLUMN show_ids TEXT;
ALTER TABLE note_drafts ADD COLUMN show_ids TEXT;
