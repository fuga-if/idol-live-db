#!/usr/bin/env python3
"""merge_duplicate_songs.py — 同じ曲が二重登録されているものを統合する。

Usage:
    python3 tools/merge_duplicate_songs.py             # 何が起きるか見るだけ
    python3 tools/merge_duplicate_songs.py --apply     # master.sqlite に反映

対象は MERGES に手で書く。機械判定で拾える話ではないため:
    歌詞が同じ = 別バージョンのことが多く、二重登録かどうかは曲名・配信ID・CD情報を
    突き合わせて 1 件ずつ判断するしかない。tools/link_song_variants.py が
    「歌詞は同じだが曲名が別系統」として報告したものから、人が選り分けてここに書く。

やること:
    1. 子テーブル (setlist_items / song_units) の参照を残す側へ付け替える
    2. 消す側の song_artists / song_units を削除する
    3. 消す側にだけある値 (MERGES の 4 つ目に列名を書いたもの) を残す側へ移す
    4. 消す側の songs 行を削除する
    5. CloudKit から物理削除するための TSV を書き出す

⚠️ CloudKit は削除が差分同期に乗らないので、DB から消すだけでは端末に残る。
   出力した TSV を tools/seed_cloudkit.py --delete-file に食わせること。
⚠️ 子 (SongArtist) を先に消す。Song を先に消すと FK 孤児になり、新規インストールで
   起動クラッシュする。
"""

import argparse
import os
import sqlite3

from lib import masterdb

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
DB_PATH = os.path.join(REPO, "ImasLiveDB", "Resources", "master.sqlite")
DUMP_PATH = os.path.join(REPO, "db", "master.sql")
OUT_TSV = os.path.join(HERE, "pending_cloudkit_deletions_song_merge.tsv")

# (消す側, 残す側, 根拠[, 残す側へ移す列])
# 移す列は「残す側が空で、消す側にだけ値がある」ときだけ書く。残す側の値は上書きしない。
MERGES = [
    (
        "876_reloading", "876_リローディング",
        "同じ曲の二重登録。歌詞サイトは英字表記 (song/371743) だが、Apple Music "
        "(1725264451) も CD 名もカタカナなので、メタの揃っているカタカナ側を残す。"
        "消す側は brand=other・配信日/配信ID/CD すべて無しのセトリ由来レコード。",
    ),
    (
        "cg_sun_high_gold", "cg_sunhighgold",
        "同じ曲の二重登録 (半角/全角の違い)。歌詞サイト (song/280408) が全角表記なので"
        "全角側を残す。song_artists は 5 件とも同一。",
    ),
    (
        "cg_cookie_dough", "cg_cookiedough",
        "同じ曲の二重登録。曲名・ブランド・配信日 (2026-08-13)・原唱者 (三船美優・"
        "大和亜季・高垣楓) がすべて同じで、どちらも Pop'n ToyBox!! の会場 CD。"
        "残す側はセトリ 4 件から参照されており、消す側はどこからも参照が無い。"
        "id の綴りは消す側 (cg_cookie_dough) の方が命名規則に沿っているが、"
        "**参照のある方を残す**。id を揃えるために参照を付け替えるのは、"
        "得るものが綴りだけで、セトリを壊す危険に見合わない。",
    ),
    (
        "765as_私はアイドル_2", "765as_私はアイドル",
        "同じ曲の二重登録 (曲名がハート 1 文字違い: ♥ と ♡)。作詞作曲・配信 ID (1659368283) が"
        "同一で、消す側は GRE@TEST BEST! 収録分として別 id で起こされたもの。"
        "コロムビアの他の盤 (REM@STER-B / ファミソン 8BIT MIX) の DB 表記に揃えて ♡ 側を残す。"
        "残す側はセトリ 15 件、消す側はセトリ 1 件 (sh_L0987) とコミュニティのタグ/お気に入り/投票。",
    ),
    (
        "sidem_pleasureforever", "sidem_pleasure_forever",
        "同じ曲の二重登録 (W の Pleasure Forever)。作詞作曲・配信 ID (1731760783)・歌詞が同じで、"
        "消す側は ST@RTING LINE-05 W のシングル側の曲名 (末尾の三点リーダ・作曲者名の旧字) で"
        "別 id に起こされ、残す側を親 (parent_song_id) にした ver 違い扱いになっていた。"
        "残す側はセトリ 10 件・ユニット紐付けあり、消す側はセトリ 1 件 (sh_L0900) とお気に入り 1 件。"
        "初出 CD の名前は消す側にしか無いので残す側へ移す。",
        ("cd_title",),
    ),
]


