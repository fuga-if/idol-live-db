#!/usr/bin/env python3
"""Grafana Cloud に読み込むダッシュボードの定義 (dashboard.json) を作る。

Infinity データソースから、publish.py と同じ Cloudflare の集計を直接読む。

- 期間は Infinity のマクロ (${__timeFrom} など) で渡す。
- トークンはデータソースに、アカウント ID は読み込むときに入れる。この JSON には入らない。
- 外に共有する画面 (Share externally) には使わない。共有画面は変数を使えず、変数をやめて
  直接書くと、送った問い合わせごとアカウント ID が見る人に返る
  (2026-12-30、Grafana 13.4.1 と Infinity 4.1.9 で確認)。外に見せるのは page/ のページ。

    python3 tools/server_status/grafana/build.py            # dashboard.json を書き直す
"""

import json
import pathlib

OUT = pathlib.Path(__file__).with_name("dashboard.json")
DS = {"type": "yesoreyeram-infinity-datasource", "uid": "${DS_CLOUDFLARE}"}
SERVERS = (("api", "imas-live-api", "アプリ"), ("web", "imas-live-web", "Web版"), ("data", "imas-data-api", "公開データ"))
BIN = "$__customInterval(36h,datetimeFifteenMinutes,datetimeHour)"
ROWS = 10000
A = "$.data.viewer.accounts[0]"
# publish.py の summarize と同じ数え方。5xx を返したものは全部、それ以外は途中で落ちたもの。
# 行が無いときも 0 になるように [] で包む。
ERRORS = "$sum([%s.sum.errors]) + $sum([%s.sum.requests]) - $sum([%s.sum.errors])"


def select(alias, worker, fields, extra=""):
    return ('%s: workersInvocationsAdaptive(limit: %d, filter: {scriptName: "%s", eventType: "fetch", '
            'datetime_geq: "${__timeFrom:date:iso}", datetime_lt: "${__timeTo:date:iso}"%s}) { %s }'
            % (alias, ROWS, worker, extra, fields))


def target(selections, root, columns):
    query = '{ viewer { accounts(filter: {accountTag: "${cf_account}"}) { %s } } }' % " ".join(selections)
    return {
        "refId": "A", "datasource": DS, "type": "graphql", "source": "url", "parser": "backend", "format": "table",
        "url": "https://api.cloudflare.com/client/v4/graphql",
        "url_options": {"method": "POST", "body_type": "graphql", "body_graphql_query": query,
                        "body_graphql_variables": "", "body_content_type": "application/json", "data": ""},
        # 読めなかったときに 0 件と見せない。
        "root_selector": '$exists(%s) ? %s : $error("Cloudflare の集計を読めない")' % (A, root),
        "filters": [], "global_query_id": "",
        "columns": [{"selector": s, "text": text, "type": kind} for s, text, kind in columns],
    }


def panel(ident, kind, title, description, grid, tgt, options, defaults, overrides=(), **more):
    x, y, w, h = grid
    return dict({
        "id": ident, "type": kind, "title": title, "description": description, "datasource": DS,
        "gridPos": {"x": x, "y": y, "w": w, "h": h}, "targets": [tgt], "options": options,
        "fieldConfig": {"defaults": defaults, "overrides": list(overrides)}}, **more)


def order(*names):
    """Infinity は列を名前の順で返すので、並べ直す。"""
    return [{"id": "organize", "options": {"indexByName": {n: i for i, n in enumerate(names)},
                                           "excludeByName": {}, "renameByName": {}}}]


def override(name, **props):
    return {"matcher": {"id": "byName", "options": name},
            "properties": [{"id": k.replace("__", "."), "value": v} for k, v in props.items()]}


def color(c):
    return {"mode": "fixed", "fixedColor": c}


# ---- パネル -----------------------------------------------------------------

