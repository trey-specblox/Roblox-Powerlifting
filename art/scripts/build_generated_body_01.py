"""One growing body from the Roblox-generated ladder (2026-12-03, EXPERIMENTAL look prototype).

Inputs : D:\\ClaudeScratch\\genmesh\\assembled\\<Body>.npz from gen_ladder_assemble.py
         (Novice, Strong, High, Top, FatUntrained, FatStrong; Roblox axes, Y up, faces -Z).
Method :
  1. Every generated body is re-posed to the Top body's pose (arms and legs rotated at the shoulder,
     elbow, hip and knee with soft joint weights, so no seams or kinks appear).
  2. ONE shared base mesh is made from the Top body (voxel remesh + QuadriFlow), so every stage has the
     same vertices.
  3. That base is laid onto each re-posed body: a rough per-part fit from the joint positions, then
     repeated nearest-surface steps with smoothing (each base part only snaps onto the same part).
  4. The results become shape keys of one mesh: Novice -> Strong -> High -> Top -> TopPlus (pushed past
     the generator's top), plus fat deltas measured at the skinny end (FatUntrained - Novice) and at the
     strong end (FatStrong - Top). Body(muscle, fat) = Lean(muscle) + fat * FatDelta(muscle).
Outputs: art/blender/GeneratedBody_01.blend, renders in art/previews/GeneratedBody01/.
Run    : blender -b --python art/scripts/build_generated_body_01.py
Env    : GENBODY_FACES (QuadriFlow target faces, default 7000), GENBODY_PLUS (how far past Top, default 0.6)
"""
import os, sys, json, math, time
import numpy as np
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
ASM = r"D:\ClaudeScratch\genmesh\assembled"
OUT_BLEND = os.path.join(REPO, "art", "blender", "GeneratedBody_01.blend")
PREV = os.path.join(REPO, "art", "previews", "GeneratedBody01")
os.makedirs(PREV, exist_ok=True)
FACES = int(os.environ.get("GENBODY_FACES", "7000"))
PLUS = float(os.environ.get("GENBODY_PLUS", "0.6"))

