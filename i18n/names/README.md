# 名前の訳

アイドル・声優・ユニット・曲・ライブなど、データの名前を他の言語で出すための表。
画面の文言 (`i18n/catalog`) とは別に、`i18n/names/<言語>/<種類>.tsv` に置く。

表は imas-core がスナップショットを組むときに読む (`imas-core/src/domain/name_translations.rs`)。
DB は日本語のままで、表に無い名前は日本語で出る。DB を直に読む画面は、読んだ行を
`withDisplayNames()` (iOS `DisplayNames.swift` / Android `DisplayNames.kt`) に通す。

⚠️ 訳した名前を DB やサーバーへ書き戻さない。名前を直す画面は DB の行から始める
(iOS `masterRow` / Android `rememberMasterRow` と DAO の `master…`)。

| 列 | 中身 |
|---|---|
| ja | 原文。`db/master.sql` の表記と 1 文字も違わないこと |
| ko | 訳 |
| state | `draft` (下書き) / `checked` (その言語が分かる人が見た) / `official` (公式の表記)。読みの写しで書かないものは後ろに `!` |
| kana | 読み。DB に読みが無いものだけ書く |
| note | 迷った点・出典 |

## 書き方 (韓国語)

- 人名は読みの写し。清音の語頭も 카・타・츠 で書き、のばす音は書かない (たなか → 타나카、おおさき → 오사키)。
  名字の途中の う のように、のばす音でないものは書く (いのうえ → 이노우에)。名字と名前の間は空ける。
- 外国の名前は、元の言葉の韓国語での書き方にする (エミリースチュアート → 에밀리 스튜어트)。`draft!` にする。
- 英字・数字はそのまま残す。
- 公式の表記が見つかったら、それに合わせて `official` にし、note に出典を書く。

## 検査

```sh
python3 tools/i18n/names.py check          # 表の検査。i18n-guard が変更のたびに走らせる
python3 tools/i18n/names.py missing song   # 訳の無い名前と読み
```

訳の空・日本語の残り・重複・同じ名前の食い違い・読みとの不一致・数字や英字の抜けがあると落ちる。
訳がまだ無い名前は数を出すだけで、落とさない (曲やライブは毎日増えるので)。
