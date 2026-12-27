"""称号ガチャの演出 v2: 満員のアリーナを組んで、光の役割ごとに分けて描く (Blender 5.3 / Cycles)。

    blender -b --factory-startup -P venue.py -- --shot cue --scale 25 --samples 48 --out DIR
    blender -b --factory-startup -P venue.py -- --anim 1-270 --scale 33 --samples 24 --out DIR
    blender -b --factory-startup -P venue.py -- --shot cue --save venue.blend

座標: ステージの前の縁が y=0、客席は y<0、奥が +y。単位はメートル。
光はすべて白で描き、役割ごとのライトグループ (LAYERS) に分ける。色は grade.py (アプリではシェーダ) で掛ける。
幕と空だけは決まった色なので、色つきで描く。
"""

import argparse
import math
import os
import random
import sys
import signal
import time

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import people            # noqa: E402
import screens           # noqa: E402
from shots import BEAT, SEQS, SHOTS, camera_at   # noqa: E402

NG = 7   # 虹のための組の数 (ペンライトと照明を 7 組に分ける)
W, H = 1080, 2340
rng = random.Random(20261225)
COL = None
DECK_Z = 1.75
RUN_Z = 1.55
RUN_END = -7.2
RUN_R = 2.35


# ---------------------------------------------------------------- 材質

def mat(name, build):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    nt.links.new(build(nt), out.inputs['Surface'])
    return m


def N(nt, kind, **kw):
    n = nt.nodes.new(kind)
    for k, v in kw.items():
        if k.startswith('in_'):
            key = k[3:]
            n.inputs[int(key) if key.isdigit() else key.replace('_', ' ')].default_value = v
        else:
            setattr(n, k, v)
    return n


def M(nt, op, a, b=0.0, clamp=False):
    n = nt.nodes.new('ShaderNodeMath')
    n.operation, n.use_clamp = op, clamp
    for i, v in enumerate((a, b)):
        if hasattr(v, 'links'):
            nt.links.new(v, n.inputs[i])
        else:
            n.inputs[i].default_value = v
    return n.outputs[0]


def principled(name, color, rough=0.6, metal=0.0, spec=0.5, extra=None):
    def b(nt):
        p = N(nt, 'ShaderNodeBsdfPrincipled')
        p.inputs['Base Color'].default_value = (*color, 1)
        p.inputs['Roughness'].default_value = rough
        p.inputs['Metallic'].default_value = metal
        p.inputs['Specular IOR Level'].default_value = spec
        if extra:
            extra(nt, p)
        return p.outputs[0]
    return mat(name, b)


def emission(name, strength, sampling='AUTO'):
    def b(nt):
        return N(nt, 'ShaderNodeEmission', in_Strength=strength).outputs[0]
    m = mat(name, b)
    m.cycles.emission_sampling = sampling
    return m


