#!/usr/bin/env python3
"""韓国語のストア画像を撮るシミュレータに、見本の記録を入れる。

使い方:
    seed_ko.py <シミュレータの Documents/master.sqlite> <ティアー表の 16 進の出力先>

**シミュレータの DB にだけ使う。** 端末 (iPhone) や手元の実データの DB には使わない。
誤って渡しても書き込まないよう、パスに CoreSimulator が無ければ止まる。
何度流しても同じ結果になる (前の見本を消してから入れる)。
"""
from __future__ import annotations

import json
import sqlite3
import sys
import zlib

NOW = "2026-12-28T00:00:00Z"
PLAYLIST_ID = "store-shot-playlist"
PLAYLIST_NAME = "라이브 예습"
PLAYLIST_SONGS = [
    "sc_バベルシティグレイス", "gakuen_初", "ml_brand_new_theater", "cg_お願いシンデレラ",
    "765as_ready", "sidem_drive_a_live", "sc_いつだって僕らは", "gakuen_campus_mode",
]

SOLO = "sh_283_production_solo_live_collection_-master_showpiece-_1"
ML1 = "sh_the_idolm@ster_million_live_14thlive_1"
ML2 = "sh_the_idolm@ster_million_live_14thlive_2"
GAKUEN = "sh_学園アイドルマスター_live_tour_-標-_kアリーナ横浜公演_final_1"
STILL_BLUE = "sh_shiny_the_first_refrac7ions_still_blue_1"
ATTENDED = [ML1, ML2, SOLO, GAKUEN, STILL_BLUE]

# (日付, 費目, 円, 公演)
EXPENSES = [
    ("2026-12-19", "ticket", 14000, STILL_BLUE),
    ("2026-12-19", "transport", 13870, STILL_BLUE),
    ("2026-12-19", "lodging", 9800, STILL_BLUE),
    ("2026-12-19", "goods", 6500, STILL_BLUE),
    ("2026-12-19", "food", 2400, STILL_BLUE),
    ("2026-11-07", "ticket", 14000, GAKUEN),
    ("2026-11-07", "transport", 1980, GAKUEN),
    ("2026-11-07", "goods", 8200, GAKUEN),
    ("2026-11-07", "party", 4500, GAKUEN),
    ("2026-09-26", "ticket", 14000, SOLO),
    ("2026-09-26", "transport", 5620, SOLO),
    ("2026-09-26", "goods", 5400, SOLO),
    ("2026-09-20", "ticket", 14000, ML2),
    ("2026-09-20", "food", 1800, ML2),
    ("2026-09-19", "ticket", 14000, ML1),
    ("2026-09-19", "transport", 7240, ML1),
    ("2026-09-19", "lodging", 11200, ML1),
    ("2026-09-19", "penlight", 2400, ML1),
]

# 日本語の画像と同じ並び。残りは未分類のまま。
TIERS = [
    ("S", "#FF5A5F", ["765as_天海春香", "765as_如月千早"]),
    ("A", "#FF9F43", ["765as_星井美希", "765as_萩原雪歩", "765as_秋月律子"]),
    ("B", "#F6C744", ["765as_高槻やよい", "765as_三浦あずさ"]),
    ("C", "#2BC48A", ["765as_水瀬伊織"]),
    ("D", "#4C8DFF", []),
]
# 2026-12-28 00:00 UTC を 2001-01-01 からの秒で (Swift の JSONDecoder の既定)。
SAVED_AT = 820108800.0


def bucket(text: str, size: int) -> int:
    return zlib.crc32(text.encode("utf-8")) % size


def mastery_level(series: str, song_id: str) -> int:
    """シリーズごとに進み具合を変える。全体で半分くらいの曲に段階が付く。"""
    done = 20 + bucket(series, 65)
    roll = bucket(song_id, 100)
    if roll >= done:
        return 0
    if roll < done * 0.55:
        return 3
    return 2 if roll < done * 0.85 else 1


