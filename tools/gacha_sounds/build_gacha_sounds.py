#!/usr/bin/env python3
"""称号ガチャの音を、別々に作った素材から組む。

    python build_gacha_sounds.py 素材1のフォルダ 素材2のフォルダ [出力先]

素材は ChatGPT の音の生成で作った 30 本だけ (PARTS)。それ以外の音は読まない (sha256 を parts.json と照らし、
違えば止まる)。素材そのものは大きいのでリポジトリに入れていない。

出力は ImasLiveDB/Resources/GachaSounds/*.m4a (Android も同じファイルを使う)。
- gacha_venue_*: 開演 (タップ) から 1 枚目までの通し。時刻はコアの domain/gacha_show.rs と同じ。
- それ以外: 1 枚ずつの場面とリザルトで重ねる短い音と、繰り返し。
"""
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
import soundfile as sf

R = 48000
HERE = Path(__file__).resolve().parent
PARTS = {
    1: ['puchun_3', 'puchun_4', 'build', 'riser', 'crowd_wait', 'impact', 'drop', 'fanfare', 'cheer', 'sparkle', 'crash', 'final_hit'],
    2: ['hit_white', 'idol_color', 'flip', 'reveal_r', 'reveal_sr', 'reveal_top', 'promote', 'result_in', 'result_loop'],
}
USED = {}


def fade(x, a=0.0, r=0.0):
    x, n = x.copy(), len(x)
    if a:
        k = int(a * R)
        x[:k] *= np.linspace(0, 1, k)[:, None]
    if r:
        k = min(n, int(r * R))
        x[n - k:] *= np.linspace(1, 0, k)[:, None] ** 1.3
    return x


def add(buf, x, at, gain=1.0):
    i = int(round(at * R))
    x = x[:max(0, len(buf) - i)]
    buf[i:i + len(x)] += x * gain


