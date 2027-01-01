-- URの称号がもう一度出たときに、好きなSSRを1つ選べる権利 (2026-12-26 fuga「UR被りは好きなSSRと交換できるとか」)。
-- 1 行 = 1 回分。選ぶ前に画面を閉じても残るように、引いたときに行を作り、選んだときに used_at を入れる。
--   brand: 引いたガチャ (NULL は ALL)。選べるのは同じガチャに入っているものだけ。
--   item_kind / item_id / title: もう一度出た UR。picked_kind / picked_id: 選んだもの。
CREATE TABLE IF NOT EXISTS gacha_picks (
  id TEXT PRIMARY KEY,
  uid TEXT NOT NULL,
  draw_id TEXT NOT NULL,
  brand TEXT,
  item_kind TEXT NOT NULL,
  item_id TEXT NOT NULL,
  title TEXT NOT NULL,
  created_at TEXT NOT NULL,
  used_at TEXT,
  picked_kind TEXT,
  picked_id TEXT
);
CREATE INDEX IF NOT EXISTS idx_gacha_picks_uid ON gacha_picks (uid, used_at);
