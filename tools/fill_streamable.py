#!/usr/bin/env python3
"""fill_streamable.py — 曲が Apple Music で聴けるか (iTunes の isStreamable) を確かめ、
song_streams の投入ファイル (data/song_streams/*.json) を書く。

    python3 tools/fill_streamable.py                         # 全曲を確かめて書く
    python3 tools/fill_streamable.py --brand ml --dry-run    # 件数だけ見る
    python3 tools/fill_streamable.py --candidates 30         # 聴けない曲の差し替え候補を 30 曲まで探す

書いたら `python3 tools/apply_data.py --check --only <書いたファイル>` で検査してから入れる。

# 決まりごと

- 見るのは `songs.apple_music_id` がある曲だけ。**無い曲には行を作らない** (行が無いのは未確認)。
- iTunes の trackId と apple_music_id は同じ番号。lookup (`country=jp&entity=song`) を
  150 件ずつ送る (tools/check_apple_music_links.py と同じ送り方)。
- `isStreamable` が真 → `apple_music` の行を `available=1`。
  偽 → `apple_music` の行を `available=0` にし、同じ id の `itunes` の行 (`available=1`、
  iTunes Store で買える) も足す。
- lookup に返ってこない id (配信停止・id の振り直し) には行を作らず、一覧に出すだけ。
- iTunes の `releaseDate` は解禁日に使わない (盤の発売日で、サブスクの解禁日ではない)。
- 偽の曲は、同じ曲名で `isStreamable` が真の別の盤を探して**候補として一覧に出すだけ**。
  apple_music_id を自動で書き換えない (同名の別曲を掴む事故があった)。

判定の規則 (聴ける / 未解禁 / 未確認) は imas-core `domain/song_streams.rs` が持つ。
"""

import argparse
import datetime
import json
import sqlite3
import sys
import time
import urllib.parse
from pathlib import Path

from lib import itunes
from lib.text import squash_spaces_lower

ROOT = Path(__file__).resolve().parent.parent
DB = ROOT / "ImasLiveDB/Resources/master.sqlite"
OUT_DIR = ROOT / "data/song_streams"
LOOKUP = "https://itunes.apple.com/lookup?country=jp&entity=song&limit=200&id="
CHUNK = 150
UA = "ImasLiveDB/1.0"


def lookup_streamable(ids):
    """trackId → (isStreamable, 結果)。返ってこない id は入らない。"""
    out = {}
    for i in range(0, len(ids), CHUNK):
        url = LOOKUP + ",".join(ids[i:i + CHUNK])
        data = itunes.get_json(url, user_agent=UA, timeout=60)
        for r in data.get("results", []):
            if r.get("wrapperType") != "track" or r.get("kind") not in (None, "song"):
                continue
            out[str(r.get("trackId"))] = (bool(r.get("isStreamable")), r)
        sys.stderr.write("  %d/%d 照会\n" % (min(i + CHUNK, len(ids)), len(ids)))
        time.sleep(1.5)
    return out


def rows_for(songs, found, today):
    """song_streams の行と、返ってこなかった曲。"""
    rows, missing = [], []
    for song_id, title, am_id in songs:
        hit = found.get(am_id)
        if hit is None:
            missing.append((song_id, title, am_id))
            continue
        streamable, _ = hit
        rows.append({"song_id": song_id, "service": "apple_music", "service_id": am_id,
                     "available": 1 if streamable else 0, "checked_at": today})
        if not streamable:
            rows.append({"song_id": song_id, "service": "itunes", "service_id": am_id,
                         "available": 1, "checked_at": today})
    return rows, missing


def base_title(name):
    """曲名の比較用。括弧の版表記 (M@STER VERSION / GAME VERSION 等) を落として畳む。"""
    for open_, close in (("(", ")"), ("（", "）")):
        while open_ in name and close in name and name.index(open_) < name.rindex(close):
            a, b = name.index(open_), name.index(close, name.index(open_))
            name = name[:a] + name[b + 1:]
    return squash_spaces_lower(name)