def limit(x, top):
    """先読みで山だけを抑える (歪ませない)。"""
    w = int(0.004 * R)
    a = np.abs(x).max(1)
    n = -(-len(a) // w)
    pk = np.array([a[i * w:(i + 1) * w].max() for i in range(n)])
    need = np.minimum(1, top / np.maximum(pk, 1e-9))
    need = np.minimum.reduce([need, np.r_[need[1:], 1], np.r_[need[2:], 1, 1], np.r_[1, need[:-1]]])
    g, r = np.ones(n), 1.0
    for i, v in enumerate(need):
        r = v if v < r else r + (v - r) * 0.06
        g[i] = r
    return x * np.interp(np.arange(len(x)), np.arange(n) * w + w / 2, g)[:, None]


def lift(x, db, f0=450, low=0.0):
    """f0 より上を db だけ持ち上げ、120Hz より下を low だけ動かす。小さいスピーカーで前に出すため。"""
    n = len(x) + R
    f = np.maximum(np.fft.rfftfreq(n, 1 / R), 1)
    g = 1 + (10 ** (db / 20) - 1) / (1 + (f0 / f) ** 4)
    g *= 1 + (10 ** (low / 20) - 1) / (1 + (f / 120) ** 4)
    return np.fft.irfft(np.fft.rfft(np.pad(x, ((0, R), (0, 0))), axis=0) * g[:, None], n, axis=0)[:len(x)]


# ---- 開演から 1 枚目まで。中の時刻は、会場を回る 1.0 秒を含む (最後に 1.0 秒を落とす)

CUT, STOP, HIT = 3.5, 0.6, 4.9            # プチュン・線が消えるまで・虹


def before_puchun(P):
    pre = np.zeros((int((CUT + 0.4) * R), 2))
    add(pre, P('crowd_wait'), 0, 0.75)
    add(pre, P('build'), CUT - 2.7 + 0.25, 0.80)
    add(pre, P('riser'), CUT - 2.7 + 0.25, 0.62)
    add(pre, fade(P('final_hit')[:int(0.7 * R)], 0, 0.5), 1.0, 0.45)
    add(pre, fade(P('cheer')[:int(1.6 * R)], 0.05, 0.9), 1.02, 0.22)
    add(pre, fade(P('crash'), 0, 1), 2.65, 0.30)
    add(pre, fade(P('cheer'), 0.05), 2.68, 0.40)
    pre = limit(pre * 0.80, 0.55)
    # 鳴っている音ごとテープが止まるように落とす
    n = int(STOP * R)
    u = np.arange(n) / n
    pos = CUT * R + np.cumsum((1 - u) ** 1.4)
    i = np.clip(pos.astype(int), 0, len(pre) - 2)
    f = (pos - i)[:, None]
    stop = (pre[i] * (1 - f) + pre[i + 1] * f) * (1 - 0.25 * u)[:, None] * 1.05 + P('puchun_3')[:n] * 0.55
    k = int(0.20 * R)
    stop[n - k:] += fade(P('puchun_4')[-k:], 0.004) * 0.95
    return np.r_[pre[:int(CUT * R)], fade(limit(stop, 0.80), 0, 0.003), np.zeros((round((HIT - CUT - STOP) * R), 2))]


def big_hit(P, length, up, idol):
    """虹から。up は柱が立ち切る所、idol はその子の色に染まる所 (無ければ None)。"""
    post = np.zeros((round(length * R), 2))
    t = np.arange(len(post)) / R
    imp = P('impact')
    imp = 0.75 * imp + 0.28 * np.tanh(5 * imp)     # 小さいスピーカー用に倍音を足す
    duck = np.ones(len(post))
    for at, d in ((0.0, 0.25), (up, 0.45)):
        duck = np.minimum(duck, np.where(t >= at, 1 - d * np.exp(-((t - at) / 0.14) ** 2), 1))
    bed = np.zeros_like(post)
    add(bed, fade(lift(P('drop'), 9, 350, -3)[:int((up + 0.12) * R)], 0, 0.14), 0, 0.72)
    add(bed, fade(P('cheer'), 0.003, 1.2), 0, 0.72)
    add(bed, P('fanfare'), idol or 0, 0.95)
    add(bed, P('sparkle'), 0, 0.42)
    if idol:
        add(bed, P('sparkle'), idol, 0.30)
    add(bed, P('sparkle'), up - 0.8, 0.52)
    post += bed * duck[:, None]
    add(post, lift(imp, 6, 250, -3), 0, 0.72)
    add(post, lift(P('final_hit'), 6), 0, 0.55)
    add(post, P('crash'), 0, 0.80)
    add(post, lift(P('final_hit'), 5), up, 0.95)
    add(post, P('crash'), up, 0.32)
    return limit(fade(post * 1.12, 0, 0.35), 0.86)


def opening(P, end):
    """プチュンなしの、当たりの色になるまで。"""
    y = np.zeros((round(end * R), 2))
    add(y, fade(P('crowd_wait'), 0, 1.5), 0, 0.62)
    add(y, fade(P('final_hit')[:int(0.7 * R)], 0, 0.5), 1.0, 0.34)
    add(y, fade(P('cheer')[:int(1.4 * R)], 0.05, 0.9), 1.02, 0.16)
    add(y, P('build'), 3.4 - 2.7, 0.50)
    return y


def modest(P, Q, end, gold, idol):
    """金と白。大当たりだけの音 (上昇音・サビ・重い一撃・祝福のフレーズ) は鳴らさない。"""
    pil = 5.88 if idol else 4.28
    y = opening(P, end)
    if gold:
        add(y, lift(P('final_hit'), 6), 3.4, 0.62)
        add(y, fade(P('crash'), 0, 1.0), 3.4, 0.36)
        add(y, fade(P('cheer')[:int(2.0 * R)], 0.01, 1.3), 3.4, 0.38)
        add(y, fade(P('sparkle')[:int(1.0 * R)], 0, 0.6), 3.4, 0.24)
    else:
        add(y, Q('hit_white'), 3.4, 0.62)
        add(y, fade(P('cheer')[:int(1.6 * R)], 0.03, 1.2), 3.4, 0.18)
    if idol:
        add(y, Q('idol_color'), 4.28, 0.62)
    add(y, fade(P('sparkle'), 0.02), pil, 0.40 if gold else 0.28)
    add(y, lift(P('final_hit'), 5), pil + 0.72, 0.42 if gold else 0.30)
    add(y, fade(P('cheer')[:int(1.6 * R)], 0.03, 1.2), pil + 0.72, 0.24 if gold else 0.14)
    return limit(fade(y, 0, 0.3), 0.62)


def loop(x, cross):
    """終わりの cross 秒を頭に重ねて、つなぎ目の無い繰り返しにする。"""
    k = int(cross * R)
    u = np.linspace(0, 1, k)[:, None]
    y = x[:-k].copy()
    y[:k] = y[:k] * np.sqrt(u) + x[-k:] * np.sqrt(1 - u)
    return y


def main():
    src = {i: Path(p) for i, p in zip((1, 2), sys.argv[1:3])}
    out = Path(sys.argv[3]) if len(sys.argv) > 3 else HERE.parents[1] / 'ImasLiveDB/Resources/GachaSounds'
    out.mkdir(parents=True, exist_ok=True)
    known = json.loads((HERE / 'parts.json').read_text())

    def reader(i):
        def read(name):
            assert name in PARTS[i], f'{name} は決めた素材に無い'
            f = src[i] / f'{name}.wav'
            digest = hashlib.sha256(f.read_bytes()).hexdigest()
            assert known[f'{i}/{name}.wav'] == digest, f'{f} が parts.json と違う'
            USED.setdefault(CURRENT[0], set()).add(f'{i}/{name}.wav')
            x, r = sf.read(f, always_2d=True)
            assert r == R
            return x
        return read

    CURRENT = ['']
    P, Q = reader(1), reader(2)

    def tail(x):
        return x[int(1.0 * R):]

    shots = lambda n, g: (lambda: limit(Q(n) * g * 1.42, 0.84))
    jobs = {
        'venue_puchun': lambda: tail(np.r_[before_puchun(P), big_hit(P, 3.1, 1.6, None)]),
        'venue_puchun_idol': lambda: tail(np.r_[before_puchun(P), big_hit(P, 4.7, 3.2, 0.8)]),
        'venue_rainbow': lambda: tail(np.r_[limit(opening(P, 3.4), 0.62), big_hit(P, 3.4, 1.6, None)]),
        'venue_rainbow_idol': lambda: tail(np.r_[limit(opening(P, 3.4), 0.62), big_hit(P, 4.8, 3.2, 0.8)]),
        'venue_gold': lambda: tail(modest(P, Q, 6.8, True, False)),
        'venue_gold_idol': lambda: tail(modest(P, Q, 8.2, True, True)),
        'venue_white': lambda: tail(modest(P, Q, 6.8, False, False)),
        'venue_white_idol': lambda: tail(modest(P, Q, 8.2, False, True)),
        'crowd_loop': lambda: loop(P('crowd_wait'), 0.8) * 0.60,
        'flip': shots('flip', 1.9),
        'reveal_r': shots('reveal_r', 0.85),
        'reveal_sr': shots('reveal_sr', 0.95),
        'reveal_top': shots('reveal_top', 0.95),
        'promote': shots('promote', 0.78),
        'idol_color': shots('idol_color', 0.80),
        'result_in': shots('result_in', 0.80),
        'result_loop': lambda: limit(Q('result_loop') * 0.72 * 1.42, 0.84),
    }
    total = 0
    for name, make in jobs.items():
        CURRENT[0] = name
        y = make()
        peak = float(np.abs(y).max())
        assert peak < 0.95, (name, peak)
        with tempfile.TemporaryDirectory() as d:
            wav = f'{d}/a.wav'
            sf.write(wav, y, R, subtype='PCM_24')
            dst = out / f'gacha_{name}.m4a'
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', wav, '-map_metadata', '-1', '-c:a', 'aac', '-b:a', '160k',
                            '-movflags', '+faststart', str(dst)], check=True)
        total += dst.stat().st_size
        print(f'{dst.name:32s} {len(y) / R:5.2f} 秒 山 {peak:.2f} {dst.stat().st_size / 1024:4.0f} KB  ← {" ".join(sorted(USED[name]))}')
    print(f'合計 {total / 1024:.0f} KB、使った素材 {len(set().union(*USED.values()))} 本')


if __name__ == '__main__':
    main()
