"""称号ガチャの演出用 3D シーン (会場・ペンライト・チケット) を組み、必要なら書き出す。

使い方 (リポジトリの直下から):
    blender -b --factory-startup -P design/gacha3d/build_scene.py -- [options]

    --tier  white | gold | rare   段階 (白だけ / 金まで / 暗転して当たりの色まで)。既定 rare
    --count 1 | 10                引いた枚数。既定 10
    --mode  venue | mask          venue = ペンライトの光を抜いた会場、mask = 光の白黒マスク。既定 venue
    --save  PATH                  .blend を保存する
    --render DIR                  DIR/####.png に連番を書き出す
    --frames A-B                  書き出すフレーム (1 始まり)。既定 1-126
    --scale PCT                   解像度の倍率 (試し描き用)。既定 100

シーンは毎回まっさらな状態から作る。乱数は固定なので何度作っても同じ絵になる。
"""

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

# ---------------------------------------------------------------- 引数

def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    opts = {"tier": "rare", "count": 10, "mode": "venue", "save": None,
            "render": None, "frames": None, "scale": 100}
    i = 0
    while i < len(argv):
        k = argv[i].lstrip("-")
        v = argv[i + 1]
        if k == "count" or k == "scale":
            v = int(v)
        opts[k] = v
        i += 2
    assert opts["tier"] in ("white", "gold", "rare"), opts["tier"]
    assert opts["count"] in (1, 10), opts["count"]
    assert opts["mode"] in ("venue", "mask"), opts["mode"]
    return opts


OPT = parse_args()
TIER, COUNT, MODE = OPT["tier"], OPT["count"], OPT["mode"]
MASK = MODE == "mask"

# ---------------------------------------------------------------- 時間

FPS = 30
DURATION = 4.2
NFRAMES = round(DURATION * FPS)  # 126

T_LIGHT_ON = (0.6, 1.7)     # ペンライトが白く順番に灯る
T_GOLD = 1.9                # 金へ
T_BLACK = (2.7, 3.1)        # 暗転 (rare のみ)
T_HIT = 3.1                 # 当たりの色へ (rare のみ)
T_TICKET = 3.5              # チケットが落ちてくる


def fr(t):
    """秒 → フレーム (1 始まり)。"""
    return 1 + t * FPS


# ---------------------------------------------------------------- 色

def srgb(hexstr, a=1.0):
    h = hexstr.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, a)


SEAT = srgb("#15131C")        # 暗い客席
PAPER = srgb("#F6F1E7")       # 生成りの紙
INK_DASH = srgb("#B9B0A0")    # 半券の切り取り線
STAGE_FLOOR = srgb("#1E1B26")
STAGE_WALL = srgb("#100E15")
METAL = srgb("#3A3844")
BLACK = (0, 0, 0, 1)
WHITE = (1, 1, 1, 1)

# ---------------------------------------------------------------- 片付け

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------------------------------------------------------------- 小道具

def link(obj, coll=None):
    (coll or bpy.context.scene.collection).objects.link(obj)
    return obj


