"""お題の一覧を 1200×1600 の画像にする (1 列、書体は LINE Seed JP)。

核の言葉を特大で左に置き、続きをその右に小さく置く。前置きがある題だけ、核の上に小さく載せる。
要 Pillow (libraqm 付き。字詰め palt を使う)。
"""
from __future__ import annotations

import datetime as dt
import functools
import re
import unicodedata
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from pick import Poll

ROOT = Path(__file__).resolve().parents[2]
FONT_DIR = ROOT / "fonts" / "line-seed-jp"
FALLBACK_FONT = ROOT / "fonts" / "card-name" / "card_name_gothic.ttf"  # LINE Seed JP に無い漢字用
LOGO = ROOT / "web" / "public" / "logo-mark.png"

W, H = 1200, 1600
SCALE = 2           # 2 倍で描いて縮める (字の縁をなめらかにする)
MARGIN = 48
HEADER, FOOTER = 132, 76
INK, SUB_INK, LINE = "#17151c", "#5d5866", "#dcd8e0"
SONG_COLOR, OTHER_COLOR = "#1f55c4", "#d0243a"
_PALT = ["palt"]
_OPEN, _CLOSE = "「『《", "」』》"  # 全角のかぎかっこ。片側の半分が空いている (半角の ｢｣ は空いていない)
# 2 行に折るときは、ひらがな・句読点のあとの、ことばの切れ目で折る。
_BREAK = re.compile(r"(?<=[ぁ-ん、。？」）])(?=[^ぁ-んー、。？」）])")


@functools.lru_cache(None)
def _font(weight: str, size: float) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_DIR / f"LINESeedJP-{weight}.ttf"), int(size * SCALE))


@functools.lru_cache(None)
def _fallback(size: float) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FALLBACK_FONT), int(size * SCALE))


def _has(font: ImageFont.FreeTypeFont, char: str) -> bool:
    return char.isspace() or bytes(font.getmask(char)) != bytes(font.getmask("\U0010fffd"))


@functools.lru_cache(None)
def _source(char: str) -> str | None:
    """その字を持つ書体。どちらにも無い字 (絵文字など) は None で、描かずに飛ばす。"""
    if _has(_font("Regular", 20), char):
        return "main"
    return "fallback" if _has(_fallback(20), char) else None


def can_draw(text: str) -> bool:
    """文字が欠けずに描けるか。絵文字や記号は飛ばしてよいが、漢字やかなが抜けると別の言葉になる。"""
    return all(_source(c) or not unicodedata.category(c).startswith(("L", "N")) for c in text)


def _runs(text: str, weight: str, size: float):
    runs: list[list] = []
    for c in text:
        source = _source(c)
        if source is None:
            continue
        if runs and runs[-1][0] == source:
            runs[-1][1] += c
        else:
            runs.append([source, c])
    return [(_font(weight, size) if s == "main" else _fallback(size), t) for s, t in runs]


def width(text: str, weight: str, size: float) -> float:
    return sum(f.getlength(t, features=_PALT) for f, t in _runs(text, weight, size)) / SCALE


def _text(d: ImageDraw.ImageDraw, x: float, y: float, text: str, weight: str, size: float, color: str,
          right: bool = False) -> None:
    """y は字の下端の線 (ベースライン)。right なら x が右端。"""
    if right:
        x -= width(text, weight, size)
    for font, run in _runs(text, weight, size):
        d.text((x * SCALE, y * SCALE), run, font=font, fill=color, anchor="ls", features=_PALT)
        x += font.getlength(run, features=_PALT) / SCALE


def _wrap(text: str, size: float, room: float) -> list[str]:
    if width(text, "Regular", size) <= room:
        return [text]
    # 「と / 言えば」のように 1 字だけの行は作らない。
    halves = [(text[:m.start()], text[m.start():]) for m in _BREAK.finditer(text)
              if 1 < m.start() < len(text) - 1]
    fits = [(max(width(a, "Regular", size), width(b, "Regular", size)), a, b) for a, b in halves]
    fits = [f for f in fits if f[0] <= room]
    if fits:
        return list(min(fits)[1:])
    lines = [""]
    for piece in _BREAK.split(text):
        if lines[-1] and width(lines[-1] + piece, "Regular", size) > room:
            lines.append(piece)
        else:
            lines[-1] += piece
    return lines if min(map(len, lines)) > 1 else [text]


def _hard_wrap(text: str, size: float, room: float) -> list[str]:
    """ことばの切れ目で 2 行に収まらない題の最後の手段。字の途中で折る (句読点・閉じかっこ・小さいかなは行頭に置かない)。"""
    lines = [""]
    for c in text:
        if width(lines[-1] + c, "Regular", size) > room and c not in "、。？！」』》｣）ーぁぃぅぇぉっゃゅょァィゥェォッャュョ":
            lines.append(c)
        else:
            lines[-1] += c
    return lines


