#!/usr/bin/env python3
"""build_event_banners.py — ライブ (events) ごとのバナー画像の URL 一覧を作り、外部の gist に置く。

アプリに画像は同梱しない (gist の URL だけ、設定の欄にはじめから入れておく。CONTRIBUTING §2)。公式ポータルの「ライブ・イベント」一覧
(CMS の LIVE-EVENT 記事) の横長バナー (thumbnail, 1200×630) の URL と、記事のリンク先 (公式ページ) を、
DB のイベントに当てて `{event_id: {"banner": url, "page": url}}` の JSON にする。アイドル画像の gist
(idol_square_images.json) と同じく、キーで引ける JSON 1 つで、アプリ (マイページの「ライブのバナー」) は
これを取り込んで、ライブの画面の頭にバナーと「公式ページを開く」を出す。値が URL の文字列だけの古い形
(`{event_id: url}`) もアプリは読める。

    # 見るだけ。当たった件数と、確認待ち (当てられなかった記事) のレポートを出す
    python3 tools/build_event_banners.py --report-out Scripts/crawl_review/$DATE.banners.md
    # gist を更新する (Mac。gh にログイン済みであること)
    python3 tools/build_event_banners.py --gist $EVENT_BANNERS_GIST --write \\
        --report-out Scripts/crawl_review/$DATE.banners.md

- 当て方: 記事の開催期間 (event_startdate〜event_enddate、JST の日付) の前後 1 日に公演日を持ち、
  lib/live_pages.title_matches で題が合うイベント。1 つの記事が複数のイベントに当たってよい
  (ツアーの全公演を 1 記事にまとめた特設など)。1 つのイベントに複数の記事が当たるときは、
  開催期間がいちばん短い記事 (その公演だけの記事) を使う。
- 確認待ち: どのイベントにも当たらない記事。レポートに題と日付を出す。人が見て、当てる先が
  あれば data/event_banners/manual.json に `{event_id: url}` (バナーだけ) か
  `{event_id: {"banner": url, "page": url}}` で書く (null を書くとそのイベントにはバナーを出さない)。
  manual.json はいつでも自動の結果より強い。
- 既存の gist の値は消さない。ポータルの一覧から記事が消えても、前に当てた URL は残す
  (manual.json で null にしたものだけ消える)。
- 2020 年より前のライブはポータルの一覧に無いので、一覧に入らない (アプリはバナー無しで出す)。
- 標準ライブラリと gh だけで動かす。
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import sqlite3
import subprocess
import sys
import urllib.parse
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import difflib  # noqa: E402

from lib.live_pages import CMS, CMS_BRANDS, JST, Cms, _core, title_matches  # noqa: E402

DB_PATH = ROOT / "ImasLiveDB" / "Resources" / "master.sqlite"
MANUAL = ROOT / "data" / "event_banners" / "manual.json"
GIST_FILE = "event_banners.json"
IMAGE = f"{CMS}/idolmaster/Image/get"


def banner_url(thumbnail: str) -> str | None:
    """記事の thumbnail (/idolmaster/jp/live-event/…jpeg?_=…) を、そのまま開ける画像の URL にする。"""
    path = (thumbnail or "").split("?", 1)[0]
    if not path.startswith("/idolmaster/"):
        return None
    return f"{IMAGE}?path={urllib.parse.quote(path, safe='/')}"


def page_url(article: dict) -> str | None:
    """記事のリンク先 (公式ページ)。http(s) のものだけ。"""
    for key in ("event_url", "url"):
        value = (article.get(key) or "").strip()
        if value.startswith(("https://", "http://")):
            return value
    return None


def as_entry(value) -> dict | None:
    """gist・manual の値 (URL の文字列か {banner, page}) を {banner, page?} にそろえる。"""
    if isinstance(value, str) and value.strip():
        return {"banner": value.strip()}
    if isinstance(value, dict) and isinstance(value.get("banner"), str) and value["banner"].strip():
        out = {"banner": value["banner"].strip()}
        if isinstance(value.get("page"), str) and value["page"].strip():
            out["page"] = value["page"].strip()
        return out
    return None


def jst_date(ts) -> dt.date | None:
    try:
        return dt.datetime.fromtimestamp(int(ts), JST).date()
    except (TypeError, ValueError, OverflowError, OSError):
        return None


def load_events(conn) -> list[tuple[str, str, list[dt.date], set[str]]]:
    """(event_id, 名前, 公演日, CMS のブランドコード)。合同ライブは参加ブランドも入れる。"""
    rows = conn.execute(
        "SELECT e.id, e.name, e.brand_id, e.joint_brand_ids, s.date FROM events e JOIN shows s ON s.event_id = e.id"
    ).fetchall()
    events: dict[str, tuple[str, list[dt.date], set[str]]] = {}
    for eid, name, brand, joint, date in rows:
        try:
            d = dt.date.fromisoformat(date)
        except (TypeError, ValueError):
            continue
        codes = {CMS_BRANDS.get(b.strip(), "OTHER") for b in [brand or "", *(joint or "").split(",")] if b.strip()}
        events.setdefault(eid, (name, [], codes))[1].append(d)
    return [(eid, name, dates, codes) for eid, (name, dates, codes) in events.items()]


def article_brands(a: dict) -> set[str]:
    out = set()
    for b in a.get("brand") or []:
        code = b.get("code") or b.get("name") if isinstance(b, dict) else b
        if isinstance(code, str) and code:
            out.add(code.upper())
    return out


def common_run(a: str, b: str) -> int:
    """決まり文句を除いた題どうしの、共通の最長の塊の長さ。"""
    x, y = _core(a), _core(b)
    if not x or not y:
        return 0
    return difflib.SequenceMatcher(None, x, y, autojunk=False).find_longest_match(0, len(x), 0, len(y)).size


def match(articles: list[dict], events):
    """{event_id: (url, 期間の日数, 記事の題, 当て方, 公式ページ)}・どれにも当たらない記事・
    同じ長さの記事が複数当たったイベント ({event_id: 記事の題})。

    当て方は 2 段。(1) 題: 開催期間に公演日があり、title_matches で題が合う。
    (2) 日付: (1) で 1 つも合わないとき、開催期間に公演日があり、ブランドが重なるイベントのうち、
    題の共通の塊が 4 文字以上でいちばん長いものが 1 つに決まればそれ。決まらなければ確認待ち。"""
    hits: dict[str, tuple[str, int, str, str, str | None]] = {}
    ties: dict[str, set[str]] = {}
    unmatched = []
    for a in articles:
        url = banner_url(a.get("thumbnail") or "")
        start, end = jst_date(a.get("event_startdate")), jst_date(a.get("event_enddate"))
        title = (a.get("title") or "").strip()
        if not url or not start:
            unmatched.append({"title": title, "start": str(start or ""), "why": "バナーか開催日が無い"})
            continue
        if not end or end < start or (end - start).days > 400:
            end = start
        lo, hi = start - dt.timedelta(days=1), end + dt.timedelta(days=1)
        near = [(eid, name, codes) for eid, name, dates, codes in events if any(lo <= d <= hi for d in dates)]
        found = [eid for eid, name, _ in near if title_matches(name, title)]
        how = "題"
        if not found:
            # ツアーの記事 (「DEBUT LIVE 初 TOUR -初陣公演-」) は、DB では会場ごとのイベントに分かれていて、
            # イベント名のほうが長い。記事の題がまるごとイベント名に入っていれば、その全部に当てる。
            core = len(_core(title))
            found = [eid for eid, name, _ in near if core >= 8 and common_run(name, title) >= core]
            how = "題 (ツアー)"
        span = (end - start).days
        if not found and span <= 4:
            # 展示や上映会のような長い期間の記事は、日付だけでは決めない。
            brands = article_brands(a)
            scored = sorted(((common_run(name, title), eid) for eid, name, codes in near
                             if not brands or codes & brands), reverse=True)
            if scored and scored[0][0] >= 4 and (len(scored) == 1 or scored[1][0] < scored[0][0]):
                found, how = [scored[0][1]], "日付"
        if not found:
            why = "その日のイベントが無い" if not near else f"その日のイベント {len(near)} 件のどれとも決まらない"
            unmatched.append({"title": title, "start": start.isoformat(), "why": why})
            continue
        for eid in found:
            if eid in hits and hits[eid][1] == span and hits[eid][0] != url:
                ties.setdefault(eid, {hits[eid][2]}).add(title)
            if eid not in hits or span < hits[eid][1]:
                hits[eid] = (url, span, title, how, page_url(a))
                ties.pop(eid, None)
    return hits, unmatched, ties


def merge(base: dict, hits: dict, manual: dict) -> dict:
    """前の一覧 (base) に今回当たった分を重ね、manual で上書きする。値は {banner, page?} にそろえる。"""
    out = {eid: e for eid, e in ((eid, as_entry(v)) for eid, v in base.items()) if e}
    for eid, hit in hits.items():
        entry = {"banner": hit[0]}
        page = hit[4] if len(hit) > 4 else None
        if page:
            entry["page"] = page
        out[eid] = entry
    for eid, value in manual.items():
        if value is None:
            out.pop(eid, None)
        elif isinstance(value, str):
            # バナーだけ差し替える (公式ページは前のままにする)。
            entry = as_entry(value)
            if entry:
                out[eid] = {**out.get(eid, {}), **entry}
        else:
            entry = as_entry(value)
            if entry:
                out[eid] = entry
    return dict(sorted(out.items()))


def report(articles, hits, unmatched, ties, before: dict, after: dict) -> str:
    added = sorted(set(after) - set(before))
    changed = sorted(e for e in after if e in before and as_entry(before[e]) != after[e])
    lines = [
        "# イベントのバナー (event_banners.json)", "",
        f"- ポータルの記事: {len(articles)} 件 / 当たったイベント: {len(hits)} 件"
        f" (題で {sum(h[3].startswith('題') for h in hits.values())}・日付で {sum(h[3] == '日付' for h in hits.values())})"
        f" / 確認待ちの記事: {len(unmatched)} 件",
        f"- 一覧の件数: {len(before)} → {len(after)} (新規 {len(added)}・URL が変わった {len(changed)})", "",
    ]
    if added:
        lines += ["## 新しく入ったイベント", *[f"- `{e}` ← {hits[e][2]} ({hits[e][3]}で当てた)" for e in added if e in hits], ""]
    if ties:
        lines += ["## 確認待ち (同じイベントに記事が複数当たった。最初のものを入れてある)",
                  *[f"- `{e}` ← {' / '.join(sorted(t))}" for e, t in sorted(ties.items())], ""]
    if unmatched:
        lines += ["## 確認待ち (どのイベントにも当たらない記事)",
                  "当てる先があれば data/event_banners/manual.json に {event_id: url} で書く。", ""]
        lines += [f"- {u['start']} {u['title']} ({u['why']})" for u in unmatched]
    return "\n".join(lines) + "\n"


def gh_read(gist: str) -> dict:
    out = subprocess.run(["gh", "api", f"gists/{gist}"], capture_output=True, text=True, check=True).stdout
    files = json.loads(out).get("files") or {}
    content = (files.get(GIST_FILE) or {}).get("content") or "{}"
    return json.loads(content)


def gh_write(gist: str, data: dict) -> None:
    body = {"files": {GIST_FILE: {"content": json.dumps(data, ensure_ascii=False, indent=1) + "\n"}}}
    subprocess.run(["gh", "api", "-X", "PATCH", f"gists/{gist}", "--input", "-"],
                   input=json.dumps(body, ensure_ascii=False), text=True, check=True, capture_output=True)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--db", type=Path, default=DB_PATH)
    ap.add_argument("--cms-json", type=Path, help="CMS の記事一覧を API の代わりにこのファイルから読む (article_list の配列)")
    ap.add_argument("--manual", type=Path, default=MANUAL)
    ap.add_argument("--base", type=Path, help="今の一覧 (gist を使わないとき)")
    ap.add_argument("--gist", help="一覧を置く gist の id。--write が無ければ読むだけ")
    ap.add_argument("--write", action="store_true", help="gist を書き換える")
    ap.add_argument("--out", type=Path, help="できた一覧をこのファイルにも書く")
    ap.add_argument("--report-out", type=Path)
    args = ap.parse_args()

    if args.cms_json:
        articles = json.loads(args.cms_json.read_text(encoding="utf-8"))
    else:
        articles = Cms().live_events()
    if not articles:
        print("ポータルの記事が取れなかった。何も変えない。", file=sys.stderr)
        return 1
    conn = sqlite3.connect(str(args.db))
    hits, unmatched, ties = match(articles, load_events(conn))
    conn.close()

    manual = json.loads(args.manual.read_text(encoding="utf-8")) if args.manual.exists() else {}
    if args.gist:
        before = gh_read(args.gist)
    elif args.base and args.base.exists():
        before = json.loads(args.base.read_text(encoding="utf-8"))
    else:
        before = {}
    after = merge(before, hits, manual)

    text = report(articles, hits, unmatched, ties, before, after)
    if args.report_out:
        args.report_out.parent.mkdir(parents=True, exist_ok=True)
        args.report_out.write_text(text, encoding="utf-8")
    print(text)
    if args.out:
        args.out.write_text(json.dumps(after, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    if args.write:
        if not args.gist:
            print("--write には --gist が要る", file=sys.stderr)
            return 2
        if after != before:
            gh_write(args.gist, after)
            print(f"gist を更新した ({len(after)} 件)")
        else:
            print("gist は変わらない")
    return 0


if __name__ == "__main__":
    sys.exit(main())