def new_coll(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c


def mesh_obj(name, bm, mat=None, coll=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if mat:
        me.materials.append(mat)
    return link(bpy.data.objects.new(name, me), coll)


def box(name, size, loc, mat, coll=None, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES")
    o = mesh_obj(name, bm, mat, coll)
    o.location = loc
    return o


def cyl(name, r, depth, segs=16, mat=None, coll=None, cap_round=False):
    """原点を底面の中心に置いた円柱 (Z 向き)。cap_round で上端を丸める。"""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=depth)
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=(0, 0, depth / 2))
    if cap_round:
        top = [v for v in bm.verts if v.co.z > depth - 1e-5]
        center = Vector((0, 0, depth + r * 0.6))
        for v in top:
            if v.co.xy.length < 1e-6:
                v.co = center
    return mesh_obj(name, bm, mat, coll)


def rod(name, a, b, r, mat, coll):
    a, b = Vector(a), Vector(b)
    d = b - a
    o = cyl(name, r, d.length, segs=8, mat=mat, coll=coll)
    o.location = a
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    return o


def set_key(datablock, path, frame, value, index=-1, interp=None):
    if index >= 0:
        getattr(datablock, path)[index] = value
    else:
        setattr(datablock, path, value)
    datablock.keyframe_insert(path, frame=frame, index=index)
    if interp:
        fc = find_fcurve(datablock, path, index)
        for kp in fc.keyframe_points:
            if abs(kp.co.x - frame) < 1e-4:
                kp.interpolation = interp


def find_fcurve(datablock, path, index=-1):
    ad = datablock.animation_data if hasattr(datablock, "animation_data") else None
    if ad is None or ad.action is None:
        return None
    idx = max(index, 0)
    # Blender 4.4+ のレイヤー付きアクション
    for layer in getattr(ad.action, "layers", []):
        for strip in layer.strips:
            bag = strip.channelbag(ad.action_slot)
            if bag:
                fc = bag.fcurves.find(path, index=idx)
                if fc:
                    return fc
    return None


def ease_all(datablock, path, index=-1, mode="BEZIER"):
    fc = find_fcurve(datablock, path, index)
    if fc:
        for kp in fc.keyframe_points:
            kp.interpolation = mode
            kp.handle_left_type = kp.handle_right_type = "AUTO_CLAMPED"


# ---------------------------------------------------------------- 材質

def nodes_of(mat):
    mat.use_nodes = True
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    return nt, out


def mat_surface(name, color, rough=0.6, metal=0.0, emit=None, emit_strength=0.0, spec=0.5):
    m = bpy.data.materials.new(name)
    nt, out = nodes_of(m)
    p = nt.nodes.new("ShaderNodeBsdfPrincipled")
    p.inputs["Base Color"].default_value = color
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    p.inputs["Specular IOR Level"].default_value = spec
    if emit is not None:
        p.inputs["Emission Color"].default_value = emit
        p.inputs["Emission Strength"].default_value = emit_strength
    nt.links.new(p.outputs[0], out.inputs[0])
    return m


def mat_emit(name, color, strength):
    m = bpy.data.materials.new(name)
    nt, out = nodes_of(m)
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = color
    e.inputs["Strength"].default_value = strength
    nt.links.new(e.outputs[0], out.inputs[0])
    return m


def mat_black(name):
    """マスクでは光らないものはすべて真っ黒 (後ろの光を隠す)。"""
    return mat_emit(name, BLACK, 0.0)


def mat_obj_emit(name, color, gain):
    """オブジェクトの色 (Object Info) の R をそのまま発光の強さにする。灯り方は各オブジェクトに鍵を打つ。"""
    m = bpy.data.materials.new(name)
    nt, out = nodes_of(m)
    info = nt.nodes.new("ShaderNodeObjectInfo")
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = gain
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = color
    nt.links.new(info.outputs["Color"], sep.inputs[0])
    nt.links.new(sep.outputs[0], mul.inputs[0])
    nt.links.new(mul.outputs[0], e.inputs["Strength"])
    nt.links.new(e.outputs[0], out.inputs[0])
    return m


def mat_volume(name, density):
    m = bpy.data.materials.new(name)
    nt, out = nodes_of(m)
    v = nt.nodes.new("ShaderNodeVolumePrincipled")
    v.inputs["Density"].default_value = density
    v.inputs["Anisotropy"].default_value = 0.35
    nt.links.new(v.outputs[0], out.inputs["Volume"])
    return m


# ---------------------------------------------------------------- 会場

STAGE_FRONT_Y = 9.0
STAGE_DEPTH = 7.0
STAGE_H = 1.1
STAGE_W = 16.0
TRUSS_Z = 7.4


def build_venue(mats):
    c = new_coll("Venue")
    # 客席の床と、段になった座席の背もたれの列
    box("AudienceFloor", (40, 40, 0.2), (0, -6, -0.1), mats["seat"], c)
    for i, y in enumerate([x * 1.1 for x in range(-12, 8)]):
        z = 0.0
        box(f"SeatRow{i:02d}", (STAGE_W + 4, 0.12, 0.9), (0, y, z + 0.45), mats["seat"], c)
    # ステージ
    box("StageFloor", (STAGE_W, STAGE_DEPTH, STAGE_H),
        (0, STAGE_FRONT_Y + STAGE_DEPTH / 2, STAGE_H / 2), mats["stage_floor"], c, bevel=0.03)
    box("StageWall", (STAGE_W + 6, 0.4, 18),
        (0, STAGE_FRONT_Y + STAGE_DEPTH + 0.2, 9), mats["stage_wall"], c)
    # 奥の壁の細い目地 (暗い中でうっすら面が分かる程度)
    for i in range(-7, 8):
        box(f"WallSeam{i+7:02d}", (0.03, 0.05, 15.5),
            (i * 1.1, STAGE_FRONT_Y + STAGE_DEPTH - 0.02, 8.7), mats["wall_seam"], c)
    # 上のトラス (四角い断面の梁) と左右の柱
    t = new_coll("Truss")
    for k, (yy, zz) in enumerate(((STAGE_FRONT_Y + 0.6, TRUSS_Z), (STAGE_FRONT_Y - 4.5, TRUSS_Z + 1.6),
                                   (STAGE_FRONT_Y - 10.0, TRUSS_Z + 2.6))):
        build_truss_span(f"T{k}", yy, zz, mats, t, legs=(k == 0))
    return c


def build_truss_span(tag, y0, tz, mats, t, legs):
    w, hh = 0.42, 0.42
    x0, x1 = -STAGE_W / 2 + 0.3, STAGE_W / 2 - 0.3
    TRUSS_Z = tz
    corners = [(dy, dz) for dy in (-w / 2, w / 2) for dz in (-hh / 2, hh / 2)]
    for j, (dy, dz) in enumerate(corners):
        rod(f"{tag}Chord{j}", (x0, y0 + dy, TRUSS_Z + dz), (x1, y0 + dy, TRUSS_Z + dz), 0.035, mats["metal"], t)
    n = 30
    for k in range(n):
        xa = x0 + (x1 - x0) * k / n
        xb = x0 + (x1 - x0) * (k + 1) / n
        for dy in (-w / 2, w / 2):
            za, zb = (-hh / 2, hh / 2) if k % 2 == 0 else (hh / 2, -hh / 2)
            rod(f"{tag}DiagV{k}_{dy:+.1f}", (xa, y0 + dy, TRUSS_Z + za), (xb, y0 + dy, TRUSS_Z + zb), 0.018, mats["metal"], t)
        for dz in (-hh / 2, hh / 2):
            ya, yb = (-w / 2, w / 2) if k % 2 == 0 else (w / 2, -w / 2)
            rod(f"{tag}DiagH{k}_{dz:+.1f}", (xa, y0 + ya, TRUSS_Z + dz), (xb, y0 + yb, TRUSS_Z + dz), 0.018, mats["metal"], t)
    for sx in ((x0, x1) if legs else ()):
        for dy in (-w / 2, w / 2):
            for dx in (-w / 2, w / 2):
                rod(f"{tag}Leg{sx:+.0f}{dy:+.1f}{dx:+.1f}", (sx + dx, y0 + dy, STAGE_H), (sx + dx, y0 + dy, TRUSS_Z), 0.035, mats["metal"], t)


# ---------------------------------------------------------------- スポットライト

SPOT_X = (-3.2, 0.0, 3.2)


def build_spots(mats):
    c = new_coll("Spots")
    spots = []
    y0 = STAGE_FRONT_Y + 0.6
    for i, x in enumerate(SPOT_X):
        head = cyl(f"SpotHead{i}", 0.22, 0.45, segs=24, mat=mats["metal"], coll=c)
        lens = cyl(f"SpotLens{i}", 0.19, 0.02, segs=24, mat=mats["spot_lens"], coll=c)
        target = Vector((x * 0.55, STAGE_FRONT_Y + 2.6, STAGE_H))
        pos = Vector((x, y0 - 0.1, TRUSS_Z - 0.45))
        d = (target - pos).normalized()
        for o in (head, lens):
            o.rotation_mode = "QUATERNION"
        # 円柱は +Z 向きに伸びるので、灯体は光の向きと逆 (上) へ、レンズは先端へ置く
        head.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(-d)
        head.location = pos
        lens.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d)
        lens.location = pos
        ld = bpy.data.lights.new(f"Spot{i}", "SPOT")
        ld.spot_size = math.radians(22)
        ld.spot_blend = 0.35
        ld.shadow_soft_size = 0.05
        ld.use_shadow = True
        lo = link(bpy.data.objects.new(f"Spot{i}", ld), c)
        lo.location = pos + d * 0.05
        lo.rotation_mode = "QUATERNION"
        lo.rotation_quaternion = Vector((0, 0, -1)).rotation_difference(d)
        spots.append(lo)
    # 光の筋が見える程度のもや (ステージと最前列のあたりだけ)
    haze = box("Haze", (STAGE_W + 2, STAGE_DEPTH + 8, 9), (0, STAGE_FRONT_Y + STAGE_DEPTH / 2 - 3.5, 4.5), mats["haze"], c)
    haze.visible_shadow = False
    return spots


