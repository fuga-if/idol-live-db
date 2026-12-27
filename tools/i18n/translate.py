#!/usr/bin/env python3
"""訳の無い文言と名前を、言語ごとにまとめて訳す。

    python3 tools/i18n/translate.py status en              種類ごとの、訳のある数・残り
    python3 tools/i18n/translate.py start en               空の表を用意する (初めての言語だけ)
    python3 tools/i18n/translate.py run en --command "claude -p"
                                                           残りを全部訳す (書き出し → 訳 → 取り込みを最後までくり返す)
    python3 tools/i18n/translate.py export en              訳す束を書き出すだけ (人や別の道具に渡すとき)
    python3 tools/i18n/translate.py import en              戻ってきた訳を取り込むだけ

対象は 用語集 (i18n/glossary.json)・画面の文言 (i18n/catalog)・コアの文言 (i18n/core)・
名前とデータの文 (i18n/names) の全部。用語と人の名前を先に訳し、あとの束にはその束に出てくる
用語と名前の訳を付けるので、同じ言葉は同じ訳になる。

束は 1 つが 1 ファイル (<束>.md) で、決まりも中に入っている。訳した結果は <束>.out.json に
`{"番号": "訳"}` で置く。取り込みは 1 件ずつ検査し、通ったものだけを表へ書く。落ちたものは残り、
次の束に落ちた理由を付けて出し直す。何度流しても、訳のあるものには触らない。

言語を足すときに要るもの: i18n/config.json (planned でよい)・tools/i18n/languages.py・cldr.py。
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import shlex
import subprocess
import sys
from collections import OrderedDict, namedtuple
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import cldr  # noqa: E402
import core_strings  # noqa: E402
import i18n  # noqa: E402
import languages  # noqa: E402
import leftover  # noqa: E402
import model  # noqa: E402
import names  # noqa: E402
import source_json  # noqa: E402
import translation_doc  # noqa: E402
import validate  # noqa: E402

REPO = i18n.REPO
STAGES = OrderedDict([
    ("terms", "用語集"),
    ("people", "人の名前"),
    ("names", "ユニット・曲・ライブ・会場などの名前"),
    ("texts", "画面とコアの文言・データの文"),
])
PEOPLE = ("idol", "cast")
TEXTS = ("profile",)
MAX_ITEMS, MAX_CHARS = 120, 6000

# ref は書き戻す先。("terms", 原文) / ("name", 原文, 種類…) / ("ui", 名前空間, キー) / ("core", 原文)
Item = namedtuple("Item", "group ref ja extra")


# ---------------------------------------------------------------- 読む

class Tables:
    """1 つの言語の、いまの訳の全部。"""

    def __init__(self, root, lang):
        self.root, self.lang = root, lang
        problems = []
        self.raw = source_json.load_repo(root, problems)
        self.catalog = model.build(self.raw, problems)
        if self.catalog is None or lang not in self.catalog.config.others():
            raise SystemExit("✗ %s が %s に無い" % (lang, model.CONFIG_PATH))
        self.master = names.load_master(root)
        self.names = names.load_tables(root, lang, [])
        self.called, self.every = core_strings.source_literals(root)
        path = os.path.join(root, core_strings.table_path(lang))
        self.core = core_strings.read_table(root, lang) if os.path.exists(path) else []

    @property
    def terms(self):
        return self.raw.glossary["terms"]

    def core_sources(self):
        """訳の要る、コアの文言。直に書いたものと、ほかの言語の表にあるもの (定数を通すもの)。"""
        found = OrderedDict((ja, None) for ja in sorted(self.called) if leftover.JA.search(ja))
        for lang in core_strings.tables(self.root):
            found.update((row[0], None) for row in core_strings.read_table(self.root, lang) if row[0] in self.every)
        return list(found)

    def items(self):
        """{段: (訳のある数, 残りの Item)}"""
        lang, out = self.lang, OrderedDict((stage, [0, []]) for stage in STAGES)

        def add(stage, done, item):
            if done:
                out[stage][0] += 1
            else:
                out[stage][1].append(item)

        for t in self.terms:
            if t.get("keep") is not True:
                add("terms", lang in t, Item("terms", ("terms", t["ja"]), t["ja"], {"note": t.get("note")}))
        have = {(r.kind, r.ja) for r in self.names}
        by_ja = {}
        for kind, known in self.master.items():
            for ja, kana in known.items():
                stage = "people" if kind in PEOPLE else "texts" if kind in TEXTS else "names"
                if (kind, ja) in have:
                    out[stage][0] += 1
                elif kind == "call":
                    out[stage][1].append(Item(kind, ["name", ja, kind], ja, {"kana": kana}))
                elif ja in by_ja:
                    # 種類が違っても、同じ原文は同じ訳にする
                    item = by_ja[ja]
                    item.ref.append(kind)
                    item.extra["kana"] = item.extra["kana"] or kana
                else:
                    by_ja[ja] = Item(kind, ["name", ja, kind], ja, {"kana": kana})
                    out[stage][1].append(by_ja[ja])
        for ns in self.catalog.namespaces:
            for e in ns.entries:
                if e.full_key == model.LANGUAGE_TAG_KEY:
                    continue
                extra = {"key": e.key, "note": e.note, "max_len": e.max_len}
                if e.count_arg is not None and len(cldr.categories(lang)) > 1:
                    extra["plural"] = list(cldr.categories(lang))
                add("texts", e.has(lang), Item("ui-" + ns.name, ("ui", ns.name, e.key), e.values[self.catalog.config.source_language], extra))
        done = {row[0] for row in self.core}
        for ja in self.core_sources():
            add("texts", ja in done, Item("core", ("core", ja), ja, {"where": self.called.get(ja, "").split(":")[0]}))
        return out


# ---------------------------------------------------------------- 書き出す

RULES = """\
# {title} — {lang_name}

