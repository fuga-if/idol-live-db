#!/usr/bin/env python3
"""受付中のお題を並べた画像 3 枚と、X に出す文を作る。投稿はしない。

    python3 tools/daily_polls/make.py --remote --out out/       # 本番 D1 から (オーナーのみ)
    python3 tools/daily_polls/make.py --input polls.json --out out/   # 手元の JSON から

出るもの: 1-today.png (15 件以上の日は 1-today-2.png も) / 2-new.png / 3-others.png / post.txt
載せるお題が無い画像は作らない。毎日の実行は .github/workflows/daily-polls.yml。
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent))
import pick  # noqa: E402

# 作者はユーザー ID を取り出さず、同じ人かどうかだけが分かる番号に置き換える。
# 通報が付いていて運営がまだ見ていないお題は載せない (docs/POLL-REPORTS.md)。
SQL = """
SELECT p.id, p.title, p.target_type, p.created_at, p.ends_at,
       DENSE_RANK() OVER (ORDER BY p.created_by) AS author,
       (SELECT COALESCE(SUM(e.vote_count), 0) FROM poll_entries e WHERE e.poll_id = p.id) AS votes
  FROM polls p
 WHERE p.status = 'active'
   AND datetime(p.ends_at) > datetime('now')
   AND NOT (COALESCE(p.report_count, 0) > 0 AND p.reviewed_at IS NULL)
"""


def post_time(now: dt.datetime) -> dt.datetime:
    """投稿する時刻。正午に出すので、午前に作るときは正午の時点で選ぶ。"""
    return max(now, now.replace(hour=12, minute=0, second=0, microsecond=0))


def main() -> int:
    ap = argparse.ArgumentParser()
    src = ap.add_mutually_exclusive_group(required=True)
    src.add_argument("--remote", action="store_true", help="本番 D1 から読む")
    src.add_argument("--input", type=Path, help="SQL と同じ列の JSON 配列")
    ap.add_argument("--at", help="投稿する時刻 (日本時間、例 2026-12-23T12:00)。省略時は今日の正午")
    ap.add_argument("--out", type=Path, help="画像と文を置くディレクトリ")
    ap.add_argument("--save", type=Path, help="読んだお題を JSON に書いて終わる (あとで --input に渡す)")
    args = ap.parse_args()
    if not (args.out or args.save):
        ap.error("--out か --save が要る")

    if args.remote:
        from export_community_snapshot import run_query
        rows = run_query(" ".join(SQL.split()), "--remote")
    else:
        rows = json.loads(args.input.read_text(encoding="utf-8"))
    if not rows:
        sys.exit("受付中のお題が 0 件。取り違えの疑いがあるので作らない")
    if args.save:
        args.save.write_text(json.dumps(rows, ensure_ascii=False), encoding="utf-8")
        print(f"受付中のお題 {len(rows)} 件")
        return 0

    at = (dt.datetime.fromisoformat(args.at).replace(tzinfo=pick.JST) if args.at
          else post_time(dt.datetime.now(pick.JST)))

    from draw import can_draw, draw
    polls = pick.load_polls(rows)
    for p in polls:
        if not can_draw(p.title):
            print(f"書体に無い字があるので載せない: {p.title}")
    sel = pick.select([p for p in polls if can_draw(p.title)], at)

    today = pick.split_today(sel.today)
    images = [("1-today.png" if i == 0 else f"1-today-{i + 1}.png", "本日締切", page, pick.closing_note(at))
              for i, page in enumerate(today)]
    images += [("2-new.png", "新しいお題", sel.new, None), ("3-others.png", "その他のお題", sel.others, None)]

    args.out.mkdir(parents=True, exist_ok=True)
    # 前の日の画像が残っていると一緒に投稿してしまうので、先に消す。
    for old in ("1-today.png", "1-today-2.png", "2-new.png", "3-others.png", "post.txt"):
        (args.out / old).unlink(missing_ok=True)
    for name, title, page, note in images:
        if page:
            draw(title, page, at.date(), note, pick.shows_times(sel.today, at)).save(args.out / name, optimize=True)
            print(f"{name}: {len(page)} 件")
    text = pick.post_text(sel, at)
    (args.out / "post.txt").write_text(text, encoding="utf-8")
    print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