def make_mats():
    m = {}

    def cloth(nt, p):
        oi = N(nt, 'ShaderNodeObjectInfo')
        nt.links.new(oi.outputs['Color'], p.inputs['Base Color'])
        p.inputs['Sheen Weight'].default_value = 0.35
        p.inputs['Sheen Roughness'].default_value = 0.4
        tc = N(nt, 'ShaderNodeTexCoord')
        ns = N(nt, 'ShaderNodeTexNoise', in_Scale=22.0, in_Detail=3.0)
        nt.links.new(tc.outputs['Object'], ns.inputs['Vector'])
        bp = N(nt, 'ShaderNodeBump', in_Strength=0.35, in_Distance=0.02)
        nt.links.new(ns.outputs[0], bp.inputs['Height'])
        nt.links.new(bp.outputs[0], p.inputs['Normal'])
    m['cloth'] = principled('cloth', (0.1, 0.1, 0.1), 0.85, extra=cloth)

    def skin(nt, p):
        p.inputs['Subsurface Weight'].default_value = 0.0
    m['skin'] = principled('skin', (0.42, 0.23, 0.155), 0.45, extra=skin)
    m['towel'] = principled('towel', (0.30, 0.28, 0.30), 0.95)

    def hair(nt):
        h = N(nt, 'ShaderNodeBsdfHairPrincipled')
        h.parametrization = 'MELANIN'
        oi = N(nt, 'ShaderNodeObjectInfo')
        r = N(nt, 'ShaderNodeMapRange')
        nt.links.new(oi.outputs['Random'], r.inputs['Value'])
        r.inputs['To Min'].default_value, r.inputs['To Max'].default_value = 0.55, 0.93
        nt.links.new(r.outputs[0], h.inputs['Melanin'])
        h.inputs['Roughness'].default_value = 0.28
        h.inputs['Radial Roughness'].default_value = 0.4
        return h.outputs[0]
    m['hair'] = mat('hair', hair)
    m['hairlow'] = principled('hairlow', (0.02, 0.014, 0.011), 0.42)
    m['plastic'] = principled('plastic', (0.02, 0.02, 0.022), 0.35)

    def stick(nt):
        # 目に見える明るさと、まわりを照らす明るさを分ける (見た目は芯が白く、筒の色が残る程度)。
        lp = N(nt, 'ShaderNodeLightPath')
        tc = N(nt, 'ShaderNodeTexCoord')
        sep = N(nt, 'ShaderNodeSeparateXYZ')
        nt.links.new(tc.outputs['Object'], sep.inputs[0])
        z = M(nt, 'MULTIPLY', M(nt, 'SUBTRACT', sep.outputs[2], 0.06), 3.4, True)
        grad = M(nt, 'SUBTRACT', 1.35, M(nt, 'MULTIPLY', z, 0.75))
        geo = N(nt, 'ShaderNodeNewGeometry')
        dot = N(nt, 'ShaderNodeVectorMath', operation='DOT_PRODUCT')
        nt.links.new(geo.outputs['Normal'], dot.inputs[0])
        nt.links.new(geo.outputs['Incoming'], dot.inputs[1])
        core = M(nt, 'ADD', 0.10, M(nt, 'POWER', M(nt, 'ABSOLUTE', dot.outputs['Value']), 2.6))
        cam = M(nt, 'MULTIPLY', M(nt, 'MULTIPLY', grad, core), 5.0)
        see = M(nt, 'MAXIMUM', lp.outputs['Is Camera Ray'], lp.outputs['Is Glossy Ray'])
        s = M(nt, 'ADD', M(nt, 'MULTIPLY', cam, see), M(nt, 'MULTIPLY', M(nt, 'SUBTRACT', 1.0, see), 27.0))
        e = N(nt, 'ShaderNodeEmission')
        nt.links.new(s, e.inputs['Strength'])
        add = N(nt, 'ShaderNodeAddShader')     # 消えているときは乳白の筒に見える
        nt.links.new(e.outputs[0], add.inputs[0])
        nt.links.new(N(nt, 'ShaderNodeBsdfDiffuse', in_Color=(0.4, 0.4, 0.42, 1)).outputs[0], add.inputs[1])
        return add.outputs[0]
    m['stick'] = mat('stick', stick)
    m['farstick'] = emission('farstick', 7.0, 'NONE')

    def floor(nt, p):
        tc = N(nt, 'ShaderNodeTexCoord')
        ns = N(nt, 'ShaderNodeTexNoise', in_Scale=1.3, in_Detail=5.0)
        nt.links.new(tc.outputs['Object'], ns.inputs['Vector'])
        r = N(nt, 'ShaderNodeMapRange')
        nt.links.new(ns.outputs[0], r.inputs['Value'])
        r.inputs['To Min'].default_value, r.inputs['To Max'].default_value = 0.05, 0.22
        nt.links.new(r.outputs[0], p.inputs['Roughness'])
        br = N(nt, 'ShaderNodeTexBrick', offset=0.0, in_Scale=1.0)
        br.inputs['Mortar Size'].default_value = 0.004
        br.inputs['Brick Width'].default_value = 1.8
        br.inputs['Row Height'].default_value = 1.8
        nt.links.new(tc.outputs['Object'], br.inputs['Vector'])
        bp = N(nt, 'ShaderNodeBump', in_Strength=0.3, in_Distance=0.01)
        bp.invert = True
        nt.links.new(br.outputs['Fac'], bp.inputs['Height'])
        nt.links.new(bp.outputs[0], p.inputs['Normal'])
    m['deck'] = principled('deck', (0.035, 0.034, 0.042), 0.2, spec=0.8, extra=floor)
    m['dark'] = principled('dark', (0.03, 0.028, 0.036), 0.6)
    m['concrete'] = principled('concrete', (0.045, 0.043, 0.055), 0.8)
    m['steel'] = principled('steel', (0.20, 0.20, 0.23), 0.35, 0.9)
    m['roofsteel'] = principled('roofsteel', (0.14, 0.14, 0.17), 0.5, 0.6)
    m['fixture'] = principled('fixture', (0.02, 0.02, 0.022), 0.4)
    m['lens'] = emission('lens', 60.0, 'NONE')
    m['ledstrip'] = emission('ledstrip', 9.0)
    m['ledbar'] = emission('ledbar', 4.5)
    m['bulb'] = emission('bulb', 30.0, 'NONE')

    def beam(nt):
        geo = N(nt, 'ShaderNodeNewGeometry')
        dot = N(nt, 'ShaderNodeVectorMath', operation='DOT_PRODUCT')
        nt.links.new(geo.outputs['Normal'], dot.inputs[0])
        nt.links.new(geo.outputs['Incoming'], dot.inputs[1])
        f = M(nt, 'POWER', M(nt, 'ABSOLUTE', dot.outputs['Value']), 2.4)
        tc = N(nt, 'ShaderNodeTexCoord')
        sep = N(nt, 'ShaderNodeSeparateXYZ')
        nt.links.new(tc.outputs['Object'], sep.inputs[0])
        z = M(nt, 'MULTIPLY', sep.outputs[2], -1.0)
        fall = M(nt, 'DIVIDE', M(nt, 'POWER', M(nt, 'SUBTRACT', 1.0, z, True), 1.3), M(nt, 'ADD', z, 0.09))
        mp = N(nt, 'ShaderNodeMapping', in_Scale=(0.16, 0.16, 0.42))
        nt.links.new(geo.outputs['Position'], mp.inputs[0])
        ns = N(nt, 'ShaderNodeTexNoise', in_Scale=1.6, in_Detail=4.0, noise_dimensions='4D')
        ns.name = 'smoke'
        nt.links.new(mp.outputs[0], ns.inputs['Vector'])
        r = N(nt, 'ShaderNodeMapRange')
        r.inputs['From Min'].default_value, r.inputs['From Max'].default_value = 0.32, 0.68
        r.inputs['To Min'].default_value, r.inputs['To Max'].default_value = 0.35, 1.5
        nt.links.new(ns.outputs[0], r.inputs['Value'])
        s = M(nt, 'MULTIPLY', M(nt, 'MULTIPLY', M(nt, 'MULTIPLY', f, fall), r.outputs[0]), 0.10)
        e = N(nt, 'ShaderNodeEmission')
        nt.links.new(s, e.inputs['Strength'])
        add = N(nt, 'ShaderNodeAddShader')
        nt.links.new(e.outputs[0], add.inputs[0])
        nt.links.new(N(nt, 'ShaderNodeBsdfTransparent').outputs[0], add.inputs[1])
        return add.outputs[0]
    m['beam'] = mat('beam', beam)
    m['beam'].cycles.emission_sampling = 'NONE'

    def pillar(power, strength, noise):
        def b(nt):
            geo = N(nt, 'ShaderNodeNewGeometry')
            dot = N(nt, 'ShaderNodeVectorMath', operation='DOT_PRODUCT')
            nt.links.new(geo.outputs['Normal'], dot.inputs[0])
            nt.links.new(geo.outputs['Incoming'], dot.inputs[1])
            f = M(nt, 'POWER', M(nt, 'ABSOLUTE', dot.outputs['Value']), power)
            mp = N(nt, 'ShaderNodeMapping', in_Scale=(2.6, 2.6, 0.22))
            nt.links.new(geo.outputs['Position'], mp.inputs[0])
            ns = N(nt, 'ShaderNodeTexNoise', in_Scale=1.5, in_Detail=3.0)
            nt.links.new(mp.outputs[0], ns.inputs['Vector'])
            sep = N(nt, 'ShaderNodeSeparateXYZ')
            nt.links.new(geo.outputs['Position'], sep.inputs[0])
            up = M(nt, 'DIVIDE', M(nt, 'SUBTRACT', sep.outputs[2], DECK_Z), 19.0, True)
            foot = M(nt, 'MULTIPLY', M(nt, 'POWER', M(nt, 'SUBTRACT', 1.0, up), 14.0), 1.2)
            g = M(nt, 'ADD', M(nt, 'POWER', M(nt, 'SUBTRACT', 1.0, up), 1.15), foot)
            k = M(nt, 'ADD', 1.0 - noise, M(nt, 'MULTIPLY', ns.outputs[0], 2 * noise))
            e = N(nt, 'ShaderNodeEmission')
            nt.links.new(M(nt, 'MULTIPLY', M(nt, 'MULTIPLY', M(nt, 'MULTIPLY', f, g), k), strength), e.inputs['Strength'])
            add = N(nt, 'ShaderNodeAddShader')
            nt.links.new(e.outputs[0], add.inputs[0])
            nt.links.new(N(nt, 'ShaderNodeBsdfTransparent').outputs[0], add.inputs[1])
            return add.outputs[0]
        mm = mat('pillar', b)
        mm.cycles.emission_sampling = 'NONE'
        return mm
    m['pillar'] = pillar(2.6, 1.0, 0.8)
    m['pillarcore'] = pillar(1.3, 2.2, 0.4)
    m['pillarlight'] = emission('pillarlight', 5.0)

    def velvet(nt, p):
        p.inputs['Sheen Weight'].default_value = 0.8
        p.inputs['Sheen Roughness'].default_value = 0.35
        p.inputs['Sheen Tint'].default_value = (1.0, 0.25, 0.25, 1)
    m['velvet'] = principled('velvet', (0.36, 0.012, 0.028), 0.75, spec=0.2, extra=velvet)
    m['gold'] = principled('gold', (0.78, 0.50, 0.14), 0.38, 0.85)

    def feather(nt):
        d = N(nt, 'ShaderNodeBsdfDiffuse', in_Color=(0.93, 0.95, 1.0, 1))
        t = N(nt, 'ShaderNodeBsdfTranslucent', in_Color=(0.85, 0.92, 1.0, 1))
        mx = N(nt, 'ShaderNodeMixShader', in_0=0.45)
        nt.links.new(d.outputs[0], mx.inputs[1])
        nt.links.new(t.outputs[0], mx.inputs[2])
        return mx.outputs[0]
    m['feather'] = mat('feather', feather)
    return m


# ---------------------------------------------------------------- 形の道具

def link(ob, group='base'):
    COL.objects.link(ob)
    ob.lightgroup = group
    return ob


def obj(name, me, group='base', m=None, color=None):
    ob = bpy.data.objects.new(name, me)
    if m is not None:
        ob.matrix_world = m
    if color:
        ob.color = color
    return link(ob, group)


def mesh_np(name, V, F, mt, smooth=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata(V, [], F)
    me.materials.append(mt)
    if smooth:
        me.shade_smooth()
    me.update()
    return me


def box(name, c, s, mt, group='base', bevel=0.0, rot=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1, matrix=Matrix.Diagonal((*s, 1)))
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect='EDGES')
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mt)
    return obj(name, me, group, Matrix.Translation(c) @ (rot or Matrix.Identity(4)))