def spot_curve(t):
    """スポットの明るさ (0..1) を tier ごとに返す。白い光は会場、当たりの色の光はマスクへ。"""
    # 立ち上がり
    up = min(max((t - 0.55) / 0.9, 0), 1)
    white = up
    colored = 0.0
    if TIER == "rare":
        if T_BLACK[0] <= t < T_BLACK[1]:
            white = max(0.0, 1 - (t - T_BLACK[0]) / 0.1)
        if t >= T_HIT:
            white = 0.0
            colored = 1.0 + 0.6 * max(0.0, 1 - (t - T_HIT) / 0.35)  # 点いた瞬間に少し強く
    return white, colored


SPOT_WATTS = 2600.0


def animate_spots(spots, lens_mat):
    em = lens_mat.node_tree.nodes["Emission"]
    for f in range(1, NFRAMES + 1):
        t = (f - 1) / FPS
        white, colored = spot_curve(t)
        k = colored if MASK else white
        for lo in spots:
            set_key(lo.data, "energy", f, SPOT_WATTS * k)
        em.inputs["Strength"].default_value = 6.0 * k
        em.inputs["Strength"].keyframe_insert("default_value", frame=f)


# ---------------------------------------------------------------- ペンライト

ROWS = [
    # (名前, 客席の y, 本数, 奥行きのばらつき, 大きさ)
    ("Far", 6.2, 44, 1.0, 1.00),
    ("Mid", 3.2, 30, 1.0, 1.05),
    ("Near", 0.3, 16, 0.8, 1.10),
]
HANDLE_LEN, HANDLE_R = 0.13, 0.017
TUBE_LEN, TUBE_R = 0.24, 0.014


