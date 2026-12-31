"""光の層 (EXR) に色を掛けて 1 枚の絵にする。アプリのシェーダでも同じ式を使う。

    絵 = tonemap( 地 + Σ 色 × 強さ × 層 )      … すべて線形で足す

にじみともやも層ごとに線形なので、書き出しのときに層へ焼き込める (glow_haze)。
色と強さだけが当たりごとに変わる。

    /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 grade.py EXR LOOK OUT.png
"""

import sys

import numpy as np

NG = 7


def lin(h):
    h = h.lstrip('#')
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).astype(np.float32)


def sat(c, k):
    """ペンライトと照明は画面の色より少し濃く (芯が白へ飛ぶぶんを補う)。"""
    y = float(c @ np.array([0.2126, 0.7152, 0.0722], np.float32))
    return np.clip(y + (c - y) * k, 0, None)


WHITE = lin('#F6F1E7')
COOL = np.array([0.50, 0.80, 1.22], np.float32)
GOLD = np.array([1.0, 0.48, 0.075], np.float32)
BLUE = np.array([0.10, 0.34, 1.0], np.float32)
RAINBOW = [sat(lin(h), 1.25) for h in ('#FF4D74', '#FF9A2E', '#FFDD33', '#4FDB62', '#3DB8FF', '#7F5CFF', '#F26AD6')]
IDOL = sat(lin('#6495CF'), 1.7)     # 見本の担当色 (前の素材と同じ青)
SKY = np.array([0.75, 0.88, 1.0], np.float32)

# 1 本ごとの柱の色 (10 回の見本。N5 R2 SR1 SSR1 UR1)
PILLARS10 = ['N', 'R', 'N', 'SR', 'N', 'SSR', 'N', 'R', 'UR', 'N']


def one(c):
    return [np.asarray(c, np.float32)] * NG


LOOKS = {
    'enter':   dict(pen=(one(WHITE), 0.22), beam=(one(COOL), 0.30), led=(COOL, 0.30), mon=(COOL, 0.30), base=3.6),
    'cue':     dict(pen=(one(WHITE), 0.95), beam=(one(COOL), 0.75), led=(COOL, 0.65), mon=(COOL, 0.45), base=0.65),
    'gold':    dict(pen=(one(GOLD), 1.15), beam=(one(GOLD * 0.62 + 0.36), 0.62), led=(GOLD, 1.0), mon=(GOLD, 0.6), base=0.6),
    'idol':    dict(pen=(one(IDOL), 1.5), beam=(one(IDOL * 0.55 + 0.32), 0.62), led=(IDOL * 0.8 + 0.1, 0.7), mon=(IDOL * 0.85 + 0.08, 0.95), base=0.6),
    'ur':      dict(pen=(RAINBOW, 1.35), beam=(RAINBOW, 1.25), led=(WHITE, 0.6), mon=(WHITE, 0.45), base=0.6),
    'pillars': dict(pen=(one(WHITE), 0.30), beam=(one(COOL), 0.16), led=(COOL, 0.16), mon=(COOL, 0.10), base=0.9,
                    pil=1.0, pillars=PILLARS10),
    'curtain': dict(pen=(one(WHITE), 0.0), beam=(one(WHITE), 0.0), led=(WHITE, 0.0), mon=(WHITE, 0.0), base=1.8, egg=0.50, yel=np.array([1.0, 0.47, 0.05]) * 2.6),
    'feather': dict(pen=(one(SKY), 0.25), beam=(one(np.array([0.25, 0.55, 1.2], np.float32)), 0.40), led=(SKY, 0.12), mon=(np.ones(3, np.float32), 1.3), base=1.2, egg=1.7),
}


# ---------------------------------------------------------------- にじみ・もや

def _down(a):
    h, w = a.shape[0] // 2 * 2, a.shape[1] // 2 * 2
    a = a[:h, :w]
    return (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]) * 0.25


def _blur3(a):
    k = (0.0625, 0.25, 0.375, 0.25, 0.0625)
    for ax in (0, 1):
        pad = [(0, 0)] * a.ndim
        pad[ax] = (2, 2)
        p = np.pad(a, pad, mode='edge')
        n = a.shape[ax]
        a = sum(w * (p[i:i + n] if ax == 0 else p[:, i:i + n]) for i, w in enumerate(k))
    return a


