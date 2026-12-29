-- 回収率と未回収の一覧のシェア (routes/collection_shares.ts)。作った時の一覧をそのまま置く (あとで記録が増えても変わらない)。
-- URL (id) を知っている人は誰でも Web で見られる。名前は show_name = 1 のときだけ出す。
-- 参加した公演・担当のアイドルは入れない。本人が消すと行ごと消える。退会でも消える。
--
-- scope_kind: all | brand | myPick。brand のときだけ brand_id。
-- body: {"performed":[[曲id,披露回数,頻度の鍵],…],"unperformed":[曲id,…]}
CREATE TABLE IF NOT EXISTS collection_shares (
  id TEXT PRIMARY KEY NOT NULL,
  uid TEXT NOT NULL,
  scope_kind TEXT NOT NULL,
  brand_id TEXT,
  show_name INTEGER NOT NULL DEFAULT 0,
  collected INTEGER NOT NULL,
  total INTEGER NOT NULL,
  performed_collected INTEGER NOT NULL,
  performed_total INTEGER NOT NULL,
  uncollected INTEGER NOT NULL,
  body TEXT NOT NULL,
  created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_collection_shares_uid ON collection_shares (uid, created_at);
