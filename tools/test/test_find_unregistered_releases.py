#!/usr/bin/env python3
"""find_unregistered_releases.py の曲名の比べ方と曲一覧の読み方のテスト。

    python3 -m unittest discover -s tools/test -p 'test_*.py'
"""

import contextlib
import io
import json
import os
import sys
import tempfile
import unittest
import urllib.error
from pathlib import Path
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import find_unregistered_releases as F  # noqa: E402

PAGE = """
<tr class="filter-row MIL">
<td><span class="iconMIL">[MIL]</span></td>
<td><a href="/x" title="ハピピス♡">ハピピス♡</a></td>
<td>(XST)美奈子,エレナ,可憐,瑞希</td>
<td>2026/10/18</td>
<td>ミリシタイベント
</td></tr>
<tr class="filter-row MIL &#95;765AS">
<td><span>[MIL]</span></td><td>BLACK LIPS</td><td>(BOT)朋花</td><td>2026/07/19</td><td>ミリシタイベント</td></tr>
<tr class="filter-row XENO"><td>x</td><td>Searching</td><td>Snow*</td><td>2007/05/16</td><td>(CD発売日)</td></tr>
<tr class="filter-row SYC"><td>x</td><td>あこがれフリルドレスで</td><td>-</td><td>2026/08/18</td><td>OST</td></tr>
<tr class="filter-row _765AS"><td>x</td><td>Kosmos, Cosmos〈MA09 Ver.〉</td><td>萩原雪歩</td><td>2007/10/03</td><td>MA09</td></tr>
<tr class="filter-row GKM"><td>x</td><td>修楽旅行</td><td>初星学園</td><td>2026/08/20</td><td>配信</td></tr>
<tr class="filter-row SDM"><td>x</td><td>True End’s Tapestry</td><td>(T@LES)</td><td>2026/09/02</td><td>T@LES12</td></tr>
"""


class NormTest(unittest.TestCase):
    def test_ignores_width_case_and_symbols(self):
        self.assertEqual(F.norm("ハピピス♡"), F.norm("ハピピス"))
        self.assertEqual(F.norm("True End’s Tapestry"), F.norm("True End's Tapestry"))
        self.assertEqual(F.norm("「ねえ、言っちゃうよ。」"), F.norm("ねえ、言っちゃうよ。"))
        self.assertEqual(F.norm("ＢＬＡＣＫ　LIPS"), F.norm("black lips"))


class SongListTest(unittest.TestCase):
    def test_parse_and_filter(self):
        rows = F.parse_song_list(PAGE)
        self.assertEqual(len(rows), 7)
        self.assertEqual(rows[0]["date"], "2026-10-18")
        self.assertIn("765AS", rows[1]["classes"])
        known = {F.norm("修楽旅行 (花海咲季 ver.)"), F.norm("True End's Tapestry")}
        got = [r["title"] for r in F.list_candidates(rows, known)]
        # ゼノグラシア・歌唱者なし・〈Ver.〉・版ごとに登録済み・記号違いは出さない
        self.assertEqual(got, ["ハピピス♡", "BLACK LIPS"])


class ExcludeTest(unittest.TestCase):
    def test_variants_are_excluded(self):
        for name in ["Stick to my weapon (Off Vocal)", "クローバー (Game Size)",
                     "EVERAFTER (M@STER VERSION)", "Remain Viable (北村想楽 ソロVer.)",
                     "アニマ・フォルトゥナ (テセウスの少年 Ver.)", "nazonazo [Instrumental]"]:
            self.assertTrue(F.EXCLUDE.search(name), name)
        self.assertFalse(F.EXCLUDE.search("ハピピス♡"))


class SongListUnavailableTest(unittest.TestCase):
    """曲一覧が読めない日も、Apple Music の候補は残す。"""

    TRACK = {"wrapperType": "track", "trackId": 2, "artistId": 9, "trackName": "新しい曲",
             "artistName": "テスト (CV.テスト)", "collectionName": "新しい曲 - Single",
             "releaseDate": "2999-01-01T00:00:00Z"}

    def run_main(self, urlopen, tracks):
        with tempfile.TemporaryDirectory() as root, \
                tempfile.NamedTemporaryFile("w", suffix=".sql") as f:
            f.write("CREATE TABLE songs (title TEXT, apple_music_id TEXT, release_date TEXT);"
                    "CREATE TABLE units (name TEXT);"
                    "INSERT INTO songs VALUES ('既にある曲', '1', '2026-01-01');")
            f.flush()
            out, err = io.StringIO(), io.StringIO()
            with mock.patch.object(F, "ROOT", Path(root)), \
                    mock.patch.object(F, "lookup", return_value=tracks), \
                    mock.patch.object(F.itunes, "urlopen", urlopen), \
                    mock.patch.object(F.time, "sleep"), \
                    mock.patch.dict(os.environ, {"GITHUB_ACTIONS": "true"}), \
                    mock.patch.object(sys, "argv", ["x", "--json", "--master-sql", f.name]), \
                    contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
                code = F.main()
        return code, out.getvalue(), err.getvalue()

    def assert_apple_only(self, result):
        code, out, err = result
        self.assertEqual(code, 0)
        self.assertEqual([c["title"] for c in json.loads(out)], ["新しい曲"])
        self.assertIn("::warning", err)

    def test_denied_is_a_warning_and_not_retried(self):
        for status in (401, 403):
            with self.subTest(status=status):
                urlopen = mock.Mock(side_effect=urllib.error.HTTPError("u", status, "no", {}, None))
                self.assert_apple_only(self.run_main(urlopen, [self.TRACK]))
                self.assertEqual(urlopen.call_count, 1)

    def test_temporary_errors_are_retried_then_warned(self):
        urlopen = mock.Mock(side_effect=urllib.error.HTTPError("u", 503, "busy", {}, None))
        self.assert_apple_only(self.run_main(urlopen, [self.TRACK]))
        self.assertEqual(urlopen.call_count, 3)

    def test_page_without_rows_is_a_warning(self):
        urlopen = mock.Mock(side_effect=lambda *a, **k: io.BytesIO(b"<html>check</html>"))
        self.assert_apple_only(self.run_main(urlopen, [self.TRACK]))

    def test_readable_list_has_no_warning(self):
        urlopen = mock.Mock(side_effect=lambda *a, **k: io.BytesIO(PAGE.encode()))
        code, out, err = self.run_main(urlopen, [self.TRACK])
        self.assertEqual(code, 0)
        self.assertIn("BLACK LIPS", [c["title"] for c in json.loads(out)])
        self.assertNotIn("::warning", err)

    def test_fails_when_nothing_could_be_checked(self):
        urlopen = mock.Mock(side_effect=urllib.error.HTTPError("u", 403, "no", {}, None))
        code, _, _ = self.run_main(urlopen, [])
        self.assertEqual(code, 1)


if __name__ == "__main__":
    unittest.main()