def _up(a, shape):
    h, w = shape[:2]
    y = np.clip((np.arange(h) + 0.5) * a.shape[0] / h - 0.5, 0, a.shape[0] - 1)
    x = np.clip((np.arange(w) + 0.5) * a.shape[1] / w - 0.5, 0, a.shape[1] - 1)
    y0, x0 = y.astype(int), x.astype(int)
    y1, x1 = np.minimum(y0 + 1, a.shape[0] - 1), np.minimum(x0 + 1, a.shape[1] - 1)
    fy, fx = (y - y0).astype(np.float32)[:, None], (x - x0).astype(np.float32)[None, :]
    if a.ndim == 3:
        fy, fx = fy[..., None], fx[..., None]
    return (a[y0][:, x0] * (1 - fx) + a[y0][:, x1] * fx) * (1 - fy) + (a[y1][:, x0] * (1 - fx) + a[y1][:, x1] * fx) * fy


def glow_haze(a, mist, glow=1.0):
    """層 1 つに、光のにじみと、奥ほど濃いもやを入れる (どちらも線形)。"""
    base_h = a.shape[0] / 2340
    lv, cur = [], a
    while min(cur.shape[:2]) > 8 and len(lv) < 9:
        cur = _blur3(_down(cur))
        lv.append(cur)
    # どの解像度でも同じ見た目になるよう、にじみの半径 (画素) を 2340 の高さにそろえる
    want = {1: 0.10, 2: 0.07, 3: 0.05, 4: 0.040, 5: 0.030, 6: 0.022, 7: 0.016}
    out = a * 0.84
    veil = np.zeros_like(a)
    shift = -np.log2(base_h)
    for k, w in want.items():
        i = int(round(k - shift)) - 1
        if 0 <= i < len(lv):
            u = _up(lv[i], a.shape)
            out = out + u * w * glow
            if k >= 6:
                veil += u * 0.5
    m = mist if a.ndim == 2 else mist[..., None]
    k = 0.04 + 0.42 * m           # もや: 奥のものは薄れ、代わりにまわりの光を含む
    return out * (1 - 0.55 * k) + veil * k * 0.20


def tonemap(c):
    """明るい所は色を保ちながら白へ抜ける。暗い所は会場の黒 (#15131C) へ落とす。"""
    c = np.maximum(c, 0)
    peak = c.max(-1, keepdims=True)
    t = 1 - np.exp(-1.30 * peak ** 1.32)
    hue = c / np.maximum(peak, 1e-6)
    wash = np.clip((peak - 1.6) / 9.0, 0, 1) ** 0.85 * 0.85
    out = t * (hue * (1 - wash) + wash)
    out = out + np.array([0.0030, 0.0025, 0.0048], np.float32) * (1 - t)
    s = np.where(out <= 0.0031308, out * 12.92, 1.055 * np.maximum(out, 1e-9) ** (1 / 2.4) - 0.055)
    return np.clip(s, 0, 1)


def pillar_tint(h, w, kinds, slots):
    """画面の横の位置で柱を見分けて色を決める (アプリではシェーダで同じことをする)。slots = 柱の中心 x (0..1)。"""
    n = len(kinds)
    ys = np.linspace(0, 1, h, dtype=np.float32)
    cols = np.zeros((h, n, 3), np.float32)
    core = np.zeros((h, n, 3), np.float32)
    rb = np.array(RAINBOW)
    for i, k in enumerate(kinds):
        if k in ('SSR', 'UR'):
            p = (ys * 9.0 + i * 1.7) % NG
            a = p.astype(int)
            f = (p - a)[:, None]
            f = f * f * (3 - 2 * f)
            cols[:, i] = (rb[a % NG] * (1 - f) + rb[(a + 1) % NG] * f) * 1.35
            core[:, i] = GOLD * 5.0 if k == 'UR' else cols[:, i] * 0.7 + 0.35
        else:
            c = {'N': np.array([0.46, 0.46, 0.52], np.float32), 'R': BLUE * 1.25, 'SR': GOLD * 1.15}[k]
            cols[:, i] = c
            core[:, i] = c * 0.8 + 0.12
    # 柱と柱の中ほどだけで隣の色へ移す
    x = (np.arange(w) + 0.5) / w
    f = np.interp(x, slots, np.arange(n))
    i0 = np.clip(np.floor(f).astype(int), 0, max(n - 2, 0))
    u = np.clip((f - i0 - 0.36) / 0.28, 0, 1)
    u = (u * u * (3 - 2 * u)).astype(np.float32)[None, :, None]
    i1 = np.minimum(i0 + 1, n - 1)
    return cols[:, i0] * (1 - u) + cols[:, i1] * u, core[:, i0] * (1 - u) + core[:, i1] * u


