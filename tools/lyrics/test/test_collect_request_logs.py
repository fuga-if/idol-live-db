#!/usr/bin/env python3
"""collect_request_logs.py のユニットテスト (API 応答のフィクスチャで集計を固定する)。

    python3 -m unittest discover -s tools/lyrics/test -p 'test_*.py'

ネットワークには一切出ない。post_query に渡す opener を差し替えて、
Cloudflare Telemetry Query API の応答形を模したフィクスチャを返す。
"""

import datetime as dt
import json
import os
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import collect_request_logs as C  # noqa: E402


_next_id = iter(range(1, 10**6))


def event(message, event_id=None):
    """Workers Logs の 1 イベント (必要なキーだけ)。

    id は本番と同じく 1 件ごとに違う値にする。同じ id を並べると重複除去に
    落とされ、テストが「重複除去のテスト」に化けてしまう。
    """
    if event_id is None:
        event_id = "auto%d" % next(_next_id)
    return {"$metadata": {"id": event_id, "message": message}, "dataset": "cloudflare-workers"}


def lyrics_event(song_id, event_id=None):
    """本番の形: JSON ログの項目は source の下に入り、message は無い。"""
    if event_id is None:
        event_id = "auto%d" % next(_next_id)
    return {
        "source": {"event": "lyrics_read", "song_id": song_id},
        "$workers": {"scriptName": "imas-live-api"},
        "$metadata": {"id": event_id, "service": "imas-live-api"},
        "dataset": "cloudflare-workers",
    }


def lyrics_message_event(song_id, event_id=None):
    """文字列のまま message に載る形 (旧想定)。こちらも数える。"""
    return event(json.dumps({"event": "lyrics_read", "song_id": song_id}), event_id)


def response(events):
    return {"success": True, "result": {"events": {"events": events}}}


class FakeApi:
    """opener 差し替え用。呼ばれた body を記録し、用意した応答を順に返す。"""

    def __init__(self, pages):
        self.pages = list(pages)
        self.bodies = []

    def __call__(self, url, payload, token):
        self.bodies.append(json.loads(payload.decode("utf-8")))
        self.url = url
        return self.pages.pop(0) if self.pages else response([])


DAY = dt.date(2026, 9, 1)


class TestParseEvent(unittest.TestCase):
    def test_other_json_log_is_ignored(self):
        # 別の構造化ログが includes フィルタに引っかかっても数えない。
        self.assertIsNone(C.parse_event(event('{"event":"song_detail_lyrics_rate_limited"}')))

    def test_plain_string_log_is_ignored(self):
        self.assertIsNone(C.parse_event(event("lyrics_read っぽい素の文字列")))

    def test_structured_event_is_counted(self):
        self.assertEqual(C.parse_event(lyrics_event("gakuen_the_cute")), "gakuen_the_cute")

    def test_top_level_event_is_counted(self):
        e = {"event": "lyrics_read", "song_id": "y", "$metadata": {"id": "t1"}}
        self.assertEqual(C.parse_event(e), "y")

    def test_other_source_event_is_ignored(self):
        e = {"source": {"event": "song_detail_lyrics_rate_limited"}, "$metadata": {"id": "t2"}}
        self.assertIsNone(C.parse_event(e))

    def test_message_json_event_is_counted(self):
        self.assertEqual(C.parse_event(lyrics_message_event("x")), "x")

    def test_query_filters_on_event_field(self):
        body = C.build_query(0, 1)
        keys = [(f["key"], f["operation"], f["value"]) for f in body["parameters"]["filters"]]
        self.assertIn(("event", "eq", "lyrics_read"), keys)
        self.assertNotIn("$metadata.message", [k for k, _, _ in keys])

    def test_broken_event_does_not_raise(self):
        self.assertIsNone(C.parse_event({}))
        self.assertIsNone(C.parse_event({"$metadata": {"message": None}}))


