-- 0054: ファンアート (描いた本人が登録して投稿する絵)。画像は R2 (FANART バインディング)、ここは情報だけ。
--
-- fanart_artists: 作者登録。投稿できるのは登録した本人だけ (2026-12-01 オーナー判断)。
--   public_id は外に出す作者の id (users.id = Apple/Google の uid は出さない)。
--   approved_count はモデレーターが公開を認めた数。2 以上になると以降の投稿はすぐ公開する。
-- fanarts.status: pending (確認待ち) / published / hidden (通報や運営で一旦隠した) /
--   rejected (確認で却下) / removed (運営が消した) / deleted (作者が消した)。
--   rejected・removed・deleted は R2 の画像を消し、行は残す (同じ絵の出し直しを見分けるため dhash を残す)。
-- fanart_tags.kind: idol / song / show。entity_id はマスタの id (不透明キー)。
CREATE TABLE IF NOT EXISTS fanart_artists (
  user_id TEXT PRIMARY KEY NOT NULL,
  public_id TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  pixiv_url TEXT,
  x_url TEXT,
  approved_count INTEGER NOT NULL DEFAULT 0,
  agreed_at TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS fanarts (
  id TEXT PRIMARY KEY NOT NULL,
  user_id TEXT NOT NULL,
  title TEXT,
  caption TEXT,
  source_url TEXT,
  width INTEGER NOT NULL,
  height INTEGER NOT NULL,
  thumb_width INTEGER NOT NULL,
  thumb_height INTEGER NOT NULL,
  dhash TEXT,
  status TEXT NOT NULL DEFAULT 'pending',
  hold_reason TEXT,
  like_count INTEGER NOT NULL DEFAULT 0,
  report_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  published_at TEXT,
  reviewed_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_fanarts_published ON fanarts (status, published_at);
CREATE INDEX IF NOT EXISTS idx_fanarts_user ON fanarts (user_id, created_at);

CREATE TABLE IF NOT EXISTS fanart_tags (
  fanart_id TEXT NOT NULL,
  kind TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  PRIMARY KEY (fanart_id, kind, entity_id)
);
CREATE INDEX IF NOT EXISTS idx_fanart_tags_entity ON fanart_tags (kind, entity_id);

CREATE TABLE IF NOT EXISTS fanart_likes (
  fanart_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (fanart_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_fanart_likes_user ON fanart_likes (user_id, created_at);

CREATE TABLE IF NOT EXISTS fanart_reports (
  fanart_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  reason TEXT NOT NULL,
  note TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (fanart_id, user_id)
);

-- 見たくない作者 (App Store のユーザー投稿の要件)。一覧からの除外はアプリ側で行う。
CREATE TABLE IF NOT EXISTS fanart_blocks (
  user_id TEXT NOT NULL,
  artist_user_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (user_id, artist_user_id)
);
