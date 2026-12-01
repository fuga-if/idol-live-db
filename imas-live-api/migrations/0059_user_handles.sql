-- 書き手が自分で決める ID (@ID)。アプリのログイン (Apple / Google) の users 行にそのまま持つ。
-- ログイン直後のチュートリアルか、ノートを初めて公開するときに決める。
-- 英小文字・数字・_ で 3〜20 字。30 日に 1 回まで変えられる (最初に決めるのは数えない)。
-- 書き手のページは /notes/@<handle>/。public_id (ランダム、0056) は変わらない内部の宛先として残す。
ALTER TABLE users ADD COLUMN handle TEXT;
ALTER TABLE users ADD COLUMN handle_changed_at TEXT;
CREATE UNIQUE INDEX IF NOT EXISTS idx_users_handle ON users (handle);

-- 手放した ID。30 日は誰も取れない (なりすまし除け)。その間、古い @ID は持ち主の今の @ID へ飛ぶ。
-- 30 日を過ぎて別の人が取ったら、その人のページになる (行は取られたときに消す)。退会した人の ID も 30 日伏せる。
CREATE TABLE IF NOT EXISTS handle_history (
  handle TEXT PRIMARY KEY NOT NULL,
  user_id TEXT NOT NULL,
  released_at TEXT NOT NULL DEFAULT (datetime('now'))
);
