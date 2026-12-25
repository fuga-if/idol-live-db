#!/usr/bin/env python3
"""imas-core が作る文言の訳 (i18n/core/<言語>.tsv) を検査する。

    python3 tools/i18n/core_strings.py check     誤りがあれば 1 で終わる
    python3 tools/i18n/core_strings.py sort      表を原文の順に並べ直す (重なりは 1 行にする)

見るもの:
- `tr("…")`・`trf("…"` に書いた文言が表にあるか
- 表の原文が、いまも imas-core のコードにあるか (無くなった訳を残さない)
- 穴 (`{名前}`) が原文と訳でそろっているか
- 訳に仮名が残っていないか
"""

import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import leftover  # noqa: E402

REPO = leftover.REPO
TABLES = {"ko": "i18n/core/ko.tsv"}
SOURCE = "imas-core/src"
HEADER = "ja\tko\tnote"
HOLE = re.compile(r"\{\w+\}")
KANA = re.compile("[ぁ-ゖァ-ヺ]")
CALL = re.compile(r"\btrf?\(\s*$")


def unescape(literal):
    return literal[1:-1].replace('\\"', '"')


def source_literals(root):
    """(呼び出しに直に書いた文言 {文言: 場所}, コードにある文言すべて)"""
    called, every = {}, set()
    for folder, dirs, files in os.walk(os.path.join(root, SOURCE)):
        dirs.sort()
        for name in sorted(files):
            if not name.endswith(".rs") or name == "display_language.rs":
                continue
            path = os.path.join(folder, name)
            with open(path, encoding="utf-8") as f:
                text = leftover.strip_tests(f.read(), "rs")
            for line, body, before in leftover.literals(text, "rs"):
                if not body.startswith('"'):
                    continue
                every.add(unescape(body))
                if CALL.search(before):
                    called.setdefault(unescape(body), "%s:%d" % (os.path.relpath(path, root), line))
    return called, every


def read_table(root, rel):
    with open(os.path.join(root, rel), encoding="utf-8") as f:
        lines = f.read().split("\n")
    if lines[0] != HEADER:
        raise SystemExit("✗ %s: 1 行目は「%s」にする" % (rel, HEADER.replace("\t", "⇥")))
    return [line.split("\t") for line in lines[1:] if line]


def problems(rows, called, every, rel):
    out, seen = [], set()
    for row in rows:
        if len(row) < 2 or not row[0] or not row[1]:
            out.append("%s: 原文か訳が空: %r" % (rel, row))
            continue
        ja, ko = row[0], row[1]
        if ja in seen:
            out.append("%s: 同じ原文が 2 行ある: %s" % (rel, ja))
        seen.add(ja)
        if ja not in every:
            out.append("%s: コードに無い原文: %s" % (rel, ja))
        if set(HOLE.findall(ja)) != set(HOLE.findall(ko)):
            out.append("%s: 穴がそろっていない: %s / %s" % (rel, ja, ko))
        if KANA.search(ko) and "残す" not in "".join(row[2:]):
            out.append("%s: 訳に仮名が残っている: %s" % (rel, ko))
    for ja, where in sorted(called.items()):
        if leftover.JA.search(ja) and ja not in seen:
            out.append("%s: 訳の表に無い: %s" % (where, ja))
    return out


def main(argv):
    command = argv[0] if argv else "check"
    if command == "sort":
        for rel in TABLES.values():
            rows = {r[0]: r for r in read_table(REPO, rel)}
            with open(os.path.join(REPO, rel), "w", encoding="utf-8") as f:
                f.write(HEADER + "\n" + "".join("\t".join((r + ["", ""])[:3]) + "\n" for _, r in sorted(rows.items())))
        return 0
    called, every = source_literals(REPO)
    bad = 0
    for rel in TABLES.values():
        rows = read_table(REPO, rel)
        found = problems(rows, called, every, rel)
        bad += len(found)
        for p in found:
            print("✗ " + p)
        print("%s %s: %d 件" % ("✗" if found else "✓", rel, len(rows)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
