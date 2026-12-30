import datetime as dt
import pathlib
import re
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).parents[1]))
import page  # noqa: E402
import publish as P  # noqa: E402

NOW = dt.datetime(2026, 12, 30, 5, 20, tzinfo=P.UTC)


class Reader:
    """2 つの版があり、どの集計も同じ数字を返す。"""

    def __init__(self, deploy):
        self.deploy, self.seen = deploy, []

    def __call__(self, worker, selections):
        self.seen.append(selections)
        return {alias: self.rows(alias, text) for alias, text in selections.items()}

    def rows(self, alias, text):
        start, end = (P.parse_time(x) for x in re.findall(r'datetime_(?:geq|lt): "([^"]+)"', text))
        if "scriptVersion" in text:
            found = [("old", start), ("new", max(start, self.deploy))]
            return [{"dimensions": {"scriptVersion": v, "datetimeFiveMinutes": P.iso(t)}, "sum": {"requests": 1}}
                    for v, t in found if t < end and (v == "old" or end > self.deploy)]
        dim = re.search(r"dimensions \{ (datetime\w+)", text)
        d = {dim.group(1): P.iso(start)} if dim else {}
        if "quantiles" in text:
            return [{"dimensions": d, "quantiles": {"requestDurationP50": 1500, "requestDurationP95": 90000}}]
        return [{"dimensions": dict(d, httpResponseStatus=code), "sum": {"requests": n, "errors": 0}}
                for code, n in ((200, 90), (503, 10))]


class PageTest(unittest.TestCase):
    def test_chunks_break_only_at_midnight(self):
        got = list(page.chunks(NOW - dt.timedelta(days=14), NOW, page.CHUNK))
        self.assertEqual((got[0][0], got[-1][1]), (NOW - dt.timedelta(days=14), NOW))
        for (_, a), (b, _) in zip(got, got[1:]):
            self.assertEqual((a, a.hour, a.minute), (b, 0, 0))

    def test_collect_reads_totals_and_deploy_windows(self):
        at = NOW - dt.timedelta(hours=3, minutes=20)
        reader = Reader(at)
        out = page.collect(reader, "imas-live-api", NOW)
        same = [100, 10, 1.5, 90.0]
        for key, before in (("d1", same), ("d7", same), ("d30", None)):
            requests = sum(row[1] for row in out[key])
            self.assertEqual(out["totals"][key], [[requests, requests // 10, 1.5, 90.0], before])
        self.assertEqual(out["deploys"], [[P.iso(at), 12000, same, same]])
        self.assertTrue(all(len(s) <= page.BATCH for s in reader.seen))

    def test_short_deploy_is_listed_without_numbers(self):
        at = NOW - dt.timedelta(minutes=10)
        self.assertEqual(page.collect(Reader(at), "imas-live-api", NOW)["deploys"], [[P.iso(at), 600, None, None]])

    def test_public_data_has_only_the_three_servers(self):
        data = page.build(Reader(NOW - dt.timedelta(hours=1)), NOW)
        self.assertEqual(set(data), {"now", "workers"})
        self.assertEqual(set(data["workers"]), {"imas-live-api", "imas-data-api", "imas-live-web"})
        for w in data["workers"].values():
            self.assertEqual(set(w), {"d1", "d7", "d30", "totals", "deploys"})

    def test_page_is_under_status_and_old_url_leads_there(self):
        with tempfile.TemporaryDirectory() as d:
            out = pathlib.Path(d)
            page.write(out, {"now": "x"})
            files = sorted(str(p.relative_to(out)) for p in out.rglob("*") if p.is_file())
            self.assertEqual(files, ["index.html", "status/data.json", "status/index.html"])
            self.assertTrue(P.PAGE_URL.endswith("/%s/" % page.SUBDIR))
            self.assertIn('href="%s/"' % page.SUBDIR, (out / "index.html").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
