#!/usr/bin/env python3
"""一時的な調査。エラーの時刻と種類の件数、グラフの見本に使う推移だけを出す。

実行ログは公開なので、URL・アクセス元・ID・ログの生の文は出さない。cron の失敗の文は、
決まった形 (取り込みの名前と HTTP の番号) に当てはまる部分だけを出す。
"""
import datetime as dt
import json
import os
import re
import urllib.request

import publish as P

T, A = os.environ["CLOUDFLARE_OBSERVABILITY_TOKEN"], os.environ["CLOUDFLARE_ACCOUNT_ID"]
NOW = dt.datetime.now(P.UTC).replace(second=0, microsecond=0)
D = dt.timedelta(days=1)


def raw(worker, start, end, fields, extra=""):
    return ('workersInvocationsAdaptive(limit: 10000, filter: {scriptName: "%s", datetime_geq: "%s", datetime_lt: "%s"%s}) { %s }'
            % (worker, P.iso(start), P.iso(end), extra, fields))


def run(name, worker, start, end, fields, extra=""):
    try:
        return P.graphql(T, A, worker, {"r": raw(worker, start, end, fields, extra)})["r"]
    except P.ApiError as e:
        print("失敗", name, e)
        return []


def flat(row):
    out = []
    for k in ("dimensions", "sum", "quantiles"):
        out += [str(v) for _, v in sorted((row.get(k) or {}).items())]
    return " ".join(out)


print("== web: 時 / 状態 / HTTP / 要求 (200 以外の失敗だけ)  直近 3 日")
for r in sorted(run("web5xx", "imas-live-web", NOW - 3 * D, NOW, "dimensions { datetimeHour httpResponseStatus status } sum { requests errors }"), key=flat):
    d = r["dimensions"]
    if (d["httpResponseStatus"] or 0) >= 500 or r["sum"]["errors"] or d["status"] != "success":
        print(d["datetimeHour"], d["httpResponseStatus"], d["status"], r["sum"])
print("== web: 5xx の応答の大きさと時間")
for r in run("size", "imas-live-web", NOW - 2 * D, NOW, "dimensions { httpResponseStatus status } sum { requests } quantiles { responseBodySizeP25 responseBodySizeP50 responseBodySizeP99 cpuTimeP50 cpuTimeP99 requestDurationP50 requestDurationP99 memoryUsageBytesP50 memoryUsageBytesP99 }"):
    print(json.dumps(r))
print("== web: 5 分ごとの 5xx の数")
print(" ".join("%s=%d" % (r["dimensions"]["datetimeFiveMinutes"][5:16], r["sum"]["requests"]) for r in sorted(
    run("burst", "imas-live-web", NOW - D, NOW, "dimensions { datetimeFiveMinutes } sum { requests }", ", httpResponseStatus_geq: 500"), key=flat)))
print("== api: 同じ時間の HTTP の内訳 (fetch)")
for r in sorted(run("api", "imas-live-api", NOW - D, NOW, "dimensions { datetimeHour httpResponseStatus status } sum { requests errors }", ', eventType: "fetch", httpResponseStatus_geq: 400'), key=flat):
    print(r["dimensions"]["datetimeHour"][5:13], r["dimensions"]["httpResponseStatus"], r["dimensions"]["status"], r["sum"]["requests"])
print("== cron: 失敗した回")
for r in sorted(run("cron", "imas-live-api", NOW - 7 * D, NOW, "dimensions { datetimeMinute status } sum { requests errors }", ', eventType: "cron"'), key=flat):
    if r["dimensions"]["status"] != "success":
        print(r["dimensions"]["datetimeMinute"], r["dimensions"]["status"])

SAFE = re.compile(r"(?:(?:news|schedule|videos|updates|inquiries|live threads|dev weekly): )?(?:HTTP \d{3}(?: youtube)?|no token|no article_list|github \d{3}|active threads \d{3}|archived threads \d{3}|starter message \d{3}|create \d{3}|discord (?:digest|playlist digest|note digest) post failed|D1_ERROR|Network connection lost|internal error|Too many subrequests|exceeded|timed? ?out)", re.I)


