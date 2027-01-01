"""かなの読みと、ローマ字の書き方が合うかを調べる (人名の英語の検査)。

ヘボン式をもとにするが、長音の書き方 (Yuki / Yuuki / Yuhki)・つ と ん の書き方・訓令式の揺れは
どれも受け入れる。姓と名の順はどちらでもよい。綴りが違えば別の読みになる所だけを見る。
"""

from __future__ import annotations

import re

from ko_reading import hiragana

_ROWS = {
    "": "あいうえお", "k": "かきくけこ", "g": "がぎぐげご", "s": "さしすせそ", "z": "ざじずぜぞ",
    "t": "たちつてと", "d": "だぢづでど", "n": "なにぬねの", "h": "はひふへほ", "b": "ばびぶべぼ",
    "p": "ぱぴぷぺぽ", "m": "まみむめも", "r": "らりるれろ",
}
_TABLE = {kana: lead + vowel for lead, row in _ROWS.items() for kana, vowel in zip(row, "aiueo")}
_TABLE.update({
    "し": "shi", "じ": "ji", "ち": "chi", "つ": "tsu", "ぢ": "ji", "づ": "zu", "ふ": "fu",
    "や": "ya", "ゆ": "yu", "よ": "yo", "わ": "wa", "ゐ": "i", "ゑ": "e", "を": "o", "ん": "n", "ゔ": "vu",
    "ふぁ": "fa", "ふぃ": "fi", "ふぇ": "fe", "ふぉ": "fo", "てぃ": "ti", "でぃ": "di", "でゅ": "dyu",
    "うぃ": "wi", "うぇ": "we", "うぉ": "wo", "ゔぁ": "va", "ゔぃ": "vi", "ゔぇ": "ve", "ゔぉ": "vo",
    "しぇ": "she", "ちぇ": "che", "じぇ": "je",
})
for _kana, _lead in (("き", "ky"), ("ぎ", "gy"), ("に", "ny"), ("ひ", "hy"), ("び", "by"), ("ぴ", "py"),
                     ("み", "my"), ("り", "ry"), ("し", "sh"), ("じ", "j"), ("ち", "ch"), ("ぢ", "j")):
    for _small, _vowel in (("ゃ", "a"), ("ゅ", "u"), ("ょ", "o")):
        _TABLE[_kana + _small] = _lead + _vowel


def romaji(kana):
    """読み → 長音もそのまま書いたローマ字。かな以外は捨てる。"""
    text = hiragana(kana)
    out, i, double = [], 0, False
    while i < len(text):
        c = text[i]
        if c == "っ":
            double, i = True, i + 1
            continue
        step = 2 if text[i:i + 2] in _TABLE else 1
        sound = _TABLE.get(text[i:i + step], "")
        if double and sound:
            sound = sound[0] + sound
        out.append(sound)
        double = False
        i += step
    return "".join(out)


def _fold(text):
    """綴りの揺れを 1 つに寄せる。"""
    text = re.sub("[^a-z]", "", text.lower())
    for a, b in (("tch", "cch"), ("shi", "si"), ("sh", "sy"), ("chi", "ti"), ("ch", "ty"), ("tsu", "tu"), ("ji", "zi"),
                 ("j", "zy"), ("dzu", "zu"), ("fu", "hu"), ("wo", "o"), ("l", "r"), ("m(?=[bmp])", "n")):
        text = re.sub(a, b, text)
    text = re.sub("([aiueo])h(?![aiueoy])", r"\1", text)
    text = text.replace("ou", "o")
    return re.sub(r"([aiueo])\1+", r"\1", text).replace("nn", "n")


def matches(kana, name):
    want = _fold(romaji(kana))
    words = name.split()
    return any(_fold("".join(words[i:] + words[:i])) == want for i in range(max(1, len(words))))


def safe_draft(kana):
    return romaji(kana).capitalize()
