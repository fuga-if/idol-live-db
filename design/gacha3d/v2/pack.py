"""本番の連番 (EXR) を、アプリに入れる動画に詰める。色は焼き込まず、アプリのシェーダが掛ける。

    python3.13 pack.py EXR_DIR OUT_DIR run burst burst1 tour wait still
    python3.13 pack.py --check EXR_DIR OUT_DIR run 番号 look      # 動画から組み直した絵と、元の絵の差

動画は H.265 の 8bit。ファイル名の頭に gacha_ が付く。1 コマの Y (明るさ)・U・V (色差、縦横半分) に、別々の白黒の層を入れる。

  <名前>_a.mp4   Y=ペンライト      U=照明          V=舞台の光る線 + 0.65 × モニター
  <名前>_b.mp4   Y=地の明かり      U・V=虹の色合い (赤み・青み)
  <名前>_p10.mp4 Y=柱 10 本        U=柱の芯        V=空き
  <名前>_p1.mp4  Y=柱 1 本         U=柱の芯        V=空き

柱の動画は、柱が立ち始めるコマから始まる (PILLAR_FROM)。
1 枚ずつの場面の背景は動かない絵 1 枚なので、gacha_still.mp4 の 4 コマに分けて入れる。

  1 コマ目  上の a と同じ (V はモニターを含まない)     2 コマ目  上の b と同じ
  3 コマ目  Y=モニター   U・V=ペンライトの揺れ (7 組の位相。0.5 が真ん中)
  4 コマ目  Y=空き       U・V=照明の揺れ
"""

import os
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grade import NG, RAINBOW, glow_haze, load  # noqa: E402
from shots import SEQS  # noqa: E402

K, TOP = 24.0, 12.0      # TOP より明るい所はどのみち白へ飛ぶ
SPAN = np.log2(1 + K * TOP)
SCREEN_MON = 0.65        # V の中の、モニターの重み
LUM = np.array([0.2126, 0.7152, 0.0722], np.float32)
PILLAR_FROM = {'run': 98, 'burst': 26, 'burst1': 74}
PILLARS = {'run': (10, 1), 'burst': (10, 1), 'burst1': (1,)}
FPS, PRESET, CRF = 30, 'medium', dict(a=26, b=30, p=26)
BASE_TINT = np.array([0.850, 0.639, 1.503], np.float32)      # 地の明かりは色がほぼ一定なので、白黒にして色を掛け戻す


def _hue_sum():
    """虹の色合い (赤・青の割合) から、その色の R+G+B を戻す式の係数。色ごとに明るさが違うため。"""
    c = np.array(RAINBOW)
    t = c.sum(1)
    r, b = c[:, 0] / t, c[:, 2] / t
    return np.linalg.lstsq(np.stack([np.ones(NG), r, b, r * r, b * b, r * b], 1), t, rcond=None)[0].astype(np.float32)


HUE_SUM = _hue_sum()



def encode(x):
    """暗い所に階調を寄せて 0..1 にする。"""
    return np.clip(np.log2(1 + K * np.maximum(x, 0)) / SPAN, 0, 1)


def decode(v):
    return (2.0 ** (v * SPAN) - 1) / K


def byte(v):
    """動画の決まり (16..235) に収める。"""
    return np.clip(16 + v * 219 + 0.5, 16, 235).astype(np.uint8)


def half(a):
    h, w = a.shape[0] // 2 * 2, a.shape[1] // 2 * 2
    a = a[:h, :w]
    return (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]) * 0.25


def even(a):
    """横 1209 は奇数なので、右端を 1 画素だけ写して 1210 にする。"""
    return np.pad(a, ((0, a.shape[0] % 2), (0, a.shape[1] % 2)), mode='edge')


