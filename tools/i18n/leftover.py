#!/usr/bin/env python3
"""カタログへ移していない日本語 (= 韓国語の画面に日本語のまま出る文言) を、コードから洗い出す。

    python3 tools/i18n/leftover.py                 画面のまとまりごとの残り
    python3 tools/i18n/leftover.py --list Units    パスにその語を含むファイルの、残っている文言
    python3 tools/i18n/leftover.py check           移し終えたファイルに日本語が戻っていないか (CI)
    python3 tools/i18n/leftover.py check --update  移し終えたファイルを i18n/leftover_done.txt に足す

見るのは iOS と Android の画面のコードと、画面に出る文言を作る imas-core。コメント・プレビュー・
テスト・`#if DEBUG`・ログの文は数えない。保存・送信・突き合わせに使う値など、訳さないと決めた文字列は
i18n/leftover_keep.tsv に理由と一緒に書く。データ (アイドル名・曲名) は names.py が見る。
シミュレータを使わないので、全画面を数秒で見られる。実際の画面に何が出るかは、画面を開く検査
(ImasLiveDBUITests/LanguageLeftoverUITests.swift) が見る。

落とすのは「i18n/leftover_done.txt に載ったファイル」に日本語が増えたときだけ。まだ移していない
ファイルや新しい画面は、残りとして数えるだけで止めない。
"""

from __future__ import annotations

import argparse
import os
import re
import sys
from collections import OrderedDict

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DONE = "i18n/leftover_done.txt"
KEEP = "i18n/leftover_keep.tsv"
JA = re.compile("[ぁ-ゖァ-ヺ一-鿿々]")

ANDROID = "ImasLiveDB-Android/app/src/main/kotlin/com/fugaif/imaslivedb"
ROOTS = (
    ("iOS", "ImasLiveDB", ".swift"),
    ("iOS", "ImasLiveDBWidget", ".swift"),
    ("Android", ANDROID, ".kt"),
    ("core", "imas-core/src/domain", ".rs"),
)
# 使う人の画面に出ないもの: 生成物・部品の見本・プレビュー用・管理者だけの画面
SKIP = re.compile(r"/[Gg]enerated/|/DesignSystem/Catalog/|DesignCatalog|PreviewHarness|/Admin/|/admin/|SearchOnDeviceAI|/Previews?/")
LOG = re.compile(r"\.expect\s*\($|(?<![.\w])(print|debugPrint|NSLog|fatalError|assertionFailure|preconditionFailure|assert|precondition"
                 r"|Log\.[a-z]+|require|check|error|panic!|expect|debug_assert!|assert_eq!|assert!)\s*\($")
LOGGER = re.compile(r"\b(logger|log|Logger\([^)]*\)|Self\.log|Self\.logger)\.[a-z]+\($")


def literals(source, lang):
    """(行番号, 中身) を順に返す。コメントは飛ばし、文字列の中の式 (\\(…)・${…}) は中身に含める。"""
    out, i, n, line = [], 0, len(source), 1
    nested_comments = lang in ("swift", "kt", "rs")
    while i < n:
        c = source[i]
        two = source[i:i + 2]
        if two == "//":
            j = source.find("\n", i)
            i = n if j < 0 else j
            continue
        if two == "/*":
            depth, i = 1, i + 2
            while i < n and depth:
                if source[i:i + 2] == "*/":
                    depth, i = depth - 1, i + 2
                elif nested_comments and source[i:i + 2] == "/*":
                    depth, i = depth + 1, i + 2
                else:
                    line += source[i] == "\n"
                    i += 1
            continue
        if c == "\n":
            line += 1
            i += 1
            continue
        if c == "'" and lang in ("kt", "rs"):
            m = re.compile(r"'(\\.[^']*|[^'\\])'").match(source, i)
            i = m.end() if m else i + 1
            continue
        if c == '"':
            j = _end_of_string(source, i, lang)
            body = source[i:j]
            before = source[max(0, i - 60):i].rstrip()
            out.append((line, body, before))
            line += body.count("\n")
            i = j
            continue
        i += 1
    return out


