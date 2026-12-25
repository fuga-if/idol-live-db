-- お題の一覧の「急上昇」(GET /polls?sort=hot、2026-12-25)。直近 48 時間の票だけを読む。
-- 索引が無いと、並べるたびに全期間の票をなめる。0072 は別のブランチ (投票したら順位が見えるお題) が使う。
CREATE INDEX IF NOT EXISTS idx_poll_votes_voted_at ON poll_votes (voted_at, poll_id, user_id);
