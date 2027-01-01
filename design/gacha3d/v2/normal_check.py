"""大当たりでない場合 (金で終わる 10 回) の見本。描いてある連番に別の色を掛けるだけで、3D は描き直さない。

    python3.13 normal_check.py EXR_DIR PNG_DIR [何番目 何分割]
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from animatic import blend, ease  # noqa: E402
from grade import finish, load, mix, save, slots_for  # noqa: E402
from shots import camera_at  # noqa: E402

FPS, GOLD, PIL, END = 30, 3.4, 4.28, 6.8        # 金に変わる / 柱 / 終わり
COLORS = ['N', 'R', 'N', 'N', 'R', 'N', 'SR', 'N', 'R', 'N']


def look(t):
    if t < 0.9:
        L = blend('enter', 'enter', 0)
    elif t < 1.3:
        L = blend('enter', 'cue', ease((t - 0.9) / 0.4))
    elif t < GOLD - 0.1:
        L = blend('cue', 'cue', 0)
    elif t < PIL:
        L = blend('cue', 'gold', ease((t - GOLD + 0.1) / 0.18))
    else:
        L = blend('gold', 'pillars', ease((t - PIL) / 0.4))
    for hit, g in ((1.8, 0.7), (2.65, 0.7), (GOLD, 0.9)):
        if hit <= t < hit + 0.5:
            for n in ('pen', 'beam', 'led'):
                L[n] = (L[n][0], L[n][1] * (1 + g * (1 - (t - hit) / 0.5) ** 2))
    rise = float(np.clip((t - PIL) / 0.72, 0, 1))
    L['pil'], L['pillars'] = float(rise > 0), COLORS
    return L, 1 - (1 - rise) ** 3


src, dst = sys.argv[1:3]
part, parts = (int(v) for v in sys.argv[3:5]) if len(sys.argv) > 3 else (0, 1)
os.makedirs(dst, exist_ok=True)
for i in range(part, round(END * FPS), parts):
    t = i / FPS
    n = min(i + 1, 105) if t < PIL else min(193 + i - round(PIL * FPS), 240)
    L = load(os.path.join(src, f'a{n:04d}.exr'))
    L['mon'] = L['idle']
    lk, rise = look(t)
    if lk['pil']:
        h = L['base'].shape[0]
        e = np.clip(((np.arange(h) + 0.5) / h - (0.70 - 0.80 * rise)) / 0.10, 0, 1).astype(np.float32)[:, None, None]
        L['pil'], L['core'] = L['pil'] * e, L['core'] * e
    save(os.path.join(dst, f'{i + 1:04d}.png'), finish(mix(L, lk, slots_for(camera_at((n - 1) / FPS), 10)), i + 1))