class Tubes:
    """細い棒をたくさん 1 つのメッシュにまとめる。"""
    def __init__(self):
        self.V, self.F = [], []

    def add(self, a, b, r, seg=6):
        a, b = Vector(a), Vector(b)
        d = b - a
        if d.length < 1e-5:
            return
        q = d.to_track_quat('Z', 'Y').to_matrix()
        base = len(self.V)
        for p in (a, b):
            for k in range(seg):
                t = 2 * math.pi * k / seg
                self.V.append(p + q @ Vector((r * math.cos(t), r * math.sin(t), 0)))
        for k in range(seg):
            j = (k + 1) % seg
            self.F.append((base + k, base + j, base + seg + j, base + seg + k))

    def path(self, pts, r, seg=6):
        for a, b in zip(pts, pts[1:]):
            self.add(a, b, r, seg)

    def done(self, name, mt, group='base'):
        return obj(name, mesh_np(name, self.V, self.F, mt, True), group)


def truss(tb, a, b, w=0.5, r=0.035, step=0.75, up=Vector((0, 0, 1))):
    """四角断面のトラス。"""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    s = d.cross(up).normalized() * w / 2
    u = s.cross(d).normalized() * w / 2
    cs = [s + u, s - u, -s - u, -s + u]
    for c in cs:
        tb.add(a + c, b + c, r)
    n = max(int((b - a).length / step), 1)
    for i in range(n):
        p, q = a.lerp(b, i / n), a.lerp(b, (i + 1) / n)
        for k in range(4):
            c0, c1 = cs[k], cs[(k + 1) % 4]
            tb.add(p + c0, q + c1 if i % 2 else p + c1, r * 0.55, 4)
            tb.add(p + (c0 if i % 2 else c1), q + (c1 if i % 2 else c0), r * 0.55, 4)


# ---------------------------------------------------------------- 会場

def build_shell(m):
    box('floor', (0, -14, -0.05), (90, 90, 0.1), m['concrete'])
    box('roof', (0, -14, 24.5), (100, 100, 0.2), m['dark'])
    tb = Tubes()
    for y in range(-46, 26, 6):       # 屋根の梁 (弓なり)
        for dz, r in ((0, 0.09), (-1.5, 0.07)):
            tb.path([(x, y, 22.8 + dz - 0.0042 * x * x) for x in range(-36, 37, 3)], r)
        for x in range(-36, 36, 3):
            z0, z1 = 22.8 - 0.0042 * x * x, 21.3 - 0.0042 * (x + 1.5) ** 2
            tb.add((x, y, z0), (x + 1.5, y, z1), 0.045, 4)
            tb.add((x + 1.5, y, z1), (x + 3, y, 22.8 - 0.0042 * (x + 3) ** 2), 0.045, 4)
    for x in range(-30, 31, 6):
        tb.add((x, -48, 22.6 - 0.0042 * x * x), (x, 26, 22.6 - 0.0042 * x * x), 0.06)
    for x in (-8.2, 8.2):  # 天井の配管
        tb.add((x, -48, 20.0), (x, 26, 20.0), 0.05)
    tb.done('roofbeams', m['roofsteel'])


def bowl_point(a, off):
    """客席の輪 (角の丸い長円)。a=角度、off=内側の線からの距離。"""
    p = 3.2
    c, s = math.cos(a), math.sin(a)
    k = (abs(c) ** p + abs(s) ** p) ** (-1 / p)
    return (16.5 + off) * k * c, -12.5 + (29.5 + off) * k * s


def build_stands(m):
    """すり鉢のスタンド 2 段と、そこを埋める人とペンライト。"""
    tiers = [(0.0, 2.6, 13, 0.85, 0.46), (13.5, 11.2, 11, 0.85, 0.62)]
    NA = 200
    V, F = [], []
    HV, HF = [], []
    sticks = [([], []) for _ in range(NG)]
    ico = bmesh.new()
    bmesh.ops.create_icosphere(ico, subdivisions=1, radius=1)
    iv = [v.co.copy() for v in ico.verts]
    iface = [[v.index for v in f.verts] for f in ico.faces]
    ico.free()

    def blob(VV, FF, c, r):
        b = len(VV)
        VV.extend((c[0] + v.x * r[0], c[1] + v.y * r[1], c[2] + v.z * r[2]) for v in iv)
        FF.extend([b + i for i in f] for f in iface)
    for off0, z0, rows, dr, dz in tiers:
        rings = [(off0 - 0.05, z0 - 2.4), (off0 - 0.05, z0 + 0.95), (off0 + 0.05, z0 + 0.95), (off0 + 0.05, z0)]
        for r in range(rows):
            rings += [(off0 + (r + 1) * dr, z0 + r * dz), (off0 + (r + 1) * dr, z0 + (r + 1) * dz)]
        b = len(V)
        for off, z in rings:
            for k in range(NA):
                x, y = bowl_point(2 * math.pi * k / NA, off)
                V.append((x, y, z))
        for i in range(len(rings) - 1):
            for k in range(NA):
                j = (k + 1) % NA
                F.append((b + i * NA + k, b + i * NA + j, b + (i + 1) * NA + j, b + (i + 1) * NA + k))
        for r in range(rows):
            off = off0 + (r + 0.5) * dr
            L = 2 * math.pi * (23 + off)
            n = int(L / 0.56)
            for k in range(n):
                a = 2 * math.pi * (k + rng.uniform(-0.2, 0.2)) / n
                if (a * 36 / math.pi) % 9 < 0.45 or rng.random() < 0.02:   # 階段の通路
                    continue
                x, y = bowl_point(a, off)
                if y < -46:
                    continue
                z = z0 + r * dz
                h = rng.uniform(1.42, 1.66)
                blob(HV, HF, (x, y, z + h), (0.105, 0.105, 0.135))
                blob(HV, HF, (x, y, z + h - 0.42), (0.25, 0.17, 0.33))
                if rng.random() < 0.86:
                    g = rng.randrange(NG)
                    SV, SF = sticks[g]
                    px, py, pz = x + rng.uniform(-0.25, 0.25), y, z + h + rng.uniform(-0.05, 0.35)
                    tx, ty = rng.uniform(-0.12, 0.12), rng.uniform(-0.05, 0.05)
                    q = len(SV)
                    rr = 0.026
                    for (cx, cy, cz) in ((px, py, pz), (px + tx, py + ty, pz + 0.33)):
                        SV += [(cx - rr, cy - rr, cz), (cx + rr, cy - rr, cz), (cx + rr, cy + rr, cz), (cx - rr, cy + rr, cz)]
                    SF += [[q + i, q + (i + 1) % 4, q + 4 + (i + 1) % 4, q + 4 + i] for i in range(4)] + [[q + 4, q + 5, q + 6, q + 7]]
    obj('stands', mesh_np('stands', V, F, m['concrete']))
    obj('standpeople', mesh_np('standpeople', HV, HF, m['hairlow'], True))
    for g, (SV, SF) in enumerate(sticks):
        obj(f'farsticks{g}', mesh_np(f'farsticks{g}', SV, SF, m['farstick']), f'pen{g}')


SHIRTS = [tuple(c * 0.55 for c in s) for s in [(0.02, 0.02, 0.025), (0.03, 0.03, 0.04), (0.05, 0.05, 0.06), (0.60, 0.58, 0.56), (0.45, 0.43, 0.42),
          (0.25, 0.05, 0.06), (0.06, 0.09, 0.22), (0.30, 0.22, 0.10), (0.12, 0.20, 0.17), (0.35, 0.20, 0.26)]]
CROWD = []   # (腕の物, 棒の物, 肩の行列, 手, 向き, 位相, 速さ, 傾き)


