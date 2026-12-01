-- みんなの投票 v2 (docs/POLLS-V2.md §3.1)
-- お題の主役・順位を伏せる、投票者の属性 (票の行に写す)、締切後の区分集計。
ALTER TABLE polls ADD COLUMN subject_type TEXT
  CHECK (subject_type IS NULL OR subject_type IN ('idol', 'unit', 'song', 'event', 'show'));
ALTER TABLE polls ADD COLUMN subject_id TEXT;
ALTER TABLE polls ADD COLUMN hide_interim INTEGER NOT NULL DEFAULT 0;
CREATE INDEX IF NOT EXISTS idx_polls_subject ON polls(subject_type, subject_id, status, ends_at);

-- 投票した時点の属性。NULL = 答えない。brands は JSON 配列。
ALTER TABLE poll_votes ADD COLUMN voter_gender TEXT;
ALTER TABLE poll_votes ADD COLUMN voter_age TEXT;
ALTER TABLE poll_votes ADD COLUMN voter_career TEXT;
ALTER TABLE poll_votes ADD COLUMN voter_brands TEXT;

-- 締切後の区分集計 (初回の GET /polls/:id/segments が書く)。
-- entity_id = '' の行はその区分の投票者数。axis = '_all' は全体 (segment 'total' / 'answered')。
CREATE TABLE IF NOT EXISTS poll_segments (
  poll_id TEXT NOT NULL,
  axis TEXT NOT NULL,
  segment TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  count INTEGER NOT NULL,
  PRIMARY KEY (poll_id, axis, segment, entity_id)
);
CREATE TABLE IF NOT EXISTS poll_segments_done (
  poll_id TEXT PRIMARY KEY NOT NULL,
  computed_at TEXT NOT NULL DEFAULT (datetime('now'))
);
