"""かなの読みと、ハングルの書き方が合うかを調べる (人名の韓国語の検査)。

日本の名前をハングルで書くときの決まりを、かな 1 つずつの対応で持つ。長音 (おう・うう・おお) は
書かないのが普通だが、書く人もいて、名字と名前の境目では必ず書く (いのうえ → 이노우에)。
どちらが正しいかは読みだけでは決まらないので、ありうる書き方を全部受け入れる。

清音の語頭は、韓国語版の作品や愛好家の書き方に合わせて 카・타・츠 にする
(国の外来語表記法は 가・다・쓰。どちらを使うかは i18n/names/README.md で決める)。
"""

from __future__ import annotations

import re

# 1 つのかな (拗音は 2 文字) → ありうるハングル。先頭が普通の書き方。
_TABLE = {
    "あ": "아", "い": "이", "う": "우", "え": "에", "お": "오",
    "か": "카", "き": "키", "く": "쿠", "け": "케", "こ": "코",
    "が": "가", "ぎ": "기", "ぐ": "구", "げ": "게", "ご": "고",
    "さ": "사", "し": "시", "す": "스", "せ": "세", "そ": "소",
    "ざ": "자", "じ": "지", "ず": "즈", "ぜ": "제", "ぞ": "조",
    "た": "타", "ち": "치", "つ": "츠", "て": "테", "と": "토",
    "だ": "다", "ぢ": "지", "づ": "즈", "で": "데", "ど": "도",
    "な": "나", "に": "니", "ぬ": "누", "ね": "네", "の": "노",
    "は": "하", "ひ": "히", "ふ": "후", "へ": "헤", "ほ": "호",
    "ば": "바", "び": "비", "ぶ": "부", "べ": "베", "ぼ": "보",
    "ぱ": "파", "ぴ": "피", "ぷ": "푸", "ぺ": "페", "ぽ": "포",
    "ま": "마", "み": "미", "む": "무", "め": "메", "も": "모",
    "や": "야", "ゆ": "유", "よ": "요",
    "ら": "라", "り": "리", "る": "루", "れ": "레", "ろ": "로",
    "わ": "와", "ゐ": "이", "ゑ": "에", "を": "오", "ゔ": "부",
    "ふぁ": "파", "ふぃ": "피", "ふぇ": "페", "ふぉ": "포",
    "てぃ": "티", "でぃ": "디", "でゅ": "듀", "うぃ": "위", "うぇ": "웨", "うぉ": "워",
    "ゔぁ": "바", "ゔぃ": "비", "ゔぇ": "베", "ゔぉ": "보",
    "しぇ": "셰", "ちぇ": "체", "じぇ": "제",
}
_YOON = {"き": "ㅋ", "ぎ": "ㄱ", "に": "ㄴ", "ひ": "ㅎ", "び": "ㅂ", "ぴ": "ㅍ", "み": "ㅁ", "り": "ㄹ",
         "し": "ㅅ", "じ": "ㅈ", "ぢ": "ㅈ", "ち": "ㅊ"}
_LEAD = "ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ"
_VOWEL = "ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ"
_GLIDE = {"ゃ": "ㅑ", "ゅ": "ㅠ", "ょ": "ㅛ"}
_PLAIN = {"ㅑ": "ㅏ", "ㅠ": "ㅜ", "ㅛ": "ㅗ"}


def _syllable(lead, vowel):
    return chr(0xAC00 + (_LEAD.index(lead) * 21 + _VOWEL.index(vowel)) * 28)


# ㅈ・ㅊ のあとの ㅑㅠㅛ は、書かない (주) のも書く (쥬) のも見かける
for _k, _lead in _YOON.items():
    for _g, _v in _GLIDE.items():
        _opts = [_syllable(_lead, _v)]
        if _lead in "ㅈㅊ":
            _opts.insert(0, _syllable(_lead, _PLAIN[_v]))
        _TABLE[_k + _g] = "|".join(_opts)


def hiragana(text):
    return "".join(chr(ord(c) - 0x60) if "ァ" <= c <= "ヶ" else c for c in text)


def _vowel_of(kana):
    first = _TABLE[kana].split("|")[0]
    return _VOWEL[(ord(first) - 0xAC00) // 28 % 21]


def pattern(kana):
    """読みに合うハングルの正規表現 (空白は除いて比べる)。読めない字があれば None。"""
    kana = re.sub(r"[\s・=＝]", "", hiragana(kana))
    out, prev, i = [], None, 0
    while i < len(kana):
        pair, one = kana[i:i + 2], kana[i]
        if one == "ー":
            i += 1
            continue
        if one in "んっ":
            if not out:
                return None
            out.append(("tail", "ㄴ" if one == "ん" else "ㅅ"))
            prev = None
            i += 1
            continue
        key = pair if pair in _TABLE else one
        if key not in _TABLE:
            return None
        vowel = _vowel_of(key)
        # 前の音をのばすだけの う・お・う は、書かなくてもよい
        long = prev is not None and (
            (key == "う" and prev in "ㅗㅛㅜㅠ") or (key == "お" and prev in "ㅗㅛ")
            or (key == "い" and prev == "ㅣ") or (key == "あ" and prev in "ㅏㅑ") or (key == "え" and prev == "ㅔ"))
        out.append(("opt" if long else "syl", _TABLE[key]))
        prev = vowel
        i += len(key)
    return _compile(out)


def _compile(parts):
    regex = ""
    i = 0
    while i < len(parts):
        kind, body = parts[i]
        opts = body.split("|")
        optional = kind == "opt"
        if i + 1 < len(parts) and parts[i + 1][0] == "tail":
            tail = 4 if parts[i + 1][1] == "ㄴ" else 19  # ㄴ・ㅅ の終声の番号
            opts = [chr(ord(o) + tail) for o in opts]
            optional = False
            i += 1
        regex += "(?:%s)%s" % ("|".join(opts), "?" if optional else "")
        i += 1
    return re.compile(regex + r"\Z")


def matches(kana, ko):
    """True / False。読みがかなでない (英字の入った読みなど) ときは None。"""
    rx = pattern(kana)
    if rx is None:
        return None
    return bool(rx.match(re.sub(r"[\s.]", "", ko)))


def draft(kana):
    """読みからハングルの下書きを作る。空白で区切った語の中の長音は落とす。

    名字の途中の う のように落とせない所は、前に ' を置いて示す (いの'うえ → 이노우에)。
    """
    words = []
    for word in kana.split():
        text = ""
        for i, part in enumerate(word.split("'")):
            text += _draft_word(part)
        words.append(text)
    return " ".join(words)


def _draft_word(kana):
    kana = hiragana(kana)
    out, prev, i = "", None, 0
    while i < len(kana):
        one, pair = kana[i], kana[i:i + 2]
        if one == "ー":
            i += 1
            continue
        if one in "んっ":
            out = out[:-1] + chr(ord(out[-1]) + (4 if one == "ん" else 19))
            prev = None
            i += 1
            continue
        key = pair if pair in _TABLE else one
        if not (prev is not None and ((key == "う" and prev in "ㅗㅛㅜㅠ") or (key == "お" and prev in "ㅗㅛ"))):
            out += _TABLE[key].split("|")[0]
        prev = _vowel_of(key)
        i += len(key)
    return out


def safe_draft(kana):
    try:
        return draft(kana)
    except (KeyError, IndexError):
        return "?"
