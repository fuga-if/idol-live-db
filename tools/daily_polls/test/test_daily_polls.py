#!/usr/bin/env python3
"""毎日のお題投稿 (tools/daily_polls) のユニットテスト。ネットワークには出ない。

    python3 -m unittest discover -s tools/daily_polls/test -p 'test_*.py'

画像のテストは Pillow (libraqm 付き) があるときだけ走る。CI では daily-polls.yml が同じテストを
Pillow 入りで回す。
"""
from __future__ import annotations

import datetime as dt
import json
import sqlite3
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import make  # noqa: E402
import pick  # noqa: E402
from core_word import CoreFinder, split_title  # noqa: E402

try:
    from PIL import features
    HAS_PILLOW = features.check("raqm")
except ImportError:
    HAS_PILLOW = False

NOON = dt.datetime(2026, 12, 23, 12, tzinfo=pick.JST)


def row(id, title="料理の時に流したい曲は？", ends="2027-01-05 00:00:00", created="2026-12-01 00:00:00",
        author="a", votes=0, kind="song"):
    return {"id": id, "title": title, "target_type": kind, "created_at": created, "ends_at": ends,
            "author": author, "votes": votes}


def select(rows, at=NOON):
    return pick.select(pick.load_polls(rows), at)


def ids(polls):
    return [p.id for p in polls]


class TestCoreWord(unittest.TestCase):
    TITLES = [
        "トンチキソングと言えば", "「三拍子」といえば思い浮かぶ曲は？", "一緒にカフェ巡りをしたいアイドルは？",
        "アイマス未履修、知らない人でも有名なアイドルは？", "なんか似てる2人", "ドヤ顔が似合うアイドル",
    ]

    LONG = ("｢BRAND NEW FIELD1回分の茹で時間で良い感じの半熟卵が出来る｣というツイートがバズった後に"
            "そのやり方でゆで卵を作ってるアイドルは？")

    def parts(self, title):
        return split_title(title, CoreFinder(self.TITLES).find(title))

    def test_picks_the_topic(self):
        self.assertEqual(self.parts("トンチキソングと言えば"), ("", "トンチキソング", "と言えば"))
        self.assertEqual(self.parts("一緒にカフェ巡りをしたいアイドルは？"), ("一緒に", "カフェ巡り", "をしたいアイドルは？"))
        self.assertEqual(self.parts("ドヤ顔が似合うアイドル"), ("", "ドヤ顔", "が似合うアイドル"))

    def test_brackets_and_commas_stay_with_the_core(self):
        self.assertEqual(self.parts("「三拍子」といえば思い浮かぶ曲は？"), ("", "「三拍子」", "といえば思い浮かぶ曲は？"))
        self.assertEqual(self.parts("アイマス未履修、知らない人でも有名なアイドルは？")[1], "アイマス未履修、")

    def test_names_and_quotes_are_not_cut(self):
        self.assertEqual(self.parts("CINDERELLA MASTERが出てほしいアイドル")[1], "CINDERELLA MASTER")
        self.assertEqual(self.parts("ROSE〜禁じられた恋〜をカバーしてほしいユニットは？")[1], "ROSE〜禁じられた恋〜")
        self.assertEqual(self.parts("「君のステージ衣装、本当は…」を歌ってほしいアイドル")[1], "「君のステージ衣装、本当は…」")

    def test_a_long_quote_stays_whole_in_the_small_text(self):
        before, word, _ = self.parts(self.LONG)
        self.assertEqual(before, "｢BRAND NEW FIELD1回分の茹で時間で良い感じの半熟卵が出来る｣という")
        self.assertEqual(word, "ツイート")

    def test_title_is_never_changed(self):
        for title in self.TITLES + [self.LONG, "？", "あ", "っすドル", "あ" * 80, "ケーキ入刀です！"]:
            self.assertEqual("".join(self.parts(title)), title)


