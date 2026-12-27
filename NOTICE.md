# NOTICE

このリポジトリには、ライセンスの違うものが混ざっています。何にどれが付いているかをここにまとめます。

## ライセンスの内訳

| 対象 | ライセンス |
|---|---|
| ソースコード (下に挙げたもの以外すべて) | MIT ([LICENSE](LICENSE)) |
| データ: `db/master.sql` `db/calls_dashboard.json` `data/` `tools/data/` `tools/jasrac/works.tsv` `tools/lyrics/` の TSV | CC BY 4.0 ([LICENSE-DATA.md](LICENSE-DATA.md)) |
| `data/personas/call_names.json` のうち `source` が im@sparql の行 | 上の CC BY 4.0 に加えて、元データの MIT License の表示を残しています ([data/personas/LICENSE-imasparql.txt](data/personas/LICENSE-imasparql.txt)、Copyright (c) 2017 IM@Study) |
| 称号ガチャの音: `ImasLiveDB/Resources/GachaSounds/` (ChatGPT の音の生成で作った素材を、`tools/gacha_sounds/build_gacha_sounds.py` で組んだもの) | MIT ([LICENSE](LICENSE)) |
| フォント: `fonts/card-name/*.ttf` `fonts/line-seed-jp/*.ttf` `web/public/fonts/` | SIL Open Font License 1.1 (同じフォルダの `OFL*.txt`) |

## ライセンスの対象外

次のものは、上のどのライセンスでも提供していません。fork して配るときは外すか差し替えてください。

**JASRAC・NexTone の許諾マーク** — 許諾を受けたこのアプリと Web 版のために表示しているものです。

- `ImasLiveDB/Resources/Assets.xcassets/jasrac_mark.imageset/`
- `ImasLiveDB/Resources/Assets.xcassets/nextone_mark.imageset/`
- `ImasLiveDB-Android/app/src/main/res/drawable-nodpi/jasrac_mark.png`
- `ImasLiveDB-Android/app/src/main/res/drawable-nodpi/nextone_mark.png`
- `web/public/jasrac-mark.png` `web/public/nextone-mark.png`

アプリと Web 版に出している許諾番号も、このプロジェクトが受けたものです。歌詞を出すなら、自分で許諾を取ってください。

**アプリのアイコン・ロゴ**

- `ImasLiveDB/Resources/Assets.xcassets/AppIcon.appiconset/`
- `ImasLiveDB/Resources/Assets.xcassets/LaunchLogo.imageset/`
- `ImasLiveDB-Android/app/src/main/res/mipmap-*/`
- `ImasLiveDB-Android/app/src/main/res/drawable/ic_launcher_monochrome.xml`
- `web/public/` の `favicon.ico` `favicon.png` `apple-touch-icon.png` `icon-192.png` `icon-512.png` `logo-mark.png` `og/`

**利用者の投稿** — `db/community.sql` (タグ・投票・記事などの公開用スナップショット)。
投稿は利用規約の範囲で預かっているもので、このリポジトリのライセンスでは提供していません。

## 名前について

「アイドルマスター」「THE IDOLM@STER」などの名称は、それぞれの権利者の商標です。
このプロジェクトは非公式のファンメイドで、公式とは関係ありません。上のライセンスは、商標を使う権利を含みません。

## 権利者の方へ

掲載内容に問題があれば、info@fugaapp.site までご連絡ください。確認して対応します。
