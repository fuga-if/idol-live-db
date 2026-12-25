"""吊りモニターに映す絵 (numpy で描く。線形の明るさ)。"""

import numpy as np

W, H = 1920, 1080
_y, _x = np.mgrid[0:H, 0:W].astype(np.float32)
X = (_x + 0.5 - W / 2) / H          # -0.889..0.889
Y = (H / 2 - _y - 0.5) / H          # -0.5..0.5 (上が正)


def _smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _curve(pts, n=14, closed=False):
    """点を通るなめらかな曲線 (Catmull-Rom)。"""
    P = np.array(pts, np.float32)
    k = len(P)
    out = []
    for i in range(k if closed else k - 1):
        q = [P[(i + j) % k] if closed else P[min(max(i + j, 0), k - 1)] for j in (-1, 0, 1, 2)]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * q[1] + (q[2] - q[0]) * t + (2 * q[0] - 5 * q[1] + 4 * q[2] - q[3]) * t * t
                              + (3 * q[1] - q[0] - 3 * q[2] + q[3]) * t ** 3))
    if not closed:
        out.append(P[-1])
    return np.array(out)


def _stroke(x, y, pts):
    """太さの変わる線 (x, y, 半径)。距離を返す。"""
    c = _curve(pts)
    d = np.full_like(x, 9.0)
    for (ax, ay, ra), (bx, by, rb) in zip(c, c[1:]):
        dx, dy = bx - ax, by - ay
        t = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
        d = np.minimum(d, np.hypot(x - ax - t * dx, y - ay - t * dy) - (ra + (rb - ra) * t))
    return d


def _fill(x, y, pts):
    """閉じた曲線の内側。距離 (内側は負) を返す。"""
    c = _curve(pts, 10, True)
    d = np.full_like(x, 9.0)
    inside = np.zeros(x.shape, bool)
    for (ax, ay), (bx, by) in zip(c, np.roll(c, -1, 0)):
        dx, dy = bx - ax, by - ay
        t = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
        d = np.minimum(d, np.hypot(x - ax - t * dx, y - ay - t * dy))
        if ay != by:
            inside ^= ((ay > y) != (by > y)) & (x < dx * (y - ay) / dy + ax)
    return np.where(inside, -d, d)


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


def silhouette():
    """片手を上げ、片手を腰に当てた人の影。髪型も服も手がかりにならない形にする。"""
    w, h = 1280, 720
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x, y = (xx + 0.5 - w / 2) / h, (h / 2 - yy - 0.5) / h + 0.03
    ang, rad = np.arctan2(y + 0.02, x), np.hypot(x, y + 0.02)
    rays = _smooth(0.35, 0.95, 0.5 + 0.5 * np.cos(ang * 18 + 0.4))
    bg = 0.10 + 1.15 * np.exp(-(rad / 0.34) ** 2) + 0.42 * rays * np.exp(-rad * 1.0)
    hair = [(0.010, 0.350), (0.052, 0.338), (0.084, 0.304), (0.094, 0.258), (0.089, 0.212), (0.080, 0.176), (0.066, 0.158),
            (0.030, 0.150), (-0.030, 0.150), (-0.064, 0.156), (-0.079, 0.174), (-0.090, 0.210), (-0.096, 0.256), (-0.084, 0.308),
            (-0.046, 0.340), (-0.014, 0.344)]
    right = [(0.034, 0.150), (0.034, 0.105), (0.044, 0.080), (0.084, 0.062), (0.132, 0.046), (0.158, 0.014), (0.152, -0.050),
             (0.138, -0.120), (0.124, -0.190), (0.117, -0.250), (0.120, -0.320), (0.128, -0.390), (0.133, -0.470), (0.136, -0.560)]
    body = right + [(-px, py) for px, py in reversed(right)]
    d = np.minimum(_fill(x, y, hair), _fill(x, y, body))
    d = np.minimum(d, (np.hypot(x / 0.064, (y - 0.222) / 0.100) - 1) * 0.064)
    d = np.minimum(d, _stroke(x, y, [(-0.112, 0.008, 0.038), (-0.165, 0.022, 0.036), (-0.222, 0.062, 0.031), (-0.243, 0.118, 0.028),
                                     (-0.236, 0.190, 0.024), (-0.222, 0.262, 0.0155), (-0.217, 0.292, 0.0195), (-0.214, 0.314, 0.017)]))
    d = np.minimum(d, _stroke(x, y, [(-0.206, 0.312, 0.0075), (-0.201, 0.345, 0.0068), (-0.197, 0.382, 0.0048)]))
    d = np.minimum(d, _stroke(x, y, [(0.112, 0.008, 0.038), (0.160, -0.030, 0.035), (0.210, -0.090, 0.030), (0.238, -0.142, 0.027),
                                     (0.212, -0.190, 0.026), (0.168, -0.226, 0.020), (0.142, -0.244, 0.0175), (0.110, -0.262, 0.019)]))
    a = _smooth(-0.0016, 0.0016, d)
    rim = np.exp(-np.maximum(d, 0) / 0.010) * 0.6
    img = (bg + rim) * a + 0.004 * (1 - a)
    return (img * np.where(np.minimum(xx % 106.67, yy % 90) < 1.0, 0.75, 1.0)).astype(np.float32)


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