class TestSelect(unittest.TestCase):
    def test_times_are_japanese(self):
        self.assertEqual(pick.parse_time("2026-12-22 15:00:00").isoformat(), "2026-12-23T00:00:00+09:00")
        self.assertEqual(pick.parse_time("2026-12-22T15:00:00.000Z").isoformat(), "2026-12-23T00:00:00+09:00")

    def test_today_is_until_four_in_the_morning_in_deadline_order(self):
        sel = select([
            row("noon", ends="2026-12-23 03:00:00"),       # 正午ちょうどに締切 = もう投票できない
            row("night", ends="2026-12-23 14:59:00"),
            row("midnight", ends="2026-12-23 15:00:00"),
            row("morning", ends="2026-12-23 19:00:00"),
            row("next", ends="2026-12-23 19:00:01"),
            row("soon", ends="2026-12-23 03:01:00"),
        ])
        self.assertEqual(ids(sel.today), ["soon", "night", "midnight", "morning"])
        self.assertEqual(ids(sel.others), ["next"])        # 次の投稿の前に締め切る

    def test_times_are_left_out_when_every_poll_closes_at_four(self):
        at_four, evening = row("a", ends="2026-12-23 19:00:00"), row("b", ends="2026-12-23 12:00:00")
        self.assertFalse(pick.shows_times(select([at_four]).today, NOON))
        self.assertTrue(pick.shows_times(select([at_four, evening]).today, NOON))

    def test_today_after_midnight_ends_this_morning(self):
        rows = [row("this", "今朝までの曲", "2026-12-23 19:00:00"), row("tomorrow", "翌朝までの曲", "2026-12-24 19:00:00")]
        night, morning = NOON + dt.timedelta(hours=14), NOON + dt.timedelta(hours=16)
        self.assertEqual(ids(select(rows, night).today), ["this"])
        self.assertEqual(pick.closing_note(night), "朝4時まで")
        self.assertIn("・今朝までの曲\n\n", pick.post_text(select(rows, night), night))
        self.assertEqual(ids(select(rows, morning).today), ["tomorrow"])
        self.assertEqual([pick.closing_note(t) for t in (morning, NOON)], ["明日の朝4時まで"] * 2)

    def test_tomorrow_afternoon_waits_for_tomorrow(self):
        sel = select([row("tomorrow", ends="2026-12-24 08:00:00")])
        self.assertEqual(sel, ([], [], []))

    def test_new_is_newest_first_with_a_limit_per_author(self):
        rows = [row(f"n{i}", created=f"2026-12-22 0{i}:00:00") for i in range(5)]
        rows.append(row("other", created="2026-12-21 00:00:00", author="b"))
        rows.append(row("old", created="2026-12-20 02:00:00", author="c"))
        sel = select(rows)
        self.assertEqual(ids(sel.new), ["n4", "n3", "n2", "other"])

    def test_not_opened_yet_is_left_out(self):
        self.assertEqual(select([row("future", created="2026-12-23 04:00:00")]), ([], [], []))

    def test_nothing_appears_twice(self):
        rows = [row(f"p{i}", author=str(i), created=f"2026-12-{1 + i % 22:02d} 00:00:00",
                    ends=f"2026-12-{23 + i % 9:02d} {i % 24:02d}:30:00") for i in range(200)]
        sel = select(rows)
        shown = ids(sel.today) + ids(sel.new) + ids(sel.others)
        self.assertEqual(len(shown), len(set(shown)))

    def test_others_rotate(self):
        rows = [row(f"p{i}", "トンチキソングと言えば", "2027-02-01 00:00:00", author=str(i)) for i in range(100)]
        seen = set()
        previous: set = set()
        for day in range(pick.ROTATION_DAYS):
            shown = set(ids(select(rows, NOON + dt.timedelta(days=day)).others))
            self.assertEqual(len(shown), pick.PER_IMAGE)
            self.assertFalse(shown & previous, "2 日続けて同じお題が出た")
            seen |= shown
            previous = shown
        self.assertGreaterEqual(len(seen), 95)

    def test_many_closing_polls_are_split_in_two(self):
        polls = pick.load_polls([row(f"p{i}") for i in range(15)])
        self.assertEqual([len(p) for p in pick.split_today(polls)], [8, 7])
        self.assertEqual([len(p) for p in pick.split_today(polls[:14])], [14])
        self.assertEqual(pick.split_today([]), [])


