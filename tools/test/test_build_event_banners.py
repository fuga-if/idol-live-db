#!/usr/bin/env python3
"""build_event_banners.py の一覧の組み立て (merge・値の形) のテスト。ネットワークには出ない。

    python3 -m unittest discover -s tools/test -p 'test_*.py'
"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import build_event_banners as B  # noqa: E402


class PageUrlTest(unittest.TestCase):
    def test_prefers_event_url_and_requires_http(self):
        self.assertEqual(B.page_url({"event_url": "https://a/live/", "url": "https://b/"}), "https://a/live/")
        self.assertEqual(B.page_url({"event_url": "", "url": "https://b/"}), "https://b/")
        self.assertIsNone(B.page_url({"event_url": "/live_event/x/"}))


class MergeTest(unittest.TestCase):
    def test_old_string_values_become_objects(self):
        self.assertEqual(B.merge({"ev_a": "https://x/a.jpg"}, {}, {}), {"ev_a": {"banner": "https://x/a.jpg"}})

    def test_hits_carry_page_and_override_base(self):
        hits = {"ev_a": ("https://x/new.jpg", 1, "題", "題", "https://site/a/")}
        out = B.merge({"ev_a": "https://x/old.jpg"}, hits, {})
        self.assertEqual(out["ev_a"], {"banner": "https://x/new.jpg", "page": "https://site/a/"})

    def test_manual_string_replaces_banner_and_keeps_page(self):
        hits = {"ev_a": ("https://x/new.jpg", 1, "題", "題", "https://site/a/")}
        out = B.merge({}, hits, {"ev_a": "https://x/manual.jpg"})
        self.assertEqual(out["ev_a"], {"banner": "https://x/manual.jpg", "page": "https://site/a/"})

    def test_manual_null_removes(self):
        out = B.merge({"ev_a": "https://x/a.jpg"}, {}, {"ev_a": None})
        self.assertEqual(out, {})


if __name__ == "__main__":
    unittest.main()
