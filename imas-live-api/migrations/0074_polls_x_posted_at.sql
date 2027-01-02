-- 結果を公式の X に投稿した日時 (2026-12-28)。運営が結果のシェアの画面で付け外しする (PUT /admin/polls/:id/x-posted)。
-- NULL = まだ投稿していない。運営にだけ返し、公開の書き出し (tools/export_community_snapshot.py) にも入れない。
ALTER TABLE polls ADD COLUMN x_posted_at TEXT;
