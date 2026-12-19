"""会場の映像とマスクを重ねて、確認用の完成見本を作る (アプリでの重ね方と同じ式)。

    完成 = 会場 + 色(t) × マスク   (加算。0..1 で切る)

色(t) は timeline.json の段階ごとの色の変わり目から求める。当たりの色は引数で渡す。
numpy が要るので Blender 同梱の Python で動かす:

    /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 \
        design/gacha3d/composite.py VENUE.mp4 MASK.mp4 TIER OUT.mp4 [--hit "#6495CF"] [--stills DIR PREFIX]
"""

import json
import os
import subprocess
import sys

import numpy as np

W, H, FPS = 1080, 2340, 30
HERE = os.path.dirname(os.path.abspath(__file__))


def hex_rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], dtype=np.float32)


def tint_at(timeline, tier, t, hit):
    """段階の鍵 [{t, color, fade}] を順に当て、fade 秒かけて前の色から移す。"""
    named = {k: hex_rgb(v) for k, v in timeline["colors"].items()}
    named["hit"] = hit
    keys = timeline["tiers"][tier]
    col = named[keys[0]["color"]]
    for k in keys[1:]:
        if t < k["t"]:
            break
        x = 1.0 if k.get("fade", 0) == 0 else min((t - k["t"]) / k["fade"], 1.0)
        x = x * x * (3 - 2 * x)
        col = col * (1 - x) + named[k["color"]] * x
    return col


def reader(path, pix):
    return subprocess.Popen(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "rawvideo", "-pix_fmt", pix, "-"],
                            stdout=subprocess.PIPE)


def main():
    venue, mask, tier, out = sys.argv[1:5]
    rest = sys.argv[5:]
    hit = hex_rgb("#6495CF")
    stills = None
    if "--hit" in rest:
        hit = hex_rgb(rest[rest.index("--hit") + 1])
    if "--stills" in rest:
        i = rest.index("--stills")
        stills = (rest[i + 1], rest[i + 2])
    timeline = json.load(open(os.path.join(HERE, "renders", "timeline.json")))
    want = {}
    if stills:
        for name, t in timeline["stills"].items():
            want[round(t * FPS)] = name
    rv, rm = reader(venue, "rgb24"), reader(mask, "gray")
    enc = subprocess.Popen(["ffmpeg", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24",
                            "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
                            "-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p",
                            "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    n = 0
    while True:
        bv = rv.stdout.read(W * H * 3)
        bm = rm.stdout.read(W * H)
        if len(bv) < W * H * 3 or len(bm) < W * H:
            break
        v = np.frombuffer(bv, np.uint8).reshape(H, W, 3).astype(np.float32) / 255
        m = np.frombuffer(bm, np.uint8).reshape(H, W, 1).astype(np.float32) / 255
        c = tint_at(timeline, tier, n / FPS, hit)
        img = np.clip(v + m * c, 0, 1)
        b = (img * 255 + 0.5).astype(np.uint8)
        enc.stdin.write(b.tobytes())
        if n in want:
            png = os.path.join(stills[0], f"{stills[1]}_{want[n]}.png")
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24",
                            "-s", f"{W}x{H}", "-i", "-", "-frames:v", "1", png], input=b.tobytes(), check=True)
        n += 1
    enc.stdin.close()
    enc.wait()
    print(out, n, "frames")


main()
