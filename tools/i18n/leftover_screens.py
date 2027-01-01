#!/usr/bin/env python3
"""全画面を開く検査 (LanguageLeftoverUITests) のログを、画面ごとの表にする。

    python3 tools/i18n/leftover_screens.py <xcodebuild のログ>

画面に出ていた日本語を、データの名前 (db/master.sql に在る) とアプリの文言に分ける。
"""

from __future__ import annotations

import os
import sys
from collections import OrderedDict

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import names  # noqa: E402


def parse(lines):
    """(見た画面, {画面: [文字]})"""
    seen, left = OrderedDict(), OrderedDict()
    for line in lines:
        cells = line.rstrip("\n").split("\t")
        if cells[0].endswith("LANG-SEEN") and len(cells) == 2:
            seen.setdefault(cells[1])
        elif cells[0].endswith("LANG-LEFT") and len(cells) == 3:
            texts = left.setdefault(cells[1], [])
            if cells[2] not in texts:
                texts.append(cells[2])
    return list(seen), left


def split_names(texts, known):
    """名前そのもの、または名前が文字の半分を超えて占めるものを、データとして分ける。"""
    wording, data = [], []
    for text in texts:
        bare = text.strip()
        hit = bare in known or any(len(part) >= 2 and part in known for part in bare.replace("、", ",").split(","))
        (data if hit else wording).append(text)
    return wording, data


def report(seen, left, known):
    out = ["| 画面 | 文言 | 名前 |", "|---|---:|---:|"]
    detail = []
    for screen in seen:
        wording, data = split_names(left.get(screen, []), known)
        out.append("| %s | %d | %d |" % (screen, len(wording), len(data)))
        if wording:
            detail.append("【%s】 %s" % (screen, " ／ ".join(wording)))
    return "\n".join(out), "\n".join(detail)


def main(argv):
    with open(argv[1], encoding="utf-8", errors="replace") as f:
        seen, left = parse(f)
    known = set()
    for table in names.load_master(names.REPO).values():
        known.update(table)
    table, detail = report(seen, left, known)
    print(table)
    print()
    print(detail)
    if os.environ.get("GITHUB_ACTIONS"):
        for title, text in (("韓国語の画面に残る日本語 (数)", table), ("韓国語の画面に残る日本語 (文言)", detail)):
            text = text.encode("utf-8")[:60000].decode("utf-8", "ignore")
            print("::notice title=%s::%s" % (title, text.replace("%", "%25").replace("\n", "%0A")))
    return 0 if seen else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
