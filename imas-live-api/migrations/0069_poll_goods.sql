-- お題の good / bad (docs/POLL-REPORTS.md)。2026-12-07 fuga「3件低評価で見えなくするにしてね。good,badのボタンつけて」。
-- bad は通報と同じもの (fuga「低評価と通報同じ」) なので poll_reports に reason='bad' で入れる。ここは good だけ。
-- good は数を表に出さない (運営にだけ見せる)。1 アカウント 1 お題 1 件。bad を付けたら消す (どちらか片方)。退会で消す。
CREATE TABLE IF NOT EXISTS poll_goods (
  poll_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (poll_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_poll_goods_user ON poll_goods (user_id);
