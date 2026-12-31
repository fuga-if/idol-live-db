"""カメラの位置と、静止画 8 枚の設定。cam = (位置, 見る所, 縦の画角, ピントの距離, 絞り)。"""

SHOTS = {
    'enter':   dict(cam=((-4.6, -37.5, 3.0), (0.6, 0, 7.0), 78, 24, 1.6), screen='idle'),
    'cue':     dict(cam=((0.0, -27.5, 4.3), (0, 0, 7.7), 80, 24, 1.8), screen='idle'),
    'gold':    dict(cam=((0.0, -22.5, 4.2), (0, 2, 8.0), 80, 20, 1.8), screen='idle'),
    'idol':    dict(cam=((-2.4, -21.0, 4.4), (0, 2, 8.9), 80, 20, 1.8), screen='rays'),
    'ur':      dict(cam=((3.8, -35.0, 7.6), (0, -4, 5.6), 78, 26, 2.0), screen='idle'),
    'pillars': dict(cam=((0.0, -20.5, 3.9), (0, 0, 7.6), 80, 21, 2.0), screen='idle', groups=['pil', 'core'], pillars=10),
    'curtain': dict(cam=((0.0, -18.5, 3.9), (0, 0, 8.0), 80, 18, 1.8), screen='idle', groups=['egg', 'yel'], curtain=5.4),
    'feather': dict(cam=((0.0, -18.0, 4.2), (0, 2, 9.4), 80, 18, 1.6), screen='sky', groups=['egg'], feathers=True),
    'anim':    dict(screen='rays', second='idle', groups=['idle', 'pil', 'core'], pillars=10),
}

# 動きの確認用。(秒, 位置, 見る所, 画角)
PATH = [
    (0.0, (-6.0, -41.0, 2.7), (1.6, 0, 6.2), 78),
    (1.0, (0.0, -29.5, 4.4), (0, 0, 7.6), 80),
    (1.8, (0.0, -29.0, 4.4), (0, 0, 7.6), 80),
    (2.25, (0.0, -25.5, 4.3), (0, 1, 7.8), 80),
    (2.65, (0.0, -25.2, 4.3), (0, 1, 7.8), 80),
    (3.1, (0.0, -22.0, 4.2), (0, 2, 8.0), 80),
    (3.5, (0.0, -21.7, 4.2), (0, 2, 8.0), 80),
]
CUT = 3.9    # プチュンの後はカメラを切り替える
PATH2 = [
    (3.9, (3.8, -35.0, 7.6), (0, -4, 5.6), 78),
    (4.5, (3.0, -33.0, 7.3), (0, -3, 6.0), 78),
    (5.5, (-2.4, -21.0, 4.4), (0, 2, 8.9), 80),
    (6.2, (-2.0, -20.7, 4.4), (0, 2, 8.9), 80),
    (6.9, (0.0, -20.5, 3.9), (0, 0, 7.6), 80),
    (9.0, (0.0, -20.1, 3.9), (0, 0, 7.6), 80),
]


def camera_at(t, keys=None):
    keys = keys or (PATH if t < CUT else PATH2)
    a, b = keys[0], keys[-1]
    if t <= a[0]:
        k, u = (a, a), 0.0
    elif t >= b[0]:
        k, u = (b, b), 0.0
    else:
        for p, q in zip(keys, keys[1:]):
            if p[0] <= t <= q[0]:
                k, u = (p, q), (t - p[0]) / (q[0] - p[0])
                break
    u = u * u * (3 - 2 * u)
    mix = lambda x, y: tuple(i + (j - i) * u for i, j in zip(x, y))
    return mix(k[0][1], k[1][1]), mix(k[0][2], k[1][2]), k[0][3] + (k[1][3] - k[0][3]) * u, 20, 2.0


# ---------------------------------------------------------------- 本番の書き出し (--seq)
#
# 色と柱の立ち上がりは後で掛けるので、カメラの動きが違うものだけを描き分ける。
#   tour    会場を回る (0-1.0 秒)
#   wait    開演待ち。1.6 秒でつながる繰り返し
#   run     タップから柱まで、プチュンなし (白・金・虹、10 回・1 回、アイドルの色の場面も同じ絵で足りる)
#   burst   プチュンのあと、虹からそのまま柱へ (10 回と、1 回でアイドルでないとき)
#   burst1  プチュンのあと、虹 → アイドルの色 → 柱 (1 回でアイドルのとき)
# 客の揺れは 0.8 秒で 1 往復 (曲の 2 拍)。

FPS, BEAT, LOOP = 30, 1.25, 1.6
RUN = PATH[:-1] + [
    (3.5, (0.0, -21.7, 4.2), (0, 2, 8.0), 80),
    (4.9, (0.0, -20.5, 3.9), (0, 0, 7.6), 80),
    (8.5, (0.0, -20.1, 3.9), (0, 0, 7.6), 80),
]


def _burst_time():
    """決まった動画の寄り方 (はじめゆっくり・途中 2〜3 倍・最後ゆっくり) を、なめらかにつないだもの。"""
    import numpy as np
    step = np.array([1] * 12 + [2] * 18 + [3] * 7 + [2] * 10 + [1] * 80, float)
    k = np.exp(-0.5 * (np.arange(-9, 10) / 3.5) ** 2)
    step = np.convolve(np.pad(step, 9, mode='edge'), k / k.sum(), 'valid')
    return CUT + np.concatenate([[0], np.cumsum(step)]) / FPS


_BURST = _burst_time()


def _wait_smoke(t):
    import math
    return 1.0 + LOOP / (2 * math.pi) * math.sin(2 * math.pi * (t - 1.0) / LOOP)


# 名前: (コマ数, カメラ(i), 客の時刻(i), 煙の時刻(i), 柱の本数)
SEQS = {
    'tour': (30, lambda i: camera_at(i / FPS), lambda i: i / FPS, lambda i: i / FPS, ()),
    'wait': (48, lambda i: camera_at(1.0), lambda i: 1.0 + i / FPS, lambda i: _wait_smoke(1.0 + i / FPS), ()),
    'run': (225, lambda i: camera_at(1.0 + i / FPS, RUN), lambda i: 1.0 + i / FPS, lambda i: 1.0 + i / FPS, (10, 1)),
    'burst': (105, lambda i: camera_at(float(_BURST[i]), PATH2), lambda i: 4.9 + i / FPS, lambda i: 4.9 + i / FPS, (10, 1)),
    'burst1': (150, lambda i: camera_at(CUT + i / FPS, PATH2), lambda i: 4.9 + i / FPS, lambda i: 4.9 + i / FPS, (1,)),
}