def build_floor_crowd(m):
    kit = people.PeopleKit(m)
    y = -45.0
    row = 0
    while y < -1.9:
        row += 1
        x = -14.6 + (row % 2) * 0.27
        while x < 14.6:
            px, py = x + rng.uniform(-0.07, 0.07), y + rng.uniform(-0.09, 0.09)
            x += 0.55
            on_run = abs(px) < 2.2 and py > RUN_END
            on_end = math.hypot(px, py - RUN_END) < RUN_R + 0.85
            if on_run or on_end:
                continue
            s = rng.uniform(0.94, 1.07)
            yaw = math.atan2(px, 6 - py) * 0.8 + rng.uniform(-0.22, 0.22)
            base = Matrix.Translation((px, py, 0)) @ Matrix.Rotation(yaw, 4, 'Z').inverted() @ Matrix.Scale(s, 4)
            color = (*rng.choice(SHIRTS), 1)
            bi, hi = rng.randrange(len(kit.bodies)), rng.randrange(len(kit.hairs))
            lean = Matrix.Rotation(rng.uniform(-0.05, 0.05), 4, 'Y') @ Matrix.Rotation(rng.uniform(-0.05, 0.03), 4, 'X')
            obj('p', kit.bodies[bi], 'base', base @ lean, color)
            cap, strands = kit.hairs[hi]
            obj('h', cap, 'base', base @ lean)
            obj('hs', strands, 'base', base @ lean)
            right = rng.random() < 0.8
            both = rng.random() < 0.28
            g = rng.randrange(NG)
            for side in (1, -1):
                mir = Matrix.Scale(-1, 4, (1, 0, 0)) if side < 0 else Matrix.Identity(4)
                sh = base @ lean @ mir @ Matrix.Translation(people.SHOULDER)
                if both or (side == 1) == right:
                    k = rng.choices(range(4), (4, 3, 2, 3))[0]
                    me, hand, grip = kit.arms[k]
                    arm = obj('a', me, 'base', sh, color)
                    st = obj('s', rng.choice(kit.sticks), f'pen{g if rng.random() < 0.85 else rng.randrange(NG)}')
                    grip = (grip + Vector((rng.uniform(-0.28, 0.28), rng.uniform(-0.1, 0.3), 0))).normalized()
                    CROWD.append((arm, st, sh, hand, grip, rng.gauss(0, 0.5) + px * 0.05, side, rng.uniform(0.6, 1.2)))
                else:
                    obj('r', kit.rest, 'base', sh, color)
        y += 0.74
    pose_crowd(0.35)
    print('crowd', len(CROWD))


def pose_crowd(t, beat=1.15):
    """腕と棒を肩から振る。"""
    for arm, st, sh, hand, grip, ph, side, amp in CROWD:
        a = math.sin(2 * math.pi * beat * t + ph)
        sw = Matrix.Rotation(0.20 * amp * a * side, 4, 'Y') @ Matrix.Rotation(0.10 * amp * (a * 0.6 - 0.3), 4, 'X')
        arm.matrix_world = sh @ sw
        g = Matrix.Rotation(0.22 * amp * math.sin(2 * math.pi * beat * t + ph - 0.5) * side, 4, 'Y')
        st.matrix_world = sh @ sw @ Matrix.Translation(hand) @ (g.to_3x3() @ grip).to_track_quat('Z', 'Y').to_matrix().to_4x4()


# ---------------------------------------------------------------- ステージ

def build_stage(m):
    box('deck', (0, 6, DECK_Z - 0.06), (21, 12, 0.12), m['deck'], bevel=0.02)
    box('deckfront', (0, 6.05, DECK_Z / 2 - 0.08), (20.8, 11.8, DECK_Z - 0.16), m['dark'])
    box('run', (0, RUN_END / 2, RUN_Z - 0.05), (2.8, -RUN_END, 0.1), m['deck'])
    box('runbody', (0, RUN_END / 2, RUN_Z / 2 - 0.08), (2.6, -RUN_END, RUN_Z - 0.14), m['dark'])

    def disc(r, z0, z1, mt, seg=72):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=z1 - z0,
                              matrix=Matrix.Translation((0, RUN_END, (z0 + z1) / 2)))
        me = bpy.data.meshes.new('disc')
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mt)
        obj('disc', me)
    disc(RUN_R, RUN_Z - 0.1, RUN_Z + 0.004, m['deck'])
    disc(RUN_R - 0.1, 0, RUN_Z - 0.12, m['dark'])
    # 縁の光る線
    led = Tubes()
    z = DECK_Z - 0.05
    led.path([(-10.5, 0.0, z), (-1.42, 0.0, z)], 0.028)
    led.path([(1.42, 0.0, z), (10.5, 0.0, z)], 0.028)
    zr = RUN_Z - 0.03
    a0 = math.asin(1.42 / (RUN_R + 0.03))
    for s in (-1, 1):
        led.path([(s * 1.42, 0, zr), (s * 1.42, RUN_END + (RUN_R + 0.03) * math.cos(a0), zr)], 0.026)
    led.path([((RUN_R + 0.03) * math.sin(t), RUN_END + (RUN_R + 0.03) * math.cos(t), zr)
              for t in np.linspace(a0, 2 * math.pi - a0, 80)], 0.026)
    # 段 (ひな壇) と縁の線
    for i, (w, y0, h) in enumerate(((15.0, 6.2, 0.45), (12.0, 7.6, 0.95), (9.0, 9.0, 1.5))):
        box('riser', (0, (y0 + 12) / 2, DECK_Z + h / 2), (w, 12 - y0, h), m['deck'])
        led.path([(-w / 2, y0 - 0.01, DECK_Z + h - 0.04), (w / 2, y0 - 0.01, DECK_Z + h - 0.04)], 0.022)
    led.done('strips', m['ledstrip'], 'led')
    # 奥の光る縦棒 (半円の並び) と、弓なりのトラス
    bars, posts = Tubes(), Tubes()
    for i in range(-15, 16):
        x = i * 0.66
        top = DECK_Z + 1.6 + 7.4 * math.sqrt(max(0.0, 1 - (x / 10.6) ** 2))
        n = int((top - DECK_Z - 1.2) / 1.05)
        for k in range(n):
            z0 = DECK_Z + 1.2 + k * 1.05
            bars.add((x, 11.6, z0), (x, 11.6, z0 + 0.92), 0.045, 6)
        posts.add((x, 11.75, DECK_Z), (x, 11.75, top + 0.2), 0.05)
    pts = [(10.4 * math.cos(t), 11.95, DECK_Z + 1.2 + 7.9 * math.sin(t)) for t in np.linspace(0, math.pi, 60)]
    obj('backdrop', mesh_np('backdrop', [(10.4, 11.95, 0)] + pts + [(-10.4, 11.95, 0)], [tuple(range(62))], m['dark']))
    bars.done('bars', m['ledbar'], 'led')
    arch, bulbs = Tubes(), Tubes()
    for R, y in ((9.6, 9.6), (11.2, 6.6)):
        pts = [Vector((R * math.cos(t), y, DECK_Z + 0.3 + (R * 0.98) * math.sin(t))) for t in np.linspace(0, math.pi, 31)]
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            truss(arch, a, b, 0.5, 0.032, 0.6, up=Vector((0, 1, 0)))
            c = a.lerp(b, 0.5)
            inn = (Vector((0, y, DECK_Z)) - c).normalized() * 0.3
            bulbs.add(c + inn, c + inn + Vector((0, -0.02, 0)) + inn * 0.22, 0.055, 8)
    arch.done('arches', m['steel'])
    posts.done('posts', m['dark'])
    bulbs.done('bulbs', m['bulb'], 'led')
    # 柵・モニタースピーカー
    rail = Tubes()
    for s in (-1, 1):
        rail.path([(s * 1.95, -1.3, 1.1), (s * 1.95, RUN_END + 2.2, 1.1)], 0.03)
        rail.path([(s * 1.95, -1.3, 1.1), (s * 15, -1.3, 1.1)], 0.03)
        for k in range(12):
            rail.add((s * (1.95 + k * 1.1), -1.3, 0), (s * (1.95 + k * 1.1), -1.3, 1.1), 0.022)
    rail.done('rail', m['steel'])
    for x in (-7.5, -4.6, 4.6, 7.5):
        box('wedge', (x, 0.75, DECK_Z + 0.17), (0.7, 0.45, 0.32), m['fixture'], bevel=0.03,
            rot=Matrix.Rotation(0.35, 4, 'X'))
    # 吊りスピーカー (弓なりに連なる箱)
    for s in (-1, 1):
        x, y, z, ang = s * 9.3, -1.2, 15.0, 0.0
        for k in range(12):
            box('pa', (x, y, z), (1.25, 0.75, 0.36), m['fixture'], bevel=0.03, rot=Matrix.Rotation(-ang, 4, 'X'))
            ang += 0.022 + k * 0.004
            z -= 0.40 * math.cos(ang)
            y += 0.40 * math.sin(ang)