def build_penlights(mats):
    rnd = random.Random(573)
    c = new_coll("Penlights")
    # 形は 1 つ作って使い回す
    handle_me = cyl("PenHandleMesh", HANDLE_R, HANDLE_LEN, segs=14).data
    bpy.data.objects.remove(bpy.data.objects["PenHandleMesh"])
    ring_me = cyl("PenRingMesh", HANDLE_R * 1.08, 0.012, segs=14).data
    bpy.data.objects.remove(bpy.data.objects["PenRingMesh"])
    tube_me = cyl("PenTubeMesh", TUBE_R, TUBE_LEN, segs=14, cap_round=True).data
    bpy.data.objects.remove(bpy.data.objects["PenTubeMesh"])
    handle_me.materials.append(mats["pen_handle"])
    ring_me.materials.append(mats["pen_handle"])
    tube_me.materials.append(mats["pen_tube"])

    pens = []
    for rname, y, n, jit, scale in ROWS:
        span = 7.8 if rname == "Far" else (6.6 if rname == "Mid" else 4.6)
        for i in range(n):
            x = -span + 2 * span * (i + 0.5) / n + rnd.uniform(-0.12, 0.12) * span / n * 4
            yy = y + rnd.uniform(-jit, jit) * 0.5
            z = 1.78 + rnd.uniform(-0.10, 0.22)   # 頭の少し上に掲げる
            root = link(bpy.data.objects.new(f"Pen{rname}{i:02d}", None), c)
            root.empty_display_size = 0.05
            root.location = (x, yy, z)
            root.scale = (scale * 2.0,) * 3
            h = link(bpy.data.objects.new(f"Pen{rname}{i:02d}Handle", handle_me), c)
            r = link(bpy.data.objects.new(f"Pen{rname}{i:02d}Ring", ring_me), c)
            tb = link(bpy.data.objects.new(f"Pen{rname}{i:02d}Tube", tube_me), c)
            r.location = (0, 0, HANDLE_LEN)
            tb.location = (0, 0, HANDLE_LEN + 0.004)
            for o in (h, r, tb):
                o.parent = root
            pens.append({"root": root, "tube": tb, "x": x, "y": yy, "row": rname, "rnd": rnd.random()})
    return pens


def person_mesh():
    """客の影 (肩から上)。暗い中で輪郭だけ分かればよい。"""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * 0.44, v.co.y * 0.26, v.co.z * 0.8 + 0.95))
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(v.co.z > 1.2 for v in e.verts)],
                    offset=0.1, segments=3, affect="EDGES")
    head = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.105)
    bmesh.ops.translate(bm, verts=head["verts"], vec=(0, 0, 1.52))
    bmesh.ops.scale(bm, verts=head["verts"], vec=(0.92, 1.0, 1.12), space=__import__("mathutils").Matrix.Translation((0, 0, -1.52)))
    me = bpy.data.meshes.new("PersonMesh")
    bm.to_mesh(me)
    bm.free()
    return me


def build_crowd(mats, pens):
    rnd = random.Random(1080)
    c = new_coll("Crowd")
    me = person_mesh()
    me.materials.append(mats["crowd"])
    spots = []
    # ペンライトを持つ人 (ペンライトのすぐ後ろ)
    for p in pens:
        spots.append((p["x"] + rnd.uniform(-0.06, 0.06), p["y"] + 0.22))
    # 列の間を埋める、持っていない人
    for y in [x * 1.0 for x in range(-6, 8)]:
        n = 24
        for i in range(n):
            x = -8.5 + 17 * (i + rnd.random() * 0.6) / n
            if any(abs(x - sx) < 0.4 and abs(y - sy) < 0.5 for sx, sy in spots):
                continue
            spots.append((x, y))
    for k, (x, y) in enumerate(spots):
        o = link(bpy.data.objects.new(f"Person{k:03d}", me), c)
        s = rnd.uniform(0.93, 1.07)
        o.location = (x, y, 0)
        o.scale = (s, s, s * rnd.uniform(0.95, 1.05))
        o.rotation_euler = (0, 0, rnd.uniform(-0.25, 0.25))


def add_sine(datablock, path, index, amp, freq, phase):
    fc = find_fcurve(datablock, path, index)
    mod = fc.modifiers.new("FNGENERATOR")
    mod.function_type = "SIN"
    mod.amplitude = amp
    mod.phase_multiplier = 2 * math.pi * freq / FPS
    mod.phase_offset = phase
    mod.use_additive = True


