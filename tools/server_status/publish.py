#!/usr/bin/env python3
"""サーバー 3 つのリクエスト数・エラー・応答時間の表を、固定の Issue の本文に書く。

Cloudflare の権限が無い協力者も、デプロイの前後で数字がどう変わったかを見られるようにする。

- 数字は Cloudflare の集計 (GraphQL Analytics API の workersInvocationsAdaptive) から読む。
  ログは読まない。
- デプロイの時刻は、新しい版が最初にリクエストを受けた時刻 (5 分刻み)。デプロイの一覧を
  読む権限を鍵に足さないで済ませるため。
- 比べる相手は、前日の同じ時間帯。直前と比べると、昼と夜の差がデプロイの影響に見える。

Issue も Actions の実行ログも公開。URL・アクセス元・ほかの Worker・アカウント ID は、
読みもしないし出しもしない。API の応答も、失敗したときに番号だけを出す。

    export CLOUDFLARE_OBSERVABILITY_TOKEN=... CLOUDFLARE_ACCOUNT_ID=...
    python3 tools/server_status/publish.py --dry-run     # 本文を標準出力へ
    GH_TOKEN=... GITHUB_REPOSITORY=owner/repo python3 tools/server_status/publish.py
"""

import argparse
import datetime as dt
import json
import os
import sys
import time
import urllib.error
import urllib.request

GRAPHQL_URL = "https://api.cloudflare.com/client/v4/graphql"
WORKERS = (
    ("imas-live-api", "アプリの API"),
    ("imas-data-api", "公開データ API"),
    ("imas-live-web", "Web 版 (ブログ・お題・API の中継だけ)"),
)
LABEL = "server-status"
ISSUE_AUTHOR = "github-actions[bot]"
TITLE = "サーバーの状態 (自動更新)"
PAGE_URL = "https://fuga-if.github.io/idol-live-db/status/"

JST = dt.timezone(dt.timedelta(hours=9))
UTC = dt.timezone.utc
DAY = dt.timedelta(hours=24)
# 直近の数分は集計が出そろっていないので、その手前までを数える。
LAG = dt.timedelta(minutes=10)
# 版が前からあったかを見分けるために、載せる期間より長くさかのぼる。
LOOKBACK = dt.timedelta(days=14)
SHOW_DEPLOYS_WITHIN = dt.timedelta(days=7)
MAX_DEPLOYS = 5
MIN_COMPARE = dt.timedelta(minutes=30)
RETRY_WAITS = (3, 10, 30)
ROW_LIMIT = 10000


class ApiError(RuntimeError):
    pass


def iso(t):
    return t.astimezone(UTC).strftime("%Y-%m-%dT%H:%M:%SZ")


def parse_time(s):
    return dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=UTC)


# ---- 読む -------------------------------------------------------------------

