# 韓国語のストア画像に使う画面を撮る

韓国語のストア画像 9 枚に使うアプリの画面を、シミュレータで撮る手順です。枠と見出しに入れる作業は、撮った画像を受け取った側がします。

## 決まり
- つないである iPhone と、実際に使っている記録は使わない。見本の記録だけで撮る。
- アプリのコードは直さない。develop と、ほかの作業の枝には push しない。App Store Connect は開かない。
- 新しいソフトやライブラリは入れない。足りない物があれば、止めて名前を報告する。
- ほかのテストやビルドが動いていたら、そちらを先に終わらせる。
- シミュレータは、道具が作る専用の 1 台「ImasStoreShots」だけを動かす。終わると自動で閉じて消える。

## 使うコード
- 枝 `tmp/ko-store-shots` の先頭。依頼に書いたコミットの番号と同じかを、手順 1 で確かめる。
- 中身は develop に、撮る道具 3 ファイルとこの手順書を足しただけ。
  - `ImasLiveDBUITests/StoreShotsUITests.swift`: 9 画面を開いて撮る
  - `tools/store_shots/seed_ko.py`: 見本の記録を入れる (シミュレータの DB 以外では止まる)
  - `tools/store_shots/run_ko.sh`: 通しで動かす
- 道具の 3 ファイルがビルドや操作で失敗したら、その 3 ファイルに限って直し、`tmp/ko-store-shots` に push してよい。

## 手順
1. いまの作業場とは別の worktree を作る。
   ```bash
   cd <いつもの idol-live-db の場所>
   git fetch origin tmp/ko-store-shots
   git worktree add ../idol-live-db-shots origin/tmp/ko-store-shots
   cd ../idol-live-db-shots
   git rev-parse HEAD   # 依頼に書いた番号と違えば、止めて報告
   bash tools/link_shared_build_dirs.sh
   ```
   前に作った `../idol-live-db-shots` が残っていれば、その中で `git fetch origin tmp/ko-store-shots && git checkout --detach origin/tmp/ko-store-shots` とし、番号を確かめる。2 と 3 はもう一度する。
2. ビルドの準備をする。
   ```bash
   bash imas-core/build.sh --ios-only
   bash tools/build_db.sh
   ```
3. `ImasLiveDB/Resources/GoogleService-Info.plist` に、`.github/workflows/lang-tour.yml` の「Place placeholder GoogleService-Info.plist」にある中身をそのまま置く。本物は使わない (撮影の操作が利用状況の集計に混ざるため)。そのあと `xcodegen generate`。
4. 撮る。ほかの xcodebuild が動いていたら、終わるのを待つ (ビルドの置き場が共通なので、同時だと落ちる)。
   ```bash
   tools/store_shots/run_ko.sh ~/Desktop/ko-store-shots
   ```
   専用のシミュレータ (iPhone 17 Pro Max。無ければ 16 Pro Max) を作り、時計 9:41・電池満タン・明るい外観にして、見本の記録を入れ、9 画面を撮る。
5. 歌唱表の見出しの直しが入ったあとの撮り直しは、4 の代わりに次の 1 回で済む。韓国語の歌唱表が `ko/`、日本語の歌唱表が `ja/` に入る。
   ```bash
   RETAKE=singing tools/store_shots/run_ko.sh ~/Desktop/store-shots-singing
   ```
   見る所は「撮り直しの点検」。
6. 1 画面だけ撮り直すとき: `ONLY=test2Setlist KEEP_SIM=1 tools/store_shots/run_ko.sh ~/Desktop/ko-store-shots`。`KEEP_SIM=1` を付けた回のあとは、最後に `xcrun simctl shutdown ImasStoreShots; xcrun simctl delete ImasStoreShots` で片づける。
7. 画像を渡して報告が済んだら、worktree を `git worktree remove` で片づける。`~/Desktop/ko-store-shots` は残す。

## 端末と画像の大きさ
どれも 1320×2868 の PNG。最後に大きさの一覧が出るので、違うものがあれば報告する。

## 9 画面の開き方と、写っていてほしい物
言語は起動の引数 `-AppleLanguages (ko) -AppleLocale ko_KR` で韓国語にしている。道具が自動で開くが、途中で止まったら、この表を見て手で開いてよい。