class TestCollectDay(unittest.TestCase):
    def test_counts_per_song(self):
        api = FakeApi([response([
            lyrics_event("a"), lyrics_event("b"), lyrics_event("a"),
            event("何か別のログ"),
        ])])
        counts, seen = C.collect_day("tok", DAY, opener=api)
        self.assertEqual(counts, {"a": 2, "b": 1})
        self.assertEqual(seen, 4)

    def test_unreadable_events_are_not_zero(self):
        # 引けたのに読めないなら 0 回ではなく失敗にする。
        api = FakeApi([response([event("何か別のログ"), event("もう 1 件")])])
        with self.assertRaises(C.ApiError):
            C.collect_day("tok", DAY, opener=api)

    def test_stops_when_cursor_does_not_advance(self):
        # 同じページを返し続ける API でも無限ループせず、二重計上もしない。
        same = [lyrics_event("a", "id%d" % i) for i in range(C.PAGE_SIZE)]
        api = FakeApi([response(same)] * 5)
        with self.assertRaisesRegex(C.ApiError, "カーソル"):
            C.collect_day("tok", DAY, opener=api)
        # 2 回目でカーソルが進んでいないと分かって止まる。
        self.assertEqual(len(api.bodies), 2)

    def test_overlapping_pages_are_not_double_counted(self):
        # カーソル行を含む向きにページが動くと境目が 1 件重なる。重複は落とす。
        page1 = [lyrics_event("a", "id%d" % i) for i in range(C.PAGE_SIZE)]
        page2 = [page1[-1], lyrics_event("b", "id-new")]
        api = FakeApi([response(page1), response(page2)])
        counts, seen = C.collect_day("tok", DAY, opener=api)
        self.assertEqual(counts, {"a": C.PAGE_SIZE, "b": 1})
        self.assertEqual(seen, C.PAGE_SIZE + 1)

    def test_api_error_response_raises(self):
        api = FakeApi([{"success": False, "errors": [{"message": "bad token"}]}])
        with self.assertRaises(C.ApiError):
            C.collect_day("tok", DAY, opener=api)

    def test_malformed_response_is_not_zero(self):
        for bad in (None, {}, {"success": True}, {"success": True, "result": {"events": {}}}):
            with self.subTest(bad=bad), self.assertRaises(C.ApiError):
                C.collect_day("tok", DAY, opener=FakeApi([bad]))

    def test_page_limit_is_not_a_complete_day(self):
        api = FakeApi([response([lyrics_event("a") for _ in range(C.PAGE_SIZE)])])
        with patch.object(C, "MAX_PAGES_PER_DAY", 1), self.assertRaises(C.ApiError):
            C.collect_day("tok", DAY, opener=api)

    def test_event_without_id_is_not_counted_as_complete(self):
        with self.assertRaises(C.ApiError):
            C.collect_day("tok", DAY, opener=FakeApi([response([{"$metadata": {}}])]))

    def test_short_page_below_reported_total_is_incomplete(self):
        r = response([lyrics_event("a")])
        r["result"]["events"]["count"] = 2
        with self.assertRaisesRegex(C.ApiError, "取得が不足"):
            C.collect_day("tok", DAY, opener=FakeApi([r]))

    def test_sampling_is_not_an_exact_count(self):
        r = response([])
        r["result"]["statistics"] = {"abr_level": 2}
        with self.assertRaisesRegex(C.ApiError, "間引いた"):
            C.collect_day("tok", DAY, opener=FakeApi([r]))

    def test_bad_lyrics_payload_is_not_zero(self):
        r = response([event('{"event":"lyrics_read"}')])
        with self.assertRaisesRegex(C.ApiError, "song_id"):
            C.collect_day("tok", DAY, opener=FakeApi([r]))


class TestRetention(unittest.TestCase):
    def test_expired_day_never_creates_zero_file(self):
        with tempfile.TemporaryDirectory() as d, patch.dict(os.environ, {"CLOUDFLARE_OBSERVABILITY_TOKEN": "tok"}):
            with patch.object(C, "collect_day") as collect, self.assertRaisesRegex(SystemExit, "保持期限外"):
                C.main(["--date", "2026-01-01", "--out-dir", d])
            collect.assert_not_called()
            self.assertEqual(os.listdir(d), [])

    def test_expired_saved_day_is_never_overwritten(self):
        with tempfile.TemporaryDirectory() as d, patch.dict(os.environ, {"CLOUDFLARE_OBSERVABILITY_TOKEN": "tok"}):
            path = os.path.join(d, "2026-01-01.tsv")
            C.write_tsv(path, {"a": 7})
            with patch.object(C, "collect_day") as collect:
                C.main(["--date", "2026-01-01", "--out-dir", d])
            collect.assert_not_called()
            with open(path) as f:
                self.assertIn("a\t7", f.read())

    def test_future_day_rejected(self):
        with patch.dict(os.environ, {"CLOUDFLARE_OBSERVABILITY_TOKEN": "tok"}):
            with self.assertRaisesRegex(SystemExit, "終了していない"):
                C.main(["--date", "2099-01-01"])


class TestWriteTsv(unittest.TestCase):
    def test_sorted_and_idempotent(self):
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "2026-09-01.tsv")
            C.write_tsv(path, {"b": 1, "a": 5, "c": 1})
            with open(path, encoding="utf-8") as f:
                first = f.read()
            self.assertEqual(first, "song_id\tcount\na\t5\nb\t1\nc\t1\n")
            # 同じ日を引き直しても同じ中身 = 冪等 (差分が出ない)。
            C.write_tsv(path, {"c": 1, "a": 5, "b": 1})
            with open(path, encoding="utf-8") as f:
                self.assertEqual(f.read(), first)


class TestTargetDays(unittest.TestCase):
    def test_explicit_date(self):
        args = type("A", (), {"date": "2026-09-01", "days": 3})()
        self.assertEqual(C.target_days(args), [DAY])

    def test_defaults_to_three_days_back_from_yesterday(self):
        args = type("A", (), {"date": None, "days": 3})()
        days = C.target_days(args)
        today = dt.datetime.now(dt.timezone.utc).date()
        self.assertEqual(days, [today - dt.timedelta(days=i) for i in (1, 2, 3)])


if __name__ == "__main__":
    unittest.main()