MON_C, MON_W = Vector((0, 1.2, 11.7)), 11.2
MON_H = MON_W * 9 / 16


def build_monitor(m, image, second=None):
    """トラスから 4 本の鎖で吊る。下には何も付けない。"""
    fr = 0.16
    for dx, dz, sx, sz in ((0, MON_H / 2 + fr / 2, MON_W + 2 * fr, fr), (0, -MON_H / 2 - fr / 2, MON_W + 2 * fr, fr),
                           (MON_W / 2 + fr / 2, 0, fr, MON_H), (-MON_W / 2 - fr / 2, 0, fr, MON_H)):
        box('monframe', MON_C + Vector((dx, 0.05, dz)), (sx, 0.42, sz), m['fixture'], bevel=0.02)
    box('monback', MON_C + Vector((0, 0.2, 0)), (MON_W, 0.2, MON_H), m['fixture'])
    img = bpy.data.images.new('screen', image.shape[1], image.shape[0], float_buffer=True)
    img.colorspace_settings.name = 'Linear Rec.709'
    px = np.ones((*image.shape[:2], 4), np.float32)
    px[..., :3] = image[::-1] if image.ndim == 3 else image[::-1, :, None]
    img.pixels.foreach_set(px.ravel())

    def b(nt):
        tx = N(nt, 'ShaderNodeTexImage')
        tx.image, tx.extension = img, 'EXTEND'
        e = N(nt, 'ShaderNodeEmission', in_Strength=3.0)
        nt.links.new(tx.outputs[0], e.inputs[0])
        return e.outputs[0]
    mt = mat('screen', b)
    w, h = MON_W / 2, MON_H / 2
    me = mesh_np('screen', [(-w, 0, -h), (w, 0, -h), (w, 0, h), (-w, 0, h)], [(0, 1, 2, 3)], mt)
    uv = me.uv_layers.new()
    for i, c in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uv.data[i].uv = c
    obj('screen', me, 'mon', Matrix.Translation(MON_C + Vector((0, -0.17, 0))))
    if second is not None:      # 手前に重ねる 2 枚目の絵 (足し算。別の層になる)
        img2 = img.copy()
        img2.scale(second.shape[1], second.shape[0])
        p2 = np.ones((*second.shape[:2], 4), np.float32)
        p2[..., :3] = second[::-1, :, None]
        img2.pixels.foreach_set(p2.ravel())

        def b2(nt):
            tx = N(nt, 'ShaderNodeTexImage')
            tx.image, tx.extension = img2, 'EXTEND'
            e = N(nt, 'ShaderNodeEmission', in_Strength=3.0)
            nt.links.new(tx.outputs[0], e.inputs[0])
            add = N(nt, 'ShaderNodeAddShader')
            nt.links.new(e.outputs[0], add.inputs[0])
            nt.links.new(N(nt, 'ShaderNodeBsdfTransparent').outputs[0], add.inputs[1])
            return add.outputs[0]
        me2 = me.copy()
        me2.materials[0] = mat('screen2', b2)
        obj('screen2', me2, 'idle', Matrix.Translation(MON_C + Vector((0, -0.18, 0))))
    ch = Tubes()
    for x in (-4.6, -1.6, 1.6, 4.6):
        ch.add(MON_C + Vector((x, 0.05, MON_H / 2)), (x, 1.25, 16.3), 0.022, 5)
        box('hoist', (x, 1.25, 16.0), (0.24, 0.24, 0.5), m['fixture'])
    ch.done('chains', m['steel'])


HEADS = []


def build_rig(m):
    tb = Tubes()
    lines = [((-12, -3.2, 15.6), (12, -3.2, 15.6)), ((-12, 1.25, 16.6), (12, 1.25, 16.6)),
             ((-11, 5.5, 15.4), (11, 5.5, 15.4)), ((-10, 9.2, 14.4), (10, 9.2, 14.4)),
             ((-12, -10.5, 17.0), (12, -10.5, 17.0)), ((-12, -18.5, 17.6), (12, -18.5, 17.6)),
             ((-12, -3.2, 15.6), (-12, -18.5, 17.6)), ((12, -3.2, 15.6), (12, -18.5, 17.6)),
             ((-6, -3.2, 15.6), (-6, -18.5, 17.6)), ((6, -3.2, 15.6), (6, -18.5, 17.6))]
    for a, b in lines:
        truss(tb, a, b, 0.55, 0.036, 0.7)
    for (a, b) in lines[:6]:
        for t in (0.05, 0.35, 0.65, 0.95):
            p = Vector(a).lerp(Vector(b), t)
            tb.add(p, (p.x, p.y, 22), 0.018, 4)
    tb.done('rig', m['steel'])

    # 灯体の形 (頭 + レンズ)。-Z を向く
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.17, radius2=0.12, depth=0.42,
                          matrix=Matrix.Translation((0, 0, 0.12)))
    bmesh.ops.create_cone(bm, cap_ends=False, segments=16, radius1=0.19, radius2=0.17, depth=0.08,
                          matrix=Matrix.Translation((0, 0, -0.11)))
    body = bpy.data.meshes.new('head')
    bm.to_mesh(body)
    bm.free()
    body.materials.append(m['fixture'])
    seg = 20
    lens = mesh_np('lens', [(0.13 * math.cos(2 * math.pi * k / seg), 0.13 * math.sin(2 * math.pi * k / seg), -0.10)
                            for k in range(seg)], [tuple(range(seg))], m['lens'])
    # 光の筋: 頂点が原点、-Z へ長さ 1、先の半径 1
    seg = 40
    r0 = 0.035
    V = [(r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z) for r, z in ((r0, 0), (1, -1)) for k in range(seg)]
    cone = mesh_np('cone', V, [(k, (k + 1) % seg, seg + (k + 1) % seg, seg + k) for k in range(seg)], m['beam'], True)

    def head(p, tgt, i, L=22.0, spread=0.048, power=900, spot=True, group='beam'):
        p, tgt = Vector(p), Vector(tgt)
        q = (p - tgt).to_track_quat('Z', 'Y').to_matrix().to_4x4()
        g = f'{group}{i % NG}' if group == 'beam' else group
        mw = Matrix.Translation(p) @ q
        obj('head', body, 'base', mw)
        le = obj('lens', lens, g, mw)
        c = obj('beam', cone, g, mw @ Matrix.Translation((0, 0, -0.1)) @ Matrix.Diagonal((L * spread, L * spread, L, 1)))
        c.visible_diffuse = c.visible_shadow = c.visible_transmission = False
        rec = [p, tgt, mw, le, c, None, L, spread]
        if spot:
            li = bpy.data.lights.new('spot', 'SPOT')
            li.energy, li.spot_size, li.spot_blend, li.shadow_soft_size = power, 2 * math.atan(spread) * 1.25, 0.5, 0.12
            lo = bpy.data.objects.new('spot', li)
            lo.matrix_world = mw @ Matrix.Translation((0, 0, -0.16))
            link(lo, g)
            rec[5] = lo
        HEADS.append(rec)

    n = 0
    for k in range(11):                                   # ステージ前のトラス → 花道と舞台
        x = -10 + k * 2.0
        head((x, -3.2, 15.2), (x * 0.45 + (1.5 if k % 2 else -1.5), 2.4 if k % 2 else -7.5, DECK_Z), k, 17, 0.05, 1500)
    for k in range(9):                                    # 奥のトラス → 客席へ扇に
        x = -9 + k * 2.25
        head((x, 9.2, 14.0), (x * 2.1, -20 - 3 * abs(k - 4), 3.0), k * 2, 34, 0.036, 2600)
    for k in range(8):                                    # 舞台の床から上へ
        x = -8.75 + k * 2.5
        head((x, 10.6 if abs(x) < 6 else 8.2, DECK_Z + (1.7 if abs(x) < 5 else 0.4)),
             (x * 2.3, -3 - abs(x), 24), k * 3 + 1, 24, 0.034, 500, spot=False)
    for k in range(7):                                    # 客席の上のトラス → 客席を交差して
        x = -10.5 + k * 3.5
        head((x, -10.5, 16.6), (-x * 0.55, -17 - (k % 3) * 3, 1.5), k * 2 + 3, 19, 0.045, 1000)
    for k in range(10):                                   # 中のトラスの両側 → 上の空間に交差する細い筋
        x = -11.2 + k * 2.49
        head((x, 5.5, 15.0), (-x * 0.9 + (4 if k % 2 else -4), -16, 21.5 - (k % 3) * 2.5), k * 3 + 2, 30, 0.020, 0, spot=False)
    for k in range(12):                                   # 舞台の両わきの床 → 客席の上へ
        s = -1 if k % 2 else 1
        i = k // 2
        head((s * (9.6 + 0.1 * i), 0.6 + i * 1.5, DECK_Z + 0.35), (-s * (9 - i * 3.2), -16 - i, 23 - i * 1.6), k * 2, 32, 0.022, 0, spot=False)
    for k in range(7):
        x = -10.5 + k * 3.5
        head((x, -18.5, 17.2), (x * 0.4 + (3 if k % 2 else -3), -26 + (k % 3) * 3, 1.5), k + 5, 19, 0.045, 1000)
    # 客席側を向いた面の明かり (人の輪郭を出す)
    for k in range(6):
        x = -8.5 + k * 3.4
        a = bpy.data.lights.new('rim', 'AREA')
        a.energy, a.size, a.spread = 1500, 0.7, math.radians(110)
        o = bpy.data.objects.new('rim', a)
        p = Vector((x, 5.5, 15.0))
        o.matrix_world = Matrix.Translation(p) @ (p - Vector((x * 1.2, -22, 1))).to_track_quat('Z', 'Y').to_matrix().to_4x4()
        link(o, f'beam{k}')