def layers(L, screen_mon=SCREEN_MON):
    """1 コマの層を、にじみともやを焼き込んだ白黒 (と虹の色合い) にする。"""
    mist = np.clip(L['mist'], 0, 1)
    g = lambda a: glow_haze(a, mist)
    pens, beams = [L[f'pen{i}'].mean(-1) for i in range(NG)], [L[f'beam{i}'].mean(-1) for i in range(NG)]
    out = {'pen': g(sum(pens)), 'beam': g(sum(beams)), 'base': g(L['base'].mean(-1)),
           'screen': g(L['led'].mean(-1) + screen_mon * L['idle' if 'idle' in L else 'mon'].mean(-1))}
    # 虹の色合い: 赤と青が全体に占める割合。暗い所は動画が重くなるだけなので、まわりの平均へ寄せる
    rgb = g(sum((L[f'pen{i}'] + L[f'beam{i}']) * RAINBOW[i] for i in range(NG)))
    hs = [half(even(rgb[..., c])) for c in range(3)]
    tot = np.maximum(sum(hs), 1e-6)
    w = np.clip(tot / 0.04, 0, 1)
    out['hue'] = [1 / 3 + (hs[c] / tot - 1 / 3) * w for c in (0, 2)]
    for n in (10, 1):
        if f'pil{n}' in L:
            out[f'pil{n}'], out[f'core{n}'] = g(L[f'pil{n}'].mean(-1)), g(L[f'core{n}'].mean(-1))
    return out


def planes(o):
    e = lambda k: encode(even(o[k]))
    eh = lambda k: encode(half(even(o[k])))
    out = {'a': (e('pen'), eh('beam'), eh('screen')), 'b': (e('base'), *o['hue'])}
    for n in (10, 1):
        if f'pil{n}' in o:
            out[f'p{n}'] = (e(f'pil{n}'), eh(f'core{n}'), np.zeros_like(eh(f'core{n}')))
    return {k: [byte(p) for p in v] for k, v in out.items()}


def _job(a):
    src, raw = a
    if not os.path.exists(raw):
        p = planes(layers(load(src)))
        np.savez(raw + '.part.npz', **{f'{k}{i}': v for k, ps in p.items() for i, v in enumerate(ps)})
        os.rename(raw + '.part.npz', raw)
    return raw


def still_planes(L):
    """動かない背景 1 枚を 4 コマに分ける。"""
    o = layers(L, 0.0)
    p = planes(o)
    mist = np.clip(L['mist'], 0, 1)
    sway = {}
    for n in ('pen', 'beam'):
        g = [half(even(glow_haze(L[f'{n}{i}'].mean(-1), mist))) for i in range(NG)]
        tot = np.maximum(sum(g), 1e-4)
        sway[n] = [byte(0.5 + 0.5 * sum(f(4 * np.pi * i / NG) * x for i, x in enumerate(g)) / tot) for f in (np.cos, np.sin)]
    mon = byte(encode(even(glow_haze(L['mon'].mean(-1), mist))))
    return [p['a'], p['b'], [mon, *sway['pen']], [np.full_like(mon, 16), *sway['beam']]]


def pack_still(src, dst):
    frames = still_planes(load(src))
    h, w = frames[0][0].shape
    out = os.path.join(dst, 'gacha_still.mp4')
    p = writer(out, w, h, 16)
    for f in frames:
        for a in f:
            p.stdin.write(a.tobytes())
    p.stdin.close()
    p.wait()
    print(f'still: {w}x{h} {os.path.getsize(out) / 1024:.0f} KB', flush=True)


def writer(path, w, h, crf):
    return subprocess.Popen(
        ['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'yuv420p', '-s', f'{w}x{h}', '-r', str(FPS), '-i', '-',
         '-c:v', 'libx265', '-preset', PRESET, '-crf', str(crf), '-tag:v', 'hvc1', '-pix_fmt', 'yuv420p', '-color_range', 'tv',
         '-x265-params', 'log-level=error:pools=3:keyint=30:bframes=3:open-gop=0', '-movflags', '+faststart', '-an', path],
        stdin=subprocess.PIPE)


def raws(src, dst, name, n):
    os.makedirs(os.path.join(dst, 'raw'), exist_ok=True)
    return [(os.path.join(src, f'{name}_{i:04d}.exr'), os.path.join(dst, 'raw', f'{name}_{i:04d}.npz')) for i in range(n)]


