#!/usr/bin/env python3
"""一時的な調査。Web 版の 503 の件数を、時刻・版・読み込みの種類ごとに数える。

実行ログは公開なので、件数だけを出す。URL・ページの id・アクセス元・ログの生の文は出さない。
"""
import collections
import datetime as dt
import json
import os
import re
import urllib.request
from urllib.parse import unquote, urlsplit

import publish as P

T, A = os.environ["CLOUDFLARE_OBSERVABILITY_TOKEN"], os.environ["CLOUDFLARE_ACCOUNT_ID"]
NOW = dt.datetime.now(P.UTC).replace(second=0, microsecond=0)
D = dt.timedelta(days=1)
WEB = "imas-live-web"


def rows(start, end, fields, extra=""):
    return P.graphql(T, A, WEB, {"r": (
        'workersInvocationsAdaptive(limit: 10000, filter: {scriptName: "%s", eventType: "fetch", datetime_geq: "%s", datetime_lt: "%s"%s}) { %s }'
        % (WEB, P.iso(start), P.iso(end), extra, fields))})["r"]


print("now", P.iso(NOW))
print("== 1. 5xx: 日 / 番号 / 件数 (28 日)")
c = collections.Counter()
for w in range(4):
    for r in rows(NOW - (w + 1) * 7 * D, NOW - w * 7 * D, "dimensions { date httpResponseStatus } sum { requests }"):
        d = r["dimensions"]
        c[d["date"], "5xx" if (d["httpResponseStatus"] or 0) >= 500 else "all"] += r["sum"]["requests"]
        c[d["date"], "total"] += r["sum"]["requests"]
for day in sorted({k[0] for k in c}):
    print(day, "5xx", c[day, "5xx"], "/", c[day, "total"])
print("== 2. 5xx: 時 / 番号 / 版 / 件数 / 本文の大きさ / 時間 (3 日)")
for r in sorted(rows(NOW - 3 * D, NOW, "dimensions { datetimeHour httpResponseStatus scriptVersion } sum { requests } quantiles { responseBodySizeP25 responseBodySizeP99 requestDurationP50 requestDurationP99 }", ", httpResponseStatus_geq: 500"), key=lambda r: r["dimensions"]["datetimeHour"]):
    d, q = r["dimensions"], r["quantiles"]
    print(d["datetimeHour"], d["httpResponseStatus"], str(d["scriptVersion"])[:8], r["sum"]["requests"],
          "body", q["responseBodySizeP25"], q["responseBodySizeP99"], "us", q["requestDurationP50"], q["requestDurationP99"])


def events(start, end):
    body = {"queryId": "web-404", "view": "events", "limit": 2000,
            "timeframe": {"from": int(start.timestamp() * 1000), "to": int(end.timestamp() * 1000)},
            "parameters": {"datasets": ["cloudflare-workers"], "limit": 2000, "filters": [
                {"key": "$metadata.service", "type": "string", "operation": "eq", "value": "imas-live-api"},
                {"key": "$workers.event.request.url", "type": "string", "operation": "includes", "value": "api.internal"},
                {"key": "$workers.event.response.status", "type": "number", "operation": "gte", "value": 400}]}}
    res = P.request_json(urllib.request.Request(
        "https://api.cloudflare.com/client/v4/accounts/%s/workers/observability/telemetry/query" % A,
        data=json.dumps(body).encode(), headers={"Authorization": "Bearer " + T, "Content-Type": "application/json"}))
    return ((res.get("result") or {}).get("events") or {}).get("events") or []


print("== 3. Web から API への読み込みの失敗 (API のログ、3 日を 6 時間ずつ)")
KIND = re.compile(r"^/notes/refs/([a-z_]{1,20})/([^/]+)$")
by, ids, hours, seen = collections.Counter(), collections.defaultdict(set), collections.Counter(), set()
for i in range(12):
    end = NOW - i * dt.timedelta(hours=6)
    try:
        es = events(end - dt.timedelta(hours=6), end)
    except P.ApiError as e:
        print(i, "読めない", e)
        continue
    print("窓", P.iso(end), "行", len(es))
    for e in es:
        w = e.get("$workers") or {}
        ev = w.get("event") or {}
        rid = w.get("requestId") or id(e)
        if rid in seen:
            continue
        seen.add(rid)
        path = urlsplit((ev.get("request") or {}).get("url") or "").path
        m = KIND.match(path)
        status = (ev.get("response") or {}).get("status")
        if m:
            raw = m.group(2)
            what = "refs/%s %s" % (m.group(1), "200字超" if len(raw) > 200 else "200字以内")
            ids[what].add(unquote(raw))
        else:
            what = path.split("/")[1] if re.fullmatch(r"/[a-z-]{1,20}(/.*)?", path) else "?"
        by[what, status] += 1
        t = dt.datetime.fromtimestamp((e.get("timestamp") or 0) / 1000, P.UTC)
        if m and len(m.group(2)) > 200:
            hours[t.strftime("%m-%dT%H")] += 1
for (what, status), n in by.most_common():
    print(what, status, n, "ページの種類", len(ids.get(what, ())))
print("時ごと (200字超の refs):", " ".join("%s=%d" % kv for kv in sorted(hours.items())))
