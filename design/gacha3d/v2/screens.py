"""吊りモニターに映す絵 (numpy で描く。線形の明るさ)。"""

import numpy as np

W, H = 1920, 1080
_y, _x = np.mgrid[0:H, 0:W].astype(np.float32)
X = (_x + 0.5 - W / 2) / H          # -0.889..0.889
Y = (H / 2 - _y - 0.5) / H          # -0.5..0.5 (上が正)


def _smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _fbm(x, y, seed, octaves=6):
    r = np.random.default_rng(seed)
    out, amp = np.zeros_like(x), 0.5
    for _ in range(octaves):
        g = r.random((257, 257)).astype(np.float32)
        xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
        fx, fy = x - xi, y - yi
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        q = lambda i, j: g[(yi + j) % 257, (xi + i) % 257]
        out += amp * ((q(0, 0) * (1 - fx) + q(1, 0) * fx) * (1 - fy) + (q(0, 1) * (1 - fx) + q(1, 1) * fx) * fy)
        amp *= 0.5
        x, y = x * 2.03 + 17.1, y * 2.03 + 5.7
    return out


def _panels(img):
    """LED パネルの継ぎ目。"""
    s = np.minimum(np.abs((_x % 160) - 0), np.abs((_y % 135) - 0))
    k = np.where(s < 1.5, 0.72, 1.0)
    return img * (k if img.ndim == 2 else k[..., None])


def idle():
    """開演前・演出中の模様: 下の中央から開く光の扇と細い弧。"""
    ang = np.arctan2(Y + 0.62, X)
    rad = np.hypot(X, Y + 0.62)
    fan = 0.5 + 0.5 * np.cos(ang * 26)
    img = 0.05 + 0.55 * _smooth(0.62, 0.98, fan) * np.exp(-rad * 1.1)
    for r in (0.34, 0.52, 0.70, 0.88, 1.06):
        img += 0.75 * np.exp(-((rad - r) / 0.006) ** 2) + 0.22 * np.exp(-((rad - r) / 0.03) ** 2)
    img *= 0.35 + 0.65 * np.exp(-(X / 0.75) ** 2)
    return _panels(img.astype(np.float32))


def rays():
    """アイドルが当たったときの模様: 中央から開く光の筋。人の影は出さない。色はその子の色を掛ける。"""
    ang, rad = np.arctan2(Y, X), np.hypot(X, Y)
    k = _smooth(0.35, 0.95, 0.5 + 0.5 * np.cos(ang * 18 + 0.4))
    k = 0.45 + (k - 0.45) * _smooth(0.02, 0.16, rad)     # 中心は筋をほどいて光の玉にする
    img = 0.10 + 1.15 * np.exp(-(rad / 0.34) ** 2) + 0.42 * k * np.exp(-rad * 1.0)
    return _panels(img.astype(np.float32))


def sky():
    """青空と雲。ここだけ色つき (線形)。"""
    v = np.clip(Y + 0.5, 0, 1)[..., None]
    img = (np.array([0.42, 0.68, 1.0]) * (1 - v) + np.array([0.045, 0.21, 0.78]) * v) * 0.95
    persp = 1.0 / (0.25 + 0.9 * v[..., 0])
    n = _fbm(X * 3.2 * persp + 40, Y * 6.5 * persp + 40, 5)
    n2 = _fbm(X * 3.2 * persp + 40.12, Y * 6.5 * persp + 40.3, 5)
    c = _smooth(0.47, 0.72, n)
    lit = np.clip(0.78 + (n - n2) * 2.4, 0.45, 1.25)[..., None]
    img = img * (1 - c[..., None]) + lit * np.array([1.0, 1.0, 1.02]) * c[..., None]
    return _panels(img.astype(np.float32))