def streamable_alternatives(title, am_id):
    """同じ曲名で聴ける別の盤 (候補)。アイマスの盤 (アルバム名・アーティスト名に手がかり) に限る。"""
    url = "https://itunes.apple.com/search?" + urllib.parse.urlencode(
        {"term": title, "country": "JP", "entity": "song", "limit": 50})
    data = itunes.get_json(url, user_agent=UA, timeout=60)
    want = base_title(title)
    out = []
    for r in data.get("results", []):
        if str(r.get("trackId")) == am_id or not r.get("isStreamable"):
            continue
        if base_title(r.get("trackName", "")) != want:
            continue
        hint = (r.get("collectionName", "") + " " + r.get("artistName", "")).upper()
        if not any(k in hint for k in ("IDOLM@STER", "M@STER", "アイドルマスター", "CINDERELLA", "MILLION", "SHINY", "SIDEM")):
            continue
        out.append((r.get("trackId"), r.get("trackName"), r.get("collectionName"), r.get("artistName")))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--db", default=str(DB))
    ap.add_argument("--brand", help="このブランドの曲だけ")
    ap.add_argument("--dry-run", action="store_true", help="件数だけ出して書かない")
    ap.add_argument("--candidates", type=int, default=0, help="聴けない曲の差し替え候補をこの数まで探す (1 曲 1 検索)")
    ap.add_argument("--out", help="書き出す先 (既定 data/song_streams/<日付>_apple_music_streamable.json)")
    args = ap.parse_args()

    conn = sqlite3.connect(args.db)
    sql = "SELECT id, title, apple_music_id FROM songs WHERE apple_music_id IS NOT NULL AND apple_music_id <> ''"
    params = []
    if args.brand:
        sql += " AND brand_id = ?"
        params.append(args.brand)
    songs = [(a, b, str(c).strip()) for a, b, c in conn.execute(sql + " ORDER BY id", params)]
    ids = sorted({am for _, _, am in songs})
    sys.stderr.write(f"apple_music_id のある曲: {len(songs)} 曲 ({len(ids)} id)\n")

    found = lookup_streamable(ids)
    today = datetime.date.today().isoformat()
    rows, missing = rows_for(songs, found, today)
    on = sum(1 for r in rows if r["service"] == "apple_music" and r["available"])
    off = sum(1 for r in rows if r["service"] == "apple_music" and not r["available"])
    print(f"聴ける {on} 曲 / 聴けない (iTunes で買える) {off} 曲 / lookup に無い {len(missing)} 曲")

    if missing:
        print("\n## lookup に返ってこない apple_music_id (行は作らない)")
        for song_id, title, am in missing:
            print(f"- {song_id}\t{title}\t{am}")

    if args.candidates:
        print("\n## 聴けない曲の差し替え候補 (自動では書き換えない)")
        offs = [(s, t, a) for s, t, a in songs if a in found and not found[a][0]]
        for song_id, title, am in offs[:args.candidates]:
            try:
                alts = streamable_alternatives(title, am)
            except Exception as e:  # 1 曲の失敗で全体を止めない
                print(f"- {song_id}\t{title}\t(検索に失敗: {e})")
                continue
            for tid, name, album, artist in alts[:3]:
                print(f"- {song_id}\t{title}\t今 {am} → 候補 {tid}\t{name} / {album} / {artist}")
            time.sleep(3)

    if args.dry_run:
        return
    out = Path(args.out) if args.out else OUT_DIR / f"{today.replace('-', '')}_apple_music_streamable.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    body = {
        "title": "Apple Music で聴けるか (iTunes lookup の isStreamable)",
        "source": "https://itunes.apple.com/lookup?country=jp&entity=song (tools/fill_streamable.py)",
        "note": "isStreamable が偽の曲は itunes (買える) の行も足す。lookup に無い id は行を作らない。",
        "song_streams": rows,
    }
    out.write_text(json.dumps(body, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"\n書いた: {out.relative_to(ROOT) if out.is_relative_to(ROOT) else out} ({len(rows)} 行)")


if __name__ == "__main__":
    main()
