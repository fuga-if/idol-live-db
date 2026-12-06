-- 公式ポータルのスケジュール (https://idolmaster-official.jp/schedule) の見出し。Pデスクの「予定」。
-- 公式ニュースと同じ CMS API の SCHEDULE を、30 分ごとに今日の前後数日ぶん取り込む (p_desk.ts)。
-- 題・種類・ブランド・日時・URL だけを持つ (本文は持たない。押すと公式サイト)。
--   id:        公式の記事の path + 開始時刻 (毎週のラジオなどは同じ記事で回ごとに開始時刻が違う)
--   kinds:     公式の小分類 (RADIO / LIVESTREAM / GAME / GOODS / COLLABO-CAMP / EVENT ...) をカンマ区切り
--   brands:    公式のブランドの code をカンマ区切り (アプリの brand_id への読み替えは imas-core p_desk.rs)
--   starts_at / ends_at: epoch ミリ秒
-- 終わって 7 日たったものは消す。
CREATE TABLE IF NOT EXISTS official_schedule (
  id TEXT PRIMARY KEY NOT NULL,
  title TEXT NOT NULL,
  kinds TEXT NOT NULL DEFAULT '',
  brands TEXT NOT NULL DEFAULT '',
  url TEXT NOT NULL,
  starts_at INTEGER NOT NULL,
  ends_at INTEGER NOT NULL,
  fetched_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_official_schedule_starts ON official_schedule(starts_at);
