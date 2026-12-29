#!/usr/bin/env python3
"""登録済みの鍵で、サーバーの集計とデプロイの時刻を読めるかを確かめる (読むだけ)。

公開される実行ログに出すのは、可否・HTTP の状態・エラー番号・項目の名前だけ。
"""

import datetime as dt
import json
import os
import urllib.error
import urllib.request

API = "https://api.cloudflare.com/client/v4"
WORKERS = ("imas-live-api", "imas-data-api", "imas-live-web")
TOKENS = ("CLOUDFLARE_OBSERVABILITY_TOKEN", "CLOUDFLARE_API_TOKEN")
FIELDS = """{ __type(name: "%s") { fields { name } } }"""
TYPES = ("AccountWorkersInvocationsAdaptiveQuantiles", "AccountWorkersInvocationsAdaptiveDimensions",
         "AccountWorkersInvocationsAdaptiveSum")
QUERY = """query($a: string!, $w: string!, $s: Time!, $e: Time!) {
  viewer { accounts(filter: {accountTag: $a}) {
    workersInvocationsAdaptive(limit: 1, filter: {scriptName: $w, datetime_geq: $s, datetime_lt: $e}) {
      sum { requests errors } } } } }"""


def call(token, path, body=None):
    req = urllib.request.Request(
        API + path, data=json.dumps(body).encode() if body else None,
        headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as res:
            return res.status, json.load(res)
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.load(e)
        except ValueError:
            return e.code, {}
    except (urllib.error.URLError, ValueError):
        return 0, {}


def codes(data):
    out = []
    for e in data.get("errors") or []:
        out.append(str(e.get("code") or (e.get("extensions") or {}).get("code") or "?"))
    return ",".join(out) or "-"


def main():
    account = os.environ["CLOUDFLARE_ACCOUNT_ID"]
    now = dt.datetime.now(dt.timezone.utc).replace(microsecond=0)
    iso = lambda d: d.strftime("%Y-%m-%dT%H:%M:%SZ")
    for name in TOKENS:
        token = os.environ.get(name)
        if not token:
            print("%s: 未登録" % name)
            continue
        for worker in WORKERS:
            status, data = call(token, "/graphql", {"query": QUERY, "variables": {
                "a": account, "w": worker, "s": iso(now - dt.timedelta(hours=24)), "e": iso(now)}})
            ok = status == 200 and not data.get("errors") and bool(data.get("data"))
            print("%s: %s 集計 %s (HTTP %s, エラー %s)" % (name, worker, "可" if ok else "不可", status, codes(data)))
            status, data = call(token, "/accounts/%s/workers/scripts/%s/deployments" % (account, worker))
            print("%s: %s デプロイ %s (HTTP %s, エラー %s)" % (
                name, worker, "可" if status == 200 else "不可", status, codes(data)))
        for t in TYPES:
            _, data = call(token, "/graphql", {"query": FIELDS % t})
            fields = ((data.get("data") or {}).get("__type") or {}).get("fields") or []
            print("%s: %s = %s" % (name, t, " ".join(f["name"] for f in fields) or "読めない"))


if __name__ == "__main__":
    main()
