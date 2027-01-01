#!/usr/bin/env python3
"""曲の英語の表記を、Apple Music の米国ストアから集める。

曲名の英語表記は「公式の英語名があればそれ、無ければローマ字」。公式の英語名を確かめる
元の 1 つとして、`songs.apple_music_id` の曲が米国ストアでどう書かれているかを TSV に書く。
訳の表 (`i18n/names/en/song.tsv`) は書き換えない。どれを使うかは人が見て決める。

    python3 tools/i18n/store_titles.py --out /tmp/apple-us-titles.tsv

master.sql の写しから読むだけで、アプリのデータにもサーバーにも触らない。
"""

from __future__ import annotations

import argparse
import csv
import html
import re
import sqlite3
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

from lib import itunes  # noqa: E402

USER_AGENT = "imas-live-db-tools"
JAPANESE = re.compile(r"[ぁ-んァ-ヶ一-龠々]")
COLUMNS = ["song_id", "brand", "ja", "apple_music_id", "us_title", "us_artist", "us_album", "via"]
BATCH = 150
# 学マス「小さな野望」。公式の YouTube も米国ストアも Tiny Ambition と書く。
# 一括の照会が英語の表記を返すかを、これで確かめる。
PROBE = ("1779186194", "Tiny Ambition")


def japanese_songs(sql: Path) -> list[tuple[str, str, str, str]]:
    """日本語の字を含む曲のうち、Apple Music の番号があるもの。"""
    con = sqlite3.connect(":memory:")
    con.executescript(sql.read_text(encoding="utf-8"))
    rows = con.execute(
        "SELECT id, brand_id, title, apple_music_id FROM songs"
        " WHERE apple_music_id IS NOT NULL AND apple_music_id != '' ORDER BY brand_id, id"
    ).fetchall()
    return [r for r in rows if JAPANESE.search(r[2])]


def lookup(ids: list[str]) -> dict[str, tuple[str, str, str]]:
    found = itunes.results(
        "lookup",
        {"id": ",".join(ids), "country": "us", "lang": "en_us", "entity": "song"},
        user_agent=USER_AGENT, timeout=30,
    )
    return {
        str(r["trackId"]): (r.get("trackName", ""), r.get("artistName", ""), r.get("collectionName", ""))
        for r in found if "trackId" in r
    }


def page_title(track_id: str) -> tuple[str, str, str] | None:
    """米国ストアの曲のページの題。米国で配信していない曲は None。"""
    req = urllib.request.Request(
        f"https://music.apple.com/us/song/{track_id}", headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(req, timeout=30) as res:
            body = res.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        if e.code in (404, 410):
            return None
        raise
    m = re.search(r'<h1[^>]*>(.*?)</h1>', body, re.S)
    if not m:
        return None
    return (html.unescape(re.sub(r"<[^>]+>", "", m[1])).strip(), "", "")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--sql", type=Path, default=ROOT / "db" / "master.sql")
    p.add_argument("--pages", action="store_true", help="一括の照会を使わず、曲のページを 1 件ずつ読む")
    a = p.parse_args()

    songs = japanese_songs(a.sql)
    print(f"対象 {len(songs)} 曲", flush=True)
    use_pages = a.pages
    if not use_pages:
        got = lookup([PROBE[0]]).get(PROBE[0], ("",))[0]
        print(f"確かめ: {PROBE[0]} → {got!r}", flush=True)
        if got != PROBE[1]:
            print("一括の照会は英語の表記を返さないので、曲のページを 1 件ずつ読む (1 秒おき)", flush=True)
            use_pages = True

    titles: dict[str, tuple[str, str, str]] = {}
    ids = sorted({s[3] for s in songs})
    if use_pages:
        for i, tid in enumerate(ids, 1):
            if (t := page_title(tid)) is not None:
                titles[tid] = t
            if i % 50 == 0:
                print(f"{i}/{len(ids)}", flush=True)
            time.sleep(1)
    else:
        for i in range(0, len(ids), BATCH):
            titles.update(lookup(ids[i:i + BATCH]))
            print(f"{min(i + BATCH, len(ids))}/{len(ids)}", flush=True)
            time.sleep(3)

    with a.out.open("w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, delimiter="\t", lineterminator="\n")
        w.writerow(COLUMNS)
        for sid, brand, ja, tid in songs:
            w.writerow([sid, brand, ja, tid, *titles.get(tid, ("", "", "")), "page" if use_pages else "lookup"])
    hit = [s for s in songs if titles.get(s[3], ("",))[0]]
    latin = [s for s in hit if not JAPANESE.search(titles[s[3]][0])]
    print(f"米国ストアにある {len(hit)} 曲、うち英字の題 {len(latin)} 曲 → {a.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