def penlight_intensity(t, order, rnd):
    """ペンライト 1 本の明るさ。order は 0..1 の灯る順番。"""
    t_on = T_LIGHT_ON[0] + (T_LIGHT_ON[1] - T_LIGHT_ON[0] - 0.15) * order
    v = min(max((t - t_on) / 0.12, 0.0), 1.0)
    # 金に変わるときの小さな波 (金以上)
    if TIER in ("gold", "rare"):
        tp = T_GOLD + 0.35 * order
        v += 0.55 * max(0.0, 1 - abs(t - tp) / 0.12)
    if TIER == "rare":
        if T_BLACK[0] <= t < T_HIT:
            v *= max(0.0, 1 - (t - T_BLACK[0]) / 0.08)
        if t >= T_HIT:
            t_on2 = T_HIT + 0.22 * order
            v = min(max((t - t_on2) / 0.06, 0.0), 1.0)
            v += 0.7 * max(0.0, 1 - abs(t - t_on2 - 0.06) / 0.15)
    # ちらつき (ほんの少し)
    v *= 0.94 + 0.06 * math.sin(t * 9.0 + rnd * 40)
    return v


def animate_penlights(pens):
    xs = [p["x"] for p in pens]
    xmin, xmax = min(xs), max(xs)
    row_rank = {"Far": 0.0, "Mid": 0.35, "Near": 0.7}
    for p in pens:
        root, tube, rnd = p["root"], p["tube"], p["rnd"]
        # 灯る順番: 奥の列から手前へ、列の中は左から右へ流れる
        order = 0.7 * row_rank[p["row"]] / 0.7 * 0.55 + 0.45 * (p["x"] - xmin) / (xmax - xmin) + 0.08 * rnd
        order = min(max(order, 0.0), 1.0)
        # 傾きと揺れ
        rr = random.Random(int(rnd * 1e6))
        root.rotation_euler = (math.radians(rr.uniform(-14, 6)), math.radians(rr.uniform(-16, 16)), 0)
        root.keyframe_insert("rotation_euler", frame=1)
        freq = rr.uniform(0.9, 1.25)
        add_sine(root, "rotation_euler", 1, math.radians(rr.uniform(8, 13)), freq, rr.uniform(0, 6.28))
        add_sine(root, "rotation_euler", 0, math.radians(rr.uniform(2, 4)), freq * 2, rr.uniform(0, 6.28))
        # 明るさ (Object Info の Color.r)
        for f in range(1, NFRAMES + 1):
            t = (f - 1) / FPS
            v = penlight_intensity(t, order, rnd)
            set_key(tube, "color", f, v, index=0)
        fc = find_fcurve(tube, "color", 0)
        for kp in fc.keyframe_points:
            kp.interpolation = "LINEAR"


# ---------------------------------------------------------------- チケット

TICKET_W, TICKET_H, TICKET_T = 0.60, 1.00, 0.012
CORNER = 0.045                 # 角丸 (幅の約 7%)
STUB_FROM_BOTTOM = 0.27        # 半券の切り取り線の高さ
NOTCH_R = 0.045                # 左右の半円の切り欠き
BAND_H = 0.13                  # 上のペンライト色の帯


def ticket_outline(w, h, rc, ys, rn, seg=10):
    """角丸の長方形に、高さ ys で左右の半円の切り欠きを入れた輪郭 (反時計回り)。原点は中心。"""
    pts = []
    hw, hh = w / 2, h / 2

    def arc(cx, cy, r, a0, a1, n):
        for k in range(n + 1):
            a = a0 + (a1 - a0) * k / n
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))

    yn = -hh + ys
    # 下辺 → 右下角
    arc(hw - rc, -hh + rc, rc, -math.pi / 2, 0, seg)
    # 右辺の切り欠き (内側へ凹む半円)
    arc(hw, yn, rn, -math.pi / 2, -3 * math.pi / 2, seg * 2)
    # 右上角
    arc(hw - rc, hh - rc, rc, 0, math.pi / 2, seg)
    # 左上角
    arc(-hw + rc, hh - rc, rc, math.pi / 2, math.pi, seg)
    # 左辺の切り欠き
    arc(-hw, yn, rn, math.pi / 2, -math.pi / 2, seg * 2)
    # 左下角
    arc(-hw + rc, -hh + rc, rc, math.pi, 3 * math.pi / 2, seg)
    # 右の切り欠きは時計回りに凹ませるため向きを直す
    return pts


