-- ノートに貼る画像 (書き手がアプリから上げたもの)。中身は R2 (NOTE_IMAGES) の `notes/<id>.<ext>`。
-- Web には https://idollivedb.fugaapp.site/notes/img/<id>.<ext> で出す (web の Worker → API の WebReader)。
--
-- 見せる条件 (routes/note_images.ts):
--   公開中のノートで使われている / まだどのノートにも使われておらず上げてから 30 日以内 (下書きの見た目のため)
-- 伏せたノートだけで使われている画像は出さない。ノートを消すと、ほかのノートで使っていない画像は R2 からも消す。
-- どのノートにも使われないまま 30 日たった画像は日次の掃除で消す。退会したら全部消す。
CREATE TABLE IF NOT EXISTS note_images (
  id TEXT PRIMARY KEY,
  author_id TEXT NOT NULL,
  ext TEXT NOT NULL,          -- jpg / png / webp / gif (中身から決める)
  bytes INTEGER NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_note_images_author ON note_images (author_id, created_at);
CREATE INDEX IF NOT EXISTS idx_note_images_created ON note_images (created_at);

-- どのノートがどの画像を使っているか。公開・書き直しのたびに入れ直す。
CREATE TABLE IF NOT EXISTS note_image_uses (
  note_id TEXT NOT NULL,
  image_id TEXT NOT NULL,
  PRIMARY KEY (note_id, image_id)
);
CREATE INDEX IF NOT EXISTS idx_note_image_uses_image ON note_image_uses (image_id);
