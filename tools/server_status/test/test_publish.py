#!/usr/bin/env python3
"""publish.py のテスト。通信はしない。

    python3 -m unittest discover -s tools/server_status/test -p 'test_*.py'
"""

import datetime as dt
import os
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import publish as P  # noqa: E402

NOW = dt.datetime(2026, 12, 29, 12, 0, tzinfo=P.UTC)
H = dt.timedelta(hours=1)


def status_row(status, requests, errors=0, **dims):
    return {"dimensions": dict(httpResponseStatus=status, **dims), "sum": {"requests": requests, "errors": errors}}


def version_row(version, at):
    return {"dimensions": {"scriptVersion": version, "datetimeFiveMinutes": P.iso(at)}, "sum": {"requests": 1}}


def fake_graphql(version_rows):
    def answer(token, account, worker, selections):
        out = {}
        for alias in selections:
            if alias == "versions":
                out[alias] = version_rows
            elif alias == "hours":
                out[alias] = [status_row(200, 10, datetimeHour=P.iso(NOW - H))]
            elif alias.endswith("_t"):
                out[alias] = [{"quantiles": {"requestDurationP50": 12400, "requestDurationP95": 1234000}}]
            else:
                out[alias] = [status_row(200, 150 if alias.startswith("a") else 100)]
        return out
    return answer


class TestSummarize(unittest.TestCase):
    def test_5xx_and_exceptions_are_errors_without_double_count(self):
        s = P.summarize([], [status_row(200, 90), status_row(404, 5), status_row(500, 3, 3), status_row(0, 2, 1)])
        self.assertEqual((s["requests"], s["errors"]), (100, 4))

    def test_no_requests(self):
        s = P.summarize([{"quantiles": {"requestDurationP50": 0}}], [])
        self.assertEqual((P.rate(s), P.ms(s["p50"])), ("—", "—"))

    def test_tiny_rate_is_not_zero(self):
        self.assertEqual(P.rate({"requests": 1000000, "errors": 1}), "0.01% 未満")

    def test_fast_response_is_not_zero(self):
        self.assertEqual((P.ms(464), P.ms(46136)), ("1 ms 未満", "46 ms"))

    def test_change(self):
        self.assertEqual([P.change(9, 896), P.change(100, 75), P.change(100, 1200)], ["", " (-25%)", " (12 倍)"])

    def test_only_fetch_is_counted(self):
        self.assertIn('eventType: "fetch"', P.select("imas-live-api", NOW - H, NOW, "x"))


class TestDeploys(unittest.TestCase):
    def test_first_seen_version_is_not_a_deploy(self):
        rows = [version_row("old", NOW - 300 * H), version_row("new", NOW - 5 * H),
                version_row("new", NOW - 7 * H), version_row("old", NOW - 1 * H)]
        self.assertEqual(P.find_deploys(rows, NOW), [NOW - 7 * H])

    def test_older_than_a_week_is_dropped(self):
        rows = [version_row("a", NOW - 330 * H), version_row("b", NOW - 200 * H)]
        self.assertEqual(P.find_deploys(rows, NOW), [])

    def test_window_stops_at_next_deploy(self):
        rows = [version_row("a", NOW - 300 * H), version_row("b", NOW - 50 * H), version_row("c", NOW - 40 * H)]
        with patch.object(P, "graphql", fake_graphql(rows)):
            r = P.collect("t", "acc", "imas-live-api", NOW)
        self.assertEqual([d["length"] for d in r["deploys"]], [24 * H, 10 * H])
        self.assertEqual(r["deploys"][0]["after"]["requests"], 150)
        self.assertEqual(r["deploys"][0]["before"]["requests"], 100)


class TestRender(unittest.TestCase):
    def render(self, rows):
        with patch.object(P, "graphql", fake_graphql(rows)):
            return P.render([P.collect("t", "SECRET-ACCOUNT", n, NOW) for n, _ in P.WORKERS], NOW)

    def test_comparison_row(self):
        body = self.render([version_row("ver-old", NOW - 300 * H), version_row("ver-new", NOW - 10 * H)])
        self.assertIn("| 12/29 11:00 | 10 時間 | 100 → **150** (+50%) | 0.00% → **0.00%** "
                      "| 12 ms → **12 ms** | 1,234 ms → **1,234 ms** |", body)
        self.assertIn("更新 12/29 21:00", body)

    def test_no_ids_in_public_text(self):
        body = self.render([version_row("ver-old", NOW - 300 * H), version_row("ver-new", NOW - 10 * H)])
        for secret in ("SECRET-ACCOUNT", "ver-new", "ver-old"):
            self.assertNotIn(secret, body)

    def test_fresh_deploy_is_not_compared_yet(self):
        body = self.render([version_row("a", NOW - 300 * H), version_row("b", NOW - H / 6)])
        self.assertIn("まだ短いので次の更新で", body)

    def test_no_deploys(self):
        self.assertIn("この 7 日間のデプロイはありません。", self.render([]))


class TestPublish(unittest.TestCase):
    def run_publish(self, issues):
        calls = []

        def fake(method, path, body=None):
            calls.append((method, path))
            return issues if method == "GET" else {"html_url": "u"}
        with patch.object(P, "github", fake):
            P.publish("本文")
        return calls[1]

    def test_creates_once_then_updates(self):
        self.assertEqual(self.run_publish([]), ("POST", "/issues"))
        mine = {"number": 7, "user": {"login": P.ISSUE_AUTHOR}}
        self.assertEqual(self.run_publish([mine]), ("PATCH", "/issues/7"))

    def test_never_touches_issues_by_people(self):
        self.assertEqual(self.run_publish([{"number": 8, "user": {"login": "someone"}}]), ("POST", "/issues"))


class TestErrors(unittest.TestCase):
    def test_api_error_does_not_leak_the_message(self):
        reply = {"errors": [{"message": "account SECRET-ACCOUNT denied", "extensions": {"code": "authz"}}]}
        with patch.object(P, "request_json", lambda req: reply), self.assertRaises(P.ApiError) as c:
            P.graphql("t", "SECRET-ACCOUNT", "imas-live-api", {})
        self.assertNotIn("SECRET", str(c.exception))
        self.assertIn("authz", str(c.exception))


if __name__ == "__main__":
    unittest.main()
