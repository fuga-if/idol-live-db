-- Pデスクの既読と公式動画。
--
-- desk_reads: 既読 (routes/desk.ts の GET/PUT /me/desk-reads)。ログイン中だけ端末をまたいで揃える
-- (未ログインは端末の中だけ)。1 人 1 行。
--   read_ids:    既読にした行の id (JSON 配列、新しいものを後ろに、上限 1000)。行の id は imas-core p_desk.rs が組む。
--   read_before: 「すべて既読」を押した時刻 (epoch ミリ秒)。これより前の行は既読。
--   last_seen:   最後に Pデスクを見た時刻 (epoch ミリ秒)。「ここまで読んだ」の線を引く位置。
-- 退会で消す (routes/users.ts)。
CREATE TABLE IF NOT EXISTS desk_reads (
  user_id TEXT PRIMARY KEY NOT NULL,
  read_ids TEXT NOT NULL DEFAULT '[]',
  read_before INTEGER NOT NULL DEFAULT 0,
  last_seen INTEGER NOT NULL DEFAULT 0,
  updated_at INTEGER NOT NULL DEFAULT 0
);

-- desk_videos: 公式 YouTube チャンネルの新着動画 (Pデスクの「ニュース」に混ぜる)。チャンネルの RSS
--   (https://www.youtube.com/feeds/videos.xml?channel_id=...) を公式ニュースと同じ 30 分ごとに読む。
--   API キーは要らない。題・チャンネル名・サムネ・公開日時・URL だけ持つ。90 日で消す。
CREATE TABLE IF NOT EXISTS desk_videos (
  id TEXT PRIMARY KEY NOT NULL,       -- YouTube の動画 id
  title TEXT NOT NULL,
  channel TEXT NOT NULL,
  url TEXT NOT NULL,
  thumbnail TEXT,
  published_at INTEGER NOT NULL,
  fetched_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_desk_videos_published ON desk_videos(published_at);