def counts(db, song_id):
    return {
        t: db.execute(f"SELECT count(*) FROM {t} WHERE song_id=?", (song_id,)).fetchone()[0]
        for t in ("setlist_items", "song_artists", "song_units")
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="master.sqlite に反映する")
    args = ap.parse_args()

    db = sqlite3.connect(DB_PATH)
    db.execute("PRAGMA foreign_keys = ON")
    deletions: list[tuple[str, str]] = []

    for dup, keep, why, *rest in MERGES:
        carry = rest[0] if rest else ()
        exists = lambda sid: db.execute("SELECT 1 FROM songs WHERE id=?", (sid,)).fetchone()
        # MERGES は「何を統合したか」の履歴も兼ねるので、適用済みの行はここに残り続ける。
        # 消す側がもう居ないなら統合は済んでいる。落とさずに飛ばす
        # (落とすと、新しく足した 1 件を試すたびに過去分を消して回ることになる)。
        if not exists(dup):
            if not exists(keep):
                raise SystemExit(f"消す側も残す側も songs に無い: {dup} / {keep}")
            print(f"済: {dup} → {keep}")
            continue
        if not exists(keep):
            raise SystemExit(f"残す側が songs に無い: {keep}")

        # 同じ公演に両方載っていると付け替えで主キーが衝突する。事前に弾く。
        clash = db.execute(
            "SELECT a.show_id FROM setlist_items a JOIN setlist_items b"
            " ON a.show_id=b.show_id WHERE a.song_id=? AND b.song_id=?",
            (dup, keep),
        ).fetchall()
        if clash:
            raise SystemExit(f"{dup} と {keep} が同じ公演に併載: {clash}。手で解消すること")

        before = counts(db, dup)
        print(f"{dup} → {keep}")
        print(f"  {why}")
        print(f"  付け替え: setlist_items {before['setlist_items']} 件 /"
              f" song_units {before['song_units']} 件")
        print(f"  削除: song_artists {before['song_artists']} 件 + songs 1 件")
        moves = []
        for col in carry:
            kv, dv = db.execute(
                f"SELECT k.{col}, d.{col} FROM songs k, songs d WHERE k.id=? AND d.id=?", (keep, dup)
            ).fetchone()
            if dv not in (None, "") and kv in (None, ""):
                moves.append((col, dv))
                print(f"  移す: {col} = {dv!r}")
            elif dv not in (None, "") and kv != dv:
                print(f"  移さない: {col} (残す側に {kv!r} がある。消す側は {dv!r})")

        # ⚠️ CloudKit 側の一覧は**削除する前に**作ること。DELETE 後に SELECT すると
        #    0 件になり、SongArtist が CloudKit に孤児として残る (端末で起動クラッシュ)。
        for idol_id, role in db.execute(
            "SELECT idol_id, role FROM song_artists WHERE song_id=?", (dup,)
        ).fetchall():
            deletions.append(("SongArtist", f"song_artists-{dup}-{idol_id}-{role}"))
        deletions.append(("Song", dup))

        if args.apply:
            db.execute("UPDATE setlist_items SET song_id=? WHERE song_id=?", (keep, dup))
            db.execute("UPDATE song_units SET song_id=? WHERE song_id=?", (keep, dup))
            # 残す側に既に同じ紐付けがあるので、消す側の song_artists は移さず消す。
            db.execute("DELETE FROM song_artists WHERE song_id=?", (dup,))
            # 派生曲がこの曲を親にしていたら、残す側へ付け替える。
            db.execute("UPDATE songs SET parent_song_id=? WHERE parent_song_id=?", (keep, dup))
            for col, value in moves:
                db.execute(f"UPDATE songs SET {col}=? WHERE id=?", (value, keep))
            db.execute("DELETE FROM songs WHERE id=?", (dup,))

    if not args.apply:
        print("\n(--apply で master.sqlite に反映する)")
        return

    # db/master.sql を吐き直す (このリポジトリではこちらが正)。書く前に一時 DB で外部キーを
    # 検査し、通れば手元の DB も commit する。壊れていればどちらも書き換えない。
    # 削除リストは正本を書けたときだけ作る。
    masterdb.write_master_sql(db, DUMP_PATH)

    with open(OUT_TSV, "w", encoding="utf-8") as f:
        f.write("# 二重登録の統合で不要になったレコード。子 (SongArtist) を先に消す。\n")
        for rtype, rname in deletions:
            f.write(f"{rtype}\t{rname}\n")
    print(f"\nCloudKit 削除リスト: {OUT_TSV} ({len(deletions)} 件)")



if __name__ == "__main__":
    main()
