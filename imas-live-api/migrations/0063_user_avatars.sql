-- ユーザーごとのプロフィール画像 (本人がアプリから上げたもの)。routes/avatars.ts。
-- 中身は R2 (NOTE_IMAGES と同じバケット) の `avatars/<file>`。file は `<ランダム 16 字>.<ext>` で、
-- 上げ直すたびに名前が変わる (= 版。古いものは差し替え時に消す)。
-- Web には https://idollivedb.fugaapp.site/notes/avatars/<file> で出す (web の Worker → API の WebReader)。
ALTER TABLE users ADD COLUMN avatar_file TEXT;
CREATE UNIQUE INDEX IF NOT EXISTS idx_users_avatar_file ON users (avatar_file);

-- avatar_url には Google ログインの picture (外部の URL) が入っていた。表示には自前の画像だけを
-- 使うので、もう書かないし読まない。外部の写真の URL を持ち続けないよう空にする。
UPDATE users SET avatar_url = NULL WHERE avatar_url IS NOT NULL;