def load(path):
    import OpenImageIO as oiio
    inp = oiio.ImageInput.open(path)
    L, i = {}, 0
    while inp.seek_subimage(i, 0):
        s = inp.spec()
        px = inp.read_image(i, 0, 0, s.nchannels, oiio.FLOAT)
        for c, n in enumerate(s.channelnames):
            L[n] = px[..., c]
        i += 1
    inp.close()
    out = {}
    for n in L:
        parts = n.split('.')
        if parts[-1] in 'RGB' and len(parts) >= 2:
            key = parts[-2] if parts[-2] != 'Combined' else parts[-3]
            out.setdefault(key, {})[parts[-1]] = L[n]
        elif 'mist' in n:
            out['mist'] = L[n]
    return {k: (v if k == 'mist' else np.nan_to_num(np.stack([v['R'], v['G'], v['B']], -1))) for k, v in out.items()}


GAIN = dict(base=1.0, pen=1.0, beam=1.0, led=1.0, mon=1.0, pil=1.0, core=1.0, egg=1.0, yel=1.0)


def mix(L, look, slots=None):
    """層と見た目の設定から、線形の絵を作る。"""
    mist = np.clip(L['mist'], 0, 1)
    acc = L['base'] * look['base']
    for name in ('pen', 'beam'):
        cols, k = look[name]
        if k:
            for g in range(NG):
                acc = acc + L[f'{name}{g}'] * cols[g] * k
    for name in ('led', 'mon'):
        c, k = look[name]
        acc = acc + L[name] * c * k
    if 'pillars' in look and 'pil' in L and look['pil']:
        h, w = acc.shape[:2]
        c, k = pillar_tint(h, w, look['pillars'], slots)
        acc = acc + (L['pil'] * c + L['core'] * k) * look['pil']
    for name in ('egg', 'yel'):
        if name in L:
            acc = acc + L[name] * np.asarray(look.get(name, 0), np.float32)
    return glow_haze(acc, mist)


def finish(acc, seed=0, exposure=1.0):
    img = tonemap(acc * exposure)
    h, w = img.shape[:2]
    r = np.random.default_rng(seed)
    g = r.normal(0, 1, (h, w, 1)).astype(np.float32)
    img = img + g * 0.0055 * (1 - img.mean(-1, keepdims=True))   # 段差を隠す細かい粒
    return (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)


def save(path, u8):
    import OpenImageIO as oiio
    o = oiio.ImageOutput.create(path)
    o.open(path, oiio.ImageSpec(u8.shape[1], u8.shape[0], 3, oiio.UINT8))
    o.write_image(u8)
    o.close()


def slots_for(shot_cam, n, spacing=1.52, y=0.45, aspect=1080 / 2340):
    """柱の中心の画面での x (0..1)。カメラの設定から求める。"""
    import math
    (px, py, pz), (tx, ty, tz), vfov = shot_cam[:3]
    f = np.array([tx - px, ty - py, tz - pz], float)
    f /= np.linalg.norm(f)
    s = np.cross(f, [0, 0, 1.0])
    s /= np.linalg.norm(s)
    th = math.tan(math.radians(vfov) / 2) * aspect
    out = []
    for i in range(n):
        d = np.array([(i - (n - 1) / 2) * spacing - px, y - py, 6.0 - pz])
        out.append(0.5 + 0.5 * (d @ s) / (d @ f) / th)
    return np.array(out)


if __name__ == '__main__':
    import os
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from shots import SHOTS
    src, look, dst = sys.argv[1:4]
    sl = slots_for(SHOTS[look]['cam'], SHOTS[look].get('pillars', 1))
    save(dst, finish(mix(load(src), LOOKS[look], sl)))