def build_base_light():
    """常にある薄暗い明かり。色つき (会場の紫がかった黒)。"""
    def area(p, tgt, size, e, col):
        a = bpy.data.lights.new('amb', 'AREA')
        a.energy, a.size, a.color = e, size, col
        o = bpy.data.objects.new('amb', a)
        p = Vector(p)
        o.matrix_world = Matrix.Translation(p) @ (p - Vector(tgt)).to_track_quat('Z', 'Y').to_matrix().to_4x4()
        o.visible_camera = o.visible_glossy = False
        link(o, 'base')
    area((0, 9, 13), (0, -30, 0), 12, 1900, (0.40, 0.42, 1.0))     # 奥からの逆光
    area((0, -14, 19), (0, -14, 0), 26, 220, (0.55, 0.45, 1.0))
    area((-16, -20, 8), (0, -20, 2), 8, 260, (0.9, 0.35, 0.75))
    area((16, -26, 8), (0, -20, 2), 8, 260, (0.25, 0.55, 1.0))
    area((0, -10, 9), (0, -10, 30), 26, 1300, (0.45, 0.42, 1.0))    # 屋根の梁を下から


# ---------------------------------------------------------------- 柱・幕・羽

def pillar_x(i, n):
    return (i - (n - 1) / 2) * 1.52


def build_pillars(m, n, y=0.45, tag=''):
    pil, cor = 'pil' + tag, 'core' + tag
    seg = 40

    def cyl(r, z0, z1, mt, name):
        V = [(r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z) for z in (z0, z1) for k in range(seg)]
        return mesh_np(name, V, [(k, (k + 1) % seg, seg + (k + 1) % seg, seg + k) for k in range(seg)], mt, True)
    top = 24.0
    outer, core = cyl(0.46, DECK_Z, top, m['pillar'], 'pil'), cyl(0.12, DECK_Z, top, m['pillarcore'], 'core')
    lightm = cyl(0.2, DECK_Z + 0.02, 12, m['pillarlight'], 'pl')
    ring = Tubes()
    for i in range(n):
        mw = Matrix.Translation((pillar_x(i, n), y, 0))
        for me, g in ((outer, pil), (core, cor)):
            o = obj('pillar', me, g, mw)
            o.visible_diffuse = o.visible_shadow = False
        o = obj('pillight', lightm, pil, mw)
        o.visible_camera = o.visible_shadow = False
        ring.path([(pillar_x(i, n) + 0.5 * math.cos(t), y + 0.5 * math.sin(t), DECK_Z + 0.02) for t in np.linspace(0, 2 * math.pi, 40)], 0.018)
    o = ring.done('pilring', m['ledstrip'], pil)


