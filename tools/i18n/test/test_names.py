"""名前の訳の検査 (names.py・ko_reading.py) と、直書きの日本語の洗い出し (leftover.py)。"""

import unittest

import support  # noqa: F401  (sys.path)

import ko_reading
import leftover
import names


def row(ja, ko, kind="idol", state="draft", kana="", loan=False):
    return names.Row("t.tsv", 2, kind, ja, ko, state, kana, "", loan)


MASTER = {"idol": {"田中摩美々": "たなかまみみ", "井上春": "いのうえはる"},
          "song": {"田中摩美々の歌2": "", "アンティーカ": ""}, "unit": {"アンティーカ": ""}}


def messages(*rows):
    return [m for _, _, m in names.check_rows(list(rows), MASTER)[0]]


class ReadingTest(unittest.TestCase):
    def test_long_vowels_may_be_dropped_or_kept(self):
        for ko in ("이노우에 하루", "이노에 하루"):
            self.assertTrue(ko_reading.matches("いのうえはる", ko), ko)
        self.assertTrue(ko_reading.matches("ゆうこくきりこ", "유코쿠 키리코"))
        self.assertTrue(ko_reading.matches("しんげんせいじ", "신겐 세이지"))
        self.assertTrue(ko_reading.matches("はっとりとうこ", "핫토리 토코"))
        self.assertTrue(ko_reading.matches("さいじょうじゅり", "사이조 주리"))

    def test_wrong_sound_is_rejected(self):
        self.assertFalse(ko_reading.matches("たなかまみみ", "타나카 마미"))
        self.assertFalse(ko_reading.matches("しらせさくや", "시라세 사쿠라"))
        self.assertIsNone(ko_reading.matches("ABC", "에이비시"))

    def test_draft(self):
        self.assertEqual(ko_reading.draft("つきおか こがね"), "츠키오카 코가네")
        self.assertEqual(ko_reading.draft("いの'うえ ほのか"), "이노우에 호노카")


class NamesTest(unittest.TestCase):
    def test_good(self):
        self.assertEqual(messages(row("田中摩美々", "타나카 마미미"),
                                  row("田中摩美々の歌2", "타나카 마미미의 노래 2", "song")), [])

    def test_reading_mismatch(self):
        self.assertIn("合わない", messages(row("田中摩美々", "타나카 마미"))[0])
        self.assertEqual(messages(row("田中摩美々", "마미미 T", loan=True)), [])

    def test_leftover_duplicate_and_conflict(self):
        self.assertTrue(any("日本語が残っている" in m for m in messages(row("アンティーカ", "안티ー카", "unit"))))
        self.assertTrue(any("行目にもある" in m for m in messages(
            row("アンティーカ", "안티카", "unit"), row("アンティーカ", "안티카", "unit"))))
        self.assertTrue(any("になっている" in m for m in messages(
            row("アンティーカ", "안티카", "unit"), row("アンティーカ", "앤티카", "song"))))

    def test_number_and_idol_name_must_survive(self):
        got = messages(row("田中摩美々", "타나카 마미미"), row("田中摩美々の歌2", "마미미의 노래", "song"))
        self.assertTrue(any("「2」" in m for m in got))
        self.assertTrue(any("타나카 마미미 と書く" in m for m in got))

    def test_unknown_name_is_only_a_warning(self):
        problems, warnings = names.check_rows([row("無い曲", "없는 곡", "song")], MASTER)
        self.assertEqual((len(problems), len(warnings)), (0, 1))


class LeftoverTest(unittest.TestCase):
    def texts(self, source, lang="swift"):
        return [body for _, body in leftover.scan_text(source, lang)]

    def test_comments_logs_and_previews_are_skipped(self):
        source = '''
// "コメント"
/* "これも" /* "入れ子" */ "まだ中" */
Text("最初に書く") // 後ろの "コメント"
print("記録")
#Preview { Text("見本") }
Text(L10n.Common.actionBack)
'''
        self.assertEqual(self.texts(source), ['"最初に書く"'])

    def test_interpolation_and_multiline(self):
        self.assertEqual(len(self.texts('Text("\\(name ?? "未登録")の行")\nText("ok")')), 1)
        self.assertEqual(len(self.texts('Text("${name ?: "未登録"}の行")', "kt")), 1)
        self.assertEqual(leftover.scan_text('\nlet a = """\n  長い文\n  """\nText("次")', "swift")[1][0], 5)

    def test_rust_tests_are_skipped(self):
        self.assertEqual(self.texts('fn a() { "楽曲" }\n#[cfg(test)]\nmod tests { fn b() { "見本" } }', "rs"), ['"楽曲"'])


if __name__ == "__main__":
    unittest.main()
