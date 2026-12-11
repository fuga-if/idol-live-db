-- ユーザーごとのプロフィール画像 (本人がアプリから上げたもの)。routes/avatars.ts。
-- 中身は R2 (NOTE_IMAGES と同じバケット) の `avatars/<file>`。file は `<ランダム 16 字>.<ext>` で、
-- 上げ直すたびに名前が変わる (= 版。古いものは差し替え時に消す)。
-- Web には https://idollivedb.fugaapp.site/notes/avatars/<file> で出す (web の Worker → API の WebReader)。
--
-- 出す順: 自前の画像 (avatar_file) → Google ログインの写真 (avatar_url、lh3.googleusercontent.com だけ)
-- → どちらも無ければ頭文字。Google の写真を出したくない人は外せる (avatar_google_hidden = 1)。
ALTER TABLE users ADD COLUMN avatar_file TEXT;
CREATE UNIQUE INDEX IF NOT EXISTS idx_users_avatar_file ON users (avatar_file);
ALTER TABLE users ADD COLUMN avatar_google_hidden INTEGER NOT NULL DEFAULT 0;
