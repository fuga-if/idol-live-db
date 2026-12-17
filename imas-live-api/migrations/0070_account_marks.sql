-- 自分の記録 (参加・お気に入り・回収・所有・メモ・担当・座席・習熟度…) をアカウントで持つ。
-- アプリ (iOS・Android) の user_marks と同じ形で、Web もここを読み書きする。本人だけが読める。
-- 行は消さない (外したマークは bool_value = 0・text_value が空の行。端末の user_marks と同じ)。
--
-- updated_at: 記録を書き換えた時刻 (端末の時計、ミリ秒 3 桁の UTC `2026-12-13T03:45:00.000Z`)。
--             同じ鍵がぶつかったら新しい方が勝つ (形を揃えてあるので文字列のまま比べる)。
-- server_at:  サーバーが受け取った時刻 (ミリ秒)。端末は「前回読んだ所から後」をこれで読む。
-- kind は iOS 表記 (myPick・note)。Android は送る前と受けた後にコアで変える。
-- 収支 (expenses) は端末だけに置く方針なので、ここには入れない。
CREATE TABLE IF NOT EXISTS account_marks (
  uid TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  kind TEXT NOT NULL,
  bool_value INTEGER NOT NULL DEFAULT 0,
  text_value TEXT,
  updated_at TEXT NOT NULL,
  server_at INTEGER NOT NULL,
  PRIMARY KEY (uid, entity_type, entity_id, kind)
);
CREATE INDEX IF NOT EXISTS idx_account_marks_since ON account_marks (uid, server_at, entity_type, entity_id, kind);