PARTS = ["UpperTorso", "LowerTorso", "Head",
         "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
         "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
PI = {p: i for i, p in enumerate(PARTS)}
BODIES = ["Novice", "Strong", "High", "Top", "FatUntrained", "FatStrong"]
BASE = "Top"
SKIN = (0.92, 0.72, 0.57, 1.0)
t0 = time.time()


def log(*a):
    print(f"[{time.time() - t0:6.1f}s]", *a, flush=True)


# ---------------------------------------------------------------- data
def load(body):
    d = np.load(os.path.join(ASM, body + ".npz"))
    j = json.loads(str(d["joints"]))
    J = {
        "neck": j["UpperTorso>Head"], "waist": j["UpperTorso>LowerTorso"],
        "Lsh": j["UpperTorso>LeftUpperArm"], "Lel": j["LeftUpperArm>LeftLowerArm"], "Lwr": j["LeftLowerArm>LeftHand"],
        "Rsh": j["UpperTorso>RightUpperArm"], "Rel": j["RightUpperArm>RightLowerArm"], "Rwr": j["RightLowerArm>RightHand"],
        "Lhip": j["LowerTorso>LeftUpperLeg"], "Lkn": j["LeftUpperLeg>LeftLowerLeg"], "Lan": j["LeftLowerLeg>LeftFoot"],
        "Rhip": j["LowerTorso>RightUpperLeg"], "Rkn": j["RightUpperLeg>RightLowerLeg"], "Ran": j["RightLowerLeg>RightFoot"],
    }
    return {"v": d["v"].astype(np.float64), "f": d["f"].astype(np.int64), "part": d["part"].astype(np.int64),
            "J": {k: np.array(v) for k, v in J.items()}}


def edges_of(f):
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    e.sort(axis=1)
    return np.unique(e, axis=0)


def smooth(vals, E, n, iters, lam=0.5, fixed=None):
    vals = vals.copy()
    deg = np.bincount(E.ravel(), minlength=n).astype(np.float64)
    deg[deg == 0] = 1
    for _ in range(iters):
        acc = np.zeros_like(vals)
        np.add.at(acc, E[:, 0], vals[E[:, 1]])
        np.add.at(acc, E[:, 1], vals[E[:, 0]])
        avg = acc / deg[:, None] if vals.ndim == 2 else acc / deg
        new = vals + lam * (avg - vals)
        if fixed is not None:
            new[fixed] = vals[fixed]
        vals = new
    return vals


def rot_between(u, v):
    u = u / np.linalg.norm(u); v = v / np.linalg.norm(v)
    c = float(np.dot(u, v)); ax = np.cross(u, v); s = np.linalg.norm(ax)
    if s < 1e-9:
        return np.eye(3)
    ax /= s
    K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
    return np.eye(3) + s * K + (1 - c) * K @ K


# bones: name, parts it carries, joint at its root, joint at its tip, parent bone
BONES = [
    ("root", ["UpperTorso", "LowerTorso", "Head"], None, None, None),
    ("LUA", ["LeftUpperArm"], "Lsh", "Lel", "root"), ("LLA", ["LeftLowerArm", "LeftHand"], "Lel", "Lwr", "LUA"),
    ("RUA", ["RightUpperArm"], "Rsh", "Rel", "root"), ("RLA", ["RightLowerArm", "RightHand"], "Rel", "Rwr", "RUA"),
    ("LUL", ["LeftUpperLeg"], "Lhip", "Lkn", "root"), ("LLL", ["LeftLowerLeg", "LeftFoot"], "Lkn", "Lan", "LUL"),
    ("RUL", ["RightUpperLeg"], "Rhip", "Rkn", "root"), ("RLL", ["RightLowerLeg", "RightFoot"], "Rkn", "Ran", "RUL"),
]


def soft_weights(part, E, iters=40):
    n = len(part)
    W = np.zeros((n, len(BONES)))
    for bi, (_, parts, *_r) in enumerate(BONES):
        for p in parts:
            W[part == PI[p], bi] = 1.0
    W = smooth(W, E, n, iters, 0.5)
    W /= W.sum(1, keepdims=True)
    return W


def repose(body, ref):
    """Rotate body's limbs so every bone points the same way as in ref (forward kinematics, soft weights)."""
    v, J = body["v"], body["J"]
    E = edges_of(body["f"])
    W = soft_weights(body["part"], E)
    T = {}  # bone -> (R, t) acting as x -> R x + t
    newJ = dict(J)
    for name, parts, a, b, parent in BONES:
        if parent is None:
            T[name] = (np.eye(3), np.zeros(3)); continue
        Rp, tp = T[parent]
        a_new = Rp @ J[a] + tp
        dir_now = Rp @ (J[b] - J[a])
        R = rot_between(dir_now, ref["J"][b] - ref["J"][a]) @ Rp
        t = a_new - R @ J[a]
        T[name] = (R, t)
        newJ[a] = a_new; newJ[b] = R @ J[b] + t
    out = np.zeros_like(v)
    for bi, (name, *_r) in enumerate(BONES):
        R, t = T[name]
        out += W[:, bi:bi + 1] * (v @ R.T + t)
    return {"v": out, "f": body["f"], "part": body["part"], "J": newJ, "E": E}


# ---------------------------------------------------------------- Blender helpers
def rb2bl(p):
    p = np.asarray(p)
    return np.stack([-p[..., 0], p[..., 2], p[..., 1]], axis=-1)


def bl2rb(p):
    p = np.asarray(p)
    return np.stack([-p[..., 0], p[..., 2], p[..., 1]], axis=-1)


def make_obj(name, v_rb, f, coll):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(x) for x in rb2bl(v_rb)], [], [tuple(int(i) for i in x) for x in f])
    me.update()
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    return ob


def skin_material():
    m = bpy.data.materials.get("GenSkin") or bpy.data.materials.new("GenSkin")
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = SKIN
    bsdf.inputs["Roughness"].default_value = 0.55
    m.use_backface_culling = True
    return m


