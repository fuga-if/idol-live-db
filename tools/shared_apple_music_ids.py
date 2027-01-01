#!/usr/bin/env python3
"""別の曲なのに同じ Apple Music の番号を持つ行を集め、正しい番号の候補を並べる (読むだけ)。

    python3 tools/shared_apple_music_ids.py --out data/review/shared-apple-music-ids.tsv

`songs.apple_music_id` が重なる曲の組ごとに、日本のストアから次の 3 つを取って 1 つの TSV に書く。

- current: いまの番号が指すトラック
- album:   それぞれの行の `apple_music_album_id` の盤に入っている、組の曲の名前を含むトラック
- search:  曲名で探して出た、組の曲の名前を含むトラック

どれが正しいかは人が見て決める。DB もサーバーも書き換えない。
"""

from __future__ import annotations

import argparse
import csv
import re
import sqlite3
import sys
import time
import unicodedata
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from lib import itunes  # noqa: E402

AGENT = "imas-live-db-tools"
COLUMNS = ["group", "from", "asked_by", "track_id", "track_name", "artist", "album_id", "album",
           "release_date", "seconds", "streamable", "artwork", "preview"]


def fold(text: str) -> str:
    return re.sub(r"[\W_]", "", unicodedata.normalize("NFKC", text)).lower()


def names_song(track: str, base: str) -> bool:
    """トラックの名前が組の曲のものか。短い名前 (「i」) は、その名前で始まる版だけを拾う。"""
    name, want = fold(track), fold(base)
    if len(want) < 4:
        return re.fullmatch(re.escape(want) + r"(remster.*|mastver.*)?", name) is not None
    return want in name


def shared_groups(con: sqlite3.Connection) -> dict[str, list[tuple]]:
    groups = defaultdict(list)
    for row in con.execute(
        "SELECT id, title, apple_music_id, apple_music_album_id, parent_song_id FROM songs"
        " WHERE apple_music_id IN (SELECT apple_music_id FROM songs WHERE apple_music_id != ''"
        " GROUP BY apple_music_id HAVING count(*) > 1) ORDER BY apple_music_id, id"
    ):
        groups[row[2]].append(row)
    return dict(groups)


def base_title(rows: list[tuple]) -> str:
    """組の曲に共通する名前 (版の違いを表す後ろの部分を落とした、いちばん短い題)。"""
    titles = [re.split(r"[(（]REM@STER|　-|\s*[〜～]For|\s*ー花葉|\s*初星", r[1])[0].strip() for r in rows]
    return min(titles, key=len)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--out", type=Path, required=True)
    a = p.parse_args()

    con = sqlite3.connect(":memory:")
    con.executescript((ROOT / "db" / "master.sql").read_text(encoding="utf-8"))
    groups = shared_groups(con)
    print(f"番号の重なる組 {len(groups)}", flush=True)

    lines, seen, albums = [], set(), {}

    def ask(path: str, params: dict) -> list:
        time.sleep(3)
        return [r for r in itunes.results(path, params, user_agent=AGENT, timeout=30) if r.get("trackId")]

    def add(group: str, source: str, asked_by: str, r: dict) -> None:
        key = (group, source, asked_by, r["trackId"])
        if key in seen:
            return
        seen.add(key)
        lines.append([group, source, asked_by, r["trackId"], r.get("trackName", ""), r.get("artistName", ""),
                      r.get("collectionId", ""), r.get("collectionName", ""), (r.get("releaseDate") or "")[:10],
                      round((r.get("trackTimeMillis") or 0) / 1000), r.get("isStreamable", ""),
                      itunes.artwork_600(r), r.get("previewUrl", "")])

    for number, rows in groups.items():
        base = base_title(rows)
        group = f"{number} {base}"
        print(group, flush=True)
        for r in ask("lookup", {"id": number, "country": "jp"}):
            add(group, "current", "/".join(x[0] for x in rows), r)
        for song_id, _title, _num, album, _parent in rows:
            if not album:
                continue
            if album not in albums:
                albums[album] = ask("lookup", {"id": album, "entity": "song", "country": "jp", "limit": 200})
            for r in albums[album]:
                if names_song(r.get("trackName", ""), base):
                    add(group, "album", song_id, r)
        for song_id, title, *_ in rows:
            for term in dict.fromkeys([title, f"{base} アイドルマスター"]):
                for r in ask("search", itunes.song_search(term)):
                    blob = f"{r.get('artistName', '')} {r.get('collectionName', '')}".lower()
                    if names_song(r.get("trackName", ""), base) and ("idolm@ster" in blob or "アイドルマスター" in blob):
                        add(group, "search", song_id, r)

    a.out.parent.mkdir(parents=True, exist_ok=True)
    with a.out.open("w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, delimiter="\t", lineterminator="\n")
        w.writerow(COLUMNS)
        w.writerows(lines)
    print(f"{len(lines)} 行 → {a.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
