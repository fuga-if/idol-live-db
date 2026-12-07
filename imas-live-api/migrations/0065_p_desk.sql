-- Pデスク (アプリのプロデュースタブ) に並べる材料。routes/desk.ts と p_desk.ts。
--
-- official_news: 公式ポータルのニュースの見出しだけ (題・ブランド・日時・URL)。本文は持たない
--   (押すと公式サイトを開く)。5 分 cron のうち 30 分に 1 回、新しい順に 80 件を取り込む。
--   id は公式の記事の path (01_20500 など)。ブランドは公式の code をカンマ区切りで
--   (IDOLMASTER, CINDERELLAGIRLS ... アプリの brand_id への読み替えは imas-core p_desk.rs)。
--   published_at は epoch ミリ秒 (公式の startdate)。90 日で消す。
CREATE TABLE IF NOT EXISTS official_news (
  id TEXT PRIMARY KEY NOT NULL,
  title TEXT NOT NULL,
  brands TEXT NOT NULL DEFAULT '',
  url TEXT NOT NULL,
  published_at INTEGER NOT NULL,
  fetched_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_official_news_published ON official_news(published_at);

-- desk_updates: アプリのデータに入ったもの (新しい曲・公演のセトリ)。CloudKit の公開 DB を
--   modifiedAt で差分に読み、作られた (created) のが前回より後のレコードだけを数える。
--   1 行 = その JST の日の 1 まとまり (曲はその日の全部で 1 行、セトリは公演ごとに 1 行)。
--   record_ids は JSON の配列 (曲 id / セトリの行 id)。at は最後に作られた時刻 (epoch ミリ秒)。
--   60 日で消す。
CREATE TABLE IF NOT EXISTS desk_updates (
  kind TEXT NOT NULL,               -- 'songs' | 'setlist'
  subject_id TEXT NOT NULL DEFAULT '', -- setlist は公演 id、songs は ''
  day TEXT NOT NULL,                -- JST の yyyy-MM-dd
  record_ids TEXT NOT NULL DEFAULT '[]',
  at INTEGER NOT NULL,
  PRIMARY KEY (kind, subject_id, day)
);
CREATE INDEX IF NOT EXISTS idx_desk_updates_at ON desk_updates(at);