def logs(day):
    body = {"queryId": "cron-failed", "view": "events", "limit": 500,
            "timeframe": {"from": int((NOW - (day + 1) * D).timestamp() * 1000), "to": int((NOW - day * D).timestamp() * 1000)},
            "parameters": {"datasets": ["cloudflare-workers"], "limit": 500, "filters": [
                {"key": "$metadata.service", "type": "string", "operation": "eq", "value": "imas-live-api"},
                {"key": "event", "type": "string", "operation": "eq", "value": "cron_task_failed"}]}}
    return P.request_json(urllib.request.Request(
        "https://api.cloudflare.com/client/v4/accounts/%s/workers/observability/telemetry/query" % A,
        data=json.dumps(body).encode(), headers={"Authorization": "Bearer " + T, "Content-Type": "application/json"}))


print("== cron: 失敗したタスク (ログ)")
for day in range(7):
    try:
        events = logs(day)["result"]["events"]["events"]
    except (P.ApiError, KeyError, TypeError) as e:
        print(day, "読めない", type(e).__name__, e if isinstance(e, P.ApiError) else "")
        continue
    for e in sorted(events, key=lambda e: e.get("timestamp", 0)):
        s = e.get("source") or {}
        task = str(s.get("task", ""))
        when = dt.datetime.fromtimestamp(e.get("timestamp", 0) / 1000, P.UTC).strftime("%m-%d %H:%M")
        print(when, task if re.fullmatch(r"[a-z_]{1,40}", task) else "?", SAFE.findall(str(s.get("error", ""))) or "(伏せた)")

print("== 見本の数字")
data = {"now": P.iso(NOW), "workers": {}}
Q = "quantiles { requestDurationP50 requestDurationP95 }"
for w, _ in P.WORKERS:
    out = {}
    for key, dim, span in (("d1", "datetimeFifteenMinutes", 2 * D), ("d7", "datetimeHour", 14 * D), ("d30", "datetimeSixHours", 30 * D)):
        rows = {}
        end = NOW
        while end > NOW - span:
            start = max(end - 7 * D, NOW - span)
            for r in run(key, w, start, end, "dimensions { %s httpResponseStatus } sum { requests errors }" % dim, ', eventType: "fetch"'):
                x = rows.setdefault(r["dimensions"][dim], [0, 0, None, None])
                n = r["sum"]["requests"]
                x[0] += n
                x[1] += n if (r["dimensions"]["httpResponseStatus"] or 0) >= 500 else r["sum"]["errors"]
            for r in run(key, w, start, end, "dimensions { %s } %s" % (dim, Q), ', eventType: "fetch"'):
                x = rows.setdefault(r["dimensions"][dim], [0, 0, None, None])
                x[2] = round(r["quantiles"]["requestDurationP50"] / 1000)
                x[3] = round(r["quantiles"]["requestDurationP95"] / 1000)
            end = start
        out[key] = [[k] + v for k, v in sorted(rows.items())]
    first = {}
    end = NOW
    while end > NOW - 32 * D:
        for r in run("ver", w, end - 4 * D, end, "dimensions { scriptVersion datetimeFiveMinutes } sum { requests }"):
            v, t = r["dimensions"]["scriptVersion"], r["dimensions"]["datetimeFiveMinutes"]
            first[v] = min(t, first.get(v, t))
        end -= 4 * D
    out["deploys"] = sorted(first.values())[1:]
    data["workers"][w] = out
data["cron"] = {}
for r in run("cronday", "imas-live-api", NOW - 7 * D, NOW, "dimensions { datetimeHour } sum { requests errors }", ', eventType: "cron"'):
    data["cron"][r["dimensions"]["datetimeHour"]] = [r["sum"]["requests"], r["sum"]["errors"]]
s = json.dumps(data, separators=(",", ":"))
for i in range(0, len(s), 4000):
    print("DATA|" + s[i:i + 4000])
