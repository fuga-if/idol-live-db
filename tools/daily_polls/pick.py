"""毎日の投稿に載せるお題を選び、投稿の文を作る (画像は draw.py)。

時刻はすべて日本時間。同じ入力からは必ず同じ結果になる (作り直しても中身が変わらない)。
"""
from __future__ import annotations

import collections
import datetime as dt
import hashlib
import re
from typing import NamedTuple

from core_word import Core, CoreFinder, split_title

JST = dt.timezone(dt.timedelta(hours=9))
POLLS_URL = "https://idollivedb.fugaapp.site/polls/"

PER_IMAGE = 12          # 1 枚に並べる数。スマホの幅で続きの文まで読めるのは 12〜14 件だった
MAX_TODAY_PER_IMAGE = 14  # 本日締切は全部載せる。これを超えたら 2 枚に分ける (X は 1 投稿 4 枚まで)
NEW_DAYS = 3
NEW_PER_AUTHOR = 3
OTHERS_PER_AUTHOR = 2
CLOSE_HOUR = 4          # お題を締め切る時刻 (imas-live-api/src/poll_deadline.ts と同じ)
ROTATION_DAYS = 14      # その他のお題は、この日数で一回りする (変えたら _FILL_ORDER も直す)


class Poll(NamedTuple):
    id: str
    title: str
    target_type: str
    author: str          # 同じ作者かどうかだけが分かる番号 (ユーザー ID は受け取らない)
    created_at: dt.datetime
    ends_at: dt.datetime
    votes: int
    core: Core

    @property
    def parts(self) -> tuple[str, str, str]:
        return split_title(self.title, self.core)


class Selection(NamedTuple):
    today: list[Poll]
    new: list[Poll]
    others: list[Poll]


def parse_time(value: str) -> dt.datetime:
    """D1 の日時 (UTC。'2026-12-22 03:00:00' と ISO 形式が混ざっている) を日本時間にする。"""
    t = dt.datetime.fromisoformat(value.strip().replace("Z", "+00:00"))
    return (t if t.tzinfo else t.replace(tzinfo=dt.timezone.utc)).astimezone(JST)


def load_polls(rows: list[dict]) -> list[Poll]:
    titles = [" ".join(r["title"].split()) for r in rows]
    finder = CoreFinder(titles)
    return [
        Poll(r["id"], title, r["target_type"], str(r["author"]), parse_time(r["created_at"]),
             parse_time(r["ends_at"]), int(r["votes"]), finder.find(title))
        for r, title in zip(rows, titles) if title
    ]


def _take(polls: list[Poll], limit: int, per_author: int) -> list[Poll]:
    seen: collections.Counter = collections.Counter()
    out = []
    for p in polls:
        if len(out) >= limit:
            break
        if seen[p.author] < per_author:
            seen[p.author] += 1
            out.append(p)
    return out


def _easy_to_read(p: Poll) -> bool:
    """ぱっと見て何のお題か分かるもの。その他のお題は数が多いので、ここから選ぶ。"""
    before, word, _ = p.parts
    return p.core.sure and len(p.title) <= 26 and len(word) >= 3 and len(before) <= 8


def _hash(text: str) -> int:
    return int.from_bytes(hashlib.sha256(text.encode()).digest()[:8], "big")


# 当番の日まであと何日のお題から順に使うか。0 (当番) が先頭で、足りない分は当番から離れたもので
# 埋める。k を使う日の翌日に k-1 を使うと 2 日続けて同じお題が出るので、隣り合う数は離して置く。
_FILL_ORDER = [0, 7, 3, 10, 5, 12, 8, 4, 11, 6, 13, 9, 2, 1]


def _turn(p: Poll, day: dt.date) -> tuple[int, int]:
    """その他のお題に出る順番。小さいほど先。

    載せた記録を持たずに回すため、お題ごとに ID から当番の日を決める。
    """
    days_left = (_hash(p.id) - day.toordinal()) % ROTATION_DAYS
    return _FILL_ORDER.index(days_left), _hash(f"{p.id}:{day.toordinal() // ROTATION_DAYS}")


def today_ends(at: dt.datetime) -> dt.datetime:
    """「本日締切」に入れる締切の終わり。お題は朝 4 時に締め切るので、昼に出す画像では翌朝 4 時。

    4 時に締め切るようになる前のお題 (時刻はばらばら) も、同じ区切りで分ける。
    """
    close = dt.datetime.combine(at.date(), dt.time(CLOSE_HOUR), JST)
    return close if at < close else close + dt.timedelta(days=1)


def closing_note(at: dt.datetime) -> str:
    """「本日締切」の横の小さい字。日付が変わってから朝 4 時までは、同じ日の朝なので「明日の」を付けない。"""
    return "朝4時まで" if today_ends(at).date() == at.date() else "明日の朝4時まで"


def shows_times(today: list[Poll], at: dt.datetime) -> bool:
    """行ごとの締切の時刻を出すか。全部が朝 4 時なら、見出しの横の字で分かるので出さない。"""
    return any(p.ends_at != today_ends(at) for p in today)


