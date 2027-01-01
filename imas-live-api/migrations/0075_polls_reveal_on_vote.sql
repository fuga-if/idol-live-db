-- お題の票数と順位の見せ方に「投票したあと」を足す (docs/POLLS-V2.md §3.6)。
--
-- 1 のお題は、開催中の票数と順位を投票した人にだけ返す。このとき hide_interim も必ず 1 にする
-- (列を知らない読み手 = 一覧・Pデスク・コメント・Web・配布するスナップショット・古いアプリは、
--  今までの「締切まで伏せる」として扱うので、途中の票が漏れない)。
-- 既にあるお題は 0 のまま (見せ方を後から変えない)。
ALTER TABLE polls ADD COLUMN reveal_on_vote INTEGER NOT NULL DEFAULT 0;
