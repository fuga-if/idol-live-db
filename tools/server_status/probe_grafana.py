#!/usr/bin/env python3
"""一時的な確認: 本物の集計を、手元に立てた Grafana の共有画面から読めるか。確かめたら消す。

公開ログに出すのは、行数・合計・所要時間と、アカウント ID が共有画面に混じるかどうかだけ。
"""
import base64
import datetime as dt
import json
import os
import pathlib
import subprocess
import time
import urllib.error
import urllib.request

import probe
import publish as P

BASE = "http://127.0.0.1:3300"
FILTER = '(filter: {accountTag: "${VAR_CF_ACCOUNT}"})'


def api(method, path, body=None, auth=True):
    head = {"Content-Type": "application/json"}
    if auth:
        head["Authorization"] = "Basic " + base64.b64encode(b"admin:admin").decode()
    req = urllib.request.Request(BASE + path, method=method, headers=head,
                                 data=json.dumps(body).encode() if body is not None else None)
    try:
        with urllib.request.urlopen(req, timeout=90) as res:
            return res.read().decode()
    except urllib.error.HTTPError as e:
        return e.read().decode()


def main():
    probe.shape()
    for _ in range(60):
        try:
            urllib.request.urlopen(BASE + "/api/health", timeout=5)
            break
        except OSError:
            time.sleep(2)
    api("POST", "/api/datasources", {
        "name": "Cloudflare", "uid": "cf", "type": "yesoreyeram-infinity-datasource", "access": "proxy",
        "jsonData": {"auth_method": "bearerToken", "allowedHosts": ["https://api.cloudflare.com"]},
        "secureJsonData": {"bearerToken": probe.TOKEN}})
    text = (pathlib.Path(__file__).parent / "grafana/dashboard.json").read_text(encoding="utf-8")
    now = (dt.datetime.now(P.UTC) - P.LAG).replace(second=0, microsecond=0)
    for name, body in (("filter あり", text), ("filter なし", text.replace(json.dumps(FILTER)[1:-1], ""))):
        dash = json.loads(body)
        api("POST", "/api/dashboards/import", {"dashboard": dash, "overwrite": True, "inputs": [
            {"name": "DS_CLOUDFLARE", "type": "datasource", "pluginId": "yesoreyeram-infinity-datasource", "value": "cf"},
            {"name": "VAR_CF_ACCOUNT", "type": "constant", "value": probe.ACCOUNT}]})
        path = "/api/dashboards/uid/imas-server-status/public-dashboards"
        pub = json.loads(api("GET", path))
        if "accessToken" not in pub:
            pub = json.loads(api("POST", path, {"isEnabled": True, "timeSelectionEnabled": True, "share": "public"}))
        token = pub["accessToken"]
        print("==", name, "画面の定義に ID:", probe.ACCOUNT in api("GET", "/api/public/dashboards/" + token, auth=False))
        for days in (1, 7, 14):
            for panel in dash["panels"]:
                if panel["type"] == "row":
                    continue
                t = time.time()
                raw = api("POST", "/api/public/dashboards/%s/panels/%d/query" % (token, panel["id"]), {
                    "intervalMs": 60000, "maxDataPoints": 1000, "timeRange": {
                        "from": P.iso(now - days * P.DAY), "to": P.iso(now), "timezone": "Asia/Tokyo"}}, auth=False)
                got = json.loads(raw).get("results", {}).get("A", {})
                frame = (got.get("frames") or [{}])[0]
                values = {f["name"]: v for f, v in zip(frame.get("schema", {}).get("fields", []),
                                                       frame.get("data", {}).get("values", []))}
                shown = values if panel["id"] in (1, 2) else {k: [len(v), v[0] if v else None, v[-1] if v else None]
                                                              for k, v in values.items()}
                print(days, "日", panel["id"], "%.1f 秒" % (time.time() - t), "ID が混じる" if probe.ACCOUNT in raw else "ID なし",
                      "トークンが混じる!" if probe.TOKEN in raw else "", ("エラー " + got["error"].replace(probe.ACCOUNT, "(id)").replace(probe.TOKEN, "(token)")[:200]) if got.get("error") else "",
                      json.dumps(shown, ensure_ascii=False))
    for worker, _ in P.WORKERS:
        got = P.graphql(probe.TOKEN, probe.ACCOUNT, worker, P.window_selections("x", worker, now - P.DAY, now))
        print("publish.py", worker, P.summarize(got["x_t"], got["x_s"]))


if __name__ == "__main__":
    main()