# ---------------------------------------------------------------- main
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
work = bpy.data.collections.new("Work"); scene.collection.children.link(work)

raw = {b: load(b) for b in BODIES}
ref = raw[BASE]
posed = {}
for b in BODIES:
    posed[b] = repose(raw[b], ref) if b != BASE else dict(ref, E=edges_of(ref["f"]))
    log("reposed", b, "height", round(float(np.ptp(posed[b]["v"][:, 1])), 3))

# --- shared base mesh from the Top body
top_ob = make_obj("TopSource", posed[BASE]["v"], posed[BASE]["f"], work)
bpy.context.view_layer.objects.active = top_ob
top_ob.select_set(True)
top_ob.data.remesh_voxel_size = 0.028
bpy.ops.object.voxel_remesh()
log("voxel remesh", len(top_ob.data.polygons))
# QuadriFlow refuses this mesh, so reduce with Decimate (collapse) to the target triangle count instead
bm = bmesh.new(); bm.from_mesh(top_ob.data)
bmesh.ops.triangulate(bm, faces=bm.faces[:])
bm.to_mesh(top_ob.data); bm.free()
dec = top_ob.modifiers.new("Dec", "DECIMATE")
dec.ratio = min(1.0, (2 * FACES) / len(top_ob.data.polygons))
bpy.ops.object.modifier_apply(modifier="Dec")
bm = bmesh.new(); bm.from_mesh(top_ob.data)
bmesh.ops.triangulate(bm, faces=bm.faces[:])
bm.to_mesh(top_ob.data); bm.free()
log("decimated to", len(top_ob.data.polygons), "tris")
base_v = bl2rb(np.array([vv.co[:] for vv in top_ob.data.vertices]))
base_f = np.array([p.vertices[:] for p in top_ob.data.polygons], dtype=np.int64)
nb = len(base_v)
E_base = edges_of(base_f)
log("base mesh", nb, "verts", len(base_f), "tris")

# part label of each base vertex = label of the nearest Top vertex
kd = KDTree(len(ref["v"]))
for i, p in enumerate(posed[BASE]["v"]):
    kd.insert(p, i)
kd.balance()
base_part = np.array([ref["part"][kd.find(p)[1]] for p in base_v])
W_base = soft_weights(base_part, E_base, iters=12)


def part_bvhs(body):
    """One BVH per part, so a base vertex can only snap onto the same body part."""
    out = {}
    v, f, part = body["v"], body["f"], body["part"]
    fpart = part[f[:, 0]]
    for p in range(len(PARTS)):
        sel = f[fpart == p]
        if len(sel) == 0:
            continue
        used, inv = np.unique(sel, return_inverse=True)
        out[p] = BVHTree.FromPolygons([tuple(x) for x in v[used]], [tuple(x) for x in inv.reshape(-1, 3)])
    return out


# rough per-part fit: map each base part from the base joints to the target joints
SEG = {"LeftUpperArm": ("Lsh", "Lel"), "LeftLowerArm": ("Lel", "Lwr"), "RightUpperArm": ("Rsh", "Rel"),
       "RightLowerArm": ("Rel", "Rwr"), "LeftUpperLeg": ("Lhip", "Lkn"), "LeftLowerLeg": ("Lkn", "Lan"),
       "RightUpperLeg": ("Rhip", "Rkn"), "RightLowerLeg": ("Rkn", "Ran")}
END = {"Head": "neck", "LeftHand": "Lwr", "RightHand": "Rwr", "LeftFoot": "Lan", "RightFoot": "Ran"}