def request_json(req):
    """JSON を返す。失敗は状態と番号だけの ApiError にする (本文は公開ログに出さない)。"""
    for wait in RETRY_WAITS + (None,):
        try:
            with urllib.request.urlopen(req, timeout=60) as res:
                return json.loads(res.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            failure = "HTTP %d" % e.code
            retryable = e.code == 429 or e.code >= 500
        except (urllib.error.URLError, OSError):
            failure, retryable = "接続失敗", True
        if wait is None or not retryable:
            raise ApiError(failure)
        time.sleep(wait)


def graphql(token, account, worker, selections):
    """selections: {別名: 選択}。accounts[0] を返す。"""
    query = "query($a: string!) { viewer { accounts(filter: {accountTag: $a}) { %s } } }" % (
        " ".join("%s: %s" % kv for kv in selections.items()))
    data = request_json(urllib.request.Request(
        GRAPHQL_URL, data=json.dumps({"query": query, "variables": {"a": account}}).encode("utf-8"),
        headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"}))
    if data.get("errors"):
        codes = [str((e.get("extensions") or {}).get("code") or "?") for e in data["errors"]]
        raise ApiError("%s: 集計を読めない (%s)" % (worker, ",".join(codes)))
    accounts = ((data.get("data") or {}).get("viewer") or {}).get("accounts")
    if not accounts:
        raise ApiError("%s: 集計が空" % worker)
    for alias in selections:
        if len(accounts[0][alias]) >= ROW_LIMIT:
            raise ApiError("%s: 行が多すぎて集計が欠ける" % worker)
    return accounts[0]


def select(worker, start, end, fields, order=""):
    return ('workersInvocationsAdaptive(limit: %d, filter: {scriptName: "%s", eventType: "fetch", '
            'datetime_geq: "%s", datetime_lt: "%s"}%s) { %s }'
            % (ROW_LIMIT, worker, iso(start), iso(end), order, fields))


def window_selections(name, worker, start, end):
    return {
        name + "_t": select(worker, start, end,
                            "quantiles { requestDurationP50 requestDurationP95 }"),
        name + "_s": select(worker, start, end,
                            "dimensions { httpResponseStatus } sum { requests errors }"),
    }


def summarize(quantile_rows, status_rows):
    """1 つの期間の数字。エラーは、途中で落ちたものと 5xx を返したもの。"""
    requests = errors = 0
    for row in status_rows:
        n = row["sum"]["requests"]
        requests += n
        errors += n if (row["dimensions"]["httpResponseStatus"] or 0) >= 500 else row["sum"]["errors"]
    q = quantile_rows[0]["quantiles"] if quantile_rows and requests else {}
    return {"requests": requests, "errors": errors,
            "p50": q.get("requestDurationP50"), "p95": q.get("requestDurationP95")}


def find_deploys(rows, now):
    """版ごとに最初にリクエストを受けた時刻。新しい順。

    さかのぼった範囲で最初の版は、それより前からあったかもしれないので数えない。
    """
    first = {}
    for row in rows:
        version = row["dimensions"]["scriptVersion"]
        if not version:
            continue
        t = parse_time(row["dimensions"]["datetimeFiveMinutes"])
        first[version] = min(t, first.get(version, t))
    times = sorted(set(first.values()))[1:]
    return [t for t in reversed(times) if now - t <= SHOW_DEPLOYS_WITHIN]


def collect(token, account, worker, now):
    base = graphql(token, account, worker, dict(
        versions=select(worker, now - LOOKBACK, now,
                        "dimensions { scriptVersion datetimeFiveMinutes } sum { requests }"),
        hours=select(worker, now - DAY, now,
                     "dimensions { datetimeHour httpResponseStatus } sum { requests errors }",
                     ", orderBy: [datetimeHour_ASC]"),
        **window_selections("now", worker, now - DAY, now),
        **window_selections("prev", worker, now - 2 * DAY, now - DAY)))
    found = find_deploys(base["versions"], now)
    deploys = []
    for i, at in enumerate(found[:MAX_DEPLOYS]):
        until = min(found[i - 1] if i else now, at + DAY)
        deploys.append({"at": at, "length": until - at})
    wanted = {}
    for i, d in enumerate(deploys):
        if d["length"] >= MIN_COMPARE:
            wanted.update(window_selections("a%d" % i, worker, d["at"], d["at"] + d["length"]))
            wanted.update(window_selections("b%d" % i, worker, d["at"] - DAY, d["at"] - DAY + d["length"]))
    got = graphql(token, account, worker, wanted) if wanted else {}
    for i, d in enumerate(deploys):
        if "a%d_t" % i in got:
            d["after"] = summarize(got["a%d_t" % i], got["a%d_s" % i])
            d["before"] = summarize(got["b%d_t" % i], got["b%d_s" % i])
    hours = {}
    for row in base["hours"]:
        hours.setdefault(parse_time(row["dimensions"]["datetimeHour"]), []).append(row)
    return {
        "now": summarize(base["now_t"], base["now_s"]),
        "prev": summarize(base["prev_t"], base["prev_s"]),
        "last_deploy": found[0] if found else None,
        "deploys": deploys,
        "hours": [(t, summarize([], rows)) for t, rows in sorted(hours.items())],
    }


# ---- 書く -------------------------------------------------------------------

def jst(t):
    t = t.astimezone(JST)
    return "%d/%d %s" % (t.month, t.day, t.strftime("%H:%M"))


def count(n):
    return "{:,}".format(n)


def rate(s):
    if not s["requests"]:
        return "—"
    p = 100.0 * s["errors"] / s["requests"]
    if 0 < p < 0.01:
        return "0.01% 未満"
    return "%.2f%%" % p


def ms(micros):
    """集計の時間はマイクロ秒で届く。"""
    if micros is None:
        return "—"
    return "1 ms 未満" if micros < 1000 else "%s ms" % count(round(micros / 1000.0))


def change(before, after):
    """増減の割合。もとが少ないと割合が大げさに出るので、添えない。"""
    if before < 50:
        return ""
    if after >= 10 * before:
        return " (%d 倍)" % round(after / before)
    return " (%+d%%)" % round(100.0 * (after - before) / before)


def pair(before, after):
    return "%s → **%s**" % (before, after)


def length(d):
    minutes = int(d.total_seconds() // 60)
    if minutes < 60:
        return "%d 分" % minutes
    return "%d 時間" % (minutes // 60) + (" %d 分" % (minutes % 60) if minutes % 60 else "")


def render(results, now):
    out = ["**更新 %s (日本時間)** ・ だいたい 1 時間ごとに自動で書き換わります。" % jst(now), "",
           "グラフは[サーバーの状態のページ](%s)で見られます。" % PAGE_URL, "",
           "## 直近 24 時間", "",
           "| サーバー | リクエスト (その前の 24 時間から) | エラー | 応答時間 中央 | 応答時間 95% | 最後のデプロイ |",
           "|---|--:|--:|--:|--:|---|"]
    for (name, about), r in zip(WORKERS, results):
        s = r["now"]
        out.append("| **%s**<br>%s | %s%s | %s | %s | %s | %s |" % (
            name, about, count(s["requests"]), change(r["prev"]["requests"], s["requests"]), rate(s),
            ms(s["p50"]), ms(s["p95"]), jst(r["last_deploy"]) if r["last_deploy"] else "7 日より前"))
    out += ["", "## デプロイの前後", "",
            "左が**前日の同じ時間帯**、右の太字が**デプロイのあと**です。"
            "次のデプロイまで、長くても 24 時間を比べます。"]
    for (name, _), r in zip(WORKERS, results):
        out += ["", "### " + name, ""]
        if not r["deploys"]:
            out.append("この 7 日間のデプロイはありません。")
            continue
        out += ["| デプロイ | 比べた長さ | リクエスト | エラー | 応答時間 中央 | 応答時間 95% |",
                "|---|---|--:|--:|--:|--:|"]
        for i, d in enumerate(r["deploys"]):
            if "after" not in d:
                note = "まだ短いので次の更新で" if i == 0 else "すぐ次のデプロイがあり比べない"
                out.append("| %s | %s | %s | | | |" % (jst(d["at"]), length(d["length"]), note))
                continue
            b, a = d["before"], d["after"]
            out.append("| %s | %s | %s%s | %s | %s | %s |" % (
                jst(d["at"]), length(d["length"]),
                pair(count(b["requests"]), count(a["requests"])), change(b["requests"], a["requests"]),
                pair(rate(b), rate(a)), pair(ms(b["p50"]), ms(a["p50"])), pair(ms(b["p95"]), ms(a["p95"]))))
    out += ["", "## 1 時間ごと", ""]
    for (name, _), r in zip(WORKERS, results):
        out += ["<details><summary>%s の 24 時間</summary>" % name, "",
                "| 時刻 | リクエスト | エラー |", "|---|--:|--:|"]
        out += ["| %s | %s | %s |" % (jst(t), count(s["requests"]), rate(s)) for t, s in reversed(r["hours"])]
        out += ["", "</details>", ""]
    out += [
        "## 数字の見方", "",
        "- **エラー**は、途中で落ちたものと 5xx を返したものの割合です。4xx と、利用者側で切れたものは入りません。",
        "- **応答時間**は、リクエストが届いてから返し終わるまでです。95% は、100 回のうち 95 回がこれより速いという値です。",
        "- **デプロイの時刻**は、新しい版が最初にリクエストを受けた時刻です (5 分刻み)。"
        "少しずつ切り替えたときは切り替え始めの時刻で、前の版に戻したときは出ません。",
        "- **imas-live-web** は、サーバーが動くページだけです。曲やライブなどの静的なページは数えていません。",
        "- 定期実行は数えていません。リクエストが少ない時間帯は、数件の差で割合や時間が大きく動きます。",
        "- 数字は Cloudflare の集計による概算で、直近 10 分は含みません。1 時間ごとの両端は、1 時間に満たないことがあります。",
        "- 更新の時刻が半日以上前なら、[自動更新](https://github.com/fuga-if/idol-live-db/actions/workflows/server-status.yml)が止まっています。", ""]
    return "\n".join(out)


# ---- 公開する ---------------------------------------------------------------

def github(method, path, body=None):
    return request_json(urllib.request.Request(
        "%s/repos/%s%s" % (os.environ.get("GITHUB_API_URL", "https://api.github.com"),
                           os.environ["GITHUB_REPOSITORY"], path),
        data=json.dumps(body).encode("utf-8") if body is not None else None, method=method,
        headers={"Authorization": "Bearer " + os.environ["GH_TOKEN"],
                 "Accept": "application/vnd.github+json", "Content-Type": "application/json"}))


def publish(body):
    """自分が作った Issue の本文だけを書き換える。無ければ 1 件作る (閉じてあっても作り直さない)。"""
    found = [i for i in github("GET", "/issues?state=all&sort=created&direction=asc&labels=" + LABEL)
             if i["user"]["login"] == ISSUE_AUTHOR and "pull_request" not in i]
    if found:
        issue = github("PATCH", "/issues/%d" % found[0]["number"], {"title": TITLE, "body": body})
    else:
        issue = github("POST", "/issues", {"title": TITLE, "body": body, "labels": [LABEL]})
    return issue["html_url"]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dry-run", action="store_true", help="Issue に書かず、本文を標準出力へ出す")
    args = ap.parse_args(argv)
    token, account = (os.environ.get(k) for k in ("CLOUDFLARE_OBSERVABILITY_TOKEN", "CLOUDFLARE_ACCOUNT_ID"))
    if not token or not account:
        sys.exit("CLOUDFLARE_OBSERVABILITY_TOKEN と CLOUDFLARE_ACCOUNT_ID が要る")
    now = (dt.datetime.now(UTC) - LAG).replace(second=0, microsecond=0)
    try:
        results = [collect(token, account, name, now) for name, _ in WORKERS]
        body = render(results, now)
        print(body if args.dry_run else publish(body))
    except ApiError as e:
        sys.exit("更新できない: %s" % e)
    return 0


if __name__ == "__main__":
    sys.exit(main())