def _layout_row(poll: Poll, h: float, right: float):
    """1 件分の字の大きさと、続きの折り方を決める。(前置き, 核, 核の大きさ, 続きの行, 続きの大きさ, 続きの左端)"""
    before, word, after = poll.parts
    # 件数が少ない日は行が高くなるので、字の上限も上げる (12 件のとき h は 116)。
    roomy = max(0.0, min(1.0, (h - 140) / 260))
    sub = max(30, min(38 + 16 * roomy, h * 0.29))
    size = min(96 + 54 * roomy, h * 0.68)
    if before:
        size = min(size, (h - sub * 0.86 - h * 0.20) / 0.92)
        while sub > 22 and width(before, "Regular", sub * 0.86) > right - MARGIN:
            sub -= 1
    size = int(size)
    while size > 44 and width(word, "ExtraBold", size) > right - MARGIN - (150 if after else 0):
        size -= 2
    # いちばん小さくしても入らない核は、入るところまでにして残りを続きに回す。
    room = right - MARGIN - 300
    if width(word, "ExtraBold", size) > right - MARGIN:
        keep = len(word)
        while keep > 1 and width(word[:keep], "ExtraBold", size) > room:
            keep -= 1
        word, after = word[:keep], word[keep:] + after

    under = False

    def lines_at(size: float, sub: float, wrap=_wrap, most: int = 2):
        nonlocal under
        # 閉じかっこは字の右半分が空いているので、そのぶん続きを寄せる。
        x = MARGIN + width(word, "ExtraBold", size) + 16 - (size * 0.45 if word[-1] in _CLOSE else 0)
        x -= size * 0.45 if word[0] in _OPEN else 0
        lines = wrap(after, sub, right - x) if after else []
        # 前置きが続きの上まで伸びる題は、続きを 2 行にすると前置きに重なる。
        under = bool(before) and MARGIN + width(before, "Regular", sub * 0.86) > x
        ok = len(lines) <= (1 if under else most) and all(width(line, "Regular", sub) <= right - x for line in lines)
        return ok, lines, x

    ok, lines, x = lines_at(size, sub)
    # 件数が少なくて続きの字を大きくしていた分は、核を縮める前に戻す。
    while not ok and sub > 38:
        sub -= 1
        ok, lines, x = lines_at(size, sub)
    while not ok and size > 48:
        size -= 2
        ok, lines, x = lines_at(size, sub)
    # とても長い題 (80 字まで付けられる) は、字を小さくしすぎないように 3 行まで折る。
    while not ok and sub > 22:
        sub -= 1
        ok, lines, x = lines_at(size, sub, _hard_wrap, 3 if h >= sub * 3.7 else 2)
    return before, word, size, lines, sub, x


def _draw_row(d: ImageDraw.ImageDraw, poll: Poll, y: float, h: float, show_time: bool) -> None:
    right = W - MARGIN - (118 if show_time else 0)
    before, word, size, lines, sub, x = _layout_row(poll, h, right)
    above = sub if before else 0
    base = y + (h - (above + size * 0.86)) / 2 + above + size * 0.81
    if before:
        _text(d, MARGIN, base - size * 0.93, before, "Regular", sub * 0.86, INK)
    # 字の左の余白を詰めて、行の頭をそろえる (開きかっこは左半分が空いている)。
    inset = 0.45 if word[0] in _OPEN else 0.03
    color = SONG_COLOR if poll.target_type == "song" else OTHER_COLOR
    _text(d, MARGIN - size * inset, base, word, "ExtraBold", size, color)
    if len(lines) == 1:
        _text(d, x, base - size * 0.03, lines[0], "Regular", sub, INK)
    else:
        for i, line in enumerate(lines):
            offset = (i - (len(lines) - 1) / 2) * sub * 1.22
            _text(d, x, base - size * 0.39 + offset + sub * 0.37, line, "Regular", sub, INK)
    if show_time:
        _text(d, W - MARGIN, base - size * 0.03, closing_time(poll.ends_at), "Bold", 32, SUB_INK, right=True)


def closing_time(t: dt.datetime) -> str:
    return "24:00" if (t.hour, t.minute) == (0, 0) else f"{t.hour}:{t.minute:02d}"


def draw(title: str, polls: list[Poll], day: dt.date, closing_note: str | None = None,
         show_times: bool = True) -> Image.Image:
    """closing_note は見出しの横の小さい字 (「明日の朝4時まで」)。渡すと、行の右に締切の時刻も出す
    (show_times が False なら出さない)。
    """
    im = Image.new("RGB", (W * SCALE, H * SCALE), "#ffffff")
    d = ImageDraw.Draw(im)

    d.rectangle((0, 0, W * SCALE, HEADER * SCALE), fill=INK)
    _text(d, MARGIN, HEADER / 2 + 28, title, "ExtraBold", 76, "#ffffff")
    if closing_note:
        x = MARGIN + width(title, "ExtraBold", 76) + 28
        _text(d, x, HEADER / 2 + 26, closing_note, "Regular", 34, "#d8d4de")
    _text(d, W - MARGIN, HEADER / 2 + 22, f"{day.month}.{day.day}", "Bold", 56, "#ffffff", right=True)

    bottom = H - FOOTER
    h = (bottom - HEADER) / len(polls)
    for i, poll in enumerate(polls):
        y = HEADER + i * h
        if i:
            d.line((MARGIN * SCALE, y * SCALE, (W - MARGIN) * SCALE, y * SCALE), fill=LINE, width=2 * SCALE)
        _draw_row(d, poll, y, h, closing_note is not None and show_times)

    d.line((0, bottom * SCALE, W * SCALE, bottom * SCALE), fill=INK, width=4 * SCALE)
    logo = Image.open(LOGO).convert("RGBA").resize((42 * SCALE, 42 * SCALE), Image.LANCZOS)
    im.paste(logo, (MARGIN * SCALE, int((H - FOOTER / 2 - 21) * SCALE)), logo)
    _text(d, 102, H - FOOTER / 2 + 12, "アイドルライブDB", "Bold", 32, INK)
    _text(d, W - MARGIN, H - FOOTER / 2 + 11, "idollivedb.fugaapp.site/polls", "Regular", 29, SUB_INK, right=True)
    return im.resize((W, H), Image.LANCZOS)
