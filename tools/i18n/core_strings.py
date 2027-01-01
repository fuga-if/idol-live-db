#!/usr/bin/env python3
"""imas-core が作る文言の訳 (i18n/core/<言語>.tsv) を検査する。

    python3 tools/i18n/core_strings.py check     誤りがあれば 1 で終わる
    python3 tools/i18n/core_strings.py sort      表を原文の順に並べ直す (重なりは 1 行にする)

見るもの:
- `tr("…")`・`trf("…"` に書いた文言が表にあるか
- 表の原文が、いまも imas-core のコードにあるか (無くなった訳を残さない)
- 穴 (`{名前}`) が原文と訳でそろっているか
- 訳に日本語が残っていないか (漢字を使う言語では仮名だけ)
"""

import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import languages  # noqa: E402
import leftover  # noqa: E402
import model  # noqa: E402
import source_json  # noqa: E402

REPO = leftover.REPO
FOLDER = "i18n/core"
SOURCE = "imas-core/src"
# 穴。訳の側は形を付けてよい ({n:song|songs}・{m:month}。コアの `fill` が読む)
HOLE = re.compile(r"\{(\w+)(?::[^{}]*)?\}")
CALL = re.compile(r"\btrf?\(\s*$")


def header(lang):
    return "ja\t%s\tnote" % lang


def table_path(lang):
    return "%s/%s.tsv" % (FOLDER, lang)


def tables(root):
    return sorted(os.path.basename(p)[:-4] for p in glob.glob(os.path.join(root, FOLDER, "*.tsv")))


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


def read_table(root, lang):
    rel = table_path(lang)
    with open(os.path.join(root, rel), encoding="utf-8") as f:
        lines = f.read().split("\n")
    if lines[0] != header(lang):
        raise SystemExit("✗ %s: 1 行目は「%s」にする" % (rel, header(lang).replace("\t", "⇥")))
    return [line.split("\t") for line in lines[1:] if line]


def write_table(root, lang, rows):
    """rows ([原文, 訳, メモ]) を原文の順に書く。重なりは後ろのものを残す。"""
    path = os.path.join(root, table_path(lang))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    unique = {r[0]: r for r in rows}
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(header(lang) + "\n" + "".join("\t".join((list(r) + ["", ""])[:3]) + "\n" for _, r in sorted(unique.items())))


def problems(rows, called, every, lang, missing=True):
    """missing が False なら、表に無い文言は数えない (まだビルドに入れない言語の途中の表)。"""
    rel, language = table_path(lang), languages.get(lang)
    out, seen = [], set()
    for row in rows:
        if len(row) < 2 or not row[0] or not row[1]:
            out.append("%s: 原文か訳が空: %r" % (rel, row))
            continue
        ja, to = row[0], row[1]
        if ja in seen:
            out.append("%s: 同じ原文が 2 行ある: %s" % (rel, ja))
        seen.add(ja)
        if ja not in every:
            out.append("%s: コードに無い原文: %s" % (rel, ja))
        if set(HOLE.findall(ja)) != set(HOLE.findall(to)):
            out.append("%s: 穴がそろっていない: %s / %s" % (rel, ja, to))
        if language.leftover.search(to) and "残す" not in "".join(row[2:]):
            out.append("%s: 訳に日本語が残っている: %s" % (rel, to))
    for ja, where in sorted(called.items()) if missing else ():
        if leftover.JA.search(ja) and ja not in seen:
            out.append("%s: 訳の表に無い: %s" % (where, ja))
    return out


def main(argv):
    command = argv[0] if argv else "check"
    if command == "sort":
        for lang in tables(REPO):
            write_table(REPO, lang, read_table(REPO, lang))
        return 0
    called, every = source_literals(REPO)
    built = model.build_config(model.CONFIG_PATH, source_json.load_json(REPO, model.CONFIG_PATH), []).built_languages()
    bad = 0
    for lang in tables(REPO):
        rows = read_table(REPO, lang)
        found = problems(rows, called, every, lang, missing=lang in built)
        bad += len(found)
        for p in found:
            print("✗ " + p)
        print("%s %s: %d 件" % ("✗" if found else "✓", table_path(lang), len(rows)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
