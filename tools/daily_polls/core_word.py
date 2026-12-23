"""お題の題から、画像で大きく見せる言葉 (核) を 1 つ選ぶ。

題の言葉も順番も変えない。返すのは題の中の位置で、外れた選び方をしても全文はそのまま読める。
2026-12-22 の受付中 227 件を目で見て、ずれは約 1 割だった。
"""
from __future__ import annotations

import collections
import math
import re
from typing import Iterable, NamedTuple

# どの題にも出てくる言葉。大きくしても何のお題か分からないので選ばない。
STOP = set(
    "アイドル 楽曲 曲 カバー アイマス 人 誰 一番 自分 中 時 他 歌 他ブランド ブランド 担当 プロデューサー "
    "好 似合 得意 強 時間 今 本当 最初 思 聴 聞 欲 上手 様 方 何 前 後 回 一人 名前 以外 以上 意外 タイプ "
    "年上アイドル 全ブランド ペアアイドル 他ブランド曲 ユニット 相手 心配 印象 相性 小学校 人気 一緒 タイトル "
    "シリーズ 2人 ドル 子供 アイマスソング 次 合同ライブ 毎日 実 際 最後 一番最後 苦手 一面 期待 絶対 ライブ "
    "作 出 入 登場曲".split()
)

_KANJI = "一-龠々〆ヶ"
_KANA = "ァ-ヴーｦ-ﾟ・"
_LATIN = "A-Za-z0-9０-９Ａ-Ｚ"
# 漢字・カタカナ・英数のかたまり。「歌い出し」「お祭り」のように送りがなを挟むものも 1 つにする。
_UNIT = f"(?:お|ご)?[{_KANJI}{_KANA}{_LATIN}○×&♡]+(?:[けりしいきみちせえ][{_KANJI}]+)?"
_JOINED = re.compile(f"{_UNIT}(?:(?:の|、| )(?:{_UNIT}))*")
_QUOTED = re.compile(r"[「『《｢]([^」』》｣]{2,})[」』》｣]")
# 「BRAND NEW FIELD」のように空白でつながる英字の名前。途中で切ると別の名前になる。
_ENGLISH_NAME = re.compile(r"[A-Za-z][A-Za-z'’!.&×-]*(?: [A-Za-z][A-Za-z'’!.&×-]*)+")
# 「ROSE〜禁じられた恋〜」のように副題の付いた曲名。
_WITH_SUBTITLE = re.compile(r"[^\s、。「」『』｢｣〜～]{1,12}([〜～])[^\s〜～]{1,12}\1")
MAX_WIDTH = 10
WHOLE = 4.0  # かぎかっこの中を丸ごと使うときの加点
MAX_QUOTED_WIDTH = 14  # かぎかっこの中は途中で切らないので、少し長くても丸ごと使う
_ENDS_KANJI = re.compile(f"[{_KANJI}]$")
_OKURIGANA = re.compile(r"[しりきみけちびぎえめれげい](?=[がをにはのでとも、]|し|そう|曲|$)")
_PARTICLE = re.compile(
    r"[がをにはのでとも、なやへ]|から|まで|そう|っぽ|し(て|た|そ)|する|さ[れんせ]|下|だ|ごっこ|じゃ|ほど|たち|向け"
)
_COMPOUND_VERB = re.compile(f"[{_KANJI}][けりしいきみちせえ][{_KANJI}]+$")
# 「〜なアイドルは？」のような題の終わり。
_BOILERPLATE = re.compile(
    r"((の|な)?(アイドル|楽曲|曲|ソング|ユニット|ペア|2人)?"
    r"(は誰ですか|はなんですか|は|といえば|と言えば|って)?[？?。…\. ]*)$"
)


class Core(NamedTuple):
    start: int
    word: str
    sure: bool  # False = 選べる言葉が無く、決まり文句を外した残りを使った


def _trim(word: str) -> str:
    return re.sub(r"^(一番|曲)(?=.{2})", "", word.strip("・.-、 "))


def _candidates(title: str) -> list[tuple[int, str, float]]:
    """(題の中の位置, 言葉, 加点) を並べる。"""
    quoted = [m.span(1) for m in _QUOTED.finditer(title)] + [m.span() for m in _WITH_SUBTITLE.finditer(title)]
    names = [m.span() for m in _ENGLISH_NAME.finditer(title)]
    out = [(a, title[a:b], WHOLE) for a, b in quoted]
    for start, word, bonus in [(a, title[a:b], 0.0) for a, b in names] + _pieces(title):
        end = start + len(word)
        if any(_cuts(start, end, span) for span in names):
            continue
        # かっこの中が長くて丸ごと使えないときは、かっこの外の言葉を選ぶ。外に無いときだけ中から選ぶ。
        inside = any(_cuts(start, end, span) for span in quoted)
        out.append((start, word, bonus - 10 if inside else bonus))
    return out


