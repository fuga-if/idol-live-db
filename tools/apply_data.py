#!/usr/bin/env python3
"""apply_data.py — コミュニティから PR で集めたデータを一括反映する口。

data/ 配下を読み、検証 → master.sqlite に反映 → CloudKit へ一括 push する。
  - data/<種類>/*.json (songs/setlists/events/idols/units) … 新規追加 (INSERT)
  - data/fixes/*.json                                       … 既存レコードの修正 (UPDATE)
                                                               曲の原唱者の追加 (add_original_singers) もここ

    # 貢献者 (鍵不要・自己検証):
    python3 tools/apply_data.py --check

    # オーナー (レビュー後):
    python3 tools/apply_data.py --apply
    CLOUDKIT_KEY_ID=... python3 tools/apply_data.py --apply --push --production

形式は data/<種類>/_template.json / data/fixes/_template.json と data/README.md 参照。
"""
from __future__ import annotations

import argparse
import hashlib
import tempfile
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
from collections import defaultdict
from datetime import datetime
import time
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DB_PATH = ROOT / "ImasLiveDB" / "Resources" / "master.sqlite"
DATA_DIR = ROOT / "data"
SEED_SCRIPT = Path(__file__).resolve().parent / "seed_cloudkit.py"

# 絞り込みの知識は lib/ck_tables.py が持つ (seed_cloudkit.py と共有)。**写さずに読む**
# (片方だけ古くならないように)。標準ライブラリだけのモジュールなので、--check は
# requests などが無くても動く。
sys.path.insert(0, str(Path(__file__).resolve().parent))
from lib import masterdb  # noqa: E402
from lib.ck_tables import SCOPED_ID_SPACE, TABLE_ORDER as TABLE_PUSH_ORDER, scope_id  # noqa: E402
DUMP_PATH = ROOT / "db" / "master.sql"
# setlist_items.kind に書ける値。書かない (NULL) = 出演者が歌った披露。
# playback = DJ・BGM などの音源再生 (歌唱なし) (セトリには並ぶが披露に数えない。規則はコア SetlistItem::is_sung)。
SETLIST_ITEM_KINDS = ("playback",)


def ensure_db(db_path):
    """binary master.sqlite が無ければ db/master.sql から生成 (クローン直後でも --check 可)。

    指紋 (meta.content_hash) は tools/build_db.sh と同じ値を入れ直す。正本に残っている
    meta の行のままだと、中身と合わない古い指紋が付く。
    """
    p = Path(db_path)
    if not p.exists() and DUMP_PATH.exists():
        p.parent.mkdir(parents=True, exist_ok=True)
        masterdb.restore(DUMP_PATH, p)
        masterdb.stamp_content_hash(p, DUMP_PATH)
        print(f"(db/master.sql から {p.name} を生成しました)")

VALID_BRANDS = {"765as", "cg", "ml", "sidem", "sc", "gakuen", "876", "961", "other"}
# シリーズ全体の合同曲 (VOY@GER など) の songs.brand_id。曲だけの区分で、brands 表に行は無い
# (唯一の正は imas-core/src/domain/snapshot.rs の JOINT_BRAND_ID)。
JOINT_BRAND = "joint"
# どのブランドにも入らないアイマスの区分 (KR・ゼノグラシア・シリーズ全体の催し)。曲・ライブ・ユニット
# だけの区分で、brands 表に行は無い (同じファイルの INSIDE_BRAND_ID)。brands を外部キーで参照する表
# (anniversaries / staff) とアイドルには書けない。
INSIDE_BRAND = "imas"
VALID_EVENT_BRANDS = VALID_BRANDS | {INSIDE_BRAND}
VALID_SONG_BRANDS = VALID_EVENT_BRANDS | {JOINT_BRAND}
# 種類 → (主テーブル, 子テーブル群)。push 時の対象テーブル算出にも使う。
KIND_TABLES = {
    "songs": ["songs", "song_artists"],
    "setlists": ["setlist_items", "setlist_performers"],
    "events": ["events", "shows"],
    # 既存ライブに公演だけを足す入口。event は親の id で参照するだけで触らない
    # (ツアーの追加公演は後から発表される)。data/setlists/ が show_id で子を足すのと同じ形。
    "shows": ["shows"],
    "idols": ["idols", "idol_brands"],
    "units": ["units", "unit_members"],
    "unit_versions": ["unit_versions"],
    "creators": ["creators"],
    # 会場 (施設)。名前 (venue_names) とホール (venue_halls) も一緒に作る。公演の venue_id は
    # data/fixes/ の shows で付ける。
    "venues": ["venues", "venue_names", "venue_halls"],
    "costumes": ["costumes", "costume_wears"],
    # チケット受付 (旧 events.ticket_open_date/ticket_deadline/ticket_lottery_date の後継)。
    # id は事前に振らず、event_id + name から決定的に作る (wear_id と同じ考え方)。
    "ticket_sales": ["ticket_sales"],
    # アイドルの項目 (性格・好み・経歴・目の色など髪以外) と髪型。定義は imas-core/facets.json
    # (唯一の正は imas-core/src/domain/idol_facets.rs)。運用は docs/ARCHITECTURE-facets.md。
    "idol_facets": ["idol_facets"],
    "idol_hairstyles": ["idol_hairstyles"],
    # 曲の項目 (周年・テーマソング・アニメ・収録ゲーム・タイアップなど)。1 値 1 行。項目の一覧は
    # imas-core/song_facets.json (唯一の正は imas-core/src/domain/song_facets.rs)。
    "song_facets": ["song_facets"],
    # 曲がサブスク・ストアで聴ける (買える) か。1 曲 1 サービス 1 行 (主キー (service, song_id))。
    # fixes は id 列で 1 行を直す口なので、行を作り・置き換えるこの表は別の種類にしている。
    # 作るのは tools/fill_streamable.py。判定の規則は imas-core domain/song_streams.rs。
    "song_streams": ["song_streams"],
}
# song_streams.service に書ける値。itunes は「買える」でサブスクには数えない。
SONG_STREAM_SERVICES = {"apple_music", "itunes", "spotify", "youtube_music", "amazon_music", "line_music"}
# data/fixes/ で既存レコードを UPDATE 可能なテーブル (id 列を持つ事実情報のみ)
ALLOWED_FIX_TABLES = {
    "idols", "songs", "events", "shows", "units", "brands", "venues", "venue_names", "creators",
    "setlist_items", "ticket_sales", "show_tickets",
    "idol_facets", "idol_hairstyles", "song_facets",
}
# 表ごとに fixes で書き換えてよい列を絞るもの (載っていない表は全列可)。
# show_tickets は価格・券種名を fixes で直させない (価格は import_show_tickets.py の TSV で
# 出典つきに入れる)。ここから触れるのは配信アーカイブの視聴期間だけ。
FIX_FIELD_WHITELIST = {
    "show_tickets": {"archive_starts_at", "archive_ends_at"},
    # 項目の値は直せるが、どのアイドルのどの項目かは変えない (id が中身から決まっているため)。
    "idol_facets": {"value", "origin", "source_note", "sort_order"},
    # 曲の項目も同じ (どの曲のどの項目かは変えない)。
    "song_facets": {"value", "date", "origin", "source_url", "source_note", "sort_order"},
    # 髪型の is_main / label は fixes で変えない。付け替えは data/idol_hairstyles/ の set_main。
    "idol_hairstyles": {"hair_color", "hair_color_secondary", "hair_length", "styles", "bangs",
                        "accessories", "origin", "source_note", "sort_order"},
}

# idols.sub_attribute (属性をさらに分けたサブ属性) の値 → それが属する属性。
# 唯一の正は imas-core/src/domain/idol_attributes.rs の SUB_ATTRIBUTES (表示名もそちら)。
IDOL_SUB_ATTRIBUTES = {
    "pretty": "princess", "girly": "princess",
    "mystical": "fairy", "breaker": "fairy",
    "sweetie": "angel", "charming": "angel",
}

FACETS_JSON = ROOT / "imas-core" / "facets.json"
FACET_ORIGINS = {"official", "promoted"}
MAIN_HAIRSTYLE_LABEL = "基本"
SONG_FACETS_JSON = ROOT / "imas-core" / "song_facets.json"
SONG_FACET_DATE_RE = re.compile(r"^\d{4}(-\d{2}(-\d{2})?)?$")
# 髪型の複数値の列は '、' 区切りで保存する (語彙に '、' は無い)。
HAIR_MULTI_COLUMNS = {"styles", "accessories"}

TICKET_SALE_KINDS = {"lottery", "first_come", "resale", "same_day"}
TICKET_MOMENT_RE = re.compile(r"^\d{4}-\d{2}-\d{2}(?: \d{2}:\d{2})?$")
# 読みの表は fixes ではなく専用の投入口 (data/creators/) から入れる。

# 出典。投稿はファイルの先頭か各項目に source (URL か一次ソースの名前。複数なら並び) を
# 持つこと。衣装は各着の source_url も出典に数える。_sources は古い投稿の書き方。
# source は DB に入らない (source_url は衣装の列として入る)。
FILE_SOURCE_KEYS = ("source", "_sources")
ITEM_SOURCE_KEYS = ("source", "source_url")
# 各項目に付けてよい、表の列ではないキー (DB には入らない)。
ANNOTATION_KEYS = ("source", "note")

def facet_defs():
    """imas-core/facets.json: 項目キー → 定義。Rust の定義の書き出し (唯一の正は Rust 側)。"""
    data = json.loads(FACETS_JSON.read_text(encoding="utf-8"))
    return {f["key"]: f for f in data["facets"]}, data


def facet_row_id(idol_id, facet, value, multi):
    """idol_facets.id。Rust の facet_row_key と同じ式 ('if_' + sha1 の先頭 20 桁)。"""
    key = f"{idol_id}|{facet}" + (f"|{value}" if multi else "")
    return "if_" + hashlib.sha1(key.encode("utf-8")).hexdigest()[:20]


def song_facet_defs():
    """imas-core/song_facets.json: (項目キーの集合, origin に書ける値)。唯一の正は Rust 側。"""
    data = json.loads(SONG_FACETS_JSON.read_text(encoding="utf-8"))
    return {f["key"] for f in data["facets"]}, set(data["origins"])


def song_facet_row_id(song_id, facet, value):
    """song_facets.id。Rust の song_facet_row_key と同じ式 ('sf_' + sha1 の先頭 20 桁)。"""
    return "sf_" + hashlib.sha1(f"{song_id}|{facet}|{value}".encode("utf-8")).hexdigest()[:20]


