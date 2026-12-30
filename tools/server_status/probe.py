#!/usr/bin/env python3
"""一時的な測定: 直近の集計が何分で出そろうか。測ったら消す。

公開ログに出すのは、分ごとの件数が落ち着くまでの時間と、番号や行数だけ。
"""
import datetime as dt
import json
import os
import re
import sys
import time
import urllib.request

import publish as P

TOKEN, ACCOUNT = os.environ["CLOUDFLARE_OBSERVABILITY_TOKEN"], os.environ["CLOUDFLARE_ACCOUNT_ID"]


def raw(query):
    req = urllib.request.Request(P.GRAPHQL_URL, data=json.dumps({"query": query}).encode(), headers={
        "Authorization": "Bearer " + TOKEN, "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as res:
        return json.loads(res.read())


def errors(d):
    return [re.sub(r"[0-9a-fA-F]{16,}", "(id)", str(e.get("message")))[:200] for e in d.get("errors") or []]


def shape():
    now = dt.datetime.now(P.UTC)
    sel = P.select(P.WORKERS[0][0], now - P.DAY, now, "sum { requests }")
    for name, head in (("filter なし", "accounts"), ("空の filter", "accounts(filter: {})"), ("limit 1", "accounts(limit: 1)")):
        try:
            d = raw("{ viewer { %s { x: %s } } }" % (head, sel))
            got = ((d.get("data") or {}).get("viewer") or {}).get("accounts") or []
            print(name, "accounts", len(got), "行", [len(a["x"]) for a in got], errors(d))
        except Exception as e:
            print(name, type(e).__name__, getattr(e, "code", ""))
    for days in (1, 7, 14, 30):
        try:
            d = raw('{ viewer { accounts(filter: {accountTag: "%s"}) { x: %s settings { workersInvocationsAdaptive '
                    '{ maxDuration notOlderThan maxPageSize maxNumberOfFields } } } } }' % (ACCOUNT, P.select(
                        P.WORKERS[0][0], now - days * P.DAY, now,
                        "dimensions { datetimeFifteenMinutes } sum { requests errors } quantiles { requestDurationP50 }")))
            a = ((d.get("data") or {}).get("viewer") or {}).get("accounts") or [{}]
            print(days, "日", len(a[0].get("x") or []), "行", a[0].get("settings"), errors(d))
        except Exception as e:
            print(days, "日", type(e).__name__, getattr(e, "code", ""))


def lag(minutes):
    seen, end = {}, time.time() + minutes * 60
    while time.time() < end:
        now = dt.datetime.now(P.UTC)
        got = P.graphql(TOKEN, ACCOUNT, "測定", {
            "w%d" % i: P.select(w, now - dt.timedelta(minutes=30), now, "dimensions { datetimeMinute } sum { requests }")
            for i, (w, _) in enumerate(P.WORKERS)})
        total = {}
        for rows in got.values():
            for r in rows:
                t = r["dimensions"]["datetimeMinute"]
                total[t] = total.get(t, 0) + r["sum"]["requests"]
        for t, n in total.items():
            seen.setdefault(t, []).append((now, n))
        time.sleep(30)
    settle, first = [], []
    for t, obs in sorted(seen.items()):
        close = P.parse_time(t) + dt.timedelta(minutes=1)
        # 始めから見ていて、20 分後まで追えた分だけを数える
        if obs[0][0] - close > dt.timedelta(minutes=2) or obs[-1][0] - close < dt.timedelta(minutes=20):
            continue
        final = obs[-1][1]
        done = next(now for i, (now, _) in enumerate(obs) if all(n == final for _, n in obs[i:]))
        settle.append((done - close).total_seconds())
        first.append((obs[0][0] - close).total_seconds())
    print("測れた分", len(settle), "本。初めて見えた秒", sorted(round(x) for x in first))
    print("件数が動かなくなった秒", sorted(round(x) for x in settle))


if __name__ == "__main__":
    shape()
    lag(int(sys.argv[1]))