def overview(ident, title, description, y, **more):
    selections, rows = [], []
    for key, worker, label in SERVERS:
        selections += [
            select(key, worker, "sum { requests errors } quantiles { requestDurationP50 requestDurationP95 }"),
            select(key + "_5xx", worker, "sum { requests errors }", ", httpResponseStatus_geq: 500")]
        a, b = "%s.%s" % (A, key), "%s.%s_5xx" % (A, key)
        rows.append('($n := $sum([%s.sum.requests]); $e := %s; {"name": "%s", "n": $n, "e": $e, '
                    '"rate": $n > 0 ? $e / $n : 0, "p50": %s[0].quantiles.requestDurationP50, '
                    '"p95": %s[0].quantiles.requestDurationP95})' % (a, ERRORS % (a, b, b), label, a, a))
    tgt = target(selections, "([%s])" % ", ".join(rows), [
        ("name", "サーバー", "string"), ("n", "リクエスト", "number"), ("e", "エラー", "number"),
        ("rate", "エラー率", "number"), ("p50", "応答", "number"), ("p95", "応答 95%", "number")])
    levels = {"mode": "absolute", "steps": [{"color": "text", "value": None}, {"color": "orange", "value": 0.01},
                                            {"color": "red", "value": 0.05}]}
    return panel(ident, "table", title, description, (0, y, 16, 6), tgt,
                 {"showHeader": True, "cellHeight": "sm"},
                 {"custom": {"align": "auto", "filterable": False, "minWidth": 62}, "unit": "locale", "decimals": 0},
                 [override("サーバー", custom__minWidth=84), override("リクエスト", custom__minWidth=84),
                  override("エラー率", unit="percentunit", decimals=2, custom__minWidth=70, thresholds=levels,
                           color={"mode": "thresholds"}, custom__cellOptions={"type": "color-text"}),
                  override("応答", unit="µs", decimals=0),
                  override("応答 95%", unit="µs", decimals=0, custom__minWidth=78)],
                 transformations=order("サーバー", "リクエスト", "エラー率", "応答", "応答 95%", "エラー"),
                 **more)


def series(worker, fields, extra_alias, root, columns):
    dims = "dimensions { t: %s } " % BIN
    selections = [select("a", worker, dims + fields)]
    if extra_alias:
        selections.append(select("b", worker, dims + "sum { requests errors }", ", httpResponseStatus_geq: 500"))
    return target(selections, root, [("t", "時刻", "timestamp")] + columns)


def chart(ident, title, description, grid, tgt, custom, defaults, overrides):
    names = [c["text"] for c in tgt["columns"]]
    base = {"lineWidth": 0, "fillOpacity": 80, "drawStyle": "bars", "barAlignment": 1, "barWidthFactor": 0.8,
            "showPoints": "never", "axisSoftMin": 0, "stacking": {"mode": "none", "group": "A"}, "spanNulls": False}
    return panel(ident, "timeseries", title, description, grid, tgt,
                 {"legend": {"showLegend": True, "displayMode": "list", "placement": "bottom", "calcs": []},
                  "tooltip": {"mode": "multi", "sort": "none"}},
                 dict({"custom": dict(base, **custom), "min": 0}, **defaults), overrides, transformations=order(*names))


# 区切りごとの行。集計は時刻の順では届かないので並べる。5xx の行は同じ時刻のものを引き当てる。
COUNTS = ("$b := %s.b{dimensions.t: sum.requests - sum.errors}; %s.a.($t := dimensions.t; $x := $lookup($b, $t); "
          "$e := sum.errors + ($x ? $x : 0); {\"t\": $t, \"ok\": sum.requests - $e, \"e\": $e, "
          "\"rate\": sum.requests >= 10 ? $e / sum.requests : 0})^(t)" % (A, A))


def server_row(first, y, worker, label):
    counts = "(%s)" % COUNTS
    return [
        {"id": first, "type": "row", "title": label + " (" + worker + ")", "collapsed": False, "panels": [],
         "gridPos": {"x": 0, "y": y, "w": 24, "h": 1}},
        chart(first + 1, "リクエスト", "24 時間は 15 分ごと、36 時間より長い期間は 1 時間ごとの件数。",
              (0, y + 1, 8, 7),
              series(worker, "sum { requests errors }", True, counts, [("ok", "正常", "number"), ("e", "エラー", "number")]),
              {"stacking": {"mode": "normal", "group": "A"}}, {"unit": "locale", "decimals": 0},
              [override("正常", color=color("blue")), override("エラー", color=color("red"))]),
        chart(first + 2, "エラー率", "途中で落ちたものと 5xx を返したものの割合。10 件に満たない区切りは 0 と出す。",
              (8, y + 1, 8, 7),
              series(worker, "sum { requests errors }", True, counts, [("rate", "エラー率", "number")]),
              {"axisSoftMax": 0.05}, {"unit": "percentunit"}, [override("エラー率", color=color("red"))]),
        chart(first + 3, "応答時間", "リクエストが届いてから返し終わるまで。95% は、100 回のうち 95 回がこれより速いという値。",
              (16, y + 1, 8, 7),
              series(worker, "quantiles { requestDurationP50 requestDurationP95 }", False,
                     "%s.a.{\"t\": dimensions.t, \"p50\": quantiles.requestDurationP50, \"p95\": quantiles.requestDurationP95}^(t)" % A,
                     [("p50", "中央", "number"), ("p95", "95%", "number")]),
              {"drawStyle": "line", "lineWidth": 2, "fillOpacity": 0, "spanNulls": True}, {"unit": "µs"},
              [override("中央", color=color("blue")), override("95%", color=color("orange"))]),
    ]


