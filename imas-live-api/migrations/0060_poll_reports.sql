-- お題 (みんなの投票) そのものの通報 (docs/POLL-REPORTS.md)。コメントの通報 (0057) と同じ作り。
--
-- polls.status に 'hidden' が増える:
--   active  … みんなに見える
--   hidden  … 通報が集まって自動で隠した / 運営が隠した。一覧・Web・結果の知らせから消え、投票もできない。
--              詳細は立てた本人と運営にだけ見える (「隠しています」の帯つき)
--   removed … 立てた本人か運営が消した (今まで通り)
-- 運営が active に戻したら reviewed_at を今にし、それより前の通報は数えない (同じ人はもう通報できないので、
-- 戻したそばから隠れ直すことがない)。
ALTER TABLE polls ADD COLUMN report_count INTEGER NOT NULL DEFAULT 0;
ALTER TABLE polls ADD COLUMN reviewed_at TEXT;

-- reason: rivalry / abuse / inappropriate / spoiler / spam / other
-- 1 アカウント 1 お題 1 件。行は消さない (Discord の知らせと突き合わせるため)。通報した人が退会したら消す。
CREATE TABLE IF NOT EXISTS poll_reports (
  poll_id TEXT NOT NULL,
  reporter_id TEXT NOT NULL,
  reason TEXT NOT NULL,
  detail TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (poll_id, reporter_id)
);
CREATE INDEX IF NOT EXISTS idx_poll_reports_reporter ON poll_reports (reporter_id);
