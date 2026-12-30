#!/usr/bin/env python3
"""サーバーの状態のページ (tools/server_status/page) に載せる数字を data.json に書く。

読み方と、載せないものの決まりは publish.py と同じ。data.json はそのまま公開される。
コミットはしない。毎時の Actions が作り直し、GitHub Pages に置く。

    python3 tools/server_status/page.py --out _site
"""

import argparse
import datetime as dt
import json
import os
import pathlib
import shutil
import sys
from concurrent.futures import ThreadPoolExecutor

import publish as P

PAGE = pathlib.Path(__file__).parent / "page"
# リポジトリ名だけの URL はアプリの紹介に見えるので、ページは status/ に置く。
# 先に案内した前の URL を開いた人は、選んでいた期間とサーバーのまま送る。
SUBDIR = "status"
MOVED = """<!doctype html>
<html lang="ja">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>サーバーの状態 | アイドルライブDB</title>
<script>location.replace("status/" + location.search)</script>
<noscript><meta http-equiv="refresh" content="0; url=status/"></noscript>
<a href="status/">サーバーの状態</a>
</html>
"""
DAYS = dt.timedelta(days=1)
# 画面の期間: (集計の区切り, 長さ)。24 時間と 7 日は、その前の同じ長さの合計も読む。
RANGES = {
    "d1": ("datetimeFifteenMinutes", 1 * DAYS),
    "d7": ("datetimeHour", 7 * DAYS),
    "d30": ("datetimeSixHours", 30 * DAYS),
}
CHUNK = 6 * DAYS
VERSION_CHUNK = 4 * DAYS
MIN_DEPLOY = dt.timedelta(minutes=15)
BATCH = 24


def chunks(start, end, size):
    """UTC の日付の境目でそろえて区切る。集計の 1 本が 2 つに割れないようにする。"""
    while start < end:
        midnight = start.replace(hour=0, minute=0, second=0, microsecond=0)
        until = min(midnight + size, end)
        yield start, until
        start = until


def stat(quantile_rows, status_rows):
    """[リクエスト, エラー, 中央値 ms, 95% ms]"""
    s = P.summarize(quantile_rows, status_rows)
    return [s["requests"], s["errors"]] + [None if s[k] is None else round(s[k] / 1000.0, 1) for k in ("p50", "p95")]


def series(read, worker, dim, start, end):
    times, counts = {}, {}
    for a, b in chunks(start, end, CHUNK):
        got = read(worker, {
            "t": P.select(worker, a, b, "dimensions { %s } quantiles { requestDurationP50 requestDurationP95 }" % dim),
            "s": P.select(worker, a, b, "dimensions { %s httpResponseStatus } sum { requests errors }" % dim)})
        for row in got["t"]:
            times.setdefault(row["dimensions"][dim], []).append(row)
        for row in got["s"]:
            counts.setdefault(row["dimensions"][dim], []).append(row)
    return [[t] + stat(times.get(t, []), rows) for t, rows in sorted(counts.items())]


def deploy_times(read, worker, start, end):
    """新しい版が最初にリクエストを受けた時刻。範囲で最初の版は、前からあったかもしれないので数えない。"""
    first = {}
    for a, b in chunks(start, end, VERSION_CHUNK):
        rows = read(worker, {"v": P.select(
            worker, a, b, "dimensions { scriptVersion datetimeFiveMinutes } sum { requests }")})["v"]
        for row in rows:
            version, t = row["dimensions"]["scriptVersion"], P.parse_time(row["dimensions"]["datetimeFiveMinutes"])
            if version:
                first[version] = min(t, first.get(version, t))
    return sorted(set(first.values()))[1:]


def windows(read, worker, wanted):
    """{名前: (始まり, 終わり)} の合計をまとめて読む。"""
    out, names = {}, sorted(wanted)
    for i in range(0, len(names), BATCH // 2):
        part, selections = names[i:i + BATCH // 2], {}
        for name in part:
            selections.update(P.window_selections(name, worker, *wanted[name]))
        got = read(worker, selections)
        out.update({name: stat(got[name + "_t"], got[name + "_s"]) for name in part})
    return out


def collect(read, worker, now):
    out, wanted = {}, {}
    for key, (dim, span) in RANGES.items():
        out[key] = series(read, worker, dim, now - span, now)
        wanted[key] = (now - span, now)
        if key != "d30":
            wanted[key + "p"] = (now - 2 * span, now - span)
    times = [t for t in deploy_times(read, worker, now - 32 * DAYS, now) if t >= now - 30 * DAYS]
    lengths = [min(b - a, DAYS) for a, b in zip(times, times[1:] + [now])]
    for i, (at, length) in enumerate(zip(times, lengths)):
        if length >= MIN_DEPLOY:
            wanted["a%d" % i] = (at, at + length)
            wanted["b%d" % i] = (at - DAYS, at - DAYS + length)
    got = windows(read, worker, wanted)
    # 件数は棒の合計にする。長い期間は集計が抜き取りになり、別々に読むと見出しと棒がずれる。
    out["totals"] = {key: [[sum(r[i] for r in out[key]) for i in (1, 2)] + got[key][2:], got.get(key + "p")]
                     for key in RANGES}
    out["deploys"] = [[P.iso(at), int(length.total_seconds()), got.get("a%d" % i), got.get("b%d" % i)]
                      for i, (at, length) in enumerate(zip(times, lengths))]
    return out


def build(read, now):
    names = [name for name, _ in P.WORKERS]
    with ThreadPoolExecutor(len(names)) as pool:
        return {"now": P.iso(now), "workers": dict(zip(names, pool.map(lambda name: collect(read, name, now), names)))}


def write(out, data):
    shutil.copytree(PAGE, out / SUBDIR, dirs_exist_ok=True)
    (out / SUBDIR / "data.json").write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")
    (out / "index.html").write_text(MOVED, encoding="utf-8")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", required=True, type=pathlib.Path, help="ページを書き出すフォルダ")
    args = ap.parse_args(argv)
    token, account = (os.environ.get(k) for k in ("CLOUDFLARE_OBSERVABILITY_TOKEN", "CLOUDFLARE_ACCOUNT_ID"))
    if not token or not account:
        sys.exit("CLOUDFLARE_OBSERVABILITY_TOKEN と CLOUDFLARE_ACCOUNT_ID が要る")
    started = dt.datetime.now(P.UTC).replace(second=0, microsecond=0)
    now = started - P.LAG
    try:
        data = build(lambda worker, selections: P.graphql(token, account, worker, selections), now)
        data["updated"] = P.iso(started)
    except P.ApiError as e:
        sys.exit("ページの数字を作れない: %s" % e)
    write(args.out, data)
    print("書いた: " + ", ".join("%s デプロイ %d 件" % (w, len(d["deploys"])) for w, d in data["workers"].items()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