def _end_of_string(s, i, lang):
    n = len(s)
    hashes = 0
    k = i - 1
    while k >= 0 and s[k] == "#":
        hashes, k = hashes + 1, k - 1
    if lang == "rs" and (hashes or (k >= 0 and s[k] == "r")) and k >= 0 and s[k] == "r":
        end = s.find('"' + "#" * hashes, i + 1)
        return n if end < 0 else end + 1 + hashes
    triple = lang != "rs" and s[i:i + 3] == '"""'
    close = ('"""' if triple else '"') + "#" * (hashes if lang == "swift" else 0)
    j = i + (3 if triple else 1)
    while j < n:
        if s.startswith(close, j):
            return j + len(close)
        if s[j] == "\\" and not (triple and lang == "kt"):
            if lang == "swift" and s[j + 1:j + 2] == "(":
                j = _end_of_expr(s, j + 2, lang, "(", ")")
                continue
            j += 2
            continue
        if lang == "kt" and s.startswith("${", j):
            j = _end_of_expr(s, j + 2, lang, "{", "}")
            continue
        if s[j] == "\n" and not triple and lang != "rs":
            return j  # 閉じていない (正規表現の中の引用符など)
        j += 1
    return n


def _end_of_expr(s, j, lang, opener, closer):
    depth = 1
    while j < len(s) and depth:
        if s[j] == '"':
            j = _end_of_string(s, j, lang)
            continue
        depth += (s[j] == opener) - (s[j] == closer)
        j += 1
    return j


DEBUG = re.compile(r"^[ \t]*#if DEBUG\b[^\n]*\n(.*?)^[ \t]*#(?:else|elseif|endif)\b", re.S | re.M)


def strip_debug(source):
    """Swift の `#if DEBUG` の中 (出荷しないコード) を空白にする。中に別の #if があるまとまりは数える側に残す。"""
    def blank(m):
        return m.group(0) if "#if" in m.group(1) else re.sub(r"[^\n#]", " ", m.group(0)[:-1]) + m.group(0)[-1]
    return DEBUG.sub(blank, source)


def strip_tests(source, lang):
    """プレビューとテストのまとまりを空白にする (行番号は保つ)。"""
    starts = {"swift": r"#Preview\b|struct \w+: *PreviewProvider", "rs": r"#\[cfg\(test\)\]",
              "kt": r"@Preview\b"}[lang]
    pos = 0
    rx = re.compile(starts)
    while True:
        m = rx.search(source, pos)
        if not m:
            return source
        brace = source.find("{", m.end())
        if brace < 0:
            return source
        end = _end_of_expr(source, brace + 1, lang, "{", "}")
        block = source[m.start():end]
        source = source[:m.start()] + re.sub(r"[^\n]", " ", block) + source[end:]
        pos = end


def scan_text(source, lang):
    found = []
    if lang == "swift":
        source = strip_debug(source)
    for line, body, before in literals(strip_tests(source, lang), lang):
        if JA.search(body) and not LOG.search(before) and not LOGGER.search(before):
            found.append((line, body))
    return found


def read_keep(root):
    """訳さないと決めた文字列。{パス: {文字列, …}}。文字列が * なら、そのファイルの全部。"""
    path = os.path.join(root, KEEP)
    keep = {}
    if os.path.isfile(path):
        with open(path, encoding="utf-8") as f:
            for row in f:
                if row.strip() and not row.startswith("#"):
                    rel, text = row.rstrip("\n").split("\t")[:2]
                    keep.setdefault(rel, set()).add(text)
    return keep


def read_core_table(root):
    """訳の表 (i18n/core/ko.tsv) にある、コアの文言。"""
    path = os.path.join(root, "i18n/core/ko.tsv")
    if not os.path.isfile(path):
        return set()
    with open(path, encoding="utf-8") as f:
        return set(row.split("\t", 1)[0] for row in f)


