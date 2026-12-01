-- お題のひとこと (公開コメント)。返信・宛先・DM は作らない (人に向けて書く場所を作らない)。
-- 書けるのはそのお題に投票した人だけで、1 お題に 1 人 1 件。中身は自分の投票先 (entity_id) について。
--
-- status:
--   published … みんなに見える
--   pending   … 注意語 (比べて下げる言い方など) で止めた。本人にだけ見え、運営が通すと published
--   hidden    … 通報が集まって自動で隠した / 運営が隠した。一覧には「隠しています」で畳んで出す
--   removed   … 運営が消した。どこにも出さない。本人も書き直せない
--   withdrawn … 本人が消した。同じお題にまた書ける (同じ行を使い直す)
-- 行は消さない (通報・Discord の知らせと突き合わせるため)。退会したときだけ消す。
CREATE TABLE IF NOT EXISTS poll_comments (
  id TEXT PRIMARY KEY NOT NULL,
  poll_id TEXT NOT NULL,
  author_id TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  body TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'published'
    CHECK (status IN ('published', 'pending', 'hidden', 'removed', 'withdrawn')),
  -- 注意語で止めたときの語 (運営が見る。応答には出さない)
  flagged_word TEXT,
  like_count INTEGER NOT NULL DEFAULT 0,
  report_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE (poll_id, author_id)
);
CREATE INDEX IF NOT EXISTS idx_poll_comments_poll ON poll_comments (poll_id, status, like_count DESC, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_poll_comments_author ON poll_comments (author_id, updated_at DESC);

CREATE TABLE IF NOT EXISTS poll_comment_likes (
  comment_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (comment_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_poll_comment_likes_user ON poll_comment_likes (user_id);

-- reason: rivalry (ほかの推し・ファンを下げている) / abuse / spoiler / spam / other
CREATE TABLE IF NOT EXISTS poll_comment_reports (
  comment_id TEXT NOT NULL,
  reporter_id TEXT NOT NULL,
  reason TEXT NOT NULL,
  detail TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (comment_id, reporter_id)
);
CREATE INDEX IF NOT EXISTS idx_poll_comment_reports_reporter ON poll_comment_reports (reporter_id);