def _cuts(start: int, end: int, span: tuple[int, int]) -> bool:
    """[start, end) が span の途中で切れるか (丸ごと含むか、まったく重ならなければ切れない)。"""
    return start < span[1] and end > span[0] and not (start <= span[0] and end >= span[1])


def _pieces(title: str) -> list[tuple[int, str, float]]:
    out: list[tuple[int, str, float]] = []
    for joined in _JOINED.finditer(title):
        units = [(u.start() + joined.start(), u.group()) for u in re.finditer(_UNIT, joined.group())]
        spans = [(start, word, 0.0) for start, word in units]
        # 「の」「、」でつながる言葉は、どれもありふれた言葉でなく 10 字以内なら 1 つにまとめる。
        for i in range(len(units)):
            for j in range(i + 1, len(units)):
                if any(_trim(w) in STOP or not _trim(w) for _, w in units[i:j + 1]):
                    continue
                start, end = units[i][0], units[j][0] + len(units[j][1])
                word = title[start:end]
                if len(word) <= 10 and word[-1] not in "年月":
                    spans.append((start, word, 0.5))
        for start, raw, bonus in spans:
            word = _trim(raw)
            start += raw.find(word)
            if not word:
                continue
            if _ENDS_KANJI.search(word):
                okurigana = _OKURIGANA.match(title[start + len(word):])
                if okurigana:
                    word += okurigana.group()
            if _ENDS_KANJI.search(word):
                rest = title[start + len(word):]
                # 「猫が似合う」の「似合」のように動詞の途中で切れるものは、その漢字を落とす。
                if re.match("[ぁ-ん]", rest) and not _PARTICLE.match(rest):
                    word = _trim(re.sub(f"(の)?[{_KANJI}]+$", "", word))
                    if word.endswith("の"):
                        word = word[:-1]
            if title[start + len(word):start + len(word) + 1] == "し":
                word = _COMPOUND_VERB.sub("", word)
            if word and not re.match(f"^一番[{_KANJI}]$", word) and not re.match("^お[ァ-ヴ]", word):
                out.append((start, word, bonus))
    return out


def _width(word: str) -> float:
    return sum(0.58 if re.match(r"[A-Za-z0-9. !]", c) else 1.0 for c in word)


class CoreFinder:
    """ほかの題によく出る言葉を選びにくくするため、受付中の題を全部渡して作る。"""

    def __init__(self, titles: Iterable[str]):
        titles = list(titles)
        self._total = max(1, len(titles))
        self._seen = collections.Counter(
            w for t in titles for w in {c[1] for c in _candidates(t)}
        )

    def find(self, title: str) -> Core:
        best = None
        for start, word, bonus in _candidates(title):
            if word in STOP or re.sub(r"[ぁ-ん]+$", "", word) in STOP:
                continue
            n = _width(word)
            if n < 1.9 or n > (MAX_QUOTED_WIDTH if bonus == WHOLE else MAX_WIDTH):
                continue
            rarity = math.log(self._total / max(1, self._seen[word])) * 0.5
            score = min(n, 5) + (0.8 if start <= 6 else 0) + rarity + bonus - max(0, n - 8)
            # 「〜の時」は場面の説明で、聞いていることは後ろにある。
            if re.match(r"の?(時|頃|中|際)", title[start + len(word):]):
                score -= 2.5
            if best is None or score > best[0] + 0.01:
                best = (score, start, word)
        if best:
            return Core(best[1], best[2], True)
        return self._without_boilerplate(title)

    @staticmethod
    def _without_boilerplate(title: str) -> Core:
        m = _BOILERPLATE.search(title)
        word = title[:m.start()] if m and m.start() > 1 else title
        word = re.sub("の$", "", word)
        if _width(word) > 10:
            pieces = re.findall(r"[^、がはをにで]+[、がはをにで]*", word)
            if pieces:
                word = re.sub("の$", "", pieces[0].rstrip("、がはをにで")) or word
        return Core(max(0, title.find(word)), word, False)


def split_title(title: str, core: Core) -> tuple[str, str, str]:
    """題を (前置き, 核, 続き) に分ける。核を囲むかぎかっこと、直後の句読点は核に付ける。"""
    before, word, after = title[:core.start], core.word, title[core.start + len(core.word):]
    opened = before[-1:] in tuple("「『《｢")
    closed = after[:1] in tuple("」』》｣")
    # かっこの片方だけが大きくならないように、両方が接しているときだけ付ける。
    if opened and closed:
        before, word, after = before[:-1], before[-1] + word + after[0], after[1:]
    if after and after[0] in "、。！？!?":  # 続きの頭が句読点にならないように
        word, after = word + after[0], after[1:]
    return before.strip(), word, after.strip()
