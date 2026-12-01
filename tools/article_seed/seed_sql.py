"""out/<種類>.json から、本番の D1 に最初の記事 (AI の版) を入れる SQL を作る。

API (POST /admin/articles/seed) と同じことを SQL でする: 版が 1 つも無い対象にだけ AI の版を積み、
articles を版から作り直し、本文のリンクを page_refs に入れる。どの文も冪等なので、途中で止まっても
全部を流し直してよい。出力は 1 記事 1 要素の JSON の配列 (要素はその記事の文をつないだ SQL)。
"""
import json, sys, pathlib
here = pathlib.Path(__file__).parent
q = lambda s: "NULL" if s is None else "'" + str(s).replace("'", "''") + "'"
out = []
for kind in ["song_tag", "idol_tag", "unit_tag"]:
    data = json.loads((here / "out" / f"{kind}.json").read_text())
    for it in data["items"]:
        t, i = q(kind), q(it["targetId"])
        cur = f"FROM article_revisions WHERE target_type = {t} AND target_id = {i} AND hidden = 0"
        stmts = [
            f"INSERT INTO article_revisions (target_type, target_id, body_md, preview, summary, edited_by, is_ai, char_count, char_delta) "
            f"SELECT {t}, {i}, {q(it['markdown'])}, {q(it['preview'])}, NULL, 'ai:initial', 1, {it['charCount']}, {it['charCount']} "
            f"WHERE NOT EXISTS (SELECT 1 FROM article_revisions WHERE target_type = {t} AND target_id = {i})",
            f"INSERT INTO articles (target_type, target_id, current_revision_id, preview, is_initial_ai, revision_count, editor_count, updated_at) "
            f"SELECT {t}, {i}, (SELECT id {cur} ORDER BY id DESC LIMIT 1), (SELECT preview {cur} ORDER BY id DESC LIMIT 1), "
            f"COALESCE((SELECT is_ai {cur} ORDER BY id DESC LIMIT 1), 0), (SELECT COUNT(*) {cur}), (SELECT COUNT(DISTINCT edited_by) {cur}), datetime('now') "
            f"ON CONFLICT (target_type, target_id) DO UPDATE SET current_revision_id = excluded.current_revision_id, preview = excluded.preview, "
            f"is_initial_ai = excluded.is_initial_ai, revision_count = excluded.revision_count, editor_count = excluded.editor_count",
        ]
        # リンクは今の版が AI の版のときだけ入れる (人が書き換えた後なら、その版のリンクが正)。
        for l in it["links"]:
            stmts.append(
                f"INSERT OR IGNORE INTO page_refs (from_kind, from_id, ref_kind, ref_id) SELECT {t}, {i}, {q(l['kind'])}, {q(l['id'])} "
                f"WHERE EXISTS (SELECT 1 FROM articles WHERE target_type = {t} AND target_id = {i} AND is_initial_ai = 1)"
            )
        out.append("; ".join(stmts) + ";")
json.dump(out, sys.stdout, ensure_ascii=False)