| # | ファイル | 画面 | 開き方 | 写っていてほしい物 |
|---|---|---|---|---|
| 1 | `1-live-a` `b` | ライブの一覧 | 下のタブの左から 2 番目 | これからのライブと受付中のチケット |
| 2 | `2-setlist-a`〜`d` | 公演のセトリ (詳細表示) | 環境変数 `SHOW_PAGE_PREVIEW=show:sh_L1100` `SHOW_PAGE_DISPLAY=detailed` | 1 画面に「…년 … 만」「첫 공연」「오리지널 멤버」が全部入る位置 |
| 3 | `3-singing-a`〜`c` | 同じ公演の歌唱表 | `SHOW_PAGE_PREVIEW=show:sh_L1100` `SHOW_PAGE_SETLIST_VIEW=matrix` | 出演者 7 人の名前と、丸の付いた表 |
| 4 | `4-calls-a` `b` | アンティーカの呼称表 | `PROFILE_PARTS_PREVIEW=unit` `PREVIEW_UNIT=アンティーカ` | 表の全体。名前も呼び方もハングル |
| 5 | `5-day-a` | 何の日 | 左端のタブ →「무슨 날?」→「이전 날」を 10월 5일 まで押す | 誕生日 1 人、ライブ 3 件、発売した曲 |
| 6 | `6-mastery-a` | 習熟度 | 右端のタブ → 左上のメニュー →「기록」→「숙련도」→「밀리언」 | 輪のグラフと、段階の付いたシリーズ |
| 7 | `7-tier-a` | アイドルのティアー表 | メニュー →「놀기」→「아이돌 티어표」→「좋아하는 아이돌 티어표」 | S に 2 人、A に 3 人、B に 2 人、C に 1 人 |
| 8 | `8-playlist-a` | プレイリスト | メニュー →「기록」→「플레이리스트」→「라이브 예습」 | 8 曲とジャケット |
| 9 | `9-ledger-a` `b` | 収支 | メニュー →「기록」→「가계부」 | 合計 ¥150,910 と費目ごとの棒 |

環境変数で開く画面は、どれも `SCREENSHOT_MODE=1` を一緒に付ける。手で起動するときは `SIMCTL_CHILD_` を頭に付ける (例: `SIMCTL_CHILD_SCREENSHOT_MODE=1`)。

## 見本の記録
`run_ko.sh` が、アプリを 1 回起動して DB を作らせてから `seed_ko.py` で入れる。
- どれも撮影のために作った架空の記録で、誰かの実際の記録ではない。
- 参加した公演 5 件、収支 18 件 (合計 ¥150,910)、プレイリスト 1 つ (8 曲)、ミリオンの曲の習熟度 643 曲分。
- ティアー表は DB ではなく設定に入るので、起動の引数 `-tier_list_boards_v2 <16 進>` で渡している。表が出ないときは、`~/Desktop/ko-store-shots/tier.hex` の中身を `xcrun simctl spawn ImasStoreShots defaults write com.fugaif.ImasLiveDB tier_list_boards_v2 -data <16 進>` で入れてから撮り直す。

## 見た目の点検 (画像を 1 枚ずつ開いて見る)
- `FAILED-…` という名前の画像が無いか。あれば、その画面を手で開いて撮り直す。
- 日本語が残っていないか。残っていたら、ファイル名と、その文字を報告する (直さない)。
- 名前が「…」で切れていないか。ジャケットが灰色のまま、くるくる回る印のままになっていないか。通信待ちなら撮り直す。
- 時計が 9:41 か。通知や許可を求める窓が重なっていないか。
- ログインの案内、エラーの帯、デバッグ用の表示が写っていないか。

## 撮り直しの点検 (RETAKE=singing)
できる画像は 6 枚: `ko/3-singing-a`〜`c`、`ja/3-singing-a`〜`c`。開き方は、上の表の 3 と同じ。日本語は起動の引数を `-AppleLanguages (ja) -AppleLocale ja_JP` にするだけ。
- `3-singing-*`: 出演者 7 人の名前が、縦書きの 1 文字目から全部見えるか。表の 1 行おきの色と曲の行がずれていないか。
- `ja/3-singing-*`: 画面が日本語になっているか。

## 2 枚目の撮り直し (RETAKE=setlist)
枝の先頭のコミットの題が「2枚目の撮り直し」で始まっていたら、韓国語のセトリだけを撮る。アプリの共通部分 (imas-core) の直しが入っているので、先頭を取り込んだあと、手順の 2 と 3 をもう一度する。
```bash
RETAKE=setlist tools/store_shots/run_ko.sh ~/Desktop/store-shots-setlist
```
できる画像は 4 枚: `ko/2-setlist-a`〜`d`。
- `ko/2-setlist-b`: 5 曲目の歌唱者の間に、日本語の読点「、」が残っていないか。残っていたら、直さずに報告する。
- 「…년 … 만」「첫 공연」「오리지널 멤버」が 1 画面に全部入っているか。

## 撮り直した画像の置き場所
`ko/` は `img/ko/<ファイル名>.png`、`ja/` は `img/ja/<ファイル名>.png` に置く。

## 画像の渡し方
撮った PNG は GitHub Actions の成果物にしない (受け取る側が取り出せない)。リポジトリにも入れない。
1. 非公開のページ (claude.ai の Artifact) を 1 つ作り、撮った PNG を全部 `img/<ファイル名>.png` に置く。共有の設定は変えない。
2. PNG は縮めず、JPEG にも変えない。1 枚 4 MB を超えたら、そのファイル名を報告する。
3. ページの本文は、ファイル名と画像を並べるだけでよい。

## 報告に入れる物
- 使ったコミット。道具を直した場合は、新しいコミットと直した所。
- シミュレータの機種と iOS の版。
- 撮れたファイル名と大きさ。撮れなかった画面と、その理由。
- 点検で見つけた日本語、切れた名前。
- 画像を置いたページのリンク。
- 専用のシミュレータと worktree を片づけたか。
