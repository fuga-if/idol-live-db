"""まとめて訳す仕組み (translate.py)。訳す道具の代わりに、決まった答えを返す命令を使う。"""

import json
import os
import shutil
import sys
import tempfile
import unittest

import support  # noqa: F401  (tools/i18n を import の経路に足す)

import core_strings
import names
import translate

# 束の md を読んで、かなと漢字を英字に写すだけの命令。穴と英数字は残す
FAKE = r'''
import json, re, sys
items = [json.loads(l) for l in sys.stdin.read().split("## 訳すもの", 1)[1].splitlines()[1:] if l]
def fake(text):
    return re.sub("[^\x00-\x7f]+", "x", text).strip() or "x"
answer = {}
for item in items:
    text = fake(item["ja"])
    answer[item["id"]] = {c: text for c in item["plural"]} if "plural" in item else text
print("はい、訳です。\n```json\n" + json.dumps(answer) + "\n```")
'''


class TranslateTest(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.root)
        shutil.copytree(os.path.join(translate.REPO, "i18n"), os.path.join(self.root, "i18n"))
        for rel in ("db/master.sql", "data/personas", "imas-core/src"):
            os.makedirs(os.path.dirname(os.path.join(self.root, rel)), exist_ok=True)
            os.symlink(os.path.join(translate.REPO, rel), os.path.join(self.root, rel))
        for path in (core_strings.table_path("en"), "%s/en" % names.FOLDER):
            full = os.path.join(self.root, path)
            shutil.rmtree(full) if os.path.isdir(full) else os.path.exists(full) and os.remove(full)
        self.folder = os.path.join(self.root, "build")

    def merge(self, *answers):
        return translate.merge(translate.Tables(self.root, "en"), answers)

    def test_run_fills_what_passes_the_checks(self):
        script = os.path.join(self.root, "fake.py")
        with open(script, "w", encoding="utf-8") as f:
            f.write(FAKE)
        translate.run(self.root, "en", self.folder, "%s %s" % (sys.executable, script), 4, tries=1)
        left = {stage: len(items) for stage, (_, items) in translate.Tables(self.root, "en").items().items()}
        self.assertEqual(left["terms"], 0)
        self.assertGreater(left["people"], 600)  # でたらめな人名は読みと合わないので落ちる
        self.assertLess(left["texts"], 700)

    def test_each_row_is_checked_alone(self):
        taken, refused = self.merge(
            (["name", "天海春香", "idol"], "Haruka Amami"),
            (["name", "如月千早", "idol"], "Chihaya Kisaragy"),
            (["core", "{n}分前"], "{n} minutes ago"),
            (["core", "たった今"], "たった今"),
            (["ui", "common", "no_such_key"], "x"))
        self.assertEqual(taken, 2)
        self.assertEqual(sorted(json.loads(k)[1] for k in refused), ["たった今", "如月千早"])
        self.assertEqual([r.to for r in names.load_tables(self.root, "en", [])], ["Haruka Amami"])
        self.assertEqual(core_strings.read_table(self.root, "en"), [["{n}分前", "{n} minutes ago", ""]])

    def test_refused_rows_come_back_with_the_reason(self):
        translate.export(translate.Tables(self.root, "en"), self.folder, "people")
        with open(os.path.join(self.folder, "people-001.refs.json"), encoding="utf-8") as f:
            number = next(iter(json.load(f)))
        with open(os.path.join(self.folder, "people-001.out.json"), "w", encoding="utf-8") as f:
            json.dump({number: "Zzz"}, f)
        translate.take(self.root, "en", self.folder)
        translate.export(translate.Tables(self.root, "en"), self.folder, "people")
        with open(os.path.join(self.folder, "people-001.md"), encoding="utf-8") as f:
            self.assertIn("前回落ちた理由", f.read())

    def test_words_already_decided_are_given(self):
        self.merge((["name", "天海春香", "idol"], "Haruka Amami"), (["terms", "ライブ"], "concert"))
        batch = [translate.Item("core", ("core", "x"), "天海春香のライブ", {})]
        self.assertEqual(dict(translate.related(translate.Tables(self.root, "en"), batch)),
                         {"ライブ": "concert", "天海春香": "Haruka Amami"})


if __name__ == "__main__":
    unittest.main()
