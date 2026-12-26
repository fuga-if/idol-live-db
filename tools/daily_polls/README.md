# 受付中のお題を毎日 X に出すための画像と文

`.github/workflows/daily-polls.yml` が毎朝動き、画像 3 枚と投稿の文を作って枝 `bot/daily-polls` に置く
(いちばん新しい 1 回分だけ)。**投稿はしない。** 運営が X に手で出す (2026-12-23 に決定)。

取り方 (ログインは要らない):

```
git clone --depth 1 --branch bot/daily-polls https://github.com/fuga-if/idol-live-db out
```

`made-at.txt` が作った日時 (日本時間)。今日の日付でなければ、その日の分はまだできていない。

手元で作るとき:

```
python3 tools/daily_polls/make.py --remote --out out/            # 本番 D1 から (オーナーのみ。読むだけ)
python3 tools/daily_polls/make.py --input polls.json --out out/  # 手元の JSON から
```

Pillow (libraqm 付き) が要る。

## 出すもの

見た目は 2026-12-23 に fuga が決めた形 (1 列、1 枚 12 件、LINE Seed JP、1 位は出さない)。曲のお題は青、ほかは赤。

| 画像 | 載せるお題 (正午の時点で受付中のもの) |
|---|---|
| `1-today.png` 本日締切 | 翌朝 4:00 までに締め切るもの全部 (お題は朝 4 時に締め切る。2026-12-26 より前に作ったお題は時刻がばらばら)。見出しの横に「明日の朝4時まで」、締切が早い順、右に時刻。15 件以上の日は `1-today-2.png` と 2 枚に分ける |
| `2-new.png` 新しいお題 | 3 日以内に作られたもの。新しい順に 12 件、同じ作者は 3 件まで |
| `3-others.png` その他のお題 | 翌日の正午までに締め切るもの (本日締切に載る機会が無い) を先に入れ、残りは 14 日で一回りするように選ぶ。12 件、同じ作者は 2 件まで |

- 1 つのお題が 2 枚に載ることは無い。載せるお題が 0 件の画像は作らない。
- 通報が付いていて運営がまだ見ていないお題、隠したお題、書体に無い字があるお題は載せない。
- `post.txt` の文は 2026-12-25 に fuga が決めた形。お題を 3 つ入れる。18 時から翌朝 4 時に締め切るものから先に (一目で分かる題、
  票が多い順)、足りなければ新しいお題などから足し、曲とアイドルのお題を混ぜる。題は画像のとおりに写す。
  `@` `#` や URL が入る題は入れない。X の上限 (全角 140 字) に収まらない題は飛ばす。件数や票数は文に入れない。

## ファイル

- `pick.py` 選び方と文 / `core_word.py` 大きく見せる言葉の選び方 / `draw.py` 画像 / `make.py` 入口
- 書体: `fonts/line-seed-jp/` (SIL Open Font License 1.1)

## X に出すときの注意

ブラウザを機械で動かして投稿するのは X の決まりで禁止されている (アカウントの凍結もありうる)。
自動で出すなら X API を使う。

## アプリ側

同じ画像を、iPhone アプリの「みんなの投票」の右上 (運営だけに出る) からも作れる。
選び方と大きく見せる言葉は `imas-core/src/domain/daily_poll_post.rs`、描き方は
`ImasLiveDB/Views/Share/DailyPollImageRenderer.swift` に移してある。決まりを変えるときは両方を直す
(言葉の選び方を変えたら `imas-core/tests/fixtures/daily_poll_words.tsv` も書き出し直す)。