def ticket_mesh(name):
    pts = ticket_outline(TICKET_W, TICKET_H, CORNER, STUB_FROM_BOTTOM, NOTCH_R)
    # 重なった点を除く
    clean = []
    for p in pts:
        if not clean or (Vector(p) - Vector(clean[-1])).length > 1e-6:
            clean.append(p)
    if (Vector(clean[0]) - Vector(clean[-1])).length < 1e-6:
        clean.pop()
    bm = bmesh.new()
    verts = [bm.verts.new((x, y, -TICKET_T / 2)) for x, y in clean]
    face = bm.faces.new(verts)
    bmesh.ops.triangulate(bm, faces=[face], quad_method="BEAUTY", ngon_method="EAR_CLIP")
    ex = bmesh.ops.extrude_face_region(bm, geom=bm.faces[:])
    top = [g for g in ex["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=top, vec=(0, 0, TICKET_T))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = False
    return me


def mat_ticket(name):
    """紙。物体座標で帯・切り取り線を描き分ける。表 (+Z) にだけ刷る。"""
    m = bpy.data.materials.new(name)
    nt, out = nodes_of(m)
    N = nt.nodes
    L = nt.links.new
    tc = N.new("ShaderNodeTexCoord")
    sep = N.new("ShaderNodeSeparateXYZ")
    L(tc.outputs["Object"], sep.inputs[0])
    geo = N.new("ShaderNodeNewGeometry")
    nsep = N.new("ShaderNodeSeparateXYZ")
    L(geo.outputs["Normal"], nsep.inputs[0])

    def math_node(op, a=None, b=None, va=0.0, vb=0.0):
        n = N.new("ShaderNodeMath")
        n.operation = op
        n.inputs[0].default_value = va
        n.inputs[1].default_value = vb
        if a is not None:
            L(a, n.inputs[0])
        if b is not None:
            L(b, n.inputs[1])
        return n

    # 表面かどうか (法線を物体座標で見るため Object 座標の Z で判定)
    front = math_node("GREATER_THAN", sep.outputs["Z"], None, vb=TICKET_T * 0.45)
    # 帯: 上端から BAND_H
    band = math_node("GREATER_THAN", sep.outputs["Y"], None, vb=TICKET_H / 2 - BAND_H)
    band_f = math_node("MULTIPLY", band.outputs[0], front.outputs[0])
    # 切り取り線: 線の幅と点線の繰り返し
    yline = -TICKET_H / 2 + STUB_FROM_BOTTOM
    dy = math_node("SUBTRACT", sep.outputs["Y"], None, vb=yline)
    ady = math_node("ABSOLUTE", dy.outputs[0])
    on_line = math_node("LESS_THAN", ady.outputs[0], None, vb=0.0035)
    xs = math_node("MULTIPLY", sep.outputs["X"], None, vb=1 / 0.022)
    fr_ = math_node("FRACT", xs.outputs[0])
    dash = math_node("LESS_THAN", fr_.outputs[0], None, vb=0.55)
    inside = math_node("LESS_THAN", math_node("ABSOLUTE", sep.outputs["X"]).outputs[0], None,
                       vb=TICKET_W / 2 - NOTCH_R - 0.012)
    perf = math_node("MULTIPLY", math_node("MULTIPLY", on_line.outputs[0], dash.outputs[0]).outputs[0],
                     math_node("MULTIPLY", inside.outputs[0], front.outputs[0]).outputs[0])

    if MASK:
        # 帯だけ白く光らせ、ほかは真っ黒 (チケットの後ろの光を隠す)
        e = N.new("ShaderNodeEmission")
        e.inputs["Color"].default_value = WHITE
        L(band_f.outputs[0], e.inputs["Strength"])
        L(e.outputs[0], out.inputs[0])
        return m

    p = N.new("ShaderNodeBsdfPrincipled")
    p.inputs["Roughness"].default_value = 0.85
    p.inputs["Specular IOR Level"].default_value = 0.25
    mix_dash = N.new("ShaderNodeMix")
    mix_dash.data_type = "RGBA"
    mix_dash.inputs["A"].default_value = PAPER
    mix_dash.inputs["B"].default_value = INK_DASH
    L(perf.outputs[0], mix_dash.inputs["Factor"])
    mix_band = N.new("ShaderNodeMix")
    mix_band.data_type = "RGBA"
    L(mix_dash.outputs["Result"], mix_band.inputs["A"])
    mix_band.inputs["B"].default_value = BLACK     # 帯は会場では黒く抜き、色はマスクで乗せる
    L(band_f.outputs[0], mix_band.inputs["Factor"])
    L(mix_band.outputs["Result"], p.inputs["Base Color"])
    # 紙が暗い会場でも読めるよう、紙そのものを少し光らせる (帯は光らせない)
    L(mix_band.outputs["Result"], p.inputs["Emission Color"])
    p.inputs["Emission Strength"].default_value = 0.8
    L(p.outputs[0], out.inputs[0])
    return m


def ticket_layout():
    """最後に並ぶ位置 (中心, 大きさの倍率)。"""
    cy, cz = 5.2, 4.35
    if COUNT == 1:
        return [((0.0, cy, cz), 2.3)]
    s = 1.12
    w, h = TICKET_W * s, TICKET_H * s
    gx, gz = 0.11, 0.14
    out = []
    for row in range(2):
        for col in range(5):
            x = (col - 2) * (w + gx)
            z = cz + (0.5 - row) * (h + gz)
            out.append(((x, cy, z), s))
    return out


def build_tickets(mat):
    c = new_coll("Tickets")
    me = ticket_mesh("TicketMesh")
    me.materials.append(mat)
    rnd = random.Random(2340)
    for i, (pos, s) in enumerate(ticket_layout()):
        o = link(bpy.data.objects.new(f"Ticket{i:02d}", me), c)
        o.scale = (s, s, s)
        o.rotation_mode = "XYZ"
        # 立てて正面 (-Y) に向ける
        base_rot = Vector((math.radians(90 - 4), 0, 0))
        t0 = T_TICKET + 0.028 * i
        land = t0 + 0.42
        start = Vector(pos) + Vector((rnd.uniform(-0.6, 0.6), rnd.uniform(-0.8, 0.4), 7.5))
        # 落ち始めるまでは描かない
        for hide, f in ((True, 1), (False, fr(t0))):
            o.hide_render = o.hide_viewport = hide
            o.keyframe_insert("hide_render", frame=f)
            o.keyframe_insert("hide_viewport", frame=f)
        # 落ちてくる前は画面の外で待つ
        set_key(o, "location", 1, start)
        set_key(o, "location", fr(t0), start)
        set_key(o, "location", fr(land - 0.08), Vector(pos) + Vector((0, 0, -0.06)))
        set_key(o, "location", fr(land), Vector(pos))
        set_key(o, "location", NFRAMES + 2, Vector(pos) + Vector((0, 0, 0.02)))
        spin = Vector((rnd.uniform(-1.2, 1.2), rnd.uniform(-2.4, 2.4), rnd.uniform(-0.9, 0.9)))
        set_key(o, "rotation_euler", 1, base_rot + spin)
        set_key(o, "rotation_euler", fr(t0), base_rot + spin)
        set_key(o, "rotation_euler", fr(land - 0.08), base_rot + Vector((math.radians(-5), 0, rnd.uniform(-0.04, 0.04))))
        set_key(o, "rotation_euler", fr(land), base_rot)
        for k in range(3):
            ease_all(o, "location", k)
            ease_all(o, "rotation_euler", k)
        # 落ちる区間は加速して見えるよう、最初の鍵の出口を短くする
        for k in range(3):
            fc = find_fcurve(o, "location", k)
            kps = sorted(fc.keyframe_points, key=lambda kp: kp.co.x)
            kps[0].interpolation = "CONSTANT"
            kps[1].interpolation = "QUAD"
            kps[1].easing = "EASE_IN"
    return c


# ---------------------------------------------------------------- カメラ

def build_camera():
    cd = bpy.data.cameras.new("Camera")
    cd.lens = 40
    cd.sensor_fit = "HORIZONTAL"
    cd.sensor_width = 36
    cd.clip_end = 200
    cam = link(bpy.data.objects.new("Camera", cd))
    bpy.context.scene.camera = cam
    tgt = link(bpy.data.objects.new("CameraTarget", None))
    tr = cam.constraints.new("TRACK_TO")
    tr.target = tgt
    tr.track_axis = "TRACK_NEGATIVE_Z"
    tr.up_axis = "UP_Y"
    # 客席の後ろからゆっくりステージへ寄る
    set_key(cam, "location", 1, Vector((0.7, -13.5, 7.4)))
    set_key(cam, "location", fr(3.45), Vector((0.0, -3.6, 5.1)))
    set_key(cam, "location", NFRAMES, Vector((0.0, -3.35, 5.05)))
    set_key(tgt, "location", 1, Vector((0.3, 12.0, 1.2)))
    set_key(tgt, "location", fr(3.45), Vector((0.0, 12.0, 2.3)))
    set_key(tgt, "location", NFRAMES, Vector((0.0, 12.0, 2.3)))
    for k in range(3):
        fc = find_fcurve(cam, "location", k)
        kps = sorted(fc.keyframe_points, key=lambda kp: kp.co.x)
        for kp in kps:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = kp.handle_right_type = "AUTO_CLAMPED"
        ease_all(tgt, "location", k)
    return cam


# ---------------------------------------------------------------- 世界・描画設定

def build_world():
    w = bpy.data.worlds.new("World")
    bpy.context.scene.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    if MASK:
        bg.inputs["Color"].default_value = BLACK
        bg.inputs["Strength"].default_value = 0.0
        return
    bg.inputs["Color"].default_value = SEAT
    # 暗転では少しだけ落とす
    for f in range(1, NFRAMES + 1):
        t = (f - 1) / FPS
        k = 0.35 + 0.65 * min(max((t - 0.2) / 0.8, 0), 1)
        if TIER == "rare" and T_BLACK[0] <= t < T_HIT:
            k = 0.3
        bg.inputs["Strength"].default_value = k
        bg.inputs["Strength"].keyframe_insert("default_value", frame=f)


def setup_render():
    s = bpy.context.scene
    s.render.engine = "BLENDER_EEVEE"
    s.render.resolution_x = 1080
    s.render.resolution_y = 2340
    s.render.resolution_percentage = OPT["scale"]
    s.render.fps = FPS
    s.frame_start = 1
    s.frame_end = NFRAMES
    s.render.film_transparent = False
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    s.view_settings.exposure = 0.0
    s.view_settings.gamma = 1.0
    ee = s.eevee
    ee.taa_render_samples = 24
    ee.use_raytracing = False
    ee.volumetric_tile_size = "4"
    ee.volumetric_samples = 64
    ee.volumetric_start = 0.5
    ee.volumetric_end = 40.0
    ee.use_volumetric_shadows = True
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "BW" if MASK else "RGB"
    s.render.image_settings.color_depth = "8"
    s.render.image_settings.compression = 40
    build_compositor()


def build_compositor():
    s = bpy.context.scene
    tree = bpy.data.node_groups.new("Compositor", "CompositorNodeTree")
    s.compositing_node_group = tree
    tree.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    rl = tree.nodes.new("CompositorNodeRLayers")
    out = tree.nodes.new("NodeGroupOutput")
    g = tree.nodes.new("CompositorNodeGlare")

    def setin(name, val):
        try:
            g.inputs[name].default_value = val
        except Exception as e:  # noqa: BLE001
            print("glare input", name, e)

    setin("Type", "Bloom")
    setin("Quality", "High")
    if MASK:
        setin("Threshold", 0.6)
        setin("Strength", 0.9)
        setin("Size", 0.42)
    else:
        setin("Threshold", 0.9)
        setin("Strength", 0.35)
        setin("Size", 0.5)
    tree.links.new(rl.outputs["Image"], g.inputs["Image"])
    tree.links.new(g.outputs["Image"], out.inputs[0])


# ---------------------------------------------------------------- 組み立て

def build():
    reset()
    setup_render()
    if MASK:
        black = mat_black("MaskBlack")
        gray = mat_surface("MaskCatch", (0.55, 0.55, 0.55, 1), rough=0.7, spec=0.2)
        mats = {
            "seat": black, "stage_floor": gray, "stage_wall": gray, "wall_seam": black,
            "metal": black, "pen_handle": black, "crowd": black,
            "pen_tube": mat_obj_emit("PenTubeMask", WHITE, 2.6),
            "spot_lens": mat_emit("SpotLens", WHITE, 0.0),
            "haze": mat_volume("Haze", 0.045),
        }
    else:
        mats = {
            "seat": mat_surface("Seat", SEAT, rough=0.9, emit=SEAT, emit_strength=0.5),
            "stage_floor": mat_surface("StageFloor", STAGE_FLOOR, rough=0.35, spec=0.6),
            "stage_wall": mat_surface("StageWall", STAGE_WALL, rough=0.8),
            "wall_seam": mat_surface("WallSeam", srgb("#24212E"), rough=0.6, emit=srgb("#24212E"), emit_strength=0.4),
            "metal": mat_surface("Metal", METAL, rough=0.45, metal=0.9),
            "pen_handle": mat_surface("PenHandle", srgb("#2A2830"), rough=0.5),
            "crowd": mat_surface("Crowd", srgb("#0C0B11"), rough=0.55, spec=0.6),
            # 消えた筒: うっすら透けた乳白の樹脂。光はマスクにだけ出す
            "pen_tube": mat_surface("PenTubeOff", srgb("#3B3946"), rough=0.3, spec=0.7),
            "spot_lens": mat_emit("SpotLens", srgb("#FFF6E8"), 0.0),
            "haze": mat_volume("Haze", 0.045),
        }
    build_venue(mats)
    spots = build_spots(mats)
    animate_spots(spots, mats["spot_lens"])
    pens = build_penlights(mats)
    animate_penlights(pens)
    build_crowd(mats, pens)
    build_tickets(mat_ticket("Ticket"))
    build_camera()
    build_world()
    s = bpy.context.scene
    s["gacha_tier"] = TIER
    s["gacha_count"] = COUNT
    s["gacha_mode"] = MODE
    s.frame_set(1)


def main():
    build()
    if OPT["save"]:
        path = os.path.abspath(OPT["save"])
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=path, compress=True)
        print("saved", path)
    if OPT["render"]:
        s = bpy.context.scene
        outdir = os.path.abspath(OPT["render"])
        spec = OPT["frames"] or f"1-{NFRAMES}"
        if "," in spec or "-" not in spec:
            # 飛び飛びのフレーム (試し描き用)
            for f in (int(x) for x in spec.split(",")):
                s.frame_set(f)
                s.render.filepath = os.path.join(outdir, f"{f:04d}")
                bpy.ops.render.render(write_still=True)
        else:
            a, b = (int(x) for x in spec.split("-"))
            s.frame_start, s.frame_end = a, b
            s.render.filepath = os.path.join(outdir, "####")
            bpy.ops.render.render(animation=True)


main()
