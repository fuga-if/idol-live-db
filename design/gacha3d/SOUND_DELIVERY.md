# ガチャの音の置き方

2026-12-26 オーナー決定: 音はアプリのコードと一緒に、この公開リポジトリに入れる。非公開のリポジトリや鍵は作らない。

- 置き場所: `ImasLiveDB/Resources/GachaSounds/*.m4a` (17 本)。Android も同じファイルを assets に載せる (複製しない)。
- GitHub のビルド (`testflight.yml` / `ios-guard` など) には、ほかの素材と同じようにそのまま入る。足す手順は無い。
- ライセンス: MIT。[NOTICE.md](../../NOTICE.md) の表に、ChatGPT の音の生成で作ったことと合わせて書いてある。

## 入れてよい音

ChatGPT の音の生成で作った素材 30 本だけから組んだもの。ほかの素材 (`dev_tones`、録音、ほかの AI で作った音) は混ぜない。

- 素材の一覧と sha256 は `tools/gacha_sounds/parts.json`。素材そのものは大きいのでリポジトリに入れていない。
- 組むのは `tools/gacha_sounds/build_gacha_sounds.py`。一覧に無いファイルや中身の違うファイルを読もうとすると止まる。
  流すと、出来た音ごとに使った素材を 1 行ずつ書き出す。

```bash
python tools/gacha_sounds/build_gacha_sounds.py 素材1のフォルダ 素材2のフォルダ    # numpy と soundfile、ffmpeg が要る
```

## 決まり

- 時刻はコア (`imas-core/src/domain/gacha_show.rs`) と合わせてある。片方を変えたらもう片方も変える。
- 音のファイルが無くてもビルドは通り、アプリは無音で動く。
- UR のブランド別の小ネタの音は、絵を足すときに一緒に入れる (今は入れていない)。