def rough_fit(x, Jb, Jt):
    out = x.copy()
    for p, pi in PI.items():
        m = base_part == pi
        if p in SEG:
            a, b = SEG[p]
            ab, bb, at, bt = Jb[a], Jb[b], Jt[a], Jt[b]
            ax = (bb - ab) / np.linalg.norm(bb - ab)
            s = np.linalg.norm(bt - at) / np.linalg.norm(bb - ab)
            d = x[m] - ab
            along = d @ ax
            out[m] = at + d + np.outer(along * (s - 1), ax)
        elif p in END:
            out[m] = x[m] + (Jt[END[p]] - Jb[END[p]])
        else:  # torsos: scale between the joints
            if p == "UpperTorso":
                cb = (Jb["Lsh"] + Jb["Rsh"]) / 2; ct = (Jt["Lsh"] + Jt["Rsh"]) / 2
                sx = abs(Jt["Lsh"][0] - Jt["Rsh"][0]) / abs(Jb["Lsh"][0] - Jb["Rsh"][0])
                sy = abs(Jt["neck"][1] - Jt["waist"][1]) / abs(Jb["neck"][1] - Jb["waist"][1])
            else:
                cb = Jb["waist"]; ct = Jt["waist"]
                sx = abs(Jt["Lhip"][0] - Jt["Rhip"][0]) / abs(Jb["Lhip"][0] - Jb["Rhip"][0])
                sy = abs(Jt["waist"][1] - (Jt["Lhip"][1] + Jt["Rhip"][1]) / 2) / abs(Jb["waist"][1] - (Jb["Lhip"][1] + Jb["Rhip"][1]) / 2)
            sc = np.array([sx, sy, (sx + sy) / 2])
            out[m] = ct + (x[m] - cb) * sc
    # blend the per-part moves softly across the joints
    disp = smooth(out - x, E_base, nb, 10, 0.5)
    return x + disp


def fit_to(body_name):
    tgt = posed[body_name]
    bv = part_bvhs(tgt)
    x = rough_fit(base_v, posed[BASE]["J"], tgt["J"])
    sched = [(0.6, 8)] * 6 + [(0.8, 4)] * 4 + [(1.0, 2)] * 3 + [(1.0, 0)]
    for alpha, sm in sched:
        near = np.empty_like(x)
        for i in range(nb):
            hit = bv[base_part[i]].find_nearest(Vector(x[i]))
            near[i] = hit[0][:] if hit[0] is not None else x[i]
        d = near - x
        if sm:
            d = smooth(d, E_base, nb, sm, 0.5)
        x = x + alpha * d
    # light relax so the triangles stay even, then one last snap
    x = smooth(x, E_base, nb, 1, 0.25)
    err = []
    for i in range(nb):
        hit = bv[base_part[i]].find_nearest(Vector(x[i]))
        err.append(hit[3] if hit[3] is not None else 0)
    err = np.array(err)
    log(f"fit {body_name}: mean gap {err.mean():.4f} max {err.max():.4f} studs")
    return x


fits = {b: fit_to(b) for b in BODIES}


# --- clean-ups shared by every stage (masks made once on the base mesh)
def taubin(x, mask, iters, lam=0.5, mu=-0.53):
    m = mask[:, None]
    for _ in range(iters):
        x = x + m * lam * (smooth(x, E_base, nb, 1, 1.0) - x)
        x = x + m * mu * (smooth(x, E_base, nb, 1, 1.0) - x)
    return x


Jb = posed[BASE]["J"]
y = base_v[:, 1]
# shorts zone: the generator models shorts as a raised layer (hem steps, a lump at the crotch)
shorts = (base_part == PI["LowerTorso"]).astype(float)
for side in ("L", "R"):
    hip, kn = Jb[side + "hip"][1], Jb[side + "kn"][1]
    t = (hip - y) / (hip - kn)
    leg = (base_part == PI[("Left" if side == "L" else "Right") + "UpperLeg"])
    shorts = np.maximum(shorts, leg * np.clip((0.68 - t) / 0.2, 0, 1))