def build_curtain(m, bottom):
    """赤い幕。下の縁が bottom の高さまで上がったところ。"""
    y0, top, width = -0.55, 17.2, 25.0
    nx, nz = 900, 90
    nr = np.random.default_rng(3)
    phase = np.cumsum(nr.uniform(0.7, 1.3, nx))
    phase = phase / phase[-1] * 2 * math.pi * 27
    X = np.linspace(-width / 2, width / 2, nx)
    u = np.linspace(0, 1, nz)
    amp = np.interp(X, np.linspace(-width / 2, width / 2, 28), nr.uniform(0.75, 1.25, 28))
    V = []
    hem = bottom + 0.16 * np.sin(phase * 0.5) + 0.35 * (X / (width / 2)) ** 2
    for t in u:
        z = top + (hem - top) * t
        depth = (0.17 + 0.13 * t) * amp
        yy = y0 + depth * (np.sin(phase + 0.35 * np.sin(t * 5 + X)) + 0.22 * np.sin(phase * 2 + 1.0)) - 0.25 * t * t
        xx = X + 0.10 * np.sin(phase + 1.2) * (0.6 + t)
        V.append(np.stack([xx, yy, z], 1))
    V = np.concatenate(V)
    idx = np.arange(nx * nz).reshape(nz, nx)
    F = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 4)
    obj('curtain', mesh_np('curtain', V.tolist(), F.tolist(), m['velvet'], True))
    last = V[-nx:]
    band, fr = Tubes(), Tubes()
    for dz in (0.30, 0.42):
        band.path([(p[0], p[1] - 0.03, p[2] + dz) for p in last[::3]], 0.03, 6)
    for p in last[::2]:
        fr.add((p[0], p[1] - 0.02, p[2] + 0.16), (p[0] + nr.normal(0, 0.012), p[1] - 0.02, p[2] - 0.20), 0.011, 4)
    band.path([(p[0], p[1] - 0.03, p[2] + 0.15) for p in last[::3]], 0.045, 6)
    band.done('band', m['gold'])
    fr.done('fringe', m['gold'])
    # 上の飾り幕 (波形のたるみ)
    SV, SF = [], []
    n = 7
    w = width / n
    for s in range(n):
        x0 = -width / 2 + s * w
        b = len(SV)
        A, B = 40, 26
        for j in range(B):
            v = j / (B - 1)
            for i in range(A):
                q = i / (A - 1)
                sag = 4 * q * (1 - q)
                fold = 0.10 * math.sin(v * 2 * math.pi * 6) * sag
                SV.append((x0 + q * w, y0 - 0.65 - 0.30 * sag * v - fold, top + 0.6 - 1.25 * v - 1.55 * sag * v ** 0.9))
        for j in range(B - 1):
            for i in range(A - 1):
                k = b + j * A + i
                SF.append((k, k + 1, k + A + 1, k + A))
        edge = Tubes()
        edge.path([SV[b + (B - 1) * A + i] for i in range(A)], 0.05, 8)
        edge.done('swagedge', m['gold'])
    obj('swag', mesh_np('swag', SV, SF, m['velvet'], True))

    def spot(p, tgt, e, size, col, g, kind='SPOT', soft=0.4):
        li = bpy.data.lights.new('c', kind)
        li.energy, li.color = e, col
        if kind == 'SPOT':
            li.spot_size, li.spot_blend, li.shadow_soft_size = math.radians(size), 0.8, soft
        else:
            li.size, li.size_y, li.shape = size, 1.2, 'RECTANGLE'
        o = bpy.data.objects.new('c', li)
        p = Vector(p)
        o.matrix_world = Matrix.Translation(p) @ (p - Vector(tgt)).to_track_quat('Z', 'Y').to_matrix().to_4x4()
        o.visible_camera = o.visible_glossy = False
        link(o, g)
    # 前からの足もと灯と、上からの明かり
    for k in range(7):
        x = -9.6 + k * 3.2
        spot((x, -5.2, 16.3), (x * 0.95, y0, 11.0), 7500, 84, (1.0, 0.80, 0.62), 'egg')
        if abs(x) > 2.5:
            spot((x, -2.1, 2.1), (x, y0, 11), 900, 80, (1.0, 0.72, 0.48), 'egg', soft=0.2)
    # 幕のすき間からあふれる黄色
    yel = (1.0, 1.0, 1.0)
    spot((0, 5.0, 3.2), (0, -30, 2.2), 9000, 19, yel, 'yel', 'AREA')
    spot((0, 4.0, 7.5), (0, 1.0, DECK_Z), 1500, 18, yel, 'yel', 'AREA')
    for k in range(5):       # すき間から客席の頭の上へ抜ける光
        spot((-8 + k * 4, 3.0, 4.6), (-14 + k * 7, -26, 1.0), 9000, 60, yel, 'yel', soft=0.25)
    cone = bpy.data.meshes['cone']
    lens = bpy.data.meshes['lens']
    for k in range(13):
        x = -9 + k * 1.5
        p, tgt = Vector((x, 6.0, DECK_Z + 0.55 + 0.25 * (k % 2))), Vector((x * 2.0, -24, 3.2 + 1.6 * (k % 3)))
        mw = Matrix.Translation(p) @ (p - tgt).to_track_quat('Z', 'Y').to_matrix().to_4x4()
        c = obj('beam', cone, 'yel', mw @ Matrix.Diagonal((24 * 0.05, 24 * 0.05, 24, 1)))
        c.visible_diffuse = c.visible_shadow = False
        obj('lens', lens, 'yel', mw)


def feather_mesh(i, m):
    """軸と、少し割れた左右の羽枝。長さ 1、+Y へ伸びる。"""
    r = random.Random(50 + i)
    V, F = [], []
    n = 90
    curve = r.uniform(0.10, 0.28) * r.choice((-1, 1))
    lift = r.uniform(0.05, 0.16)

    def spine(t):
        return Vector((curve * t * t, t, lift * math.sin(t * math.pi * 0.9)))
    tb = Tubes()
    tb.path([spine(t) for t in np.linspace(-0.14, 0.97, 22)], 0.006, 5)
    for s in (-1, 1):
        wmax = r.uniform(0.13, 0.16) if s > 0 else r.uniform(0.18, 0.23)
        gap = [r.uniform(0.2, 0.9) for _ in range(3)]
        for k in range(n):
            t0, t1 = k / n, (k + 0.985) / n
            tm = (t0 + t1) / 2
            w = wmax * (math.sin(math.pi * min(tm * 0.93 + 0.07, 1)) ** 0.55) * (0.65 + 0.35 * (1 - tm))
            if tm < 0.12:
                w *= 0.75 + r.uniform(-0.2, 0.2)
            shift = 0.0
            for gp in gap:
                if 0 < tm - gp < 0.10:
                    shift += 0.035 * (1 - (tm - gp) / 0.10)
            pts = []
            for t in (t0, t1):
                a = spine(t)
                for q in (0.0, 0.35, 0.7, 1.0):
                    pts.append(a + Vector((s * w * q, 0.16 * q ** 1.4 * (1 - 0.4 * t) + shift * q, -0.05 * q * q + 0.006 * math.sin(k * 0.9) * q)))
            b = len(V)
            V += pts
            F += [(b + q, b + q + 1, b + 5 + q, b + 4 + q) for q in range(3)]
    b = len(V)
    V += tb.V
    F += [tuple(b + i for i in f) for f in tb.F]
    return mesh_np(f'feather{i}', V, F, m['feather'], True)


def build_feathers(m, cam_pos):
    kinds = [feather_mesh(i, m) for i in range(7)]
    r = random.Random(283)

    def put(p, size):
        e = Matrix.Rotation(r.uniform(0, 6.3), 4, 'Y') @ Matrix.Rotation(math.pi / 2 + r.gauss(0, 0.62), 4, 'X') @ Matrix.Rotation(r.gauss(0, 0.6), 4, 'Y')
        obj('feather', r.choice(kinds), 'base', Matrix.Translation(p) @ e @ Matrix.Scale(size, 4))
    for _ in range(210):       # モニターの下からあふれて、ゆるく渦を巻いて上へ
        t = r.random() ** 0.8
        a = t * 5.0 + r.uniform(0, 6.3)
        rad = 1.0 + 6.2 * t
        put((rad * math.cos(a) * 0.95 + r.gauss(0, 0.7), 0.2 - 9.5 * t + rad * 0.35 * math.sin(a), 7.2 + 11.5 * t + r.gauss(0, 1.0)), r.uniform(0.6, 1.15))
    for _ in range(46):       # モニターの面の前
        put((r.uniform(-5.6, 5.6), r.uniform(-2.8, 0.4), r.uniform(7.6, 15.5)), r.uniform(0.5, 0.95))
    cp = Vector(cam_pos)
    for _ in range(26):        # カメラの近く (大きくぼける)
        d = r.uniform(2.6, 7.0)
        put(cp + Vector((r.uniform(-0.40, 0.40) * d, d, r.uniform(-0.25, 0.95) * d)), r.uniform(0.22, 0.32))

    def area(p, tgt, size, e, col):
        a = bpy.data.lights.new('sky', 'AREA')
        a.energy, a.size, a.color = e, size, col
        o = bpy.data.objects.new('sky', a)
        p = Vector(p)
        o.matrix_world = Matrix.Translation(p) @ (p - Vector(tgt)).to_track_quat('Z', 'Y').to_matrix().to_4x4()
        o.visible_camera = o.visible_glossy = False
        link(o, 'egg')
    area((0, -6, 21), (0, -8, 0), 10, 3200, (0.80, 0.90, 1.0))
    area((-9, -16, 9), (0, -2, 12), 5, 1700, (1.0, 0.97, 0.92))
    area((9, -14, 7), (0, -2, 12), 5, 900, (0.62, 0.80, 1.0))


# ---------------------------------------------------------------- 書き出し