def select(polls: list[Poll], at: dt.datetime) -> Selection:
    today_end = today_ends(at)
    next_post = at + dt.timedelta(days=1)
    is_open = [p for p in polls if p.created_at <= at < p.ends_at]

    today = sorted((p for p in is_open if p.ends_at <= today_end), key=lambda p: (p.ends_at, p.id))
    rest = [p for p in is_open if p.ends_at > today_end]

    newest = sorted((p for p in rest if p.created_at > at - dt.timedelta(days=NEW_DAYS)),
                    key=lambda p: (p.created_at, p.id), reverse=True)
    new = _take(newest, PER_IMAGE, NEW_PER_AUTHOR)
    shown = {p.id for p in new}
    rest = [p for p in rest if p.id not in shown]

    # 次の投稿までに締め切るお題は「本日締切」に載る機会が無いので、先に入れる。
    last_chance = sorted((p for p in rest if p.ends_at <= next_post), key=lambda p: (p.ends_at, p.id))
    # 次の投稿の「本日締切」に載るものは、ここでは出さない。
    # その次の昼までのものは次の投稿で先に入るので、2 日続けて出ないように後回しにする。
    pool = sorted(
        (p for p in rest if p.ends_at > today_end + dt.timedelta(days=1) and _easy_to_read(p)),
        key=lambda p: (p.ends_at <= next_post + dt.timedelta(days=1), _turn(p, at.date())),
    )
    last_chance = last_chance[:PER_IMAGE]
    others = last_chance + _take(pool, PER_IMAGE - len(last_chance), OTHERS_PER_AUTHOR)
    return Selection(today, new, others)


def split_today(today: list[Poll]) -> list[list[Poll]]:
    if len(today) <= MAX_TODAY_PER_IMAGE:
        return [today] if today else []
    half = (len(today) + 1) // 2
    return [today[:half], today[half:]]


# 投稿の文に入れると、知らない人への通知・別のリンク・タグになってしまう題は入れない。
_UNSAFE_IN_POST = re.compile(r"[@＠#＃$]|https?:|\w\.[a-z]{2}", re.IGNORECASE)
POST_PICKS = 3          # 文に入れるお題の数
POST_MAX_LENGTH = 280   # X の上限 (全角は 2、半角は 1、URL は長さによらず 23 と数える)


def x_length(text: str) -> int:
    """X の数え方での長さ。"""
    urls = re.findall(r"https?://\S+", text)
    rest = re.sub(r"https?://\S+", "", text)
    narrow = sum(ord(c) <= 0x10FF or 0x2000 <= ord(c) <= 0x200D or 0x2010 <= ord(c) <= 0x201F
                 or 0x2032 <= ord(c) <= 0x2037 for c in rest)
    return len(rest) * 2 - narrow + len(urls) * 23


def _compose(titles: list[str], day: dt.date) -> str:
    blocks = ["【開催中のお題一覧】", f"{day.month}/{day.day} 時点の開催中お題です"]
    if titles:
        blocks.append("\n".join(f"・{t}" for t in titles))
    return "\n\n".join([*blocks, "投票お願いします！", POLLS_URL, "#アイドルライブDB"])


def _post_picks(sel: Selection, at: dt.datetime) -> list[Poll]:
    """文に入れるお題。今夜締め切るもの (18 時から翌朝 4 時) から先に、足りなければ新しいお題などから足す。

    先の 2 つが曲のお題だけ・アイドルのお題だけなら、3 つ目はもう一方から選ぶ。
    """
    evening = today_ends(at) - dt.timedelta(hours=10)
    tonight = sorted((p for p in sel.today if p.ends_at >= evening), key=lambda p: (p.votes, p.id), reverse=True)
    daytime = [p for p in reversed(sel.today) if p.ends_at < evening]
    ranked = []
    for group in (tonight, sel.new, sel.others, daytime):
        usable = [p for p in group if not _UNSAFE_IN_POST.search(p.title)]
        ranked += sorted(usable, key=lambda p: not _easy_to_read(p))  # 一目で分かる題を先に (並びは保つ)

    picks: list[Poll] = []
    while len(picks) < POST_PICKS:
        fits = [p for p in ranked if p not in picks
                and x_length(_compose([q.title for q in [*picks, p]], at.date())) <= POST_MAX_LENGTH]
        if not fits:
            break
        kinds = {p.target_type == "song" for p in picks}
        other_kind = [p for p in fits if (p.target_type == "song") not in kinds]
        picks.append(other_kind[0] if len(picks) == POST_PICKS - 1 and len(kinds) == 1 and other_kind else fits[0])
    return picks


def post_text(sel: Selection, at: dt.datetime) -> str:
    """X に出す文 (2026-12-25 に fuga が決めた形)。題は画像のとおりに写し、件数や票数は入れない。"""
    return _compose([p.title for p in _post_picks(sel, at)], at.date()) + "\n"