def prepare(src, dst, name, n):
    """層をならした途中の絵を作っておく (あるものは飛ばす)。圧縮だけのやり直しを速くするため。"""
    with ProcessPoolExecutor(3) as ex:
        list(ex.map(_job, raws(src, dst, name, n)))


def pack(src, dst, name, kind, n, crf):
    out = os.path.join(dst, f'gacha_{name}_{kind}.mp4')
    p = writer(out, 1210, 2620, crf)
    for i, (_, raw) in enumerate(raws(src, dst, name, n)):
        if kind[0] == 'p' and i < PILLAR_FROM[name]:
            continue
        z = np.load(raw)
        for c in range(3):
            p.stdin.write(z[f'{kind}{c}'].tobytes())
    p.stdin.close()
    p.wait()
    print(f'{name}_{kind}: {os.path.getsize(out) / 1024:.0f} KB (crf {crf})', flush=True)


def check(src, dst, name, i, look, png=None):
    """動画から組み直した絵と、層をそのまま重ねた絵の差 (0..255)。"""
    from grade import LOOKS, mix, save, tonemap
    raw = {}
    for k in 'ab':
        d = subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(max(0, i / FPS - 0.01)), '-i', os.path.join(dst, f'gacha_{name}_{k}.mp4'), '-frames:v', '1',
                            '-f', 'rawvideo', '-pix_fmt', 'yuv420p', '-'], capture_output=True).stdout
        a = (np.frombuffer(d, np.uint8).astype(np.float32) - 16) / 219
        n, m = 1210 * 2620, 605 * 1310
        raw[k] = a[:n].reshape(2620, 1210)[:, :1209], *[np.kron(a[n + m * j:n + m * (j + 1)].reshape(1310, 605), np.ones((2, 2)))[:, :1209]
                                                       for j in (0, 1)]
    L = load(os.path.join(src, f'{name}_{i:04d}.exr'))
    L['mon'] = L['idle']
    ref = tonemap(mix(L, LOOKS[look]))
    lk = LOOKS[look]
    pen, beam, scr = (np.maximum(decode(x), 0)[..., None] for x in raw['a'])
    r, b = raw['b'][1], raw['b'][2]
    total = np.clip(np.stack([np.ones_like(r), r, b, r * r, b * b, r * b], -1) @ HUE_SUM, 0.7, 1.95)
    hue = np.stack([r, 1 - r - b, b], -1) * total[..., None]
    acc = np.maximum(decode(raw['b'][0]), 0)[..., None] * BASE_TINT * lk['base']
    if look == 'ur':
        acc = acc + (pen * lk['pen'][1] + beam * lk['beam'][1]) * np.maximum(hue, 0)
    else:
        acc = acc + pen * lk['pen'][0][0] * lk['pen'][1] + beam * lk['beam'][0][0] * lk['beam'][1]
    acc = acc + scr * lk['led'][0] * lk['led'][1]
    got = tonemap(acc)
    e = np.abs(got - ref) * 255
    print(f'{name} {i} {look}: 平均 {e.mean():.2f} 99% {np.percentile(e, 99):.1f} / 255', flush=True)
    if png:
        save(png, (np.hstack([ref, got]) * 255 + 0.5).astype(np.uint8))


if __name__ == '__main__':
    if sys.argv[1] == '--check':
        check(sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5]), sys.argv[6], *sys.argv[7:8])
    else:
        src_, dst_ = sys.argv[1:3]
        for a in sys.argv[3:]:
            nm, *o = a.split(':')
            if nm == 'still':
                pack_still(os.path.join(src_, 'idol.exr'), dst_)
                continue
            cnt = int(o[0]) if o and o[0] else SEQS[nm][0]
            prepare(src_, dst_, nm, cnt)
            for kd in ['a', 'b'] + [f'p{k}' for k in PILLARS.get(nm, ())]:
                if kd[0] != 'p' or cnt > PILLAR_FROM[nm]:
                    pack(src_, dst_, nm, kd, cnt, CRF[kd[0]])