class TestPostText(unittest.TestCase):
    def text(self, rows):
        return pick.post_text(select(rows), NOON)

    def picks(self, rows):
        return [line[1:] for line in self.text(rows).splitlines() if line.startswith("・")]

    def test_shape(self):
        self.assertEqual(self.text([
            row("a", "昼に締め切るお題の曲", "2026-12-23 05:00:00", votes=99),
            row("b", "こたつで寝ると叱ってくれるアイドル", "2026-12-23 10:00:00", votes=5, kind="idol"),
            row("c", "「三拍子」といえば思い浮かぶ曲は？", "2026-12-23 15:00:00", votes=7),
            row("d", "トンチキソングと言えば", "2026-12-23 09:00:00", votes=6),
        ]), """【開催中のお題一覧】

12/23 時点の開催中お題です

・「三拍子」といえば思い浮かぶ曲は？
・トンチキソングと言えば
・こたつで寝ると叱ってくれるアイドル

投票お願いします！

https://idollivedb.fugaapp.site/polls/

#アイドルライブDB
""")

    def test_third_one_comes_from_the_other_kind(self):
        tonight = [row(f"t{i}", f"トンチキソング{i}と言えば", "2026-12-23 10:00:00", votes=9 - i) for i in range(4)]
        new = row("n", "あくタイプのアイドル", created="2026-12-22 00:00:00", kind="idol")
        self.assertEqual(self.picks([*tonight, new]), ["トンチキソング0と言えば", "トンチキソング1と言えば", "あくタイプのアイドル"])
        self.assertEqual(self.picks(tonight)[2], "トンチキソング2と言えば")

    def test_new_ones_fill_in_when_few_close_tonight(self):
        self.assertEqual(self.picks([
            row("d", "昼に締め切るお題の曲", "2026-12-23 05:00:00"),
            row("n", "あくタイプのアイドル", created="2026-12-22 00:00:00", kind="idol"),
            row("t", "トンチキソングと言えば", "2026-12-23 10:00:00"),
        ]), ["トンチキソングと言えば", "あくタイプのアイドル", "昼に締め切るお題の曲"])

    def test_leaves_out_mentions_links_and_tags(self):
        for bad in ("@someone が歌う曲", "#推し の曲", "example.com の曲", "HTTPS://a の曲"):
            self.assertEqual(self.picks([row("x", bad, "2026-12-23 10:00:00"), row("y", "普通の曲", "2026-12-23 09:30:00")]),
                             ["普通の曲"], bad)

    def test_stays_within_the_limit_of_x(self):
        rows = [row(f"l{i}", "あ" * 60 + str(i), "2026-12-23 10:00:00") for i in range(3)]
        self.assertEqual(len(self.picks(rows)), 1)
        self.assertLessEqual(pick.x_length(self.text(rows)), 280)

    def test_no_polls_to_name(self):
        self.assertNotIn("・", self.text([]))
        self.assertIn("お題です\n\n投票お願いします！", self.text([]))