def valid_song_facet_date(value):
    """YYYY / YYYY-MM / YYYY-MM-DD の形で、実在する日か。"""
    if not isinstance(value, str) or not SONG_FACET_DATE_RE.match(value):
        return False
    try:
        datetime.strptime(value, {4: "%Y", 7: "%Y-%m", 10: "%Y-%m-%d"}[len(value)])
        return True
    except ValueError:
        return False


def _is_tempo(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and 20 <= value <= 400


def song_bpm_problems(tag, fields):
    """songs.bpm / bpm_source の検査。data/songs/ と data/fixes/ の両方から呼ぶ。

    書き方の唯一の正は Rust の domain/song_tempo.rs (曲の頭からの配列)。
    """
    out = []
    bpm, source = fields.get("bpm"), fields.get("bpm_source")
    if bpm is not None:
        if not isinstance(bpm, list) or not bpm or not all(isinstance(x, dict) for x in bpm):
            out.append(f"{tag}: bpm は [{{\"bpm\": 172}}] の形の配列 ({bpm!r})")
        elif "min" in bpm[0] or "max" in bpm[0]:
            x = bpm[0]
            if len(bpm) != 1 or set(x) != {"min", "max"} or not (_is_tempo(x["min"]) and _is_tempo(x["max"])) or x["min"] >= x["max"]:
                out.append(f"{tag}: bpm の幅は [{{\"min\": 80, \"max\": 120}}] の 1 件だけ ({bpm!r})")
        else:
            if any(not set(x) <= {"bpm", "sec"} or not _is_tempo(x.get("bpm")) for x in bpm):
                out.append(f"{tag}: bpm の 1 件は bpm (20〜400) と、分かるときだけ sec ({bpm!r})")
            secs = [x["sec"] for x in bpm if "sec" in x]
            if any(isinstance(v, bool) or not isinstance(v, (int, float)) or v < 0 for v in secs) or secs != sorted(set(secs)):
                out.append(f"{tag}: bpm の sec は 0 以上で、曲の頭から順 ({bpm!r})")
            if any(a.get("bpm") == b.get("bpm") for a, b in zip(bpm, bpm[1:])):
                out.append(f"{tag}: bpm は変わったところだけ書く (同じ値が続いている {bpm!r})")
        if not source:
            out.append(f"{tag}: bpm には bpm_source (見たページの URL) を一緒に書く")
    if source is not None and not (isinstance(source, str) and re.match(r"^https?://", source)):
        out.append(f"{tag}: bpm_source は http(s) の URL ({source!r})")
    return out


def song_column_value(column, value):
    """songs の列に入れる値。bpm の配列は詰めた JSON の文字列にする (CloudKit にもそのまま入る)。"""
    return json.dumps(value, separators=(",", ":")) if column == "bpm" and isinstance(value, list) else value


def song_facet_row_problems(tag, row, origins):
    """曲の項目 1 行の値の検査 (曲と項目キー以外)。data/song_facets/ と data/fixes/ の両方から呼ぶ。"""
    out = []
    value = row.get("value")
    if not isinstance(value, str) or not value.strip():
        out.append(f"{tag}: value は空でない文字列")
    elif value != value.strip():
        out.append(f"{tag}: value の前後に空白がある ({value!r})")
    if row.get("date") is not None and not valid_song_facet_date(row["date"]):
        out.append(f"{tag}: date は YYYY-MM-DD / YYYY-MM / YYYY ({row['date']!r})")
    if row.get("origin") not in origins:
        out.append(f"{tag}: origin は {sorted(origins)} ({row.get('origin')!r})")
    url = row.get("source_url")
    if url is not None and not (isinstance(url, str) and re.match(r"^https?://", url)):
        out.append(f"{tag}: source_url は http(s) の URL ({url!r})")
    note = row.get("source_note")
    if note is not None and not isinstance(note, str):
        out.append(f"{tag}: source_note は文字列")
    order = row.get("sort_order", 0)
    if isinstance(order, bool) or not isinstance(order, int):
        out.append(f"{tag}: sort_order は整数")
    return out


def hairstyle_row_id(idol_id, label):
    """idol_hairstyles.id。Rust の hairstyle_row_key と同じ式 ('ih_' + sha1 の先頭 20 桁)。"""
    return "ih_" + hashlib.sha1(f"{idol_id}|{label}".encode("utf-8")).hexdigest()[:20]


def facet_value_problem(d, value):
    """項目の定義 d に対して値が妥当か。問題の説明か None。"""
    kind = d["kind"]
    if kind in ("single", "multi"):
        if not isinstance(value, str) or not value.strip():
            return "値は空でない文字列"
        if d.get("vocab") and value not in d["vocab"]:
            return f"'{value}' は語彙に無い (許可: {d['vocab']})"
    elif kind == "number":
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            return "値は数値"
    elif kind == "bool":
        if value not in (True, False, "true", "false"):
            return "値は true / false"
    elif kind == "color":
        if not (isinstance(value, str) and re.fullmatch(r"#[0-9A-Fa-f]{6}", value)):
            return "値は #RRGGBB"
    return None


def hair_row_problems(tag, row, data):
    """髪型 1 行 (styles / accessories は配列) の語彙・形。"""
    out = []
    vocab = {f["key"]: f.get("vocab") for f in data["facets"]}
    fields = data["hairstyle_fields"]
    for facet_key, col in fields.items():
        v = row.get(col)
        if v is None:
            continue
        items = v if col in HAIR_MULTI_COLUMNS else [v]
        if col in HAIR_MULTI_COLUMNS and not isinstance(v, list):
            out.append(f"{tag}: {col} は配列")
            continue
        for item in items:
            if item not in vocab[facet_key]:
                out.append(f"{tag}: {col} '{item}' が語彙に無い (許可: {vocab[facet_key]})")
    if not str(row.get("label", "")).strip():
        out.append(f"{tag}: label が空")
    return out


def hair_db_value(col, v):
    return "、".join(v) if col in HAIR_MULTI_COLUMNS and isinstance(v, list) else v


def cols(conn, table):
    return {r[1] for r in conn.execute(f"PRAGMA table_info({table})")}


def exists(conn, table, rec_id):
    return conn.execute(f"SELECT 1 FROM {table} WHERE id = ?", (rec_id,)).fetchone() is not None


def table_exists(conn, table):
    """master.sqlite (= db/master.sql) にその表があるか。

    ticket_sales は imas-core 側の DDL 反映を待たずにこのファイルをマージできるようにする
    (罠: 表が無い間も --check は中身の検証をしたい。--apply は表が無ければ諦める)。
    """
    return conn.execute(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?", (table,)
    ).fetchone() is not None


def pending_events_and_shows():
    """同じバッチで data/events, data/shows から新規に足される event/show の id。

    ticket_sales はまだ master.sqlite に無いイベント・公演も参照できる
    (受付の告知がイベント本体と同じ PR で来ることもある。resolve_song の pending と同じ考え方)。
    戻り値: (event_id の集合, {show_id: event_id})
    """
    events = set()
    shows = {}
    for _, data in load("events"):
        for ev in data.get("events", []):
            if ev.get("id"):
                events.add(ev["id"])
            for sh in ev.get("shows", []):
                if sh.get("id"):
                    shows[sh["id"]] = ev.get("id")
    for _, data in load("shows"):
        for sh in data.get("shows", []):
            if sh.get("id"):
                shows[sh["id"]] = sh.get("event_id")
    return events, shows


def ticket_sale_id(event_id, name):
    """ticket_sales.id。**中身 (event_id + name) から決定的に決める。**

    衣装の wear_id と同じ考え方: 同じ投稿を 2 度流しても同じ id になるので、
    二重登録にならない。ユーザーは id を書かなくてよい。
    """
    key = f"{event_id}\t{name}"
    return "ts_" + hashlib.sha1(key.encode("utf-8")).hexdigest()[:12]


def _ticket_moment_bound(value, pad):
    """日付だけの値を比較用に境界時刻へ正規化する (時刻つきならそのまま)。"""
    return value if len(value) > 10 else f"{value} {pad}"


def _valid_ticket_moment(value):
    """TICKET_MOMENT_RE の形式に加え、実在する日時か検査する。

    正規表現は桁数しか見ないので、2026-02-30 や 24:00 のような架空の日時も通ってしまい、
    imas-core 側では「解釈できない値」として扱われる (H1 と同じく締切が壊れて受付中のまま
    終わらなくなる)。ここで datetime.strptime に投げて実在性を確かめる。
    呼び出し側は先に TICKET_MOMENT_RE.match で形式を確認しておくこと。
    """
    fmt = "%Y-%m-%d %H:%M" if len(value) > 10 else "%Y-%m-%d"
    try:
        datetime.strptime(value, fmt)
        return True
    except ValueError:
        return False


def find_ticket_sale_id(conn, event_id, name):
    """同じ (event_id, name) の既存 ticket_sales 行の id。無ければ None。

    id は apply_data では sha1(event_id + name) から決定的に作るが、アプリ側 (Worker) が
    作った受付は ts_<uuid> を振るので、id の作り方が食い違う。id の値ではなく中身
    (event_id, name) で引かないと、アプリで作った受付と同じ名前を後から JSON で入れたときに
    「既存判定」をすり抜けて二重登録になる (L4)。
    """
    row = conn.execute(
        "SELECT id FROM ticket_sales WHERE event_id = ? AND name = ?", (event_id, name)
    ).fetchone()
    return row[0] if row else None


_TICKET_SALE_COLS = (
    "event_id", "kind", "name", "starts_at", "ends_at", "result_at", "source_url", "url", "show_ids",
)


def _merged_ticket_sale_row(conn, rid, fields):
    """既存の ticket_sales 行に data/fixes/ の fields をかぶせた値。行が無ければ None。

    show_ids は表では CSV 文字列で持つが、投稿・検査では配列で扱う (他のフィールドと
    形を揃える。fixes の fields で show_ids を渡すときも配列で書く)。ここで CSV → list に開く。
    """
    cur = conn.execute(
        f"SELECT {', '.join(_TICKET_SALE_COLS)} FROM ticket_sales WHERE id = ?", (rid,)
    ).fetchone()
    if cur is None:
        return None
    row = dict(zip(_TICKET_SALE_COLS, cur))
    row["show_ids"] = row["show_ids"].split(",") if row["show_ids"] else []
    for k, v in fields.items():
        if k in _TICKET_SALE_COLS:
            row[k] = v
    return row


def ticket_sale_row_problems(tag, row, conn, pending_events, pending_shows):
    """1 件の ticket_sales 行 (event_id/show_ids/kind/name/starts_at/ends_at/result_at/
    source_url/url) を検査する。data/ticket_sales/ の新規と data/fixes/ (table: ticket_sales)
    の両方から呼ぶ (M5: 検査を 1 箇所にまとめ、fixes 側にも同じ検査を効かせる)。

    show_ids はここでは list 前提 (呼び出し側で CSV ⇄ list を変換すること)。
    """
    problems = []
    event_id = row.get("event_id")
    if not event_id or not (exists(conn, "events", event_id) or event_id in pending_events):
        problems.append(f"{tag}: event_id '{event_id}' が存在しない")
    kind = row.get("kind")
    if kind not in TICKET_SALE_KINDS:
        problems.append(f"{tag}: kind 不正 ({kind})。許可: {sorted(TICKET_SALE_KINDS)}")
    if not row.get("name"):
        problems.append(f"{tag}: name が空")

    show_ids = row.get("show_ids")
    if show_ids is None:
        show_ids = []
    elif not isinstance(show_ids, list):
        problems.append(f"{tag}: show_ids は配列 (省略/空 = 全公演)")
        show_ids = []
    for sid in show_ids:
        r = conn.execute("SELECT event_id FROM shows WHERE id = ?", (sid,)).fetchone()
        owner = r[0] if r else pending_shows.get(sid)
        if owner is None:
            problems.append(f"{tag}: show_id '{sid}' が存在しない")
        elif event_id and owner != event_id:
            problems.append(f"{tag}: show_id '{sid}' は別のイベント ({owner}) の公演")

    moments = {}
    for field in ("starts_at", "ends_at", "result_at"):
        v = row.get(field)
        if v is None:
            continue
        if not isinstance(v, str) or not TICKET_MOMENT_RE.match(v) or not _valid_ticket_moment(v):
            problems.append(f"{tag}: {field} の形式が不正 ({v!r})。'YYYY-MM-DD' か 'YYYY-MM-DD HH:MM'")
        else:
            moments[field] = v
    if not moments:
        problems.append(f"{tag}: starts_at / ends_at / result_at のいずれかが必要")
    if "starts_at" in moments and "ends_at" in moments:
        if _ticket_moment_bound(moments["starts_at"], "00:00") > _ticket_moment_bound(moments["ends_at"], "23:59"):
            problems.append(f"{tag}: starts_at が ends_at より後になっている")
    if "ends_at" in moments and "result_at" in moments:
        if _ticket_moment_bound(moments["ends_at"], "23:59") > _ticket_moment_bound(moments["result_at"], "23:59"):
            problems.append(f"{tag}: ends_at が result_at より後になっている")

    source_url = row.get("source_url")
    if not source_url or not re.match(r"^https?://", source_url):
        problems.append(f"{tag}: source_url は http(s) URL 必須")
    url = row.get("url")
    if url and not re.match(r"^https?://", url):
        problems.append(f"{tag}: url は http(s) URL")
    return problems


# 処理対象を 1 ファイルに絞るときのファイル名 (--only)。
#
# data/ 全体を一度に流すと、無関係な保留中の投稿が 1 件でも失敗した時点で
# トランザクションごと巻き戻り、レビュー済みの投稿まで入らなくなる
# (実際、保留中のセトリの UNIQUE 違反で読み仮名 316 件が入らなかった)。
# レビューが済んだものから順に入れられるようにする。
ONLY_FILE = None


def load(kind):
    """data/<kind>/*.json を読む。反映済みを移した data/_applied/ は読まない。"""
    out = []
    d = DATA_DIR / kind
    if not d.exists():
        return out
    for p in sorted(d.glob("*.json")):
        if p.name.startswith("_"):
            continue
        if ONLY_FILE and p.name != ONLY_FILE:
            continue
        out.append((p, json.loads(p.read_text(encoding="utf-8"))))
    return out


def fold_venue_name(name):
    """会場名の同一判定用 (全角半角・空白・大小を畳む)。"""
    return re.sub(r"\s+", "", unicodedata.normalize("NFKC", name)).lower()


def venue_problems(tag, v, conn, vcol, known_names):
    """新しい会場 1 件の検査。既にある施設を別 id で作ると、公演の串刺しが割れる。"""
    problems = []
    vid = v.get("id") or ""
    if not vid.startswith("venue_"):
        problems.append(f"{tag}: id は venue_ で始める ({vid!r})")
    elif exists(conn, "venues", vid):
        problems.append(f"{tag}: id '{vid}' は既に存在 (新規追加のみ。直すのは data/fixes/)")
    if not v.get("name") or not v.get("name_kana"):
        problems.append(f"{tag}: name / name_kana は必須")
    elif not re.fullmatch(r"[\u3041-\u309fー]+", v["name_kana"]):
        problems.append(f"{tag}: name_kana はひらがなで書く ({v['name_kana']!r})")
    elif fold_venue_name(v["name"]) in known_names:
        problems.append(f"{tag}: 会場「{v['name']}」は既にある (venues か venue_names)。公演は既存の id に付ける")
    cap = v.get("capacity")
    if cap is not None and (not isinstance(cap, int) or cap <= 0):
        problems.append(f"{tag}: capacity は正の整数か省く")
    halls = v.get("halls", [])
    if not isinstance(halls, list):
        problems.append(f"{tag}: halls は配列")
        halls = []
    hall_names = [h.get("name") for h in halls if isinstance(h, dict)]
    if len(hall_names) != len(halls) or not all(hall_names):
        problems.append(f"{tag}: halls の各要素に name が要る")
    elif len(set(hall_names)) != len(hall_names):
        problems.append(f"{tag}: halls の name が重複")
    for h in halls:
        if isinstance(h, dict):
            hcap = h.get("capacity")
            if hcap is not None and (not isinstance(hcap, int) or hcap <= 0):
                problems.append(f"{tag}: ホール「{h.get('name')}」の capacity は正の整数か省く")
            for k in h:
                if k not in ("name", "capacity", *ANNOTATION_KEYS):
                    problems.append(f"{tag}: halls に未知の列 '{k}'")
    for k in v:
        if k not in vcol and k not in ("halls", *ANNOTATION_KEYS):
            problems.append(f"{tag}: venues に未知の列 '{k}'")
    return problems


def insert_venue(conn, v, vcol):
    """施設・その正式名・ホールを入れて、施設の id を返す。"""
    v = dict(v)
    halls = v.pop("halls", [])
    v.pop("note", None)
    if v.get("sort_order") is None:
        (last,) = conn.execute("SELECT IFNULL(MAX(sort_order), -1) FROM venues").fetchone()
        v["sort_order"] = last + 1
    vid = v["id"]
    insert_row(conn, "venues", {k: val for k, val in v.items() if k in vcol})
    # 正式名も venue_names に持つ (既存の施設と同じ形。改名の履歴はここに足していく)。
    insert_row(conn, "venue_names", {"id": f"{vid}__{v['name']}", "venue_id": vid, "name": v["name"]})
    for h in halls:
        insert_row(conn, "venue_halls", {"id": f"{vid}__{h['name']}", "venue_id": vid,
                                         "name": h["name"], "capacity": h.get("capacity")})
    return vid


def resolve_song(conn, brand_id, song_id, title, pending=()):
    """song_id 優先。無ければ brand 内でタイトル完全一致を試みる。

    pending は同じバッチで data/songs/ に追加される新曲。新曲を登録して同じ PR で
    その初披露のセトリも入れる、という普通の流れを --check で弾かないために見る
    (apply_all は songs → setlists の順に入れるので、反映時点では実在する)。
    """
    if song_id:
        if any(p.get("id") == song_id for p in pending):
            return song_id
        return song_id if exists(conn, "songs", song_id) else None
    hits = {p["id"] for p in pending
            if p.get("id") and p.get("brand_id") == brand_id and p.get("title") == title}
    hits |= {r[0] for r in conn.execute(
        "SELECT id FROM songs WHERE brand_id = ? AND title = ?", (brand_id, title)
    )}
    return next(iter(hits)) if len(hits) == 1 else None


# ---- 検証 -----------------------------------------------------------------

def has_source(value) -> bool:
    """出典として使える値か (空でない文字列か、空でない文字列だけの並び)。"""
    if isinstance(value, str):
        return bool(value.strip())
    if isinstance(value, list):
        return bool(value) and all(isinstance(v, str) and v.strip() for v in value)
    return False


def source_problems(kind, path, data):
    """出典の無い投稿を問題にする。ファイルの先頭か、全項目に出典があればよい。"""
    if any(has_source(data.get(k)) for k in FILE_SOURCE_KEYS):
        return []
    # セットリストは 1 公演 1 ファイルなので、出典はファイルの先頭に書く。
    items = [] if kind == "setlists" else data.get(kind, [])
    missing = [i for i, item in enumerate(items)
               if not any(has_source(item.get(k)) for k in ITEM_SOURCE_KEYS)]
    if items and not missing:
        return []
    where = f" (項目 {missing[:5]}{' ほか' if len(missing) > 5 else ''})" if items else ""
    return [f"{kind}/{path.name}: 出典が無い{where}。ファイルの先頭か各項目に source "
            f"(URL か一次ソースの名前) を書く"]


def joint_song_problems(tag, brand_id, joint_brand_ids, is_collab):
    """合同曲 (brand_id = joint) は、参加ブランドを全部 (765as も) joint_brand_ids に書く。

    書き漏らしたブランドの曲一覧には出なくなる。
    """
    if brand_id != JOINT_BRAND:
        return []
    joined = [b.strip() for b in (joint_brand_ids or "").split(",") if b.strip()]
    problems = []
    if len(joined) < 2 or not set(joined) <= VALID_BRANDS:
        problems.append(f"{tag}: 合同曲 (brand_id=joint) は joint_brand_ids に参加ブランドを全部書く ({joint_brand_ids})")
    if not is_collab:
        problems.append(f"{tag}: 合同曲 (brand_id=joint) は is_collab を 1 にする")
    return problems


def inside_brand_problems(conn):
    """「アイマス他」(imas) は、対応版のアプリが公開されてデータを切り替えるまで新しく書けない。

    前の版では、ユニットが一覧から消え、曲がブランド別の集計から漏れる。切り替えの修正そのもの
    (unconfirmed で保留中) は検査だけ通す。マスタに imas の曲が入ったら、ふつうに書ける。
    """
    if conn.execute("SELECT 1 FROM songs WHERE brand_id = ? LIMIT 1", (INSIDE_BRAND,)).fetchone():
        return []
    problems = []
    for kind in ("songs", "events", "units", "fixes"):
        for path, data in load(kind):
            if data.get("unconfirmed"):
                continue
            rows = [r.get("fields") or {} for r in data.get("fixes", [])] if kind == "fixes" else data.get(kind, [])
            if any(r.get("brand_id") == INSIDE_BRAND for r in rows):
                problems.append(f"{kind}/{path.name}: brand_id 'imas' は、アイマス他に対応した版が公開されて"
                                "データを切り替えるまで使えない (今は other)")
    return problems


def validate(conn):
    problems = inside_brand_problems(conn)

    for kind in list(KIND_TABLES) + ["fixes"]:
        for path, data in load(kind):
            problems += source_problems(kind, path, data)

    for path, data in load("songs"):
        scol = cols(conn, "songs")
        for i, s in enumerate(data.get("songs", [])):
            tag = f"songs/{path.name}[{i}]"
            if s.get("brand_id") not in VALID_SONG_BRANDS:
                problems.append(f"{tag}: brand_id 不正 ({s.get('brand_id')})")
            problems += joint_song_problems(tag, s.get("brand_id"), s.get("joint_brand_ids"), s.get("is_collab"))
            if not s.get("id"):
                problems.append(f"{tag}: id が空")
            elif exists(conn, "songs", s["id"]):
                problems.append(f"{tag}: id '{s['id']}' は既に存在 (新規追加のみ)")
            elif not s["id"].startswith(f"{s.get('brand_id')}_"):
                # 他ブランドの接頭辞を借りると、そのブランドの同名曲と id がぶつかる
                # (KR の曲を 765as_ で入れていて、KR「Dream」が 765as_dream に混ざった)。
                problems.append(f"{tag}: id '{s['id']}' は brand_id ({s.get('brand_id')}) + '_' で始める")
            for k in s:
                if k not in scol and k not in ("original_singers", *ANNOTATION_KEYS):
                    problems.append(f"{tag}: 未知の列 '{k}'")
            for idol in s.get("original_singers", []):
                if not exists(conn, "idols", idol):
                    problems.append(f"{tag}: original_singers の idol '{idol}' が存在しない")
            if s.get("unit_id") and not exists(conn, "units", s["unit_id"]):
                problems.append(f"{tag}: unit_id '{s['unit_id']}' が存在しない")
            problems += song_bpm_problems(tag, s)
            # 読みが空だと五十音順・かな検索から漏れる。既存行は全部ひらがな。
            kana = s.get("title_kana") or ""
            if not kana:
                problems.append(f"{tag}: title_kana が空")
            elif re.search(r"[ァ-ヶ]", kana):
                problems.append(f"{tag}: title_kana はひらがなで書く ({kana})")

    # 同じバッチで追加される新曲。セトリ側はこれも「存在する」として解決する。
    new_songs = [s for _, d in load("songs") for s in d.get("songs", [])]

    for path, data in load("setlists"):
        show_id = data.get("show_id")
        if not show_id or not exists(conn, "shows", show_id):
            problems.append(f"setlists/{path.name}: show_id '{show_id}' が存在しない")
            continue
        brand = conn.execute(
            "SELECT e.brand_id FROM shows s JOIN events e ON e.id=s.event_id WHERE s.id=?",
            (show_id,),
        ).fetchone()
        brand_id = brand[0] if brand else None
        # 既にこの公演のセトリが入っているなら、投入すると position の UNIQUE で落ちる。
        # --check が通ったのに --apply が落ちる状態を作らないため、ここで止める
        # (実際、CloudKit へ push 済みのセトリ 6 本が data/ に残っていて --apply が全滅した)。
        already = conn.execute(
            "SELECT count(*) FROM setlist_items WHERE show_id = ?", (show_id,)
        ).fetchone()[0]
        if already:
            problems.append(
                f"setlists/{path.name}: この公演のセトリは既に {already} 曲入っている "
                f"(push 済みなら data/ から消す。直すなら data/fixes/ で)")
            continue
        for i, sg in enumerate(data.get("songs", [])):
            tag = f"setlists/{path.name}[pos {sg.get('position')}]"
            sid = resolve_song(conn, brand_id, sg.get("song_id"), sg.get("title"), new_songs)
            if not sid:
                problems.append(f"{tag}: 曲を特定できない (song_id か brand内一意なtitleが必要): {sg.get('title')}")
            if sg.get("kind") not in (None, *SETLIST_ITEM_KINDS):
                problems.append(f"{tag}: kind は {SETLIST_ITEM_KINDS} のどれか (歌った披露なら書かない): {sg.get('kind')}")
            if sg.get("kind") and sg.get("performers") not in ([], None):
                problems.append(f"{tag}: 音源再生の行 (kind={sg.get('kind')}) は誰も歌っていないので performers は [] にする")
            perf = sg.get("performers")
            if isinstance(perf, list):
                for idol in perf:
                    if not exists(conn, "idols", idol):
                        problems.append(f"{tag}: performer '{idol}' が存在しない")
            elif perf != "all":
                problems.append(f"{tag}: performers は \"all\" か idol_id 配列")
        for idol in data.get("all_performers", []):
            if not exists(conn, "idols", idol):
                problems.append(f"setlists/{path.name}: all_performers の '{idol}' が存在しない")

    for path, data in load("events"):
        ecol, scol = cols(conn, "events"), cols(conn, "shows")
        for i, ev in enumerate(data.get("events", [])):
            tag = f"events/{path.name}[{i}]"
            if ev.get("brand_id") not in VALID_EVENT_BRANDS:
                problems.append(f"{tag}: brand_id 不正")
            if not ev.get("id") or exists(conn, "events", ev.get("id", "")):
                problems.append(f"{tag}: event id が空 or 既存")
            for k in ev:
                if k not in ecol and k not in ("shows", *ANNOTATION_KEYS):
                    problems.append(f"{tag}: events に未知の列 '{k}'")
            for sh in ev.get("shows", []):
                if not sh.get("id") or exists(conn, "shows", sh.get("id", "")):
                    problems.append(f"{tag}: show id が空 or 既存 ({sh.get('id')})")
                for k in sh:
                    if k not in scol and k not in ANNOTATION_KEYS:
                        problems.append(f"{tag}: shows に未知の列 '{k}'")

    for path, data in load("shows"):
        scol = cols(conn, "shows")
        for i, sh in enumerate(data.get("shows", [])):
            tag = f"shows/{path.name}[{i}]"
            if not sh.get("event_id") or not exists(conn, "events", sh.get("event_id", "")):
                problems.append(f"{tag}: event_id '{sh.get('event_id')}' が存在しない")
            if not sh.get("id") or exists(conn, "shows", sh.get("id", "")):
                problems.append(f"{tag}: show id が空 or 既存 ({sh.get('id')})")
            if not sh.get("date"):
                problems.append(f"{tag}: date は必須")
            for k in sh:
                if k not in scol and k not in ANNOTATION_KEYS:
                    problems.append(f"{tag}: shows に未知の列 '{k}'")

    for path, data in load("idols"):
        icol = cols(conn, "idols")
        for i, idol in enumerate(data.get("idols", [])):
            tag = f"idols/{path.name}[{i}]"
            if idol.get("brand_id") not in VALID_BRANDS:
                problems.append(f"{tag}: brand_id 不正")
            if not idol.get("id") or exists(conn, "idols", idol.get("id", "")):
                problems.append(f"{tag}: idol id が空 or 既存")
            for k in idol:
                if k not in icol and k not in ("brands", "voice_actors", *ANNOTATION_KEYS):
                    problems.append(f"{tag}: idols に未知の列 '{k}'")

    for path, data in load("creators"):
        ccol = cols(conn, "creators")
        for i, c in enumerate(data.get("creators", [])):
            tag = f"creators/{path.name}[{i}]"
            if not c.get("id") or exists(conn, "creators", c.get("id", "")):
                problems.append(f"{tag}: creator id が空 or 既存")
            if not c.get("name") or not c.get("name_kana"):
                problems.append(f"{tag}: name / name_kana は必須")
            for k in c:
                if k not in ccol and k not in ANNOTATION_KEYS:
                    problems.append(f"{tag}: creators に未知の列 '{k}'")

    known_venue_names = {fold_venue_name(n) for (n,) in conn.execute(
        "SELECT name FROM venues UNION SELECT name FROM venue_names")}
    for path, data in load("venues"):
        vcol = cols(conn, "venues")
        for i, v in enumerate(data.get("venues", [])):
            problems += venue_problems(f"venues/{path.name}[{i}]", v, conn, vcol, known_venue_names)
            known_venue_names.add(fold_venue_name(v.get("name") or ""))

    for path, data in load("unit_versions"):
        vcol = cols(conn, "unit_versions")
        for i, v in enumerate(data.get("unit_versions", [])):
            tag = f"unit_versions/{path.name}[{i}]"
            if not v.get("id") or exists(conn, "unit_versions", v.get("id", "")):
                problems.append(f"{tag}: unit_version id が空 or 既存")
            if not exists(conn, "units", v.get("unit_id", "")):
                problems.append(f"{tag}: unit_id '{v.get('unit_id')}' が存在しない")
            if not v.get("name"):
                problems.append(f"{tag}: name が空")
            for k in v:
                if k not in vcol and k not in ANNOTATION_KEYS:
                    problems.append(f"{tag}: unit_versions に未知の列 '{k}'")

    for path, data in load("costumes"):
        kcol = cols(conn, "costumes")
        for i, c in enumerate(data.get("costumes", [])):
            tag = f"costumes/{path.name}[{i}]"
            if not c.get("id") or exists(conn, "costumes", c.get("id", "")):
                problems.append(f"{tag}: costume id が空 or 既存")
            if not c.get("name"):
                problems.append(f"{tag}: name が空")
            if c.get("brand_id") is not None and c["brand_id"] not in VALID_BRANDS:
                problems.append(f"{tag}: brand_id 不正")
            for ref, table in (("unit_id", "units"), ("idol_id", "idols")):
                if c.get(ref) and not exists(conn, table, c[ref]):
                    problems.append(f"{tag}: {ref} '{c[ref]}' が存在しない")
            for k in c:
                if k not in kcol and k not in ("wears", *ANNOTATION_KEYS):
                    problems.append(f"{tag}: costumes に未知の列 '{k}'")
            if not c.get("wears"):
                problems.append(f"{tag}: wears が空 (着た公演が 1 つも無い衣装は入れない)")
            for j, w in enumerate(c.get("wears", [])):
                wtag = f"{tag}.wears[{j}]"
                if not exists(conn, "shows", w.get("show_id", "")):
                    problems.append(f"{wtag}: show_id '{w.get('show_id')}' が存在しない")
                # 曲と人は省略してよい (「公演のどこかで全員」が正規の記録)。
                item_id = w.get("setlist_item_id")
                if item_id:
                    row = conn.execute(
                        "SELECT show_id FROM setlist_items WHERE id = ?", (item_id,)
                    ).fetchone()
                    if row is None:
                        problems.append(f"{wtag}: setlist_item_id '{item_id}' が存在しない")
                    elif row[0] != w.get("show_id"):
                        problems.append(
                            f"{wtag}: setlist_item_id '{item_id}' は別の公演 ({row[0]}) の曲"
                        )
                if w.get("idol_id") and not exists(conn, "idols", w["idol_id"]):
                    problems.append(f"{wtag}: idol_id '{w['idol_id']}' が存在しない")
                for k in w:
                    if k not in ("id", "show_id", "setlist_item_id", "idol_id", "note"):
                        problems.append(f"{wtag}: 未知のキー '{k}'")

    pending_events, pending_shows = pending_events_and_shows()
    # ファイルをまたいで重複を見る (L3): 別ファイルに同じ event_id + name があると
    # --check は通るのに --apply で PK 衝突して途中で落ちていた。
    ticket_sales_seen = set()
    for path, data in load("ticket_sales"):
        tcol = cols(conn, "ticket_sales") if table_exists(conn, "ticket_sales") else None
        for i, t in enumerate(data.get("ticket_sales", [])):
            tag = f"ticket_sales/{path.name}[{i}]"
            event_id = t.get("event_id")
            problems += ticket_sale_row_problems(tag, t, conn, pending_events, pending_shows)

            key = (event_id, t.get("name"))
            if key in ticket_sales_seen:
                problems.append(f"{tag}: 同じ event_id + name の受付が重複している (name を変えるか 1 件にまとめる)")
            ticket_sales_seen.add(key)
            if tcol is not None:
                # id ではなく中身 (event_id, name) で既存を引く (L4): apply_data は id を
                # sha1(event_id + name) から決めるが、アプリ (Worker) が作った受付は
                # ts_<uuid> を振るので、id の作り方が食い違う。id で照合すると、アプリで
                # 作った受付と同じ名前を後から JSON で入れたときに二重登録を見逃す。
                existing_id = find_ticket_sale_id(conn, event_id, t.get("name"))
                if existing_id is not None:
                    problems.append(
                        f"{tag}: 同じ event_id + name の受付が既に存在 ({existing_id})。直すなら data/fixes/ で"
                    )
                for k in t:
                    if k in ("show_ids", *ANNOTATION_KEYS):
                        continue
                    if k not in tcol:
                        problems.append(f"{tag}: ticket_sales に未知の列 '{k}'")

    for path, data in load("units"):
        ucol = cols(conn, "units")
        for i, u in enumerate(data.get("units", [])):
            tag = f"units/{path.name}[{i}]"
            if u.get("brand_id") not in VALID_EVENT_BRANDS:
                problems.append(f"{tag}: brand_id 不正")
            if not u.get("id") or exists(conn, "units", u.get("id", "")):
                problems.append(f"{tag}: unit id が空 or 既存")
            for k in u:
                if k not in ucol and k not in ("members", *ANNOTATION_KEYS):
                    problems.append(f"{tag}: units に未知の列 '{k}'")
            for idol in u.get("members", []):
                if not exists(conn, "idols", idol):
                    problems.append(f"{tag}: member '{idol}' が存在しない")

    # アイドルの項目 (髪以外) と髪型。表は masterdb.ensure_facet_tables が作る。
    defs, defs_data = facet_defs()
    seen_facet_ids = set()
    for path, data in load("idol_facets"):
        for i, r in enumerate(data.get("idol_facets", [])):
            tag = f"idol_facets/{path.name}[{i}]"
            d = defs.get(r.get("facet"))
            if d is None:
                problems.append(f"{tag}: facet '{r.get('facet')}' は定義に無い (imas-core/facets.json)")
                continue
            if d["store"] != "idol_facets":
                where = {"idol_hairstyles": "data/idol_hairstyles/", "computed": "自動で決まる (投稿できない)"}[d["store"]]
                problems.append(f"{tag}: '{d['key']}' はここに書けない → {where}")
                continue
            if not exists(conn, "idols", r.get("idol_id", "")):
                problems.append(f"{tag}: idol '{r.get('idol_id')}' が存在しない")
            if r.get("origin", "official") not in FACET_ORIGINS:
                problems.append(f"{tag}: origin は {sorted(FACET_ORIGINS)}")
            for k in r:
                if k not in ("idol_id", "facet", "value", "values", "origin", "source_note", "sort_order", *ANNOTATION_KEYS):
                    problems.append(f"{tag}: 未知のキー '{k}'")
            values = r["values"] if isinstance(r.get("values"), list) else [r.get("value")]
            if "value" in r and "values" in r:
                problems.append(f"{tag}: value と values は同時に書けない")
            if len(values) > 1 and d["kind"] != "multi":
                problems.append(f"{tag}: '{d['key']}' は単一値 (values は複数値の項目だけ)")
            for v in values:
                bad = facet_value_problem(d, v)
                if bad:
                    problems.append(f"{tag}: {bad}")
                    continue
                rid = facet_row_id(r.get("idol_id"), d["key"], v, d["kind"] == "multi")
                if rid in seen_facet_ids:
                    problems.append(f"{tag}: 同じ (idol_id, facet{', value' if d['kind'] == 'multi' else ''}) が重複している")
                seen_facet_ids.add(rid)
                if exists(conn, "idol_facets", rid):
                    problems.append(f"{tag}: 既に存在 ({r.get('idol_id')} / {d['key']})。直すなら data/fixes/ で")

    # 髪型: 1 人につき is_main はちょうど 1 つ、label は重複しない (DB の部分一意索引と同じ規則)。
    hair_new = defaultdict(list)  # idol_id → 投稿された行
    for path, data in load("idol_hairstyles"):
        for i, r in enumerate(data.get("idol_hairstyles", [])):
            tag = f"idol_hairstyles/{path.name}[{i}]"
            for k in r:
                if k not in ("idol_id", "label", "is_main", "hair_color", "hair_color_secondary", "hair_length",
                             "styles", "bangs", "accessories", "origin", "source_note", "sort_order", *ANNOTATION_KEYS):
                    problems.append(f"{tag}: 未知のキー '{k}'")
            if not exists(conn, "idols", r.get("idol_id", "")):
                problems.append(f"{tag}: idol '{r.get('idol_id')}' が存在しない")
            if r.get("origin", "official") not in FACET_ORIGINS:
                problems.append(f"{tag}: origin は {sorted(FACET_ORIGINS)}")
            problems += hair_row_problems(tag, r, defs_data)
            if not any(r.get(c) for c in ("hair_color", "hair_length", "styles", "bangs", "accessories")):
                problems.append(f"{tag}: 髪色・長さ・髪型・前髪・飾りのどれも無い髪型は入れない")
            hair_new[r.get("idol_id")].append((tag, r))
        for i, sm in enumerate(data.get("set_main", [])):
            tag = f"idol_hairstyles/{path.name}.set_main[{i}]"
            if not conn.execute("SELECT 1 FROM idol_hairstyles WHERE idol_id = ? AND label = ?",
                                (sm.get("idol_id"), sm.get("label"))).fetchone() \
                    and not any(x[1].get("label") == sm.get("label") for x in hair_new.get(sm.get("idol_id"), [])):
                problems.append(f"{tag}: ({sm.get('idol_id')}, {sm.get('label')}) の髪型が無い")
            hair_new[sm.get("idol_id")].append((tag, {"_set_main": sm.get("label")}))
    for idol_id, items in hair_new.items():
        existing = {lab: bool(m) for lab, m in conn.execute(
            "SELECT label, is_main FROM idol_hairstyles WHERE idol_id = ?", (idol_id,))}
        for tag, r in items:
            if "_set_main" in r:
                continue
            if r["label"] in existing:
                problems.append(f"{tag}: ({idol_id}, {r['label']}) は既に存在。直すなら data/fixes/ で")
            existing[r["label"]] = bool(r.get("is_main"))
        for tag, r in items:
            if "_set_main" in r and r["_set_main"] in existing:
                existing = {lab: lab == r["_set_main"] for lab in existing}
        mains = sum(1 for m in existing.values() if m)
        if mains != 1:
            problems.append(f"idol_hairstyles: {idol_id} の is_main が {mains} 個 (ちょうど 1 個。"
                            "最初の髪型は is_main: true、付け替えは set_main)")

    # 曲の項目 (周年・タイアップなど)。同じ投稿 (PR) で足す曲も指せる。
    song_facet_keys, song_facet_origins = song_facet_defs()
    posted_songs = {s.get("id") for _, d in load("songs") for s in d.get("songs", [])} if load("song_facets") else set()
    seen_song_facets = set()
    for path, data in load("song_facets"):
        for i, r in enumerate(data.get("song_facets", [])):
            tag = f"song_facets/{path.name}[{i}]"
            song_id, facet, value = r.get("song_id"), r.get("facet"), r.get("value")
            if not song_id or not (exists(conn, "songs", song_id) or song_id in posted_songs):
                problems.append(f"{tag}: song_id '{song_id}' が songs に無い")
            if facet not in song_facet_keys:
                problems.append(f"{tag}: facet '{facet}' は定義に無い (imas-core/song_facets.json)")
            for k in r:
                if k not in ("song_id", "facet", "value", "date", "origin", "source_url", "source_note",
                             "sort_order", *ANNOTATION_KEYS):
                    problems.append(f"{tag}: 未知のキー '{k}'")
            problems += song_facet_row_problems(tag, {"origin": "official", **r}, song_facet_origins)
            key = (song_id, facet, value)
            if key in seen_song_facets:
                problems.append(f"{tag}: 同じ (song_id, facet, value) が重複している ({song_id} / {facet} / {value})")
            seen_song_facets.add(key)
            # id は中身から決まるが、fixes で value を直した行は id が元の値のままなので、中身でも引く。
            if table_exists(conn, "song_facets") and conn.execute(
                    "SELECT 1 FROM song_facets WHERE id = ? OR (song_id = ? AND facet = ? AND value = ?)",
                    (song_facet_row_id(song_id, facet, value), song_id, facet, value)).fetchone():
                problems.append(f"{tag}: 既に存在 ({song_id} / {facet} / {value})。直すなら data/fixes/ で")

    # サブスク・ストアの記録 (data/song_streams/)。曲が在ること・サービス名・0/1・日付だけを見る。
    for path, data in load("song_streams"):
        seen_streams = set()
        for i, r in enumerate(data.get("song_streams", [])):
            tag = f"song_streams/{path.name}[{i}]"
            song_id, service = r.get("song_id"), r.get("service")
            if not song_id or not exists(conn, "songs", song_id):
                problems.append(f"{tag}: song_id '{song_id}' が songs に無い")
            if service not in SONG_STREAM_SERVICES:
                problems.append(f"{tag}: service '{service}' は未知 (許可: {sorted(SONG_STREAM_SERVICES)})")
            if r.get("available") not in (0, 1, True, False):
                problems.append(f"{tag}: available は 0 / 1")
            if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", str(r.get("checked_at") or "")):
                problems.append(f"{tag}: checked_at は YYYY-MM-DD")
            sid = r.get("service_id")
            if sid is not None and not isinstance(sid, str):
                problems.append(f"{tag}: service_id は文字列")
            key = (service, song_id)
            if key in seen_streams:
                problems.append(f"{tag}: 同じ曲・サービスが 2 行ある ({song_id} / {service})")
            seen_streams.add(key)

    # 修正 (data/fixes/): 既存レコードのフィールド UPDATE
    for path, data in load("fixes"):
        for i, fx in enumerate(data.get("fixes", [])):
            tag = f"fixes/{path.name}[{i}]"
            table, rid, fields = fx.get("table"), fx.get("id"), fx.get("fields")
            if table not in ALLOWED_FIX_TABLES:
                problems.append(f"{tag}: table '{table}' は修正対象外 (許可: {sorted(ALLOWED_FIX_TABLES)})")
                continue
            tcol = cols(conn, table)
            if not rid or not exists(conn, table, rid):
                problems.append(f"{tag}: id '{rid}' が {table} に存在しない")
            singers = fx.get("add_original_singers")
            if singers is not None:
                if table != "songs":
                    problems.append(f"{tag}: add_original_singers は songs の修正にだけ書ける")
                elif not isinstance(singers, list) or not singers:
                    problems.append(f"{tag}: add_original_singers は idol_id の配列 (空は不可)")
                else:
                    for idol in singers:
                        if not exists(conn, "idols", idol):
                            problems.append(f"{tag}: add_original_singers の idol '{idol}' が存在しない")
            if fields is None and singers:
                pass  # 原唱者を足すだけの修正
            elif not isinstance(fields, dict) or not fields:
                problems.append(f"{tag}: fields が無い/空")
            else:
                for k in fields:
                    if k == "id":
                        problems.append(f"{tag}: id は変更不可")
                    elif k not in tcol:
                        problems.append(f"{tag}: '{table}' に列 '{k}' が無い")
                    elif k not in FIX_FIELD_WHITELIST.get(table, {k}):
                        problems.append(
                            f"{tag}: '{table}' の '{k}' は fixes で直せない "
                            f"(許可: {sorted(FIX_FIELD_WHITELIST[table])})")
                if table == "songs":
                    problems += song_bpm_problems(tag, fields)
                if table in ("events", "units") and "brand_id" in fields and fields["brand_id"] not in VALID_EVENT_BRANDS:
                    problems.append(f"{tag}: brand_id 不正 ({fields['brand_id']})")
                if table == "songs" and "brand_id" in fields and rid and exists(conn, table, rid):
                    if fields["brand_id"] is not None and fields["brand_id"] not in VALID_SONG_BRANDS:
                        problems.append(f"{tag}: brand_id 不正 ({fields['brand_id']})")
                    joint, collab = conn.execute(
                        "SELECT joint_brand_ids, is_collab FROM songs WHERE id = ?", (rid,)).fetchone()
                    problems += joint_song_problems(
                        tag, fields["brand_id"], fields.get("joint_brand_ids", joint), fields.get("is_collab", collab))
                # サブ属性は表の値だけ、かつアイドルの属性と合うものだけ (合わないと画面に出ない)。
                if table == "idols" and "sub_attribute" in fields and rid and exists(conn, table, rid):
                    sub_attribute = fields["sub_attribute"]
                    attr = fields.get("attribute") or conn.execute(
                        "SELECT attribute FROM idols WHERE id = ?", (rid,)).fetchone()[0]
                    if sub_attribute is not None and sub_attribute not in IDOL_SUB_ATTRIBUTES:
                        problems.append(f"{tag}: sub_attribute '{sub_attribute}' は未知 (許可: {sorted(IDOL_SUB_ATTRIBUTES)})")
                    elif sub_attribute is not None and IDOL_SUB_ATTRIBUTES[sub_attribute] != attr:
                        problems.append(f"{tag}: sub_attribute '{sub_attribute}' は {IDOL_SUB_ATTRIBUTES[sub_attribute]} のサブ属性 "
                                        f"(このアイドルの属性は {attr})")
                if table == "idol_facets" and rid and exists(conn, table, rid):
                    row = conn.execute("SELECT facet FROM idol_facets WHERE id = ?", (rid,)).fetchone()
                    d = defs.get(row[0])
                    if "value" in fields and (d is None or facet_value_problem(d, fields["value"])):
                        problems.append(f"{tag}: value が不正 ({row[0]}): "
                                        f"{facet_value_problem(d, fields['value']) if d else '定義に無い項目'}")
                    if fields.get("origin", "official") not in FACET_ORIGINS:
                        problems.append(f"{tag}: origin は {sorted(FACET_ORIGINS)}")
                if table == "song_facets" and rid and exists(conn, table, rid):
                    names = ("facet", "value", "date", "origin", "source_url", "source_note", "sort_order")
                    row = dict(zip(names, conn.execute(
                        f"SELECT {', '.join(names)} FROM song_facets WHERE id = ?", (rid,)).fetchone()))
                    problems += song_facet_row_problems(tag, {**row, **fields}, song_facet_origins)
                if table == "idol_hairstyles" and rid and exists(conn, table, rid):
                    problems += hair_row_problems(tag, {**fields, "label": "x"}, defs_data)
                # show_tickets のアーカイブ期間: 形式・実在性・前後関係 (ticket_sales の日時と同じ規則)
                if table == "show_tickets" and rid and exists(conn, table, rid):
                    cur = conn.execute(
                        "SELECT archive_starts_at, archive_ends_at, kind FROM show_tickets WHERE id = ?",
                        (rid,)).fetchone()
                    merged = {"archive_starts_at": cur[0], "archive_ends_at": cur[1], **fields}
                    if cur[2] != "stream" and any(fields.get(k) is not None for k in
                                                  ("archive_starts_at", "archive_ends_at")):
                        problems.append(f"{tag}: アーカイブ期間は kind=stream の券にだけ入れられる (kind={cur[2]})")
                    for k in ("archive_starts_at", "archive_ends_at"):
                        v = merged[k]
                        if v is not None and (not isinstance(v, str) or not TICKET_MOMENT_RE.match(v)
                                              or not _valid_ticket_moment(v)):
                            problems.append(f"{tag}: {k} が不正 ({v!r})。YYYY-MM-DD か YYYY-MM-DD HH:MM")
                    a, b = merged["archive_starts_at"], merged["archive_ends_at"]
                    if (isinstance(a, str) and isinstance(b, str) and TICKET_MOMENT_RE.match(a)
                            and TICKET_MOMENT_RE.match(b)
                            and _ticket_moment_bound(a, "00:00") > _ticket_moment_bound(b, "23:59")):
                        problems.append(f"{tag}: archive_starts_at が archive_ends_at より後 ({a} > {b})")
                # M5: data/fixes/ で ticket_sales を直すときも、新規投稿と同じ 1 行検査
                # (kind の値・日時の形式と実在性・前後関係・source_url の http・show_ids の
                # 配列) を効かせる。今まではここが表・id・列の存在しか見ておらず、
                # 壊れた値がそのまま UPDATE され CloudKit まで出ていた。
                if table == "ticket_sales" and rid and exists(conn, table, rid):
                    merged = _merged_ticket_sale_row(conn, rid, fields)
                    if merged is not None:
                        problems += ticket_sale_row_problems(tag, merged, conn, pending_events, pending_shows)

    return problems


# ---- 反映 -----------------------------------------------------------------

def wear_id(costume_id, show_id, setlist_item_id, idol_id):
    """着用記録の id。**中身から決定的に決める。**

    同じ投稿を 2 度流しても同じ id になるので、二重登録にならない
    (曲を別 id で起こし直して二重になった事故の再発を防ぐ)。
    """
    key = "|".join([costume_id, show_id, setlist_item_id or "", idol_id or ""])
    return "cw_" + hashlib.sha1(key.encode("utf-8")).hexdigest()[:16]


def wear_rows(conn, costume):
    """1 着ぶんの `wears` を costume_wears の行に開く。

    sort_order は曲のセトリ位置。曲が特定できていない記録は末尾に置く
    (公演の一覧を進行順に並べるための並び)。
    """
    rows = []
    for w in costume.get("wears", []):
        show_id = w.get("show_id")
        item_id = w.get("setlist_item_id")
        idol_id = w.get("idol_id")
        position = None
        if item_id:
            r = conn.execute(
                "SELECT position FROM setlist_items WHERE id = ?", (item_id,)
            ).fetchone()
            position = r[0] if r else None
        rows.append({
            "id": w.get("id") or wear_id(costume["id"], show_id or "", item_id, idol_id),
            "costume_id": costume["id"],
            "show_id": show_id,
            "setlist_item_id": item_id,
            "idol_id": idol_id,
            # 曲が分からない記録は末尾へ。
            "sort_order": position if position is not None else 9999,
        })
    return rows


def insert_row(conn, table, row):
    keys = list(row.keys())
    conn.execute(
        f"INSERT INTO {table} ({', '.join(keys)}) VALUES ({', '.join('?' for _ in keys)})",
        [row[k] for k in keys],
    )


def apply_all(conn):
    """data/ を master.sqlite に入れる。"""
    # 表 → その表に渡す id 集合。空集合の表は「全件 push」を意味する
    # (絞り込む列が無い表・fixes で行を直した表)。
    affected = defaultdict(set)
    scol = cols(conn, "songs")

    ccol = cols(conn, "creators")
    for path, data in load("creators"):
        for c in data["creators"]:
            c.pop("note", None)
            insert_row(conn, "creators", {k: v for k, v in c.items() if k in ccol})
            affected["creators"]  # 絞る列が無いので全件
        print(f"  ✓ creators/{path.name}: {len(data['creators'])} 件")

    # 会場は events / shows より先 (同じ回の公演が venue_id で指せるように)。
    vcol = cols(conn, "venues")
    for path, data in load("venues"):
        for v in data["venues"]:
            vid = insert_venue(conn, v, vcol)
            for table in KIND_TABLES["venues"]:
                affected[table].add(vid)
        print(f"  ✓ venues/{path.name}: {len(data['venues'])} 件")

    # 版は songs より先に入れる。songs.unit_version_id の参照先になるため。
    vcol = cols(conn, "unit_versions")
    for path, data in load("unit_versions"):
        for v in data["unit_versions"]:
            v.pop("note", None)
            insert_row(conn, "unit_versions", {k: val for k, val in v.items() if k in vcol})
            affected["unit_versions"]  # 絞る列が無いので全件
        print(f"  ✓ unit_versions/{path.name}: {len(data['unit_versions'])} 件")

    for path, data in load("songs"):
        for s in data["songs"]:
            singers = s.pop("original_singers", [])
            s.pop("source", None); s.pop("note", None)
            if singers and not (s.get("singer_label") or "").strip() and not (s.get("unit_name") or "").strip():
                # 名義も歌唱者表記も無い曲は、原唱者の名前を歌唱者表記にする。投票・タグ・関連曲などの
                # 行は曲だけで名義を決める (原唱者を引かない) ので、空のままだと歌唱者が出ない
                # (2026-11-10 「パラボラ」の歌唱者が空だった)。
                names = [
                    r[0] for idol in singers
                    for r in conn.execute("SELECT name FROM idols WHERE id=?", (idol,))
                ]
                if names:
                    s["singer_label"] = "、".join(names)
            insert_row(conn, "songs", {k: song_column_value(k, v) for k, v in s.items() if k in scol})
            for idol in singers:
                conn.execute(
                    "INSERT OR IGNORE INTO song_artists (song_id, idol_id, role) VALUES (?,?,'original')",
                    (s["id"], idol),
                )
            affected["songs"].add(s["id"])
            affected["song_artists"].add(s["id"])
        print(f"  ✓ songs/{path.name}: {len(data['songs'])} 曲")

    for path, data in load("setlists"):
        show_id = data["show_id"]
        brand = conn.execute(
            "SELECT e.brand_id FROM shows s JOIN events e ON e.id=s.event_id WHERE s.id=?", (show_id,)
        ).fetchone()
        brand_id = brand[0] if brand else None
        for sg in data["songs"]:
            sid = resolve_song(conn, brand_id, sg.get("song_id"), sg.get("title"))
            item_id = f"{show_id}_{int(sg['position']):04d}"
            affected["setlist_items"].add(item_id)
            affected["setlist_performers"].add(item_id)
            insert_row(conn, "setlist_items", {
                "id": item_id, "show_id": show_id, "song_id": sid,
                "position": sg["position"], "section": sg.get("section"),
                "notes": sg.get("notes"), "unit_name": sg.get("unit_name"),
                "kind": sg.get("kind"),
            })
            perf = sg.get("performers")
            idols = data.get("all_performers", []) if perf == "all" else (perf or [])
            for idol in idols:
                conn.execute(
                    "INSERT OR IGNORE INTO setlist_performers (setlist_item_id, idol_id) VALUES (?,?)",
                    (item_id, idol),
                )
        print(f"  ✓ setlists/{path.name}: {len(data['songs'])} 曲")

    # 衣装は setlists より後。着用記録がセトリ行を指すため。
    kcol = cols(conn, "costumes")
    for path, data in load("costumes"):
        wear_count = 0
        for c in data["costumes"]:
            c.pop("note", None)
            rows = wear_rows(conn, c)
            c.pop("wears", None)
            insert_row(conn, "costumes", {k: v for k, v in c.items() if k in kcol})
            for w in rows:
                # 同じ内容を 2 度流しても増えない (id が中身から決まっている)。
                conn.execute(
                    "INSERT OR IGNORE INTO costume_wears"
                    " (id, costume_id, show_id, setlist_item_id, idol_id, sort_order)"
                    " VALUES (:id, :costume_id, :show_id, :setlist_item_id, :idol_id, :sort_order)",
                    w,
                )
            wear_count += len(rows)
            # 投稿した衣装だけを押す (着用記録は costume_id で絞る)。表を丸ごと送ると、
            # 手元の古い値で CloudKit の新しい値を上書きしうる。
            affected["costumes"].add(c["id"])
            affected["costume_wears"].add(c["id"])
        print(f"  ✓ costumes/{path.name}: {len(data['costumes'])} 着 / 着用 {wear_count} 件")

    ecol, shcol = cols(conn, "events"), cols(conn, "shows")
    for path, data in load("events"):
        for ev in data["events"]:
            shows = ev.pop("shows", [])
            insert_row(conn, "events", {k: v for k, v in ev.items() if k in ecol})
            for sh in shows:
                insert_row(conn, "shows", {**{k: v for k, v in sh.items() if k in shcol}, "event_id": ev["id"]})
            affected["events"].add(ev["id"])
            affected["shows"].add(ev["id"])
        print(f"  ✓ events/{path.name}: {len(data['events'])} 件")

    for path, data in load("shows"):
        for sh in data["shows"]:
            sh.pop("note", None)
            insert_row(conn, "shows", {k: v for k, v in sh.items() if k in shcol})
            # shows は event_id で絞って push する (ID_FILTER_COLUMN)。
            affected["shows"].add(sh["event_id"])
        print(f"  ✓ shows/{path.name}: {len(data['shows'])} 公演")

    icol = cols(conn, "idols")
    for path, data in load("idols"):
        for idol in data["idols"]:
            brands = idol.pop("brands", [])
            voice_actors = idol_voice_actor_names(idol.pop("voice_actors", None))
            idol.pop("source", None)
            insert_row(conn, "idols", {k: v for k, v in idol.items() if k in icol})
            # 声優は期間つき履歴の idol_voice_actors に持つ。CloudKit へは idols の
            # voiceActors として載る (ck_records.push_columns)。
            for name in voice_actors:
                conn.execute(
                    "INSERT OR IGNORE INTO idol_voice_actors (id, idol_id, name, valid_from, valid_to)"
                    " VALUES (?,?,?,?,NULL)",
                    (f"{idol['id']}__{name}", idol["id"], name, idol.get("debut_date")),
                )
            for b in brands:
                conn.execute(
                    "INSERT OR IGNORE INTO idol_brands (idol_id, brand_id, is_primary) VALUES (?,?,?)",
                    (idol["id"], b["brand_id"], b.get("is_primary", 0)),
                )
            affected["idols"].add(idol["id"])
            affected["idol_brands"]  # 絞る列が無いので全件
        print(f"  ✓ idols/{path.name}: {len(data['idols'])} 名")

    ucol = cols(conn, "units")
    for path, data in load("units"):
        for u in data["units"]:
            members = u.pop("members", [])
            insert_row(conn, "units", {k: v for k, v in u.items() if k in ucol})
            for idol in members:
                conn.execute(
                    "INSERT OR IGNORE INTO unit_members (unit_id, idol_id) VALUES (?,?)", (u["id"], idol)
                )
            affected["units"].add(u["id"])
            affected["unit_members"]  # 絞る列が無いので全件
        print(f"  ✓ units/{path.name}: {len(data['units'])} 件")

    for path, data in load("idol_facets"):
        if data.get("unconfirmed"):
            print(f"  - idol_facets/{path.name}: 未確認 (unconfirmed) なので入れない")
            continue
        defs, _ = facet_defs()
        n = 0
        for r in data["idol_facets"]:
            d = defs[r["facet"]]
            values = r["values"] if isinstance(r.get("values"), list) else [r["value"]]
            for order, v in enumerate(values):
                text = "true" if v is True else "false" if v is False else str(v)
                insert_row(conn, "idol_facets", {
                    "id": facet_row_id(r["idol_id"], d["key"], v, d["kind"] == "multi"),
                    "idol_id": r["idol_id"], "facet": d["key"], "value": text,
                    "origin": r.get("origin", "official"), "source_note": r.get("source_note"),
                    "sort_order": r.get("sort_order", order),
                })
                n += 1
            affected["idol_facets"].add(r["idol_id"])  # idol_id で絞って push する
        print(f"  ✓ idol_facets/{path.name}: {n} 値")

    for path, data in load("idol_hairstyles"):
        if data.get("unconfirmed"):
            print(f"  - idol_hairstyles/{path.name}: 未確認 (unconfirmed) なので入れない")
            continue
        for r in data.get("idol_hairstyles", []):
            row = {c: hair_db_value(c, r.get(c)) for c in (
                "hair_color", "hair_color_secondary", "hair_length", "styles", "bangs", "accessories")}
            insert_row(conn, "idol_hairstyles", {
                "id": hairstyle_row_id(r["idol_id"], r["label"]), "idol_id": r["idol_id"], "label": r["label"],
                "is_main": 1 if r.get("is_main") else 0, **row,
                "origin": r.get("origin", "official"), "source_note": r.get("source_note"),
                "sort_order": r.get("sort_order", 0),
            })
            affected["idol_hairstyles"].add(r["idol_id"])
        for sm in data.get("set_main", []):
            conn.execute("UPDATE idol_hairstyles SET is_main = 0 WHERE idol_id = ?", (sm["idol_id"],))
            conn.execute("UPDATE idol_hairstyles SET is_main = 1 WHERE idol_id = ? AND label = ?",
                         (sm["idol_id"], sm["label"]))
            affected["idol_hairstyles"].add(sm["idol_id"])
        print(f"  ✓ idol_hairstyles/{path.name}: {len(data.get('idol_hairstyles', []))} 件"
              f"{' + set_main ' + str(len(data['set_main'])) if data.get('set_main') else ''}")

    tscol = cols(conn, "ticket_sales")  # 呼び出し側 (main) が事前に表の存在を確かめている
    for path, data in load("ticket_sales"):
        for t in data["ticket_sales"]:
            t.pop("source", None)
            show_ids = t.pop("show_ids", None) or []
            event_id, name = t["event_id"], t["name"]
            row = {k: v for k, v in t.items() if k in tscol}
            row["id"] = ticket_sale_id(event_id, name)
            row["show_ids"] = ",".join(show_ids) if show_ids else None
            row.setdefault("sort_order", 0)
            insert_row(conn, "ticket_sales", row)
            # 対象イベントの範囲で絞って push する (events/shows と同じ id 空間)。
            affected["ticket_sales"].add(event_id)
        print(f"  ✓ ticket_sales/{path.name}: {len(data['ticket_sales'])} 件")

    for path, data in load("song_facets"):
        if data.get("unconfirmed"):
            print(f"  - song_facets/{path.name}: 未確認 (unconfirmed) なので入れない")
            continue
        for r in data["song_facets"]:
            insert_row(conn, "song_facets", {
                "id": song_facet_row_id(r["song_id"], r["facet"], r["value"]),
                "song_id": r["song_id"], "facet": r["facet"], "value": r["value"],
                "date": r.get("date"), "origin": r.get("origin", "official"),
                "source_url": r.get("source_url"), "source_note": r.get("source_note"),
                "sort_order": r.get("sort_order", 0),
            })
            affected["song_facets"].add(r["song_id"])  # song_id で絞って push する
        print(f"  ✓ song_facets/{path.name}: {len(data['song_facets'])} 値")

    for path, data in load("song_streams"):
        for r in data["song_streams"]:
            # 確かめ直した結果で置き換える (主キー (service, song_id) で 1 行)。
            conn.execute(
                "INSERT OR REPLACE INTO song_streams (song_id, service, service_id, available, checked_at)"
                " VALUES (?,?,?,?,?)",
                (r["song_id"], r["service"], r.get("service_id"), int(bool(r["available"])), r["checked_at"]),
            )
            affected["song_streams"].add(r["song_id"])
        print(f"  ✓ song_streams/{path.name}: {len(data['song_streams'])} 件")

    for path, data in load("fixes"):
        if data.get("unconfirmed"):
            print(f"  - fixes/{path.name}: 保留 (unconfirmed) なので入れない")
            continue
        for fx in data["fixes"]:
            table, rid, fields = fx["table"], fx["id"], fx.get("fields") or {}
            if fields:
                # ticket_sales.show_ids は表では CSV 文字列。fixes は他の新規投稿と同じく
                # 配列で書けるようにしているので、束縛する直前に CSV へ直す
                # (M5: list のまま bind すると sqlite3 が束縛エラーで apply が途中で落ちる)。
                if table == "ticket_sales" and isinstance(fields.get("show_ids"), list):
                    fields = dict(fields, show_ids=",".join(fields["show_ids"]) or None)
                if table == "idol_hairstyles":
                    fields = {k: hair_db_value(k, v) for k, v in fields.items()}
                if table == "songs":
                    fields = {k: song_column_value(k, v) for k, v in fields.items()}
                sets = ", ".join(f"{k} = ?" for k in fields)
                conn.execute(f"UPDATE {table} SET {sets} WHERE id = ?", list(fields.values()) + [rid])
            # 原唱者は足すだけ。消すと CloudKit 側に残るので、削除は台帳 (pending_cloudkit_deletions_*) で扱う。
            for idol in fx.get("add_original_singers", []):
                conn.execute(
                    "INSERT OR IGNORE INTO song_artists (song_id, idol_id, role) VALUES (?,?,'original')",
                    (rid, idol),
                )
                affected["song_artists"].add(rid)
            if not fields and not fx.get("add_original_singers"):
                continue  # マスタの行は変わっていないので CloudKit へ押さない
            # fixes は id 列で 1 行を直す。その表が絞れるなら、その 1 行だけを押す
            # (押すときに見る列は表ごとに違うので scope_id で読み替える)。
            if SCOPED_ID_SPACE.get(table):
                affected[table].add(scope_id(conn, table, rid))
            else:
                affected[table]
        print(f"  ✓ fixes/{path.name}: {len(data['fixes'])} 件修正")

    conn.commit()
    return affected


def idol_voice_actor_names(value):
    """idols の `voice_actors` (配列か「、」「,」区切りの文字列) → 名前の並び。"""
    if not value:
        return []
    if isinstance(value, str):
        value = value.replace("、", ",").split(",")
    return [n.strip() for n in value if n and n.strip()]


def push_cloudkit(affected, production, db=None):
    """触った行だけを CloudKit へ push する。

    **表ごとに、その表の id で絞って押す。** まとめて `--tables a b` と渡すと
    seed_cloudkit は各表の**全行**を送る。セトリ 17 曲を足すために
    setlist_items + setlist_performers の全 74,240 行を送っていて、
    1 本 85 分かかっていた (2026-09-06 実測。CloudKit が 200 件バッチあたり 12.6 秒)。

    全行送信は遅いだけでなく**先祖帰りの危険**がある。手元の master.sqlite が
    CloudKit より古い行を持っていると、その古い値で上書きしてしまう。
    触っていない行を送らなければ、そもそも起こらない。

    `--ids` が見る列は表ごとに違う (shows は event_id、show_cast は show_id)。
    同じ id 空間の表だけをまとめ、空間が違えば別々に押す。
    絞る列を持たない表 (creators / idol_brands / unit_members 等) は全件のまま。
    """
    order = {t: i for i, t in enumerate(TABLE_PUSH_ORDER)}
    # 「絞れる表」を id 空間ごとにまとめ、「絞れない表」は 1 回にまとめる。
    groups = defaultdict(lambda: (set(), set()))  # 空間 → (表, id)
    unscoped = set()
    for table, ids in affected.items():
        space = SCOPED_ID_SPACE.get(table)
        if space and ids:
            tables, all_ids = groups[space]
            tables.add(table)
            all_ids |= ids
        else:
            unscoped.add(table)

    runs = []
    for space, (tables, ids) in groups.items():
        runs.append((sorted(tables, key=lambda t: order.get(t, 99)), sorted(ids), space))
    if unscoped:
        runs.append((sorted(unscoped, key=lambda t: order.get(t, 99)), None, None))
    runs.sort(key=lambda r: order.get(r[0][0], 99))

    for tables, ids, space in runs:
        cmd = [sys.executable, str(SEED_SCRIPT), "--tables", *tables]
        cmd += ["--production"] if production else ["--environment", "development"]
        if db:
            cmd += ["--db", str(db)]  # --db で入れた DB から押す (既定の同梱 DB からだと別の DB の行が飛ぶ)
        tmp = None
        if ids:
            # id は日本語やコマンドライン長の問題があるので、ファイルで渡す。
            tmp = tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8")
            tmp.write("\n".join(ids))
            tmp.close()
            cmd += ["--ids-file", tmp.name]
            print(f"\n→ CloudKit push ({space}): {' '.join(tables)} / {len(ids)} 件だけ")
        else:
            print(f"\n→ CloudKit push: {' '.join(tables)} / 全件 (絞る列が無い表)")
        try:
            rc = subprocess.call(cmd)
        finally:
            if tmp:
                os.unlink(tmp.name)
        if rc != 0:
            return rc
    return 0


def notify_discord(db_path, backup_path=None):
    """本番に入れた分を Discord の運営追加チャンネルに知らせる。失敗しても止めない。

    backup_path (反映前のバックアップ) があれば、修正の変更前の値も出す。
    """
    from lib import discord_notify

    conn = sqlite3.connect(db_path)
    before = sqlite3.connect(backup_path) if backup_path and Path(backup_path).exists() else None
    try:
        lines = discord_notify.build_report(conn, load, before)
    finally:
        conn.close()
        if before is not None:
            before.close()
    if discord_notify.post_report(lines):
        print("✓ Discord に追加のお知らせを投稿")
    elif lines:
        print("(Discord へのお知らせは出していません: チャンネル・トークン未設定か投稿失敗)")


def main():
    ap = argparse.ArgumentParser(description="コミュニティ提出の新規データを一括投入する")
    ap.add_argument("--check", action="store_true", help="検証のみ (既定・鍵不要)")
    ap.add_argument("--apply", action="store_true", help="master.sqlite に INSERT")
    ap.add_argument("--push", action="store_true", help="反映後 CloudKit へ push (要 --apply)")
    ap.add_argument("--production", action="store_true", help="push 先を Production に")
    ap.add_argument("--db", default=str(DB_PATH))
    ap.add_argument("--only", metavar="FILE.json",
                    help="この 1 ファイルだけを対象にする (他の保留中の投稿に巻き込まれない)")
    args = ap.parse_args()
    if args.only:
        global ONLY_FILE
        ONLY_FILE = Path(args.only).name

    ensure_db(args.db)
    conn = sqlite3.connect(args.db)
    conn.execute("PRAGMA foreign_keys = ON")
    # 項目の表は CloudKit の昇格・日次 export を待たずに投入できるよう、無ければここで作る
    # (DDL は imas-core/src/domain/master_schema.sql)。
    masterdb.ensure_facet_tables(conn)

    has_any = any(load(k) for k in list(KIND_TABLES) + ["fixes"])
    if not has_any:
        print("投入対象なし (data/<種類>/*.json または data/fixes/*.json)。")
        return

    print("検証中...")
    problems = validate(conn)
    if problems:
        print(f"\n✗ {len(problems)} 件の問題:", file=sys.stderr)
        for p in problems:
            print(f"  - {p}", file=sys.stderr)
        sys.exit(1)
    print("✓ 全件妥当")

    if not args.apply:
        print("\n(--check のみ。投入するには --apply)")
        return

    if load("song_streams") and not table_exists(conn, "song_streams"):
        print(
            "\n✗ song_streams 表が master.sqlite に無い (imas-core 側の DDL がこの master.sqlite に"
            " まだ無い)。db/master.sql の CREATE TABLE song_streams を当ててから流してください。",
            file=sys.stderr,
        )
        sys.exit(1)

    if load("ticket_sales") and not table_exists(conn, "ticket_sales"):
        # imas-core 側の DDL (db/master.sql の ticket_sales 表) がまだこの master.sqlite に
        # 無い。表を作ってしまうと db/master.sql の正本と食い違うので、ここでは作らずに諦める。
        print(
            "\n✗ ticket_sales 表が master.sqlite に無い"
            " (imas-core 側の DDL がこの db/master.sql にまだ反映されていない)。"
            " --apply を中止します。db/master.sql の更新を待つか pull し直してください。",
            file=sys.stderr,
        )
        sys.exit(1)

    backup = Path(args.db).with_suffix(f".sqlite.bak_{int(time.time())}")
    shutil.copy2(args.db, backup)
    print(f"\nバックアップ: {backup.name}")
    affected = apply_all(conn)
    conn.close()
    print(f"対象テーブル: {sorted(affected)}")

    if args.push:
        rc = push_cloudkit(affected, args.production, args.db)
        if rc != 0:
            sys.exit(rc)
        print("✓ CloudKit push 完了")
        if args.production:
            notify_discord(args.db, backup)
    else:
        print("\n(master.sqlite のみ反映。CloudKit へ出すには --push --production)")
    print("\n反映したファイルは data/_applied/<種類>/ へ移す (git mv。apply_data は読まない)。")


if __name__ == "__main__":
    main()