アイドルマスターのライブと楽曲の記録アプリ「アイドルライブDB」の日本語を、{lang_name}に訳す。
訳は、その言語のアプリで普通に使われる自然で短い言い方にする。直訳調・説明くさい文・大げさな文にしない。元に無い意味を足さない。

## 決まり
{rules}

## 返し方
JSON を 1 つだけ返す。前後に文を書かない。番号は下の一覧の `id`。全部に訳を付ける。

```json
{example}
```
"""


def rules_for(lang, stage, tables):
    spec, style = languages.get(lang), (tables.raw.glossary.get("style") or {}).get(lang)
    out = []
    if stage in ("people", "names"):
        out += ["人の名前: " + spec.person_rule, "ユニット・会場・ライブ・公演: " + spec.label_rule, "曲名: " + spec.song_rule,
                "`call` (アイドルの一人称・呼び方・その場面。`kana` は呼ばれる人の読み): " + spec.call_rule,
                "その言語のファンに定着している書き方や公式の表記を確信できるときは、それに合わせる。無い表記を作って「公式」と言わない。",
                "英字と数字はそのまま残す。別バージョンの印 (M@STER VERSION など) も残す。",
                "読み (`kana`) の写しでないもの、数字や英字を書き換えたものは `{\"text\": \"訳\", \"free\": true}` で返す。"
                "自信の無いものには `\"note\": \"要確認: 理由\"` を足す (日本語で)。"]
    else:
        out += ["`{名前}` は値が入る穴。訳にもちょうど 1 回ずつ入れる。名前は変えない。語順は変えてよい。",
                "`max_len` があれば、穴を除いてその文字数に収める。`note` は訳す人へのメモで、訳さない。",
                "改行は原文と同じ所に入れる。"]
        if stage == "terms":
            out.append("用語集の語を訳す。画面の見出しやボタンに使う形で 1 つ (使い分けるなら配列で 2 つまで) 書く。小文字で始める言語では、文の途中に出る形で書く。")
        if len(cldr.categories(lang)) > 1:
            out.append("`plural` がある項目は、数で形が変わる。`{%s}` のように形ごとに書く。" % ", ".join(
                '"%s": "…"' % c for c in cldr.categories(lang)))
    if style:
        out.append("文体: " + style)
    return "\n".join("- " + line for line in out)


def related(tables, batch):
    """束に出てくる用語と名前のうち、訳のあるもの。"""
    text = "\n".join(item.ja for item in batch)
    own = {item.ja for item in batch}
    out = OrderedDict()
    for t in tables.terms:
        forms = validate.glossary_forms(t, tables.lang)
        if forms and t["ja"] in text and t["ja"] not in own:
            out[t["ja"]] = " / ".join(forms)
    for r in tables.names:
        if r.kind in ("idol", "cast", "brand", "unit") and len(r.ja) >= 3 and names.contains_name(text, r.ja):
            out.setdefault(r.ja, r.to)
    return out


def batches(items):
    """同じ種類どうしを、数と長さの上限で束ねる。"""
    groups = OrderedDict()
    for item in items:
        groups.setdefault(item.group, []).append(item)
    out, batch, size = [], [], 0
    for group, members in groups.items():
        for item in members:
            if batch and (len(batch) >= MAX_ITEMS or size + len(item.ja) > MAX_CHARS
                          or batch[0].group.split("-")[0] != group.split("-")[0]):
                out.append(batch)
                batch, size = [], 0
            batch.append(item)
            size += len(item.ja)
    return out + ([batch] if batch else [])


def export(tables, folder, stage=None):
    """残りのある最初の段 (stage があればその段) を書き出す。書いた束の名前を返す。"""
    todo = tables.items()
    if stage is None:
        stage = next((s for s in STAGES if todo[s][1]), None)
    os.makedirs(folder, exist_ok=True)
    for old in glob.glob(os.path.join(folder, "*-[0-9][0-9][0-9].*")):
        os.remove(old)
    if stage is None:
        return None, []
    refused = _read_json(os.path.join(folder, "refused.json"), {})
    lang_name, written = translation_doc.LANGUAGE_NAMES.get(tables.lang, tables.lang), []
    example = '{"1": "訳", "2": {"text": "訳", "free": true}}' if stage in ("people", "names") else '{"1": "訳", "2": "訳"}'
    for number, batch in enumerate(batches(todo[stage][1]), 1):
        name = "%s-%03d" % (stage, number)
        lines = [RULES.format(title=STAGES[stage], lang_name=lang_name, rules=rules_for(tables.lang, stage, tables), example=example)]
        words = related(tables, batch)
        if words:
            lines.append("## 訳の決まっている語 (同じ書き方にする)\n" + "\n".join("- %s → %s" % w for w in words.items()) + "\n")
        lines.append("## 訳すもの (1 行に 1 件)")
        for i, item in enumerate(batch, 1):
            row = OrderedDict([("id", str(i)), ("kind", item.group), ("ja", item.ja)])
            row.update((k, v) for k, v in item.extra.items() if v)
            reason = refused.get(json.dumps(list(item.ref), ensure_ascii=False))
            if reason:
                row["前回落ちた理由"] = reason
            lines.append(json.dumps(row, ensure_ascii=False))
        with open(os.path.join(folder, name + ".md"), "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
        _write_json(os.path.join(folder, name + ".refs.json"), {str(i): list(item.ref) for i, item in enumerate(batch, 1)})
        written.append(name)
    return stage, written


# ---------------------------------------------------------------- 取り込む

def read_answer(text):
    """返ってきた文章から JSON を取り出す。前後の文や ``` は捨てる。"""
    start, end = text.find("{"), text.rfind("}")
    if start < 0 or end < start:
        raise ValueError("JSON が無い")
    answer = json.loads(text[start:end + 1])
    if not isinstance(answer, dict):
        raise ValueError("JSON がオブジェクトでない")
    return answer


def load_answers(folder):
    """([(ref, 訳)], 読めなかった束の知らせ)"""
    answers, notes = [], []
    for path in sorted(glob.glob(os.path.join(folder, "*.refs.json"))):
        out = path[:-len(".refs.json")] + ".out.json"
        if not os.path.exists(out):
            continue
        refs = _read_json(path, {})
        try:
            with open(out, encoding="utf-8") as f:
                answer = read_answer(f.read())
        except ValueError as e:
            notes.append("%s: 読めない (%s)" % (os.path.basename(out), e))
            continue
        answers += [(refs[i], value) for i, value in answer.items() if i in refs and value]
    return answers, notes


def merge(tables, answers):
    """検査に通った訳を表へ書く。(取り込んだ数, {ref の JSON: 落ちた理由})"""
    refused, taken = {}, 0

    def refuse(ref, reason):
        refused.setdefault(json.dumps(list(ref), ensure_ascii=False), reason)

    groups = {}
    for ref, value in answers:
        groups.setdefault(ref[0], []).append((ref, value))
    for ref, value in groups.get("terms", ()):
        term = next((t for t in tables.terms if t["ja"] == ref[1]), None)
        forms = [value] if isinstance(value, str) else value
        if term is None or not isinstance(forms, list) or not all(isinstance(f, str) and f.strip() for f in forms):
            refuse(ref, "文字列か、文字列の配列にする")
        elif any(languages.get(tables.lang).leftover.search(f) for f in forms):
            refuse(ref, "訳に日本語が残っている")
        else:
            term[tables.lang] = value
            taken += 1
    if groups.get("terms"):
        source_json.write_json(tables.root, model.GLOSSARY_PATH, tables.raw.glossary)
    taken += _merge_names(tables, groups.get("name", ()), refuse)
    taken += _merge_core(tables, groups.get("core", ()), refuse)
    taken += _merge_ui(tables, groups.get("ui", ()), refuse)
    return taken, refused


def _merge_names(tables, answers, refuse):
    rows, owner = [], {}
    for n, (ref, value) in enumerate(answers):
        cell = value if isinstance(value, dict) else {"text": value}
        text = cell.get("text")
        note = str(cell.get("note") or "").replace("\t", " ").replace("\n", " ")
        if not isinstance(text, str) or "\t" in text or "\n" in text:
            refuse(ref, "訳は 1 行の文字列にする")
            continue
        for kind in ref[2:]:
            rows.append(names.Row("new", len(rows), kind, ref[1], text, "draft", "", note, cell.get("free") is True))
            owner[rows[-1].line] = n
    problems, _ = names.check_rows(tables.names + rows, tables.master, tables.lang)
    bad = {}
    for path, line, message in problems:
        if path == "new":
            bad.setdefault(owner[line], message.split(": ", 1)[-1])
    for n, message in bad.items():
        refuse(answers[n][0], message)
    good = [r for r in rows if owner[r.line] not in bad]
    for kind in {r.kind for r in good}:
        names.write_table(tables.root, tables.lang, kind, [r for r in tables.names + good if r.kind == kind])
    return len({owner[r.line] for r in good})


def _merge_core(tables, answers, refuse):
    good = []
    for ref, value in answers:
        if not isinstance(value, str) or "\t" in value or "\n" in value:
            refuse(ref, "訳は 1 行の文字列にする")
            continue
        found = core_strings.problems([[ref[1], value, ""]], {}, tables.every, tables.lang, missing=False)
        if found:
            refuse(ref, found[0].split(": ", 1)[-1])
        else:
            good.append([ref[1], value, ""])
    if good:
        core_strings.write_table(tables.root, tables.lang, tables.core + good)
    return len(good)


def _merge_ui(tables, answers, refuse):
    strings = {raw["namespace"]: (rel, raw) for rel, _, raw in tables.raw.namespaces}
    placed = {}
    for ref, value in answers:
        rel, raw = strings.get(ref[1], (None, None))
        if raw is None or ref[2] not in raw["strings"]:
            continue
        raw["strings"][ref[2]][tables.lang] = value
        placed[(rel, ref[2])] = ref
    if not placed:
        return 0
    problems = []
    catalog = model.build(tables.raw, problems)
    for p in problems + validate.validate(catalog, None, False):
        ref = placed.get((p.where, p.key)) if p.is_error else None
        if ref is not None:
            refuse(ref, p.message)
            strings[ref[1]][1]["strings"][ref[2]].pop(tables.lang, None)
            del placed[(p.where, p.key)]
    for rel in {rel for rel, _ in placed}:
        source_json.write_json(tables.root, rel, next(raw for r, raw in strings.values() if r == rel))
    return len(placed)


def take(root, lang, folder):
    answers, notes = load_answers(folder)
    taken, refused = merge(Tables(root, lang), answers)
    _write_json(os.path.join(folder, "refused.json"), refused)
    for note in notes:
        print("⚠ " + note)
    for ref, reason in refused.items():
        print("✗ %s: %s" % (ref, reason))
    print("取り込んだ %d 件、落ちた %d 件" % (taken, len(refused)))
    return taken


# ---------------------------------------------------------------- 命令

def _read_json(path, default):
    if not os.path.exists(path):
        return default
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def _write_json(path, value):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(value, f, ensure_ascii=False, indent=0)


def status_text(tables):
    lines = ["| %s | 訳がある | 残り |" % tables.lang, "|---|---:|---:|"]
    for stage, (done, left) in tables.items().items():
        lines.append("| %s | %d | %d |" % (STAGES[stage], done, len(left)))
    return "\n".join(lines)


def start(root, lang):
    """空の表を用意する。在る表には触らない。"""
    languages.get(lang)
    for kind in names.KINDS:
        if not os.path.exists(os.path.join(root, names.table_path(lang, kind))):
            names.write_table(root, lang, kind, [])
    if not os.path.exists(os.path.join(root, core_strings.table_path(lang))):
        core_strings.write_table(root, lang, [])
    ns, key = model.LANGUAGE_TAG_KEY.split(".", 1)
    rel = source_json.catalog_rel(ns)
    raw = source_json.load_json(root, rel)
    if raw["strings"][key].get(lang) != lang:
        raw["strings"][key][lang] = lang
        source_json.write_json(root, rel, raw)


def ask(command, folder, name):
    """束 1 つを、標準入力で渡して標準出力を受け取る。"""
    with open(os.path.join(folder, name + ".md"), encoding="utf-8") as f:
        done = subprocess.run(shlex.split(command), stdin=f, stdout=subprocess.PIPE, encoding="utf-8")
    if done.returncode == 0:
        with open(os.path.join(folder, name + ".out.json"), "w", encoding="utf-8") as f:
            f.write(done.stdout)
    print("%s %s" % ("✓" if done.returncode == 0 else "✗", name), flush=True)


def run(root, lang, folder, command, jobs, tries=3):
    start(root, lang)
    for stage in STAGES:
        for _ in range(tries):
            _, written = export(Tables(root, lang), folder, stage)
            if not written:
                break
            print("%s: %d 束" % (STAGES[stage], len(written)), flush=True)
            with ThreadPoolExecutor(jobs) as pool:
                list(pool.map(lambda name: ask(command, folder, name), written))
            if not take(root, lang, folder):
                break


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("action", choices=["status", "start", "run", "export", "import"])
    p.add_argument("lang")
    p.add_argument("--command", help="束を標準入力で受け取り、訳の JSON を標準出力へ返す命令")
    p.add_argument("--jobs", type=int, default=4, help="同時に訳す束の数")
    p.add_argument("--stage", choices=list(STAGES), help="書き出す段 (無ければ、残りのある最初の段)")
    p.add_argument("--dir", help="束を置く所 (無ければ build/i18n/<言語>)")
    p.add_argument("--root", default=REPO)
    a = p.parse_args(argv)
    languages.get(a.lang)
    folder = a.dir or os.path.join(a.root, "build", "i18n", a.lang)
    if a.action == "start":
        start(a.root, a.lang)
    elif a.action == "export":
        stage, written = export(Tables(a.root, a.lang), folder, a.stage)
        print("%s: %d 束 → %s" % (STAGES.get(stage, "残り無し"), len(written), folder))
        return 0
    elif a.action == "import":
        take(a.root, a.lang, folder)
    elif a.action == "run":
        if not a.command:
            p.error("run には --command が要る (例: --command \"claude -p\")")
        run(a.root, a.lang, folder, a.command, a.jobs)
    if a.action != "status" and i18n.regenerate(a.root) is False:
        return 1
    print(status_text(Tables(a.root, a.lang)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
