#!/usr/bin/env python3
"""称号ガチャの効果音を作る (すべて自作。音源ファイルも外部の素材も使わない)。

正弦波・矩形波・ノイズを足し合わせて wav (22.05kHz・モノラル・16bit) に書き出す。
乱数は固定なので、何度流しても同じファイルになる。

    python3 tools/gacha_sounds/make_gacha_sounds.py

書き出し先 (同じファイルを両方に置く):
    ImasLiveDB/Resources/GachaSounds/<名前>.wav
    ImasLiveDB-Android/app/src/main/res/raw/<名前>.wav

| 名前 | 鳴らすところ |
|---|---|
| gacha_open | タップで開演 (ドン) |
| gacha_closeup | ステージに寄る (1〜3 回目) |
| gacha_puchun | プチュン (黒い画面に白い横線) |
| gacha_hit | 当たりの色 (白・金) |
| gacha_hit_rainbow | 当たりの色 (虹) |
| gacha_pillar | 床から光の柱が立つ |
| gacha_flip | 1 枚めくる |
| gacha_promote | めくるときの昇格 |
| gacha_egg_ml | UR ミリオン: 開演ブザー (ブーーー) |
| gacha_egg_cg_bell | UR シンデレラ: 鐘 12 回 (1.2 秒に詰める) |
| gacha_egg_cg_glass | UR シンデレラ: ガラスの靴 (シャラン) |
| gacha_egg_gakuen | UR 学マス: チャイム (キーンコーン カーンコーン) |
| gacha_egg_765 | UR 765AS: 客席のペンライトが変わる (ザッ) |
| gacha_egg_sc | UR シャイニーカラーズ: 羽ばたき (ふわっ・バサッ) |
"""

from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
ROOT = Path(__file__).resolve().parents[2]
OUT_DIRS = [
    ROOT / "ImasLiveDB" / "Resources" / "GachaSounds",
    ROOT / "ImasLiveDB-Android" / "app" / "src" / "main" / "res" / "raw",
]

rng = random.Random(20261222)


def buf(seconds: float) -> list[float]:
    return [0.0] * int(RATE * seconds)


def add(dst: list[float], src: list[float], at: float = 0.0, gain: float = 1.0) -> None:
    o = int(at * RATE)
    for i, v in enumerate(src):
        if 0 <= o + i < len(dst):
            dst[o + i] += v * gain


def env(n: int, attack: float, release: float, sustain_to: float | None = None) -> list[float]:
    """attack 秒で立ち上がり、最後の release 秒で消える包絡。"""
    a = max(1, int(attack * RATE))
    r = max(1, int(release * RATE))
    out = []
    for i in range(n):
        v = 1.0
        if i < a:
            v = i / a
        if i > n - r:
            v *= max(0.0, (n - i) / r)
        out.append(v)
    return out


def tone(freq: float, seconds: float, *, attack=0.005, release=0.05, decay: float = 0.0, shape="sine",
         partials: tuple[tuple[float, float], ...] = ((1.0, 1.0),), glide_to: float | None = None) -> list[float]:
    n = int(seconds * RATE)
    e = env(n, attack, release)
    out = []
    phase = [0.0] * len(partials)
    for i in range(n):
        t = i / RATE
        f = freq if glide_to is None else freq + (glide_to - freq) * (i / n)
        v = 0.0
        for k, (mult, amp) in enumerate(partials):
            phase[k] += 2 * math.pi * f * mult / RATE
            if shape == "square":
                s = 1.0 if math.sin(phase[k]) >= 0 else -1.0
            elif shape == "saw":
                s = 2 * ((phase[k] / (2 * math.pi)) % 1.0) - 1
            else:
                s = math.sin(phase[k])
            v += s * amp
        if decay:
            v *= math.exp(-t * decay)
        out.append(v * e[i])
    return out


def noise(seconds: float, *, attack=0.005, release=0.05, lowpass: float = 0.3, decay: float = 0.0,
          sweep: tuple[float, float] | None = None) -> list[float]:
    """ノイズ (一次のローパスで丸める。sweep で丸め方を時間で動かす)。"""
    n = int(seconds * RATE)
    e = env(n, attack, release)
    out, y = [], 0.0
    for i in range(n):
        a = lowpass if sweep is None else sweep[0] + (sweep[1] - sweep[0]) * (i / n)
        y += a * (rng.uniform(-1, 1) - y)
        v = y * e[i]
        if decay:
            v *= math.exp(-(i / RATE) * decay)
        out.append(v)
    return out


def bell(freq: float, seconds: float, decay: float = 4.0) -> list[float]:
    # 鐘らしい非整数倍の倍音。
    return tone(freq, seconds, attack=0.002, release=0.05, decay=decay,
                partials=((1.0, 1.0), (2.0, 0.5), (2.76, 0.35), (5.4, 0.2), (8.93, 0.1)))