def deploys(ident):
    """版ごとに最初にリクエストを受けた時刻。期間で最初の版は、前からあったかもしれないので出さない。"""
    selections, parts = [], []
    for key, worker, label in SERVERS:
        selections.append(select(key, worker, "dimensions { scriptVersion t: datetimeFiveMinutes } sum { requests }"))
        parts.append('($m := $min(%s.%s.dimensions.t.$toMillis($)); $each(%s.%s[dimensions.scriptVersion != ""]'
                     '{dimensions.scriptVersion: $min(dimensions.t.$toMillis($))}, function($v) {{"name": "%s", "ms": $v, '
                     '"first": $m}})[ms > first])' % (A, key, A, key, label))
    root = "$append($append(%s, %s), %s)^(>ms)" % tuple(parts)
    return panel(ident, "table", "デプロイ (7 日間)",
                 "新しい版が最初にリクエストを受けた時刻 (5 分刻み)。前の版に戻したときは出ない。上の期間を変えても 7 日間のまま。",
                 (16, 0, 8, 12), target(selections, root, [("ms", "時刻", "timestamp_epoch"), ("name", "サーバー", "string")]),
                 {"showHeader": True, "cellHeight": "sm"}, {"custom": {"align": "left"}},
                 [override("時刻", unit="time:M/D HH:mm", custom__width=130)], timeFrom="7d", hideTimeOverride=True,
                 transformations=order("時刻", "サーバー"))


def build():
    panels = [
        overview(1, "合計", "選んだ期間の合計。応答は、リクエストが届いてから返し終わるまでの時間の中央値。エラーは、途中で落ちたものと 5xx を返したもの。"
                 "定期実行は数えない。Web版は、サーバーが動くページだけ。", 0),
        overview(2, "前日の同じ時間帯", "上の表と同じ長さを、1 日前にずらした合計。", 6, timeShift="1d", hideTimeOverride=True),
        deploys(3)]
    for i, (_, worker, label) in enumerate(SERVERS):
        panels += server_row(10 * (i + 1), 12 + 8 * i, worker, label)
    return {
        "__inputs": [
            {"name": "DS_CLOUDFLARE", "label": "Cloudflare", "description": "トークンを入れたデータソースを選ぶ",
             "type": "datasource", "pluginId": DS["type"], "pluginName": "Infinity"},
            {"name": "VAR_CF_ACCOUNT", "label": "Cloudflare のアカウント ID", "description": "32 文字の英数字",
             "type": "constant", "value": ""}],
        "__requires": [
            {"type": "grafana", "id": "grafana", "name": "Grafana", "version": "12.0.0"},
            {"type": "datasource", "id": DS["type"], "name": "Infinity", "version": "3.0.0"}],
        "title": "サーバーの状態", "uid": "imas-server-status", "tags": [], "schemaVersion": 41, "version": 1,
        "editable": True, "graphTooltip": 1, "timezone": "Asia/Tokyo", "refresh": "5m",
        "time": {"from": "now-24h", "to": "now"},
        "timepicker": {"refresh_intervals": ["5m", "15m", "1h"]},
        "templating": {"list": [
            # 読み込みの画面で入れた値が置き換わるのは、問い合わせの中ではなく変数の中だけ。
            {"name": "cf_account", "type": "constant", "label": "Cloudflare のアカウント ID", "hide": 2, "skipUrlSync": True,
             "query": "${VAR_CF_ACCOUNT}", "current": {"value": "${VAR_CF_ACCOUNT}", "text": "${VAR_CF_ACCOUNT}", "selected": False},
             "options": [{"value": "${VAR_CF_ACCOUNT}", "text": "${VAR_CF_ACCOUNT}", "selected": False}]}]}, "annotations": {"list": []}, "links": [], "panels": panels}


def text():
    return json.dumps(build(), ensure_ascii=False, indent=2) + "\n"


if __name__ == "__main__":
    OUT.write_text(text(), encoding="utf-8")
