"""客席の人 (後ろ姿) を作る。

体・腕・髪・ペンライトを別々のメッシュにして、席ごとに組み合わせて並べる。
形は楕円体とカプセルを合わせてボクセルで 1 つにつなぎ、なだらかにしたもの (外の素材は使わない)。
人は +Y (ステージ) を向く。原点は足もと。
"""

import math
import random

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

SHOULDER = Vector((0.185, 0.0, 1.36))   # 右肩。左は x を反転
HEAD_C = Vector((0.0, 0.015, 1.605))
HEAD_R = Vector((0.077, 0.096, 0.117))


def _capsule(bm, a, b, ra, rb, seg=14):
    a, b = Vector(a), Vector(b)
    d = b - a
    m = Matrix.Translation((a + b) / 2) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=ra, radius2=rb, depth=d.length, matrix=m)
    for p, r in ((a, ra), (b, rb)):
        bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=10, radius=r, matrix=Matrix.Translation(p))


def _ellipsoid(bm, c, r, rot=None):
    m = Matrix.Translation(Vector(c)) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((*r, 1))
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=1, matrix=m)


def _fuse(bm, name, voxel, smooth, mat):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    r = ob.modifiers.new('r', 'REMESH')
    r.mode, r.voxel_size, r.use_smooth_shade = 'VOXEL', voxel, True
    s = ob.modifiers.new('s', 'SMOOTH')
    s.factor, s.iterations = 0.5, smooth
    out = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    out.name = name
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    out.materials.clear()
    out.materials.append(mat)
    out.shade_smooth()
    return out


def _join(name, meshes):
    """材質を保ったまま 1 つのメッシュにまとめる。"""
    bm = bmesh.new()
    mats = []
    for me in meshes:
        base = len(mats)
        mats += list(me.materials)
        n = len(bm.faces)
        bm.from_mesh(me)
        bm.faces.ensure_lookup_table()
        for f in bm.faces[n:]:
            f.material_index += base
    out = bpy.data.meshes.new(name)
    bm.to_mesh(out)
    bm.free()
    for m in mats:
        out.materials.append(m)
    return out


def body_mesh(i, rng, mats):
    """胴・首・頭・耳。腕は別 (振るため)。"""
    w = rng.uniform(0.92, 1.1)
    bm = bmesh.new()
    _ellipsoid(bm, (0, 0, 1.20), (0.165 * w, 0.105, 0.24))
    _ellipsoid(bm, (0, -0.012, 0.98), (0.155 * w, 0.112, 0.22))
    _capsule(bm, (-0.15 * w, 0, 1.36), (0.15 * w, 0, 1.36), 0.062, 0.062)
    _capsule(bm, (-0.05, 0, 1.40), (0.05, 0, 1.40), 0.066, 0.066)
    _capsule(bm, (-0.085, 0, 0.85), (-0.09, 0, 0.1), 0.088, 0.06)
    _capsule(bm, (0.085, 0, 0.85), (0.09, 0, 0.1), 0.088, 0.06)
    # しわ: 斜めの細いふくらみ
    for _ in range(9):
        z = rng.uniform(0.95, 1.3)
        x = rng.uniform(-0.12, 0.12)
        _capsule(bm, (x - 0.06, -0.094, z), (x + 0.06, -0.094, z + rng.uniform(-0.09, 0.09)), 0.014, 0.008, 8)
    if i % 4 == 1:   # パーカーのフード
        _ellipsoid(bm, (0, -0.085, 1.40), (0.115, 0.06, 0.085))
        _ellipsoid(bm, (0, -0.105, 1.35), (0.085, 0.05, 0.08))
    shirt = _fuse(bm, 'shirt', 0.013, 5, mats['cloth'])
    bm = bmesh.new()
    _capsule(bm, (0, -0.004, 1.38), (0, 0.004, 1.53), 0.055, 0.05)
    _ellipsoid(bm, HEAD_C, HEAD_R)
    _ellipsoid(bm, (0, 0.06, 1.545), (0.05, 0.05, 0.05))
    for s in (-1, 1):
        _ellipsoid(bm, (s * 0.079, 0.012, 1.595), (0.011, 0.022, 0.032))
    skin = _fuse(bm, 'skin', 0.010, 3, mats['skin'])
    parts = [shirt, skin]
    if i < 0:   # マフラータオル (首の輪に見えるので使わない)
        bm = bmesh.new()
        n = 18
        pts = [Vector((math.sin(t) * 0.095, -math.cos(t) * 0.078 - 0.004, 1.425 - 0.02 * math.cos(t)))
               for t in np.linspace(-2.5, 2.5, n)]
        for a, b in zip(pts, pts[1:]):
            _capsule(bm, a, b, 0.021, 0.021, 10)
        parts.append(_fuse(bm, 'towel', 0.011, 4, mats['towel']))
    return _join(f'body{i}', parts)