def setup_render(args, groups, out):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    p = bpy.context.preferences.addons['cycles'].preferences
    p.compute_device_type = 'METAL'
    p.get_devices()
    for d in p.devices:
        d.use = d.type == 'METAL'
    cy = sc.cycles
    cy.device = 'GPU'
    cy.samples = args.samples
    cy.use_adaptive_sampling = True
    cy.adaptive_threshold = args.noise
    cy.use_denoising = False
    cy.use_light_tree = True
    cy.max_bounces, cy.diffuse_bounces, cy.glossy_bounces = 5, 2, 3
    cy.transmission_bounces, cy.transparent_max_bounces, cy.volume_bounces = 2, 160, 0
    cy.sample_clamp_direct, cy.sample_clamp_indirect = 60, 6
    cy.caustics_reflective = cy.caustics_refractive = False
    sc.render.use_persistent_data = True
    sc.render.resolution_x, sc.render.resolution_y = W, H
    sc.render.resolution_percentage = args.scale
    sc.view_settings.view_transform = 'Raw'
    wd = bpy.data.worlds.new('w')
    sc.world = wd
    wd.use_nodes = True
    wd.node_tree.nodes['Background'].inputs[1].default_value = 0.0
    wd.mist_settings.start, wd.mist_settings.depth, wd.mist_settings.falloff = 3, 62, 'LINEAR'
    vl = sc.view_layers[0]
    vl.use_pass_mist = True
    vl.cycles.denoising_store_passes = True
    ng = bpy.data.node_groups.new('comp', 'CompositorNodeTree')
    sc.compositing_node_group = ng
    rl = ng.nodes.new('CompositorNodeRLayers')
    fo = ng.nodes.new('CompositorNodeOutputFile')
    fo.directory = out
    fo.format.media_type = 'MULTI_LAYER_IMAGE'
    fo.format.file_format = 'OPEN_EXR_MULTILAYER'
    fo.format.color_depth, fo.format.exr_codec = '16', 'DWAA'
    socks = {s.name: s for s in rl.outputs}
    fo.file_output_items.new('FLOAT', 'mist')
    ng.links.new(socks['Mist'], fo.inputs['mist'])
    for g in groups:
        dn = ng.nodes.new('CompositorNodeDenoise')
        ng.links.new(socks[f'Combined_{g}'], dn.inputs['Image'])
        ng.links.new(socks['Denoising Albedo'], dn.inputs['Albedo'])
        ng.links.new(socks['Denoising Normal'], dn.inputs['Normal'])
        fo.file_output_items.new('RGBA', g)
        ng.links.new(dn.outputs[0], fo.inputs[g])
    sc.render.compositor_device = 'GPU'
    return fo


def set_cam(cam, pos, tgt, vfov, focus, fstop):
    pos, tgt = Vector(pos), Vector(tgt)
    cam.matrix_world = Matrix.Translation(pos) @ (pos - tgt).to_track_quat('Z', 'Y').to_matrix().to_4x4()
    c = cam.data
    c.sensor_fit, c.sensor_height, c.sensor_width = 'VERTICAL', 36, 36
    c.lens = 18 / math.tan(math.radians(vfov) / 2)
    c.dof.use_dof = fstop > 0
    c.dof.focus_distance, c.dof.aperture_fstop = focus, max(fstop, 0.1)
    c.clip_start, c.clip_end = 0.05, 200


def wait_for_idle():
    """ほかのビルドや測定が動いている間は、次のコマを描き始めない。"""
    import subprocess
    busy = {'xcodebuild', 'xctrace', 'swift-frontend', 'swift-driver', 'cargo', 'rustc', 'clang', 'ld'}
    said = False
    while True:
        rows = subprocess.run(['ps', '-Ao', 'pcpu=,command='], capture_output=True, text=True).stdout.splitlines()
        hit = []
        for r in rows:
            pc, _, cmd = r.strip().partition(' ')
            exe = os.path.basename(cmd.split()[0]) if cmd.split() else ''
            if exe in busy or ('GradleDaemon' in cmd and float(pc) > 20):
                hit.append(exe)
        if not hit:
            return
        if not said:
            print('WAIT', sorted(set(hit)), flush=True)
            said = True
        time.sleep(20)


def main():
    global COL
    ap = argparse.ArgumentParser()
    ap.add_argument('--shot', default='cue')
    ap.add_argument('--anim')
    ap.add_argument('--seq')                # shots.SEQS の名前。--frames で範囲 (0 から)
    ap.add_argument('--frames')
    ap.add_argument('--scale', type=int, default=25)
    ap.add_argument('--samples', type=int, default=48)
    ap.add_argument('--noise', type=float, default=0.02)
    ap.add_argument('--out', default='/tmp/gacha')
    ap.add_argument('--save')
    args = ap.parse_args(sys.argv[sys.argv.index('--') + 1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    COL = bpy.data.collections.new('venue')
    sc.collection.children.link(COL)
    vl = sc.view_layers[0]
    shot = dict(SHOTS['anim' if args.anim or args.seq else args.shot])
    pillars = SEQS[args.seq][4] if args.seq else ()
    if args.seq:
        shot['groups'] = ['idle'] + [f'{k}{n}' for n in pillars for k in ('pil', 'core')]
    groups = ['base'] + [f'pen{i}' for i in range(NG)] + [f'beam{i}' for i in range(NG)] + ['led', 'mon'] + shot.get('groups', [])
    for g in groups:
        vl.lightgroups.add(name=g)
    t0 = time.time()
    m = make_mats()
    build_shell(m)
    build_stands(m)
    build_stage(m)
    build_monitor(m, getattr(screens, shot['screen'])(), getattr(screens, shot['second'])() if 'second' in shot else None)
    build_rig(m)
    build_base_light()
    build_floor_crowd(m)
    for n in pillars:
        build_pillars(m, n, tag=str(n))
    if 'pil' in groups:
        build_pillars(m, shot['pillars'])
    if shot.get('curtain') is not None:
        build_curtain(m, shot['curtain'])
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    sc.collection.objects.link(cam)
    sc.camera = cam
    if shot.get('feathers'):
        build_feathers(m, shot['cam'][0])
    print(f'build {time.time() - t0:.1f}s objects {len(bpy.data.objects)}')
    os.makedirs(args.out, exist_ok=True)
    fo = setup_render(args, groups, args.out)
    if args.seq:
        count, cam_f, crowd_f, smoke_f, _ = SEQS[args.seq]
        a, b = (int(v) for v in args.frames.split('-')) if args.frames else (0, count - 1)
        for i in range(a, b + 1):
            name = f'{args.seq}_{i:04d}'
            if os.path.exists(os.path.join(args.out, name + '.exr')):
                continue
            wait_for_idle()
            set_cam(cam, *cam_f(i))
            pose_crowd(crowd_f(i), BEAT)
            m['beam'].node_tree.nodes['smoke'].inputs['W'].default_value = smoke_f(i) * 0.12
            fo.file_name = name + '.part'
            t1 = time.time()
            # GPU のメモリが足りないと、描画が返ってこないまま固まることがある。1 コマ 10 分で打ち切る
            # (Python が動けない間も効くように、OS のアラームで落とす。続きは render_final.sh が始める)
            signal.signal(signal.SIGALRM, signal.SIG_DFL)
            signal.alarm(600)
            bpy.ops.render.render()
            signal.alarm(0)
            os.replace(os.path.join(args.out, name + '.part.exr'), os.path.join(args.out, name + '.exr'))
            print(f'FRAME {name} {time.time() - t1:.1f}s', flush=True)
        return
    if args.anim:
        a, b = (int(v) for v in args.anim.split('-'))
        for f in range(a, b + 1):
            fn = os.path.join(args.out, f'a{f:04d}')
            if os.path.exists(fn + '.exr'):
                continue
            t = (f - 1) / 30
            set_cam(cam, *camera_at(t))
            pose_crowd(t)
            m['beam'].node_tree.nodes['smoke'].inputs['W'].default_value = t * 0.12
            fo.file_name = f'a{f:04d}'
            t1 = time.time()
            bpy.ops.render.render()
            print(f'FRAME {f} {time.time() - t1:.1f}s', flush=True)
        return
    set_cam(cam, *shot['cam'])
    if args.save:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args.save), compress=True)
        return
    wait_for_idle()
    fo.file_name = args.shot
    t1 = time.time()
    bpy.ops.render.render()
    print(f'RENDER {args.shot} {time.time() - t1:.1f}s', flush=True)


main()
