"""動きの確認用の動画: 連番の EXR に、時間で変わる色と強さを掛けて PNG にする。

光の色・強さ・プチュン・柱の立ち上がりは、すべてここ (アプリならシェーダ) で付ける。3D の描き直しは要らない。

    python3.13 animatic.py EXR_DIR PNG_DIR [何番目 何分割]
    python3.13 animatic.py --puchun 秒 線の秒 PNG_DIR OUT_DIR    # できた連番の、プチュンの長さだけを変える
"""

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grade import LOOKS, PILLARS10, WHITE, finish, load, mix, save, slots_for  # noqa: E402
from shots import CUT, camera_at  # noqa: E402

FPS = 30
# 会場を回る 0-1.0 / 開演の合図 1.0-1.8 / 寄る 1.8・2.65 (金へ)・3 回目は途中で切れる /
# プチュン 3.5-3.9 / 虹の当たり 3.9 / アイドル 4.8 / 柱 6.4
PUCHUN = 3.5
KEYS = [(0.0, 'enter'), (0.9, 'enter'), (1.3, 'cue'), (2.65, 'cue'), (2.85, 'gold'), (99, 'gold')]
KEYS2 = [(3.9, 'ur'), (4.8, 'ur'), (5.2, 'idol'), (6.4, 'idol'), (6.8, 'pillars'), (99, 'pillars')]


def ease(u):
    u = float(np.clip(u, 0, 1))
    return u * u * (3 - 2 * u)


def blend(a, b, u):
    """2 つの見た目の間。層はそのまま、掛ける色だけを混ぜる。"""
    A, B = LOOKS[a], LOOKS[b]
    out = {'base': A['base'] * (1 - u) + B['base'] * u}
    for k in ('pen', 'beam', 'led', 'mon'):
        (ca, sa), (cb, sb) = A[k], B[k]
        if k in ('pen', 'beam'):
            out[k] = ([np.asarray(x) * sa * (1 - u) + np.asarray(y) * sb * u for x, y in zip(ca, cb)], 1.0)
        else:
            out[k] = (np.asarray(ca) * sa * (1 - u) + np.asarray(cb) * sb * u, 1.0)
    return out


def look_at(t):
    keys = KEYS if t < CUT else KEYS2
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t0 <= t < t1:
            L = blend(a, b, ease((t - t0) / (t1 - t0)) if a != b else 0.0)
            break
    sil = ease((t - 4.8) / 0.4) * ease((6.7 - t) / 0.3)
    for hit in (1.8, 2.65, CUT):          # 寄る瞬間に明かりがふくらむ
        if hit <= t < hit + 0.5:
            g = 1 + 0.7 * (1 - (t - hit) / 0.5) ** 2
            for n in ('pen', 'beam', 'led'):
                L[n] = (L[n][0], L[n][1] * g)
    rise = float(np.clip((t - 6.4) / 0.72, 0, 1))
    L['pil'], L['pillars'] = float(rise > 0), PILLARS10
    return L, sil, 1 - (1 - rise) ** 3


def puchun(h, w, u):
    """黒い画面に白い横線。縮んで消える。"""
    y = np.abs((np.arange(h) + 0.5) / h - 0.44)[:, None]
    x = np.abs((np.arange(w) + 0.5) / w - 0.5)[None]
    th, ln = 0.0022 * (1 - u) + 0.0006, 0.5 * (1 - u) ** 0.6
    line = np.exp(-(y / th) ** 2) * 6 + np.exp(-y / 0.012) * 0.35
    return ((line * np.clip((ln - x) / 0.02, 0, 1) * (1 - u) ** 0.5)[..., None] * WHITE).astype(np.float32)


def retime(length, line, src, dst):
    """プチュンを length 秒にする。はじめの line 秒で線が縮んで消え、残りは真っ暗。会場の描き直しは要らない。"""
    import shutil
    os.makedirs(dst, exist_ok=True)
    a, b, k = round(PUCHUN * FPS), round(CUT * FPS), round(length * FPS)     # 切れる前の数, 当たりの前の数, 新しい長さ
    names = sorted(f for f in os.listdir(src) if f.endswith('.png'))
    import OpenImageIO as oiio
    spec = oiio.ImageBuf(os.path.join(src, names[0])).spec()
    w, h = spec.width, spec.height
    for i in range(k):
        u = min(1.0, i / FPS / line)
        save(os.path.join(dst, f'{a + i + 1:04d}.png'), finish(puchun(h, w, u), a + i + 1))
    for i, f in enumerate(names):
        if i < a or i >= b:
            shutil.copyfile(os.path.join(src, f), os.path.join(dst, f'{i + 1 + (k - (b - a) if i >= b else 0):04d}.png'))


def main():
    src, dst = sys.argv[1:3]
    part, parts = (int(v) for v in sys.argv[3:5]) if len(sys.argv) > 3 else (0, 1)
    os.makedirs(dst, exist_ok=True)
    for i, f in enumerate(sorted(f for f in os.listdir(src) if f.endswith('.exr'))):
        if i % parts != part:
            continue
        n = int(f[1:5])
        t = (n - 1) / FPS
        L = load(os.path.join(src, f))
        h, w = L['base'].shape[:2]
        if PUCHUN <= t < CUT - 1e-6:
            acc = puchun(h, w, (t - PUCHUN) / (CUT - PUCHUN))
        else:
            look, sil, rise = look_at(t)
            L['mon'] = L['mon'] * sil + L['idle'] * (1 - sil)
            if look['pil']:               # 柱は床から立ち上がる
                top = 0.70 - 0.80 * rise
                edge = np.clip(((np.arange(h) + 0.5) / h - top) / 0.10, 0, 1).astype(np.float32)[:, None, None]
                L['pil'], L['core'] = L['pil'] * edge, L['core'] * edge
            acc = mix(L, look, slots_for(camera_at(t), len(PILLARS10)))
        save(os.path.join(dst, f'{n:04d}.png'), finish(acc, n))


if __name__ == '__main__':
    if sys.argv[1] == '--puchun':
        retime(float(sys.argv[2]), float(sys.argv[3]), *sys.argv[4:6])
    else:
        main()