shorts = np.clip(smooth(shorts, E_base, nb, 6, 0.5), 0, 1)
# tank zone (painted-on tank edges show as small steps on the plainer bodies)
tank = np.isin(base_part, [PI["UpperTorso"], PI["LeftUpperArm"], PI["RightUpperArm"]]).astype(float)
tank = np.clip(smooth(tank, E_base, nb, 4, 0.5), 0, 1)
# head: every stage keeps the Novice head (in the game the player's own head replaces it)
#   only the skull/face above the jaw is locked; each stage keeps its own neck so it flows into its traps
hy0 = Jb["neck"][1]
hy1 = base_v[base_part == PI["Head"], 1].max()
head = (base_part == PI["Head"]) * np.clip((y - (hy0 + 0.14 * (hy1 - hy0))) / (0.16 * (hy1 - hy0)), 0, 1)
head = np.clip(smooth(head.astype(float), E_base, nb, 2, 0.5), 0, 1)
for b in BODIES:
    x = taubin(fits[b], shorts, 25)
    if b in ("Novice", "FatUntrained", "Strong"):
        x = taubin(x, tank * 0.8, 6)
    off = raw[b]["J"]["neck"] - raw["Novice"]["J"]["neck"]
    if b != "Novice":
        x = x * (1 - head[:, None]) + (fits["Novice"] + off) * head[:, None]
    fits[b] = x

# flipped-triangle check (a fold shows as a triangle facing the other way than on the base)
def tri_normals(v):
    a, b, c = v[base_f[:, 0]], v[base_f[:, 1]], v[base_f[:, 2]]
    n = np.cross(b - a, c - a)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)
n0 = tri_normals(base_v)
for b in BODIES:
    flips = int((np.einsum("ij,ij->i", tri_normals(fits[b]), n0) < 0).sum())
    log(f"{b}: folded triangles vs base {flips} / {len(base_f)}")

# pushed past the top: carry on in the High -> Top direction
#   (the direction is smoothed first so small surface noise is not blown up, e.g. wrinkles at the traps)
fits["TopPlus"] = fits["Top"] + PLUS * smooth(fits["Top"] - fits["High"], E_base, nb, 6, 0.5)

# ---------------------------------------------------------------- one mesh with shape keys
for ob in list(work.objects):
    bpy.data.objects.remove(ob, do_unlink=True)
body_coll = bpy.data.collections.new("GeneratedBody"); scene.collection.children.link(body_coll)
ob = make_obj("GeneratedBody_01", fits["Novice"], base_f, body_coll)
ob.data.materials.append(skin_material())
for p in ob.data.polygons:
    p.use_smooth = True
ob.shape_key_add(name="Basis")
for k in ["Strong", "High", "Top", "TopPlus", "FatUntrained", "FatStrong"]:
    sk = ob.shape_key_add(name=k)
    co = rb2bl(fits[k])
    sk.data.foreach_set("co", co.ravel())
ob["tri_budget"] = len(base_f)  # look prototype only: production gets its own 5k budget + baked normal maps
ob["note"] = "EXPERIMENTAL look prototype, not for upload"

LADDER = ["Novice", "High", "Top", "TopPlus"]  # Strong dropped (block head, boxy torso); Novice->High blends replace it
lean = np.stack([fits[k] for k in LADDER])
fat_lo = fits["FatUntrained"] - fits["Novice"]       # fat measured on the skinny body
fat_hi = fits["FatStrong"] - fits["Top"]             # fat measured on the strong body


def body_at(m, fat, width=1.0):
    """m: 0..3 along LADDER (fractions blend smoothly), fat: 0..1, width: weight-class slider (x and z)."""
    i = min(int(math.floor(m)), len(LADDER) - 2); u = m - i
    base = lean[i] * (1 - u) + lean[i + 1] * u
    t = min(m / 2.0, 1.0)
    v = base + fat * (fat_lo * (1 - t) + fat_hi * t)
    c = v.mean(0)
    v = c + (v - c) * np.array([width, 1.0, width])
    v[:, 1] -= v[:, 1].min()
    return v


np.savez(os.path.join(ASM, "GeneratedBody_01_fits.npz"), f=base_f, part=base_part,
         **{k: v for k, v in fits.items()})
bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
log("saved", OUT_BLEND)

# ---------------------------------------------------------------- preview renders (Preview collection)
prev = bpy.data.collections.new("Preview"); scene.collection.children.link(prev)
body_coll.hide_render = True
mat = skin_material()