def scan(root):
    """{相対パス: [(行, 文字列)]}。日本語が無いファイルも空の表で入れる。"""
    result = OrderedDict()
    keep = read_keep(root)
    core = read_core_table(root)
    for _, base, ext in ROOTS:
        for folder, dirs, files in sorted(os.walk(os.path.join(root, base))):
            dirs.sort()
            for name in sorted(files):
                path = os.path.join(folder, name)
                rel = os.path.relpath(path, root).replace(os.sep, "/")
                if not name.endswith(ext) or SKIP.search("/" + rel):
                    continue
                with open(path, encoding="utf-8") as f:
                    kept = keep.get(rel, ())
                    result[rel] = [] if "*" in kept else [
                        (line, body) for line, body in scan_text(f.read(), ext[1:]) if body.strip('"') not in kept
                        and not (ext == ".rs" and body.strip('"') in core)]
    return result


def uses_catalog(root, rel):
    with open(os.path.join(root, rel), encoding="utf-8") as f:
        return "L10n." in f.read()


def group_of(rel):
    if rel.startswith("imas-core/"):
        return "core", "imas-core"
    if rel.startswith(ANDROID):
        return "Android", rel[len(ANDROID) + 1:].rsplit("/", 1)[0]
    parts = rel.split("/")
    if parts[0] == "ImasLiveDBWidget":
        return "iOS", "Widget"
    return "iOS", "/".join(parts[1:3]) if len(parts) > 3 else parts[1]


def read_done(root):
    path = os.path.join(root, DONE)
    if not os.path.isfile(path):
        return []
    with open(path, encoding="utf-8") as f:
        return [x.strip() for x in f if x.strip() and not x.startswith("#")]


def report(found):
    groups = OrderedDict()
    for rel, hits in found.items():
        g = groups.setdefault(group_of(rel), [0, 0])
        g[0] += len(hits)
        g[1] += bool(hits)
    lines = ["| | 画面のまとまり | 残っている文言 | ファイル |", "|---|---|---:|---:|"]
    totals = OrderedDict()
    for (platform, name), (count, files) in sorted(groups.items(), key=lambda x: (x[0][0], -x[1][0])):
        totals[platform] = totals.get(platform, 0) + count
        if count:
            lines.append("| %s | %s | %d | %d |" % (platform, name, count, files))
    lines.append("")
    lines.append("残り: " + "、".join("%s %d 件" % kv for kv in totals.items()))
    return "\n".join(lines)


def check(root, found, update):
    done = read_done(root)
    if update:
        now = sorted(set(d for d in done if d in found and not found[d])
                     | set(rel for rel, hits in found.items() if not hits and uses_catalog(root, rel)))
        with open(os.path.join(root, DONE), "w", encoding="utf-8") as f:
            f.write("# 文言をカタログへ移し終えたファイル。日本語をコードに書き足すと CI (i18n-guard) が落ちる。\n"
                    "# 足すときは python3 tools/i18n/leftover.py check --update\n")
            f.write("".join(x + "\n" for x in now))
        print("✓ %s: %d ファイル" % (DONE, len(now)))
        return 0
    bad = 0
    for rel in done:
        for line, body in found.get(rel, []):
            bad += 1
            text = " ".join(body.split())[:80]
            print("✗ %s:%d: 日本語がコードに直に書かれている: %s" % (rel, line, text))
            if os.environ.get("GITHUB_ACTIONS"):
                print("::error file=%s,line=%d::日本語がコードに直に書かれている。i18n/catalog に足して L10n から引く" % (rel, line))
    if bad:
        print("\nこのファイルは文言をカタログへ移し終えている。足し方は i18n/README.md "
              "(python3 tools/i18n/i18n.py add <名前空間> <キー> \"日本語\")")
        return 1
    print("✓ 移し終えた %d ファイルに、直書きの日本語は無い" % len(done))
    return 0


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("command", nargs="?", default="report", choices=["report", "check"])
    p.add_argument("--list", metavar="語", help="パスにこの語を含むファイルの残りを 1 件ずつ出す")
    p.add_argument("--update", action="store_true")
    p.add_argument("--root", default=REPO)
    a = p.parse_args(argv)
    found = scan(a.root)
    if a.command == "check":
        return check(a.root, found, a.update)
    if a.list:
        for rel, hits in found.items():
            if a.list in rel:
                for line, body in hits:
                    print("%s:%d\t%s" % (rel, line, " ".join(body.split())))
        return 0
    print(report(found))
    return 0


if __name__ == "__main__":
    sys.exit(main())
