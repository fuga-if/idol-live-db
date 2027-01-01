import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import store_titles  # noqa: E402

SQL = """
CREATE TABLE songs (id TEXT, brand_id TEXT, title TEXT, apple_music_id TEXT);
INSERT INTO songs VALUES ('a', 'gakuen', '小さな野望', '1779186194');
INSERT INTO songs VALUES ('b', 'gakuen', 'EGO', '2');
INSERT INTO songs VALUES ('c', 'gakuen', '初星体操第一', NULL);
"""


class StoreTitlesTests(unittest.TestCase):
    def test_reads_only_japanese_titles_with_an_id(self):
        with tempfile.TemporaryDirectory() as d:
            sql = Path(d) / "m.sql"
            sql.write_text(SQL, encoding="utf-8")
            self.assertEqual([r[0] for r in store_titles.japanese_songs(sql)], ["a"])

    def test_lookup_maps_by_track_id(self):
        found = [{"trackId": 1, "trackName": "Tiny Ambition", "artistName": "X", "collectionName": "Y"}, {"artistId": 3}]
        with mock.patch.object(store_titles.itunes, "results", return_value=found):
            self.assertEqual(store_titles.lookup(["1"]), {"1": ("Tiny Ambition", "X", "Y")})


if __name__ == "__main__":
    unittest.main()
