import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import leftover  # noqa: E402


def swift(source):
    return [body for _, body in leftover.scan_text(source, "swift")]


class LeftoverTest(unittest.TestCase):
    def test_finds_literals_and_skips_comments(self):
        self.assertEqual(swift('// "注"\nText("曲") /* "消す" */\nText("ok")'), ['"曲"'])

    def test_interpolation_stays_in_one_literal(self):
        self.assertEqual(swift('Text("\\(a.map { "x" } ?? "無し")曲")'), ['"\\(a.map { "x" } ?? "無し")曲"'])

    def test_logs_are_not_ui_but_enum_cases_are(self):
        self.assertEqual(swift('logger.error("失敗")\nprint("失敗")\nstate = .error("同期できません")'), ['"同期できません"'])

    def test_debug_block_is_skipped_until_else(self):
        self.assertEqual(swift('#if DEBUG\nText("見本")\n#else\nText("本物")\n#endif\nText("後")'), ['"本物"', '"後"'])

    def test_keep_list_paths_exist(self):
        for rel in leftover.read_keep(leftover.REPO):
            self.assertTrue(os.path.isfile(os.path.join(leftover.REPO, rel)), rel)


if __name__ == "__main__":
    unittest.main()