def require(db: sqlite3.Connection, table: str, ids: list[str]) -> None:
    found = {r[0] for r in db.execute(f"SELECT id FROM {table}")}
    missing = [i for i in ids if i not in found]
    if missing:
        sys.exit(f"{table} に無い id: {missing}")


def mark(db: sqlite3.Connection, entity: str, entity_id: str, kind: str, flag: int, text: str | None) -> None:
    db.execute(
        "INSERT OR REPLACE INTO user_marks (entity_type, entity_id, kind, bool_value, text_value, updated_at) "
        "VALUES (?, ?, ?, ?, ?, ?)", (entity, entity_id, kind, flag, text, NOW))


def tier_board(db: sqlite3.Connection) -> list[dict]:
    ids = [r[0] for r in db.execute(
        "SELECT i.id FROM idols i JOIN idol_brands b ON b.idol_id = i.id WHERE b.brand_id = 'ml' ORDER BY i.sort_order")]
    placed = [i for _, _, members in TIERS for i in members]
    missing = [i for i in placed if i not in ids]
    if missing:
        sys.exit(f"ミリオンに無いアイドル: {missing}")
    return [{
        "id": "store-shot-tier", "subject": "idol", "itemIds": ids,
        "tiers": [{"id": f"tier-{label}", "label": label, "colorSeed": color} for label, color, _ in TIERS],
        "placements": {i: f"tier-{label}" for label, _, members in TIERS for i in members},
        "order": placed + [i for i in ids if i not in placed],
        "scopeLabel": f"밀리언 {len(ids)}명", "createdAt": SAVED_AT, "savedAt": SAVED_AT,
    }]


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    path, hex_path = sys.argv[1:]
    if "CoreSimulator" not in path:
        sys.exit("シミュレータの DB ではないので止めます")
    db = sqlite3.connect(path, timeout=20)
    require(db, "songs", PLAYLIST_SONGS)
    require(db, "shows", ATTENDED)
    with db:
        db.execute("DELETE FROM user_marks")
        db.execute("DELETE FROM expenses")
        db.execute("DELETE FROM playlist_items")
        db.execute("DELETE FROM playlists")
        for show in ATTENDED:
            mark(db, "show", show, "attended", 1, "live")
        songs = db.execute("SELECT id, COALESCE(series_group, cd_series, id) FROM songs WHERE brand_id = 'ml'").fetchall()
        for song_id, series in songs:
            level = mastery_level(series, song_id)
            if level:
                mark(db, "song", song_id, "mastery", 0, str(level))
        for n, (date, category, amount, show) in enumerate(EXPENSES):
            event = db.execute("SELECT event_id FROM shows WHERE id = ?", (show,)).fetchone()[0]
            db.execute(
                "INSERT INTO expenses (id, date, category, amount, show_id, event_id, note, ticket_kind, updated_at) "
                "VALUES (?, ?, ?, ?, ?, ?, NULL, ?, ?)",
                (f"store-shot-{n:02}", date, category, amount, show, event, "live" if category == "ticket" else None, NOW))
        db.execute("INSERT INTO playlists (id, name, created_at, updated_at) VALUES (?, ?, ?, ?)",
                   (PLAYLIST_ID, PLAYLIST_NAME, NOW, NOW))
        for position, song_id in enumerate(PLAYLIST_SONGS):
            db.execute("INSERT INTO playlist_items (playlist_id, song_id, position) VALUES (?, ?, ?)",
                       (PLAYLIST_ID, song_id, position))
    board = json.dumps(tier_board(db), ensure_ascii=False).encode("utf-8").hex()
    with open(hex_path, "w", encoding="ascii") as f:
        f.write(board)
    count = lambda t: db.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0]  # noqa: E731
    print(f"user_marks {count('user_marks')} / expenses {count('expenses')} / playlist_items {count('playlist_items')}"
          f" / 合計 ¥{sum(e[2] for e in EXPENSES):,}")
    db.close()


if __name__ == "__main__":
    main()