# 腕の形。肩を原点にした (ひじ, 手, 棒の向き)
ARM_POSES = [
    ((0.075, 0.10, 0.20), (0.045, 0.17, 0.44), (-0.10, 0.10, 1.0)),    # 高く上げる
    ((0.10, 0.16, 0.10), (0.045, 0.24, 0.32), (0.05, 0.25, 1.0)),      # ななめ前
    ((0.07, 0.17, -0.10), (0.02, 0.29, 0.10), (-0.05, 0.30, 1.0)),     # 顔の横
    ((0.12, 0.05, 0.19), (0.13, 0.10, 0.44), (0.18, 0.05, 1.0)),       # まっすぐ上
]


def arm_mesh(k, mats):
    el, ha, grip = (Vector(v) for v in ARM_POSES[k])
    g = grip.normalized()
    bm = bmesh.new()
    _capsule(bm, el, el.lerp(ha, 0.45), 0.040, 0.037)
    _capsule(bm, el.lerp(ha, 0.4), ha, 0.037, 0.025)
    side = g.cross(Vector((0, 1, 0))).normalized()
    front = side.cross(g).normalized()
    _ellipsoid(bm, ha + g * 0.01, (0.034, 0.03, 0.044))
    for f in range(4):   # 握った指
        c = ha + g * (0.034 - f * 0.019)
        _capsule(bm, c + side * 0.030 + front * 0.012, c - side * 0.012 + front * 0.036, 0.0105, 0.0095, 8)
    _capsule(bm, ha + g * 0.03 - side * 0.02, ha + g * 0.052 + front * 0.026, 0.012, 0.010, 8)
    skin = _fuse(bm, 'armskin', 0.0065, 2, mats['skin'])
    bm = bmesh.new()
    _ellipsoid(bm, (-0.012, 0, 0.0), (0.066, 0.062, 0.066))
    _capsule(bm, (0, 0, 0), el * 0.85, 0.060, 0.056)
    sleeve = _fuse(bm, 'sleeve', 0.011, 3, mats['cloth'])
    me = _join(f'arm{k}', [skin, sleeve])
    return me, ha, g


def rest_arm_mesh(mats):
    """棒を持たない腕 (胸の前)。"""
    bm = bmesh.new()
    _capsule(bm, (0, 0, 0), (0.055, 0.03, -0.27), 0.058, 0.046)
    _capsule(bm, (0.055, 0.03, -0.27), (-0.05, 0.22, -0.20), 0.041, 0.028)
    return _fuse(bm, 'armrest', 0.011, 3, mats['cloth'])


HAIR_STYLES = ['short', 'bob', 'long', 'pony', 'short2', 'twin', 'semi', 'short', 'bun', 'wave']


