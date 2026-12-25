"""アプリに入れる形 (色用のマスク) を試しに書き出して、容量を測る。

光の層を 1 つずつ、にじみともやを焼き込んだ白黒の絵にし、4 層を 2×2 に並べて 1 本の動画にする。
虹 (1 本ずつ違う色) だけは白黒 1 枚では表せないので、色つきの層を別に持つ。

  mask.mp4     左上=ペンライト 右上=照明 左下=舞台の光る線 右下=モニター (白黒)
  pillar.mp4   左=柱 右=芯 (白黒。柱の場面だけ)
  base.mp4     地の明かり (色つき)
  rainbow.mp4  虹のペンライトと照明 (色つき)

    アプリ側: 層 = decode(画素)、 絵 = tonemap( 地 + Σ 色 × 強さ × 層 )

    python3.13 pack.py EXR_DIR OUT_DIR
"""

import os
import subprocess
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grade import NG, RAINBOW, glow_haze, load  # noqa: E402

K = 24.0
TOP = 12.0      # これより明るい所はどのみち白へ飛ぶ


def encode(x):
    """暗い所に階調を寄せて 8bit にする。"""
    return np.clip(np.log2(1 + K * np.maximum(x, 0)) / np.log2(1 + K * TOP), 0, 1)


def decode(v):
    return (2.0 ** (v * np.log2(1 + K * TOP)) - 1) / K


def writer(path, w, h, fps=30):
    return subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{w}x{h}', '-r', str(fps),
                             '-i', '-', '-c:v', 'libx265', '-preset', 'medium', '-crf', '24', '-tag:v', 'hvc1',
                             '-pix_fmt', 'yuv420p', path], stdin=subprocess.PIPE)


def main():
    src, dst = sys.argv[1:3]
    os.makedirs(dst, exist_ok=True)
    out, worst = {}, 0.0
    files = sorted(f for f in os.listdir(src) if f.endswith('.exr'))
    for f in files:
        L = load(os.path.join(src, f))
        mist = np.clip(L['mist'], 0, 1)
        mono = lambda *n: encode(glow_haze(sum(L[k].mean(-1) for k in n), mist))
        pen = mono(*[f'pen{i}' for i in range(NG)])
        fr = {
            'mask': np.vstack([np.hstack([pen, mono(*[f'beam{i}' for i in range(NG)])]), np.hstack([mono('led'), mono('mon')])]),
            'base': encode(glow_haze(L['base'], mist)),
            'rainbow': encode(glow_haze(sum((L[f'pen{i}'] + L[f'beam{i}']) * RAINBOW[i] for i in range(NG)), mist)),
        }
        if 'pil' in L:
            fr['pillar'] = np.hstack([mono('pil'), mono('core')])
        q = np.round(pen * 255) / 255
        worst = max(worst, float(np.abs(decode(q) - decode(pen))[pen < 0.6].max()))
        for k, a in fr.items():
            if a.ndim == 2:
                a = np.repeat(a[..., None], 3, -1)
            a = a[:a.shape[0] // 2 * 2, :a.shape[1] // 2 * 2]
            if k not in out:
                out[k] = writer(os.path.join(dst, k + '.mp4'), a.shape[1], a.shape[0])
            out[k].stdin.write((a * 255 + 0.5).astype(np.uint8).tobytes())
    for p in out.values():
        p.stdin.close()
        p.wait()
    print(f'{len(files)} frames, 8bit にしたときの誤差 (暗い側) 最大 {worst:.4f}')
    for k in out:
        s = os.path.getsize(os.path.join(dst, k + '.mp4'))
        print(f'{k:8s} {s / 1024:8.0f} KB  {s / len(files) * 30 / 1024:7.0f} KB/秒')


main()
