-- Pポイントと称号ガチャ (2026-12-18 fuga「P活動すればどんどん溜まってく…楽曲ガチャとかで称号手に入る」)。
-- 仕組みは src/points.ts と src/routes/gacha.ts の冒頭。ポイントは買えない (アプリは課金なし)。
--
-- point_events: ポイントの台帳。増えた分 (P活動) も減った分 (ガチャ) も 1 行ずつ。残高は SUM(points)。
--   主キー (uid, kind, target) で、同じお題・同じ公演などでつくのは 1 回だけにする
--   (投票を取り消して入れ直しても 2 回はつかない)。上限に当たって 0 点の回は行を残さない。
--   jst_day: 日本時間の日付 ("2026-12-20")。1 日の上限はこの日付で数える。
CREATE TABLE IF NOT EXISTS point_events (
  uid TEXT NOT NULL,
  kind TEXT NOT NULL,
  target TEXT NOT NULL,
  points INTEGER NOT NULL,
  jst_day TEXT NOT NULL,
  created_at TEXT NOT NULL,
  PRIMARY KEY (uid, kind, target)
);
CREATE INDEX IF NOT EXISTS idx_point_events_day ON point_events (uid, jst_day);

-- gacha_draws: 引いた記録 (1 回 = 1 行。10 回引きも 1 行)。
CREATE TABLE IF NOT EXISTS gacha_draws (
  id TEXT PRIMARY KEY,
  uid TEXT NOT NULL,
  count INTEGER NOT NULL,
  cost INTEGER NOT NULL,
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_gacha_draws_uid ON gacha_draws (uid, created_at);

-- gacha_titles: 持っている称号。同じものでもレア度が違えば別の称号。count は引いた枚数。
--   title / brand_id / color は引いた時点の写し (一覧のたびにマスタを引かない)。
CREATE TABLE IF NOT EXISTS gacha_titles (
  uid TEXT NOT NULL,
  item_kind TEXT NOT NULL,
  item_id TEXT NOT NULL,
  rarity TEXT NOT NULL,
  title TEXT NOT NULL,
  brand_id TEXT,
  color TEXT,
  count INTEGER NOT NULL DEFAULT 1,
  first_drawn_at TEXT NOT NULL,
  last_drawn_at TEXT NOT NULL,
  PRIMARY KEY (uid, item_kind, item_id, rarity)
);

-- gacha_worn: P名刺に付けている称号 (1 人 1 つ)。
CREATE TABLE IF NOT EXISTS gacha_worn (
  uid TEXT PRIMARY KEY,
  item_kind TEXT NOT NULL,
  item_id TEXT NOT NULL,
  rarity TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
