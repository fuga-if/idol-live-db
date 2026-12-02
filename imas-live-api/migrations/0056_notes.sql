-- ノート (ユーザーのブログ)。用語辞典 (articles) と違い、書いた本人だけが直せる。
-- 本文は imas-article の Syntax::NOTE の Markdown (太字・引用・区切り線・差し込みまで)。
-- 運営が手を出すのは伏せること (status = 'hidden') と、荒らしアカウントの BAN (users.is_banned) だけ。
-- 行は消さない (通報・Discord の知らせと突き合わせるため)。本人が消すと status = 'removed'。

-- kind: report (参戦レポ) / oshi (推し語り) / songs (曲の紹介) / ranking (ランキング) / free (白紙から)
-- show_id: 参戦レポの公演 (見出しのチケットに使う)。それ以外は NULL。
CREATE TABLE IF NOT EXISTS notes (
  id TEXT PRIMARY KEY NOT NULL,
  author_id TEXT NOT NULL,
  kind TEXT NOT NULL,
  title TEXT NOT NULL,
  body_md TEXT NOT NULL,
  preview TEXT,
  char_count INTEGER NOT NULL,
  show_id TEXT,
  status TEXT NOT NULL DEFAULT 'published',
  like_count INTEGER NOT NULL DEFAULT 0,
  report_count INTEGER NOT NULL DEFAULT 0,
  published_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_notes_latest ON notes (status, published_at DESC, id);
CREATE INDEX IF NOT EXISTS idx_notes_kind ON notes (status, kind, published_at DESC, id);
CREATE INDEX IF NOT EXISTS idx_notes_author ON notes (author_id, published_at DESC);

-- ページが指すもの (差し込みとリンク)。ノートと用語辞典 (articles) で共通の表。
-- from_kind: 'note' (from_id = notes.id) か、用語辞典の target_type (from_id = target_id)。
-- ref_kind / ref_id: 指す先 (song / idol / unit / show / event / *_tag / note / term ...)。
-- 「この曲が出てくるページ」は WHERE ref_kind = ? AND ref_id = ? の 1 本で、ノートも用語も返る。
-- 公開・書き換え (用語は新しい版) のたびに、そのページの行を全部入れ直す。
CREATE TABLE IF NOT EXISTS page_refs (
  from_kind TEXT NOT NULL,
  from_id TEXT NOT NULL,
  ref_kind TEXT NOT NULL,
  ref_id TEXT NOT NULL,
  PRIMARY KEY (from_kind, from_id, ref_kind, ref_id)
);
CREATE INDEX IF NOT EXISTS idx_page_refs_target ON page_refs (ref_kind, ref_id, from_kind, from_id);

-- 下書き。本人だけが読める。note_id があれば公開済みのノートの書き直し。
CREATE TABLE IF NOT EXISTS note_drafts (
  id TEXT PRIMARY KEY NOT NULL,
  author_id TEXT NOT NULL,
  note_id TEXT,
  kind TEXT NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  body_md TEXT NOT NULL DEFAULT '',
  show_id TEXT,
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_note_drafts_author ON note_drafts (author_id, updated_at DESC);

CREATE TABLE IF NOT EXISTS note_likes (
  note_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (note_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_note_likes_user ON note_likes (user_id, created_at DESC);

-- あとで読む。
CREATE TABLE IF NOT EXISTS note_bookmarks (
  user_id TEXT NOT NULL,
  note_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (user_id, note_id)
);

-- 書き手のフォロー。DM や個別の連絡の手段は作らない (フォローは新着を並べるためだけ)。
CREATE TABLE IF NOT EXISTS user_follows (
  follower_id TEXT NOT NULL,
  followee_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (follower_id, followee_id)
);
CREATE INDEX IF NOT EXISTS idx_user_follows_followee ON user_follows (followee_id);

-- 通報。1 人 1 ノート 1 回。集まったら自動で伏せ、運営が確かめて戻すか消す。
CREATE TABLE IF NOT EXISTS note_reports (
  note_id TEXT NOT NULL,
  reporter_id TEXT NOT NULL,
  reason TEXT NOT NULL,
  detail TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (note_id, reporter_id)
);

-- 書き手の公開用の id (uid は外に出さない)。書き手のページ・フォローの宛先に使う。最初の公開で作る。
ALTER TABLE users ADD COLUMN public_id TEXT;
CREATE UNIQUE INDEX IF NOT EXISTS idx_users_public_id ON users (public_id);
