#!/usr/bin/env python3
"""データの名前 (アイドル・声優・ユニット・曲・ライブなど) の訳の表を調べる。

    python3 tools/i18n/names.py check              表の検査 (CI)
    python3 tools/i18n/names.py stats              種類ごとの、訳のある数・無い数
    python3 tools/i18n/names.py missing song       訳の無い名前と読み (TSV)

表は i18n/names/<言語>/<種類>.tsv。列は 原文・訳・状態・読み・メモ。原文は db/master.sql の
表記と 1 文字も違わないこと (アプリはこの文字列で引く)。

止める (✗) もの:
  - 訳が空、訳に日本語が残っている、同じ原文が 2 行ある
  - 種類が違っても、同じ原文の訳が食い違う
  - 人名の訳が読みと合わない (外国の名前など、読みの写しで書かないものは状態の後ろに `!` を付ける)
  - 原文にある数字・英字が訳から落ちている
  - 曲名やユニット名の中に出てくるアイドルの名前が、アイドルの表と違う書き方になっている
知らせるだけ (⚠) のもの: DB に無い原文 (名前が変わった・消えた)、訳がまだ無い名前の数。
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import re
import sqlite3
import sys
import unicodedata
from collections import OrderedDict, namedtuple

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import en_reading  # noqa: E402
import ko_reading  # noqa: E402
import languages  # noqa: E402

REPO = os.path.dirname(os.path.dirname(HERE))
MASTER = "db/master.sql"
FOLDER = "i18n/names"
READINGS = {"ko": ko_reading, "en": en_reading}  # 読みと照らせる言語
STATES = ("draft", "checked", "official")

JA = re.compile("[ぁ-ゖァ-ヺー一-鿿々]")

# 種類 → (名前と読みを出す SQL, 読みと照らすか)
KINDS = OrderedDict([
    ("idol", ("SELECT name, name_kana FROM idols", True)),
    ("cast", ("SELECT DISTINCT name, NULL FROM idol_voice_actors", True)),
    ("brand", ("SELECT short_name, NULL FROM brands UNION SELECT name, NULL FROM brands", False)),
    ("unit", ("SELECT name, name_kana FROM units", False)),
    ("song", ("SELECT title, title_kana FROM songs", False)),
    ("event", ("SELECT name, name_kana FROM events", False)),
    ("show", ("SELECT DISTINCT name, NULL FROM shows", False)),
    ("venue", ("SELECT name, name_kana FROM venues", False)),
    # 公演の会場欄の生文字列 (「千葉・幕張メッセ国際展示場」)・ホール・改名前の名前・都道府県
    ("place", ("SELECT DISTINCT venue, NULL FROM shows WHERE venue NOT IN (SELECT name FROM venues)"
               " UNION SELECT DISTINCT name, NULL FROM venue_halls"
               " UNION SELECT name, NULL FROM venue_names WHERE name NOT IN (SELECT name FROM venues)"
               " UNION SELECT DISTINCT prefecture, NULL FROM venues WHERE prefecture IS NOT NULL", False)),
    ("creator", ("SELECT name, name_kana FROM creators", True)),
    ("costume", ("SELECT name, name_kana FROM costumes", False)),
    ("ticket", ("SELECT name, NULL FROM ticket_sales UNION SELECT name, NULL FROM show_tickets", False)),
    # 一人称・呼び方とその場面 (data/personas)
    ("call", ("SELECT text, min(name_kana) FROM persona_calls LEFT JOIN idols ON id = target GROUP BY text", False)),
    # 名前ではないデータの文: プロフィールの値と紹介文・記念日・事務員・曲とセトリの注記・髪型 (1 つずつ)
    ("profile", (" UNION ".join("SELECT DISTINCT %s, NULL FROM %s WHERE %s IS NOT NULL" % (c, t, c) for t, c in (
        ("idols", "birth_place"), ("idols", "constellation"), ("idols", "blood_type"), ("idols", "hobbies"),
        ("idols", "talents"), ("idols", "description"), ("anniversaries", "label"), ("staff", "name"),
        ("idol_facets", "value"),
        ("songs", "note"), ("songs", "first_appearance_note"), ("setlist_items", "notes"),
        ("staff", "role"), ("persona_notes", "text"),
        ("idol_hairstyles", "label"), ("idol_hairstyles", "styles"), ("idol_hairstyles", "accessories"))), False)),
])

Row = namedtuple("Row", "path line kind ja to state kana note loan")


def header(lang):
    return ("ja", lang, "state", "kana", "note")


def table_path(lang, kind):
    return "%s/%s/%s.tsv" % (FOLDER, lang, kind)


def write_table(root, lang, kind, rows):
    """rows を原文の順に並べて書く (同じ中身なら、いつも同じファイルになる)。"""
    path = os.path.join(root, table_path(lang, kind))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\t".join(header(lang)) + "\n")
        for r in sorted(rows, key=lambda r: r.ja):
            f.write("\t".join((r.ja, r.to, r.state + ("!" if r.loan else ""), r.kana, r.note)) + "\n")


def needs_translation(text):
    return bool(text) and bool(JA.search(text))


def _forms(value):
    """一人称・呼び方の値 (文字列 / 配列 / {form, scene}) に出てくる文字列。"""
    if isinstance(value, str):
        return [value.strip()]
    if isinstance(value, dict):
        return [str(v).strip() for v in (value.get("form"), value.get("scene")) if v]
    return [text for v in value or () for text in _forms(v)]


def _load_personas(root, db):
    db.execute("CREATE TABLE persona_calls (text, target)")
    db.execute("CREATE TABLE persona_notes (text)")
    for path in sorted(glob.glob(os.path.join(root, "data/personas/*.json"))):
        with open(path, encoding="utf-8") as f:
            for row in json.load(f):
                calls = _forms(row.get("called")) + _forms(row.get("first_person")) + _forms(row.get("producer_call"))
                db.executemany("INSERT INTO persona_calls VALUES (?, ?)", [(c, row.get("to")) for c in calls if c])
                if (row.get("tone_notes") or "").strip():
                    db.execute("INSERT INTO persona_notes VALUES (?)", (row["tone_notes"].strip(),))


def load_master(root):
    """{種類: {原文: 読み}}。日本語を含まない名前は訳さなくてよいので入れない。"""
    db = sqlite3.connect(":memory:")
    with open(os.path.join(root, MASTER), encoding="utf-8") as f:
        db.executescript(f.read())
    _load_personas(root, db)
    result = OrderedDict()
    for kind, (sql, _) in KINDS.items():
        names = result[kind] = OrderedDict()
        for ja, kana in db.execute(sql):
            if needs_translation(ja):
                names.setdefault(ja, kana or "")
    db.close()
    return result


def load_tables(root, lang, problems):
    rows = []
    for path in sorted(glob.glob(os.path.join(root, FOLDER, lang, "*.tsv"))):
        rel = os.path.relpath(path, root).replace(os.sep, "/")
        kind = os.path.basename(path)[:-4]
        if kind not in KINDS:
            problems.append((rel, 1, "知らない種類 (%s のどれか)" % "・".join(KINDS)))
            continue
        with open(path, encoding="utf-8", newline="") as f:
            lines = f.read().split("\n")
        if tuple(lines[0].split("\t")) != header(lang):
            problems.append((rel, 1, "1 行目は %s" % "\\t".join(header(lang))))
            continue
        for number, line in enumerate(lines[1:], 2):
            if not line:
                continue
            cells = line.split("\t")
            if len(cells) != len(header(lang)):
                problems.append((rel, number, "列が %d 個 (%d 個のはず)" % (len(cells), len(header(lang)))))
                continue
            ja, to, state, kana, note = cells
            rows.append(Row(rel, number, kind, ja, to, state.rstrip("!"), kana, note, state.endswith("!")))
    return rows


def _tokens(text):
    """訳にもそのまま残るはずの、数字と 2 文字以上の英字。"""
    text = unicodedata.normalize("NFKC", text)
    return re.findall(r"\d+|[A-Za-z]{2,}", text)


def check_rows(rows, master, lang="ko"):
    language, reading = languages.get(lang), READINGS.get(lang)
    problems, warnings = [], []
    seen, by_ja = {}, {}
    idols = {r.ja: r.to for r in rows if r.kind == "idol" and len(r.ja) >= 3}
    for r in rows:
        def bad(message, r=r):
            problems.append((r.path, r.line, "%s → %s: %s" % (r.ja, r.to or "(空)", message)))
        if r.state not in STATES:
            bad("状態は %s のどれか" % "・".join(STATES))
        if (r.kind, r.ja) in seen:
            bad("同じ原文が %d 行目にもある" % seen[(r.kind, r.ja)])
            continue
        seen[(r.kind, r.ja)] = r.line
        if not r.to.strip() or r.to != r.to.strip():
            bad("訳が空か、前後に空白がある")
            continue
        if language.leftover.search(r.to):
            bad("訳に日本語が残っている")
        # 呼び方は、同じ字の曲名と読みが違うことがある (光 は 히카루 と 빛)
        other = r if r.kind == "call" else by_ja.setdefault(r.ja, r)
        if other.to != r.to:
            bad("%s では %s になっている" % (other.path, other.to))
        known = master.get(r.kind, {})
        if r.ja not in known:
            warnings.append((r.path, r.line, "%s: DB に無い名前" % r.ja))
        if reading and KINDS[r.kind][1] and not r.loan:
            kana = r.kana or known.get(r.ja, "")
            if not kana:
                bad("読みが無くて照らせない (読みの列に書く)")
            elif not reading.matches(kana, r.to):
                bad("読み「%s」と合わない (普通の書き方は %s)" % (kana, reading.safe_draft(kana)))
        # 外国の名前や造語は、数字や英字ごと書き換えることがある
        if not r.loan:
            left = _tokens(r.to)
            for token in _tokens(r.ja):
                if token in left:
                    left.remove(token)
                else:
                    bad("原文の「%s」が訳に無い" % token)
        if r.kind != "idol":
            for name, to in idols.items():
                if contains_name(r.ja, name) and to.replace(" ", "") not in r.to.replace(" ", ""):
                    bad("%s は %s と書く" % (name, to))
    return problems, warnings


def contains_name(text, name):
    """片仮名だけの短い名前は、長い言葉の一部 (ライラ と ライラック) を数えない。"""
    if re.fullmatch("[ァ-ヺー]+", name):
        return re.search("(?<![ァ-ヺー])%s(?![ァ-ヺー])" % re.escape(name), text) is not None
    return name in text


def coverage(rows, master):
    have = {}
    for r in rows:
        have.setdefault(r.kind, set()).add(r.ja)
    return [(kind, len(names), sum(1 for n in names if n in have.get(kind, ())))
            for kind, names in master.items()]


def language_folders(root):
    base = os.path.join(root, FOLDER)
    return sorted(d for d in os.listdir(base) if os.path.isdir(os.path.join(base, d))) if os.path.isdir(base) else []


def cmd_check(root):
    master, failed = load_master(root), 0
    for lang in language_folders(root):
        problems = []
        rows = load_tables(root, lang, problems)
        more, warnings = check_rows(rows, master, lang)
        problems += more
        for path, line, message in warnings:
            print("⚠ %s:%d: %s" % (path, line, message))
        for path, line, message in problems:
            print("✗ %s:%d: %s" % (path, line, message))
            if os.environ.get("GITHUB_ACTIONS"):
                print("::error file=%s,line=%d::%s" % (path, line, message))
        failed += len(problems)
        print("%s %s: %d 行。誤り %d 件、知らせ %d 件" % ("✗" if problems else "✓", lang, len(rows), len(problems), len(warnings)))
        print(stats_text(lang, rows, master))
    return 1 if failed else 0


def stats_text(lang, rows, master):
    lines = ["", "| %s | 訳がある | 全部 | 残り |" % lang, "|---|---:|---:|---:|"]
    for kind, total, done in coverage(rows, master):
        lines.append("| %s | %d | %d | %d |" % (kind, done, total, total - done))
    return "\n".join(lines)


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("command", choices=["check", "stats", "missing"])
    p.add_argument("kind", nargs="?", choices=list(KINDS))
    p.add_argument("--lang", default="ko")
    p.add_argument("--root", default=REPO)
    a = p.parse_args(argv)
    if a.command == "check":
        return cmd_check(a.root)
    master = load_master(a.root)
    rows = load_tables(a.root, a.lang, [])
    if a.command == "stats":
        print(stats_text(a.lang, rows, master))
        return 0
    have = set((r.kind, r.ja) for r in rows)
    for kind, names in master.items():
        if a.kind in (None, kind):
            for ja, kana in names.items():
                if (kind, ja) not in have:
                    print("%s\t%s\t%s" % (kind, ja, kana))
    return 0


if __name__ == "__main__":
    sys.exit(main())
