-- 記事 (用語辞典)。タグ・曲・アイドル・ユニット・イベントの 1 つにつき 1 本の読み物。
-- Wiki と同じく、登録ユーザーなら誰でも書き換え・前の版に戻せる (自治)。運営が手を出すのは
-- 権利侵害の版を伏せること (hidden) と、荒らしアカウントの書き込み停止 (users.is_banned) だけ。
--
-- 本文は版ごとに全文を持つ (差分ではなく)。戻すときは古い版の本文を新しい版として積む。
-- 本文は絞った Markdown (小見出し・段落・箇条書き・アプリ内リンクだけ)。読み方は Rust の imas-article が唯一の実体で、
-- 保存の前に Worker が wasm で確かめ、決まった形にそろえてから入れる。

-- 版。edited_by は uid か 'ai:initial' (最初の記事を AI が書いた版)。
CREATE TABLE IF NOT EXISTS article_revisions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  target_type TEXT NOT NULL,
  target_id TEXT NOT NULL,
  body_md TEXT NOT NULL,
  summary TEXT,
  -- 一覧と記事の頭に出す最初の段落の頭 (本文から作る)。
  preview TEXT,
  edited_by TEXT NOT NULL,
  is_ai INTEGER NOT NULL DEFAULT 0,
  char_count INTEGER NOT NULL,
  char_delta INTEGER NOT NULL,
  -- 戻したときの元の版 (戻しでなければ NULL)。
  reverted_from INTEGER,
  -- 権利侵害などで運営が伏せた版。本文は返さず、今の版にもしない。
  hidden INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_article_revisions_target ON article_revisions (target_type, target_id, id DESC);
CREATE INDEX IF NOT EXISTS idx_article_revisions_editor ON article_revisions (edited_by, id DESC);

-- 記事の今。current_revision_id は伏せていない最新の版 (全部伏せたら NULL = 記事なし)。
-- 読み取りはこの 1 行 + 版 1 行で済むように、一覧用の頭の文 (preview) と数もここに持つ。
CREATE TABLE IF NOT EXISTS articles (
  target_type TEXT NOT NULL,
  target_id TEXT NOT NULL,
  current_revision_id INTEGER,
  preview TEXT,
  -- 今の版が AI の最初の版のままか (「編集してね」の案内を出す)。
  is_initial_ai INTEGER NOT NULL DEFAULT 0,
  revision_count INTEGER NOT NULL DEFAULT 0,
  editor_count INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (target_type, target_id)
);
CREATE INDEX IF NOT EXISTS idx_articles_type ON articles (target_type, target_id);

-- 下書き。書いている人だけが読める (公開するまで他の人には見えない)。1 人 1 対象に 1 つ。
-- 途中のものなので本文は確かめない (大きさだけ)。公開 (版を積んだ) か戻したときに消える。
-- base_revision_id は書き始めたときの今の版 (公開のときの同時編集の確かめにそのまま使う)。
CREATE TABLE IF NOT EXISTS article_drafts (
  user_id TEXT NOT NULL,
  target_type TEXT NOT NULL,
  target_id TEXT NOT NULL,
  markdown TEXT NOT NULL,
  base_revision_id INTEGER,
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (user_id, target_type, target_id)
);
