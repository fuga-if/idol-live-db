"""apply_data.py の曲の項目 (song_facets) の投入・検査と、CloudKit への往復のテスト。

    python3 -m unittest discover -s tools/test -p 'test_*.py'
"""

import contextlib
import hashlib
import io
import json
import re
import sqlite3
import tempfile
import unittest
from pathlib import Path

import support
import apply_data
import export_cloudkit
import seed_cloudkit
from lib import ck_tables, masterdb

ROOT = Path(__file__).resolve().parent.parent.parent


def facet(song="ml_a", facet="anniversary", value="ミリシタ 1周年", **kw):
    return {"song_id": song, "facet": facet, "value": value, **kw}


class SongFacetsTestBase(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        self.db = root / "m.sqlite"
        support.schema_only(self.db)
        conn = sqlite3.connect(str(self.db))
        conn.executescript("""
            INSERT INTO brands (id, name, short_name, sort_order) VALUES ('ml', 'ML', 'ML', 1);
            INSERT INTO songs (id, title, brand_id, song_type) VALUES ('ml_a', 'A', 'ml', 'all');
            INSERT INTO songs (id, title, brand_id, song_type) VALUES ('ml_b', 'B', 'ml', 'all');
        """)
        conn.commit()
        conn.close()
        self.data = root / "data"
        self._saved = (apply_data.DATA_DIR, apply_data.ONLY_FILE)
        apply_data.DATA_DIR, apply_data.ONLY_FILE = self.data, None

    def tearDown(self):
        apply_data.DATA_DIR, apply_data.ONLY_FILE = self._saved
        self.tmp.cleanup()

    def query(self, sql, *args):
        conn = sqlite3.connect(str(self.db))
        try:
            return conn.execute(sql, args).fetchall()
        finally:
            conn.close()

    def post(self, rows, **top):
        support.write_json(self.data / "song_facets" / "t.json", {"source": "x", "song_facets": rows, **top})

    def fix(self, rid, **fields):
        support.write_json(self.data / "fixes" / "f.json", {"source": "x", "fixes": [
            {"table": "song_facets", "id": rid, "fields": fields}]})

    def problems(self):
        conn = sqlite3.connect(str(self.db))
        try:
            return apply_data.validate(conn)
        finally:
            conn.close()

    def apply(self):
        conn = sqlite3.connect(str(self.db))
        conn.execute("PRAGMA foreign_keys = ON")
        with contextlib.redirect_stdout(io.StringIO()):
            affected = apply_data.apply_all(conn)
        conn.close()
        for f in list(self.data.glob("*/[tf].json")):
            f.rename(f.with_name(f"_applied_{f.name}"))
        return affected


class SongFacetsTest(SongFacetsTestBase):
    def test_valid_rows_apply_with_ids_from_their_content(self):
        self.post([
            facet(date="2018-06-29", source_url="https://example.com/a", source_note="公式の告知"),
            facet(value="ミリオンライブ 5周年", origin="reference", date="2018"),
            facet("ml_b", "game", "ミリシタ", date="2018-06"),
            facet("ml_b", "game", "太鼓の達人", sort_order=1),
            facet("ml_b", "theme", "ミリシタ テーマソング"),
            facet("ml_a", "tie_up", "マクドナルド CMソング"),
        ])
        self.assertEqual(self.problems(), [])
        affected = self.apply()
        self.assertEqual(affected["song_facets"], {"ml_a", "ml_b"})
        rows = self.query("SELECT id, value, date, origin, source_url, source_note, sort_order FROM song_facets"
                          " WHERE song_id = 'ml_a' AND facet = 'anniversary' ORDER BY value")
        rid = "sf_" + hashlib.sha1("ml_a|anniversary|ミリシタ 1周年".encode()).hexdigest()[:20]
        self.assertIn((rid, "ミリシタ 1周年", "2018-06-29", "official", "https://example.com/a", "公式の告知", 0), rows)
        self.assertEqual({r[3] for r in rows}, {"official", "reference"})
        self.assertEqual(len(self.query("SELECT 1 FROM song_facets")), 6)

    def test_bad_posts_are_reported(self):
        self.post([
            facet("ml_none"),                              # 曲が無い
            facet(facet="nope"),                           # 定義に無い項目
            facet(value=""),                               # 値が空
            facet(value=" ミリシタ 2周年"),                  # 前後の空白
            facet(value="a", origin="promoted"),           # 出どころ
            facet(value="b", date="2018-02-30"),           # 架空の日
            facet(value="c", date="2018/06/29"),           # 日の形
            facet(value="d", source_url="ふつうの文"),        # URL でない
            facet(facet="bpm", value="172"),               # テンポは songs の列
            facet(value="e", evidence="x"),                # 知らないキー
            facet(value="f"), facet(value="f"),            # 重複
        ])
        text = "\n".join(self.problems())
        for needle in ["songs に無い", "定義に無い", "空でない文字列", "前後に空白", "origin は", "2018-02-30",
                       "2018/06/29", "http(s) の URL", "'bpm' は定義に無い", "未知のキー 'evidence'", "重複している"]:
            self.assertIn(needle, text)

    def test_song_bpm_is_checked_and_applied(self):
        def fix(**fields):
            support.write_json(self.data / "fixes" / "f.json", {"source": "x", "fixes": [
                {"table": "songs", "id": "ml_a", "fields": fields}]})
        url = "https://example.com/bpm"
        for bad in ["172", 172, [], [{"bpm": "172"}], [{"bpm": 5}], [{"bpm": 120}, {"bpm": 120}],
                    [{"bpm": 120, "sec": 60}, {"bpm": 180, "sec": 10}], [{"bpm": 120, "sec": -1}],
                    [{"min": 120, "max": 80}], [{"min": 80, "max": 120}, {"bpm": 90}], [{"bpm": 120, "at": 3}]]:
            fix(bpm=bad, bpm_source=url)
            self.assertTrue(any("bpm" in p for p in self.problems()), bad)
        fix(bpm=[{"bpm": 172}])
        self.assertTrue(any("bpm_source" in p for p in self.problems()))
        for good, stored in [
            ([{"min": 80, "max": 120}], '[{"min":80,"max":120}]'),
            ([{"bpm": 160}, {"bpm": 167}], '[{"bpm":160},{"bpm":167}]'),
            ([{"bpm": 120, "sec": 0}, {"bpm": 180, "sec": 75.5}], '[{"bpm":120,"sec":0},{"bpm":180,"sec":75.5}]'),
        ]:
            fix(bpm=good, bpm_source=url)
            self.assertEqual(self.problems(), [])
            self.apply()
            self.assertEqual(self.query("SELECT bpm, bpm_source FROM songs WHERE id = 'ml_a'"), [(stored, url)])

    def test_a_post_without_any_source_is_rejected(self):
        support.write_json(self.data / "song_facets" / "t.json", {"song_facets": [facet()]})
        self.assertTrue(any("出典が無い" in p for p in self.problems()))
        support.write_json(self.data / "song_facets" / "t.json",
                           {"song_facets": [facet(source_url="https://example.com/a")]})
        self.assertEqual(self.problems(), [])

    def test_a_song_added_in_the_same_batch_can_be_referenced(self):
        support.write_json(self.data / "songs" / "t.json", {"source": "x", "songs": [
            {"id": "ml_new", "title": "新曲", "brand_id": "ml", "song_type": "all", "release_date": "2026-01-01"}]})
        self.post([facet("ml_new")])
        self.assertFalse([p for p in self.problems() if "song_facets/" in p])

    def test_existing_rows_must_be_fixed_not_added_again(self):
        self.post([facet()])
        self.apply()
        self.post([facet()])
        self.assertTrue(any("既に存在" in p for p in self.problems()))

    def test_fixes_check_the_value_and_keep_the_song_and_facet(self):
        self.post([facet()])
        self.apply()
        rid = apply_data.song_facet_row_id("ml_a", "anniversary", "ミリシタ 1周年")
        self.fix(rid, date="2018-13")
        self.assertTrue(any("date は" in p for p in self.problems()))
        self.fix(rid, facet="theme")
        self.assertTrue(any("fixes で直せない" in p for p in self.problems()))
        self.fix(rid, value="ミリシタ 2周年", date=None, origin="reference")
        self.assertEqual(self.problems(), [])
        # 行 id ではなく曲の id で絞って push する (--ids が見る列は song_id)。
        self.assertEqual(self.apply()["song_facets"], {"ml_a"})
        self.assertEqual(self.query("SELECT value, date, origin FROM song_facets"), [("ミリシタ 2周年", None, "reference")])
        # 直した後の値をもう一度足すと、id が違っても二重登録として見つかる。
        self.post([facet(value="ミリシタ 2周年")])
        self.assertTrue(any("既に存在" in p for p in self.problems()))

    def test_unconfirmed_files_are_checked_but_not_applied(self):
        self.post([facet()], unconfirmed="確認待ち")
        self.assertEqual(self.problems(), [])
        self.assertNotIn("song_facets", self.apply())
        self.assertEqual(self.query("SELECT count(*) FROM song_facets"), [(0,)])

    def test_the_foreign_key_check_finds_a_row_whose_song_is_gone(self):
        conn = sqlite3.connect(str(self.db))
        conn.execute("INSERT INTO song_facets (id, song_id, facet, value) VALUES ('sf_x', 'gone', 'game', 'ミリシタ')")
        conn.commit()
        self.assertEqual([r[0] for r in conn.execute("PRAGMA foreign_key_check")], ["song_facets"])
        conn.close()


class SongFacetsDefinitionTest(unittest.TestCase):
    def test_the_json_matches_the_rust_table(self):
        # cargo が無い環境でも、手で直したときのずれに気づけるように (本当の検査は Rust 側のテスト)。
        source = (ROOT / "imas-core/src/domain/song_facets.rs").read_text(encoding="utf-8")
        rust = re.findall(r'SongFacetDef \{ key: "([^"]+)", label: "([^"]+)" \}', source)
        data = json.loads(apply_data.SONG_FACETS_JSON.read_text(encoding="utf-8"))
        self.assertEqual([(f["key"], f["label"]) for f in data["facets"]], rust)

    def test_the_template_is_valid_except_for_its_placeholder_urls(self):
        row = json.loads((ROOT / "data/song_facets/_template.json").read_text(encoding="utf-8"))["song_facets"][0]
        keys, origins = apply_data.song_facet_defs()
        self.assertIn(row["facet"], keys)
        self.assertEqual(apply_data.song_facet_row_problems("t", row, origins), [])

    def test_an_old_database_gets_the_table(self):
        conn = sqlite3.connect(":memory:")
        self.addCleanup(conn.close)
        self.assertTrue(masterdb.ensure_facet_tables(conn))
        have = [r[1] for r in conn.execute("PRAGMA table_info(song_facets)")]
        self.assertEqual(have, ["id", "song_id", "facet", "value", "date", "origin", "source_url", "source_note",
                                "sort_order"])


class SongFacetsCloudKitTest(SongFacetsTestBase):
    def test_rows_survive_the_round_trip_through_cloudkit_records(self):
        self.post([facet(date="2018-06-29", origin="reference", source_url="https://example.com/a",
                         source_note="一覧に記載", sort_order=2),
                   facet("ml_b", "game", "ミリシタ")])
        self.apply()
        conn = sqlite3.connect(str(self.db))
        self.addCleanup(conn.close)
        cols, select = seed_cloudkit.push_columns(conn, "song_facets")
        cur = conn.execute(f"SELECT {select} FROM song_facets ORDER BY id")
        names = [d[0] for d in cur.description]
        before = [tuple(r) for r in conn.execute("SELECT * FROM song_facets ORDER BY id")]
        ops = seed_cloudkit.rows_to_operations(
            "song_facets", [dict(zip(names, r)) for r in cur.fetchall()], cols, seed_cloudkit.get_primary_keys(conn, "song_facets"))
        records = [op["record"] for op in ops]
        self.assertEqual({r["recordType"] for r in records}, {"SongFacet"})
        # 送る項目は、どれもスキーマの型 SongFacet にある (無いと push が弾かれる)。
        ckdb = (ROOT / "tools/cloudkit_schema.ckdb").read_text(encoding="utf-8")
        body = ckdb.split("RECORD TYPE SongFacet (")[1].split(");")[0]
        fields = set(re.findall(r"^\s+([a-z]\w*)\s+(?:STRING|INT64|TIMESTAMP)", body, re.M))
        self.assertEqual(fields - {"deletedAt"}, {k for r in records for k in r["fields"]} | {"modifiedAt"})

        saved = export_cloudkit.query_all
        self.addCleanup(setattr, export_cloudkit, "query_all", saved)
        export_cloudkit.query_all = lambda record_type: records
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(export_cloudkit.refresh_table(conn, "song_facets"), 2)
        self.assertEqual([tuple(r) for r in conn.execute("SELECT * FROM song_facets ORDER BY id")], before)

    def test_export_keeps_the_table_until_the_type_is_deployed(self):
        conn = sqlite3.connect(str(self.db))
        self.addCleanup(conn.close)
        conn.execute("INSERT INTO song_facets (id, song_id, facet, value) VALUES ('sf_x', 'ml_a', 'game', 'ミリシタ')")

        def missing(record_type):
            raise export_cloudkit.UnknownRecordTypeError(record_type)

        saved = export_cloudkit.query_all
        self.addCleanup(setattr, export_cloudkit, "query_all", saved)
        export_cloudkit.query_all = missing
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(export_cloudkit.refresh_table(conn, "song_facets"), 1)
        self.assertEqual(conn.execute("SELECT count(*) FROM song_facets").fetchone(), (1,))

    def test_ids_are_song_ids(self):
        self.assertEqual(ck_tables.RECORD_TYPE_MAP["song_facets"], "SongFacet")
        self.assertEqual(ck_tables.ID_FILTER_COLUMN["song_facets"], "song_id")
        self.assertEqual(ck_tables.SCOPED_ID_SPACE["song_facets"], ck_tables.SCOPED_ID_SPACE["songs"])
        self.assertLess(ck_tables.TABLE_ORDER.index("songs"), ck_tables.TABLE_ORDER.index("song_facets"))


if __name__ == "__main__":
    unittest.main()