def place(v, x_off, name):
    o = make_obj(name, v + np.array([-x_off, 0, 0]), base_f, prev)  # Roblox +x = Blender -x: keep left-to-right order
    o.data.materials.append(mat)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def setup_render(w, h):
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("W"); scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.36, 0.40, 0.47, 1); bg.inputs[1].default_value = 0.9
    for nm, rot, en in [("Key", (math.radians(50), 0, math.radians(-40)), 4.5), ("Fill", (math.radians(75), 0, math.radians(45)), 0.8),
                        ("Rim", (math.radians(115), 0, math.radians(170)), 2.2)]:
        ld = bpy.data.lights.new(nm, "SUN"); ld.energy = en
        lo = bpy.data.objects.new(nm, ld); lo.rotation_euler = rot; prev.objects.link(lo)


def camera(loc, look, ortho):
    cd = bpy.data.cameras.new("Cam")
    if ortho:
        cd.type = "ORTHO"; cd.ortho_scale = ortho
    else:
        cd.lens = 50
    co = bpy.data.objects.new("Cam", cd); prev.objects.link(co)
    co.location = loc
    d = Vector(look) - Vector(loc)
    co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    scene.camera = co
    return co


def clear_preview():
    for o in list(prev.objects):
        if o.type == "MESH":
            bpy.data.objects.remove(o, do_unlink=True)


def render(path):
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    log("render", path)


MSTEPS = [0, 0.5, 1, 2, 3]  # Novice, half-way to High, High, Top, TopPlus
setup_render(2000, 900)
# 1) muscle ladder, lean
clear_preview()
for i, m in enumerate(MSTEPS):
    place(body_at(m, 0), (i - 2) * 5.6, f"L{i}")
cam = camera((0, -60, 3.0), (0, 0, 3.0), 29)
render(os.path.join(PREV, "Body01_MuscleLadder_Front.png"))
cam.location = (40, -50, 8); d = Vector((0, 0, 3)) - cam.location; cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
render(os.path.join(PREV, "Body01_MuscleLadder_Threequarter.png"))
bpy.data.objects.remove(cam, do_unlink=True)

# 2) muscle x fat grid
clear_preview()
setup_render(2000, 1700)
for r, fat in enumerate([0.0, 0.5, 1.0]):
    for i, m in enumerate(MSTEPS):
        o = place(body_at(m, fat), (i - 2) * 5.8, f"G{r}{i}")
        o.location.z = -r * 6.9  # rows stacked: lean on top, fattest at the bottom
cam = camera((0, -60, -3.7), (0, 0, -3.7), 30)
render(os.path.join(PREV, "Body01_MuscleFatGrid.png"))
bpy.data.objects.remove(cam, do_unlink=True)

# 3) width slider at the top stage
clear_preview()
setup_render(1600, 1000)
for i, w in enumerate([0.78, 0.89, 1.0, 1.12]):
    place(body_at(2, 0, w), (i - 1.5) * 6.0, f"W{i}")
cam = camera((0, -60, 3.0), (0, 0, 3.0), 25)
render(os.path.join(PREV, "Body01_WidthSlider.png"))

# 4) close-up: Top and TopPlus, three-quarter, perspective
clear_preview()
setup_render(1600, 1100)
for i, m in enumerate([2, 3]):  # Top (left), TopPlus (right), same distance from the camera
    o = place(body_at(m, 0), (i - 0.5) * 5.4, f"C{i}")
    c = Vector((sum(v.co.x for v in o.data.vertices) / len(o.data.vertices), sum(v.co.y for v in o.data.vertices) / len(o.data.vertices), 0))
    o.data.transform(__import__("mathutils").Matrix.Translation(-c))
    o.location = c
    o.rotation_euler.z = math.radians(-32)
cam = camera((0, -40, 4.2), (0, 0, 3.4), 12.5)
render(os.path.join(PREV, "Body01_TopCloseup.png"))
log("done")