class TestQuery(unittest.TestCase):
    def test_leaves_out_reported_hidden_and_closed(self):
        db = sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        db.row_factory = sqlite3.Row
        db.executescript("""
            CREATE TABLE polls (id, title, target_type, created_by, created_at, ends_at, status, report_count, reviewed_at);
            CREATE TABLE poll_entries (poll_id, vote_count);
        """)
        db.executemany("INSERT INTO polls VALUES (?, 't', 'song', ?, '2026-01-01 00:00:00', ?, ?, ?, ?)", [
            ("ok", "user-1", "2999-01-01 00:00:00", "active", 0, None),
            ("reviewed", "user-1", "2999-01-01T00:00:00Z", "active", 2, "2026-01-02"),
            ("reported", "user-2", "2999-01-01 00:00:00", "active", 1, None),
            ("hidden", "user-2", "2999-01-01 00:00:00", "hidden", 0, None),
            ("closed", "user-2", "2020-01-01 00:00:00", "active", 0, None),
        ])
        db.execute("INSERT INTO poll_entries VALUES ('ok', 3), ('ok', 4)")
        rows = {r["id"]: dict(r) for r in db.execute(make.SQL)}
        self.assertEqual(set(rows), {"ok", "reviewed"})
        self.assertEqual((rows["ok"]["votes"], rows["reviewed"]["votes"]), (7, 0))
        self.assertEqual(rows["ok"]["author"], rows["reviewed"]["author"])
        self.assertNotIn("user-1", json.dumps(rows))


@unittest.skipUnless(HAS_PILLOW, "Pillow (libraqm 付き) が無い")
class TestImages(unittest.TestCase):
    def test_makes_the_images_and_the_text(self):
        rows = [row(f"t{i}", ends=f"2026-12-23 {4 + i % 10:02d}:00:00") for i in range(15)]
        rows += [row("n", "あ" * 80, created="2026-12-22 00:00:00", kind="idol")]
        with tempfile.TemporaryDirectory() as tmp:
            src, out = Path(tmp, "polls.json"), Path(tmp, "out")
            src.write_text(json.dumps(rows), encoding="utf-8")
            out.mkdir()
            (out / "3-others.png").write_text("前の日の残り", encoding="utf-8")
            argv = ["make.py", "--input", str(src), "--at", "2026-12-23T12:00", "--out", str(out)]
            with mock.patch.object(sys, "argv", argv), mock.patch("builtins.print"):
                self.assertEqual(make.main(), 0)
            self.assertEqual(sorted(p.name for p in out.iterdir()),
                             ["1-today-2.png", "1-today.png", "2-new.png", "post.txt"])
            from PIL import Image
            with Image.open(out / "1-today.png") as im:
                self.assertEqual(im.size, (1200, 1600))

    def test_a_title_is_left_out_when_a_letter_is_missing(self):
        import draw
        self.assertTrue(draw.can_draw("\U0001f384クリスマスといえば？"))   # 絵文字は飛ばして描く
        self.assertFalse(draw.can_draw("\U00020bb7野の曲は？"))         # 字が抜けると別の名前になる

    def test_every_row_stays_inside(self):
        import draw
        titles = ["あ" * 80, "ABCDEFGHIJKLMNOPQRSTUVWXYZ " * 2, "ア" * 80, "とても長い前置き" * 8 + "「推し」は？",
                  "｢BRAND NEW FIELD1回分の茹で時間で良い感じの半熟卵が出来る｣というツイートがバズった後にそのやり方でゆで卵を作ってるアイドルは？"]
        right = draw.W - draw.MARGIN - 118
        for poll in pick.load_polls([row(str(i), t) for i, t in enumerate(titles)]):
            for count in (1, 6, 14):
                h = (draw.H - draw.HEADER - draw.FOOTER) / count
                before, word, size, lines, sub, x = draw._layout_row(poll, h, right)
                # 折り返しは句読点を行頭に送らないので、1 字ぶんまでのはみ出しは許す。
                for line in lines:
                    self.assertLessEqual(x + draw.width(line, "Regular", sub), right + sub, poll.title)
                if before and draw.MARGIN + draw.width(before, "Regular", sub * 0.86) > x and count < 14:
                    self.assertLessEqual(len(lines), 1, "続きが前置きに重なる: " + poll.title)
                self.assertLessEqual(draw.MARGIN + draw.width(word, "ExtraBold", size), right, poll.title)


if __name__ == "__main__":
    unittest.main()
