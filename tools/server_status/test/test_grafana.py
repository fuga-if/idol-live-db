import json
import pathlib
import re
import sys
import unittest

HERE = pathlib.Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent), str(HERE.parent / "grafana")]

import build  # noqa: E402
import publish as P  # noqa: E402


class GrafanaTest(unittest.TestCase):
    def test_json_is_up_to_date(self):
        self.assertEqual(build.OUT.read_text(encoding="utf-8"), build.text(), "build.py を動かし直す")

    def test_same_servers_as_the_page(self):
        self.assertEqual({w for _, w, _ in build.SERVERS}, {w for w, _ in P.WORKERS})

    def test_no_account_id(self):
        self.assertIsNone(re.search(r"[0-9a-f]{32}", build.text()))
        for panel in json.loads(build.text())["panels"]:
            for target in panel.get("targets", []):
                self.assertIn('accountTag: "${cf_account}"', target["url_options"]["body_graphql_query"])


if __name__ == "__main__":
    unittest.main()