def write(name: str, data: list[float], peak: float = 0.85) -> None:
    m = max(1e-9, max(abs(v) for v in data))
    scaled = [v / m * peak for v in data]
    frames = b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 32767)) for v in scaled)
    for d in OUT_DIRS:
        d.mkdir(parents=True, exist_ok=True)
        with wave.open(str(d / f"{name}.wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(frames)


def main() -> None:
    # 開演 (ドン): 低い音が下がりながら消える + 打撃のノイズ。
    s = buf(0.9)
    add(s, tone(110, 0.9, attack=0.002, release=0.3, decay=4.0, glide_to=55))
    add(s, noise(0.12, release=0.08, lowpass=0.5), gain=0.4)
    write("gacha_open", s)

    # 寄る: 風を切るような短い音 (ノイズの丸め方を上げていく)。
    write("gacha_closeup", noise(0.45, attack=0.25, release=0.15, sweep=(0.03, 0.35)), peak=0.5)

    # プチュン: 高い音が一瞬で落ちて切れる。
    s = buf(0.25)
    add(s, tone(1800, 0.09, attack=0.001, release=0.01, glide_to=120, shape="square"), gain=0.5)
    add(s, noise(0.03, attack=0.001, release=0.01, lowpass=0.9), gain=0.3)
    write("gacha_puchun", s, peak=0.6)

    # 当たり (白・金): 明るい和音を 1 つ。
    s = buf(1.0)
    for f in (523.25, 659.25, 783.99):
        add(s, tone(f, 1.0, attack=0.01, release=0.4, decay=2.5, partials=((1, 1), (2, 0.3))), gain=0.4)
    write("gacha_hit", s)

    # 当たり (虹): 上がっていく分散和音。
    s = buf(1.4)
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0)):
        add(s, tone(f, 0.9, attack=0.005, release=0.4, decay=3.0, partials=((1, 1), (2, 0.25))), at=i * 0.07, gain=0.35)
    write("gacha_hit_rainbow", s)

    # 光の柱: 低いところから上がるきらめき。
    s = buf(1.0)
    add(s, noise(1.0, attack=0.4, release=0.4, sweep=(0.02, 0.6)), gain=0.4)
    for i in range(8):
        add(s, tone(880 * 2 ** (i / 6), 0.25, attack=0.003, release=0.15, decay=8), at=0.3 + i * 0.07, gain=0.15)
    write("gacha_pillar", s, peak=0.6)

    # めくる: 紙をはじく音。
    s = buf(0.2)
    add(s, noise(0.12, attack=0.002, release=0.08, lowpass=0.7, decay=20), gain=0.8)
    add(s, tone(260, 0.06, attack=0.001, release=0.03, decay=40), gain=0.3)
    write("gacha_flip", s, peak=0.55)

    # 昇格: 2 音で上がる。
    s = buf(0.7)
    add(s, tone(783.99, 0.3, attack=0.005, release=0.1, decay=5), gain=0.5)
    add(s, tone(1174.66, 0.45, attack=0.005, release=0.2, decay=4, partials=((1, 1), (2, 0.3))), at=0.12, gain=0.6)
    write("gacha_promote", s)

    # UR ミリオン: 開演ブザー (ブーーー)。低い矩形波を揺らしながら 0.9 秒。
    n = int(0.95 * RATE)
    s = tone(130, 0.95, attack=0.02, release=0.08, shape="square", partials=((1, 1), (1.01, 0.6)))
    s = [v * (0.85 + 0.15 * math.sin(2 * math.pi * 30 * i / RATE)) for i, v in enumerate(s[:n])]
    write("gacha_egg_ml", s, peak=0.5)

    # UR シンデレラ: 鐘 12 回を 1.2 秒に詰める。
    s = buf(1.8)
    for i in range(12):
        add(s, bell(392 if i % 2 == 0 else 349.23, 0.6, decay=5), at=i * 0.1, gain=0.35)
    write("gacha_egg_cg_bell", s)
    # ガラスの靴 (シャラン): 高い音を素早く並べる。
    s = buf(1.0)
    for i, f in enumerate((2093, 2637, 3136, 3520, 4186, 3520, 4186)):
        add(s, tone(f, 0.5, attack=0.002, release=0.25, decay=6, partials=((1, 1), (2.7, 0.2))), at=i * 0.045, gain=0.25)
    write("gacha_egg_cg_glass", s, peak=0.6)

    # UR 学マス: チャイム (キーンコーン カーンコーン)。4 音 + 4 音を 1.7 秒に。
    s = buf(2.4)
    notes = (659.25, 523.25, 587.33, 392.0, 392.0, 587.33, 659.25, 523.25)
    for i, f in enumerate(notes):
        add(s, bell(f, 0.8, decay=2.5), at=i * 0.2 + (0.1 if i >= 4 else 0), gain=0.4)
    write("gacha_egg_gakuen", s)

    # UR 765AS: 客席のペンライトが変わる (ザッ)。
    s = buf(0.6)
    add(s, noise(0.5, attack=0.01, release=0.3, sweep=(0.6, 0.15)), gain=0.8)
    write("gacha_egg_765", s, peak=0.6)

    # UR シャイニーカラーズ: ふわっ (やわらかい) と バサッ (強い) の羽ばたき。
    s = buf(1.4)
    add(s, noise(0.5, attack=0.2, release=0.25, sweep=(0.05, 0.2)), gain=0.5)
    add(s, noise(0.35, attack=0.02, release=0.25, sweep=(0.4, 0.08)), at=0.85, gain=0.9)
    write("gacha_egg_sc", s, peak=0.6)


if __name__ == "__main__":
    main()