def hair_objects(i, rng, mats, strands=2600):
    """頭の形に沿って落ちる髪。下地のメッシュ + 1 本ずつの毛。戻り値は (下地, 毛)。"""
    style = HAIR_STYLES[i % len(HAIR_STYLES)]
    length = {'short': 0.03, 'short2': 0.05, 'bob': 0.10, 'long': 0.34, 'semi': 0.2, 'wave': 0.27,
              'pony': 0.0, 'twin': 0.0, 'bun': 0.0}[style]
    tied = style in ('pony', 'twin', 'bun')
    nr = np.random.default_rng(100 + i)
    c = np.array(HEAD_C)
    r = np.array(HEAD_R) * 1.055
    crown = np.array([0.0, -0.32, 0.95])
    crown /= np.linalg.norm(crown)
    ex = np.array([1.0, 0, 0])
    ey = np.cross(crown, ex)
    if style == 'pony':
        anchors = [np.array([0, -0.122, 1.655])]
    elif style == 'twin':
        anchors = [np.array([-0.092, -0.065, 1.63]), np.array([0.092, -0.065, 1.63])]
    elif style == 'bun':
        anchors = [np.array([0, -0.115, 1.69])]
    NP = 16
    P = np.zeros((strands, NP, 3))
    clump = nr.integers(0, 70, strands)
    cphi = nr.uniform(0, 2 * math.pi, 70)
    coff = nr.normal(0, 1, (70, 3))
    for s in range(strands):
        k = clump[s]
        phi = cphi[k] * 0.55 + nr.uniform(0, 2 * math.pi) * 0.45 if s % 3 else nr.uniform(0, 2 * math.pi)
        th0 = nr.uniform(0.0, 1.0) ** 0.6 * 1.45
        d_side = ex * math.cos(phi) + ey * math.sin(phi)
        front = max(0.0, d_side[1])
        lift = 1.0 + nr.uniform(0, 0.10) + (0.05 if style in ('short2', 'wave') else 0)
        end = 1.95 - 0.75 * front       # 後ろはえり足まで、前は短く
        if tied:
            a = anchors[0] if len(anchors) == 1 else anchors[0 if d_side[0] < 0 else 1]
            a = a + nr.normal(0, 0.008, 3)
            tail = nr.uniform(0.2, 0.36)
            p0 = c + r * (crown * math.cos(end) + d_side * math.sin(end)) * lift
            for j in range(NP):
                t = j / (NP - 1)
                if t < 0.45:
                    u = t / 0.45
                    q = p0 * (1 - u) + a * u
                    v = (q - c) / r
                    q = c + r * v / max(np.linalg.norm(v), 1e-6) * max(np.linalg.norm(v), 1.03)
                    P[s, j] = q if u < 1 else a
                else:
                    u = (t - 0.45) / 0.55
                    if style == 'bun':
                        ang = u * 5 + s
                        P[s, j] = a + np.array([math.cos(ang), 0.7 * math.sin(ang), math.sin(ang * 0.7 + k)]) * 0.036
                    else:
                        sx = np.sign(a[0]) if style == 'twin' else 0
                        out = math.sin(min(u * 2.2, math.pi / 2)) * 0.05
                        P[s, j] = a + np.array([sx * out, -out * (0.4 if style == 'twin' else 1.0), 0.03 * math.sin(u * 3) - u * tail]) \
                            + coff[k] * 0.010 * math.sin(u * math.pi * 0.8) + nr.normal(0, 0.0012, 3)
            continue
        arc = max(end - th0, 0.05) * 0.105
        fall = length * nr.uniform(0.75, 1.1)
        if front > 0.55:
            fall *= 0.15
        total = arc + fall
        for j in range(NP):
            dist = total * j / (NP - 1)
            if dist < arc:
                th = th0 + dist / 0.105
                q = c + r * (crown * math.cos(th) + d_side * math.sin(th)) * lift
            else:
                th = end
                q = c + r * (crown * math.cos(th) + d_side * math.sin(th)) * lift
                u = dist - arc
                q = q + np.array([0, -0.035 * math.sin(min(u * 9, 1.57)), -u])
                if style == 'wave':
                    q = q + np.array([math.sin(u * 42 + k) * 0.012, math.cos(u * 42 + k) * 0.010, 0])
                q = q + coff[k] * 0.007 * min(u * 8, 1)
            P[s, j] = q + nr.normal(0, 0.0007, 3)
    cu = bpy.data.hair_curves.new(f'hair{i}')
    cu.add_curves([NP] * strands)
    cu.attributes['position'].data.foreach_set('vector', P.reshape(-1, 3).astype(np.float32).ravel())
    rad = np.tile(np.linspace(0.0017, 0.0007, NP), strands).astype(np.float32)
    at = cu.attributes.get('radius') or cu.attributes.new('radius', 'FLOAT', 'POINT')
    at.data.foreach_set('value', rad)
    cu.materials.append(mats['hair'])
    # 下地: 毛のすき間から地肌を見せない
    bm = bmesh.new()
    _ellipsoid(bm, HEAD_C + Vector((0, -0.012, 0.014)), HEAD_R * 1.035)
    if length > 0.08:
        _capsule(bm, (0, -0.045, 1.60), (0, -0.060, 1.50 - length * 0.75), 0.082, 0.055)
    if style == 'pony':
        _capsule(bm, (0, -0.12, 1.655), (0, -0.165, 1.40), 0.016, 0.010)
    if style == 'bun':
        _ellipsoid(bm, anchors[0], (0.036, 0.032, 0.036))
    cap = _fuse(bm, f'haircap{i}', 0.012, 2, mats['hair'])
    return cap, cu


def stick_mesh(name, length, radius, mats):
    """ペンライト: 光る筒 + 黒い持ち手。原点は握る所、+Z へ伸びる。"""
    def tube(bm, prof, seg=18):
        rings = [[bm.verts.new((rr * math.cos(2 * math.pi * k / seg), rr * math.sin(2 * math.pi * k / seg), z))
                  for k in range(seg)] for rr, z in prof]
        for a, b in zip(rings, rings[1:]):
            for k in range(seg):
                bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
        bm.faces.new(rings[-1])
        bm.faces.new(list(reversed(rings[0])))
    out = []
    z0 = 0.062
    for nm, prof, mat in (
        ('t', [(radius, z0)] + [(radius, z0 + length * t) for t in (0.3, 0.6, 0.93)]
         + [(radius * 0.8, z0 + length * 0.97), (radius * 0.4, z0 + length)], mats['stick']),
        ('h', [(radius * 0.95, -0.075), (radius * 1.12, -0.07), (radius * 0.98, 0.0), (radius * 1.05, 0.045),
               (radius * 1.25, 0.05), (radius * 1.25, z0)], mats['plastic']),
    ):
        bm = bmesh.new()
        tube(bm, prof)
        me = bpy.data.meshes.new(nm)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mat)
        me.shade_smooth()
        out.append(me)
    me = _join(name, out)
    me['len'] = length
    return me


class PeopleKit:
    def __init__(self, mats, seed=7, bodies=8, hairs=10):
        rng = random.Random(seed)
        self.bodies = [body_mesh(i, rng, mats) for i in range(bodies)]
        self.arms = [arm_mesh(k, mats) for k in range(len(ARM_POSES))]
        self.rest = rest_arm_mesh(mats)
        self.hairs = [hair_objects(i, rng, mats) for i in range(hairs)]
        self.sticks = [stick_mesh('stickA', 0.27, 0.0165, mats), stick_mesh('stickB', 0.30, 0.0135, mats),
                       stick_mesh('stickC', 0.23, 0.0185, mats)]
