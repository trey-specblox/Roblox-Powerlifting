# THE GYM PEOPLE'S OWN CLOTHES (user 2026-12-23: "they shouldnt just have basic hair, give them more to their character
# give them unique looks, like if its gonna be a girl why would they have a normal button up shirt"). One outfit a person:
#   TrackJacket  the front desk (woman): a fitted zip track jacket with panels, leggings with a side stripe.
#   Scrubs       the physio (woman): a V-neck scrub top with a pocket, scrub trousers, a stethoscope.
#   SpaWrap      the spa desk (woman): a crossed wrap tunic with a sash and a bow, wide trousers.
#   Jersey       the cyclist (woman): a zipped cycling jersey in two colours, tights with side panels.
#   Hoodie       the cafe guest: a hoodie with its hood down, joggers.
#   Varsity      the shop: a varsity jacket with pale sleeves and striped ribs, jeans.
#   Shinobi      Haruki Senpu (Naruto): a tight black under-layer, an orange wrap vest with black sides and the whirl on
#                its back, slim orange trousers, wrapped forearms and shins, a lever belt (References/Haruki Senpu (Naruto) Study.md).
#   KingJacket   Sun Wukong (Goku): a slim sleeveless crimson jacket with jade edges, a stand-up collar and jade knots, a jade
#                sash with one long end, slim black trousers, white wraps on forearms and shins (References/Sun Wukong Study.md).
#   QueenDress   Brunhild: a wine red training dress, ivory front, petal skirt edged in gold (References/Brunhild Study.md).
# The women's are fitted on the game's own 53 kg body, the men's on the 83 kg one; no body is reshaped. The 53 kg body has
# the same proportions, 0.811 the size, so it is fitted at the big one's size (every tool here works in its studs) and
# export_outfit_data.py takes it back down (the rig's "fit_scale").
# The tools are build_gym_staff_01.py's (and, through it, build_coach_garments_04.py's). Nothing is uploaded.
#
#   LOOK=Scrubs blender -b --gpu-backend opengl --python art/scripts/build_gym_looks_01.py
# writes LOOK_OUT (default art/blender/GymLook_<LOOK>_01.blend). REF_COARSE=1.8 for a quick look.
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import senpu_mark  # noqa: E402

LOOK = os.environ["LOOK"]
WOMAN = LOOK in ("QueenDress", "TrackJacket", "Scrubs", "SpaWrap", "Jersey")
UP = 5.0956 / 4.1322 if WOMAN else 1.0
os.environ["STAFF_KIND"] = LOOK
os.environ["STAFF_OUT"] = os.environ.get("LOOK_OUT", r"D:\Powerlifting Roblox\art\blender\GymLook_%s_01.blend" % LOOK)
code = open(r"D:\Powerlifting Roblox\art\scripts\build_gym_staff_01.py", encoding="utf-8").read()
head, tail = code.split("\nbody()\nstaff()\n")
if WOMAN:                                                        # (the referee tools' body reader, on the slim body)
    old = 'exec(compile(src, "referee_tools", "exec"), globals())'
    assert head.count(old) == 1
    head = head.replace(old, '''for a, b in (("Referee_body_83kg", "Member_body_53kg"), ("cur[0].append((-x, z, y))", "cur[0].append((-x * UP, z * UP, y * UP))"),
             ("1.108", "1.229"),
             ('"SH": 0.974, "E": 1.288, "WR": 1.557, "HJ": 0.605, "K": 0.605', '"SH": 0.886, "E": 1.130, "WR": 1.376, "HJ": 0.554, "K": 0.554')):
    assert a in src, a
    src = src.replace(a, b)
''' + old)
exec(compile(head, "staff_tools", "exec"), globals())

leg_tube, Tube, neck_size, neck_hole = G["leg_tube"], G["Tube"], G["neck_size"], G["neck_hole"]
N, SH, W, HJ, K, A, E, WR = (SK[k] for k in ("N", "SH", "W", "HJ", "K", "A", "E", "WR"))
front = lambda P: P[:, 1]
UT, LT = [["UpperTorso"]], [["LowerTorso"]]
# (down to the wrist: the game hides the bare arm inside, GymPeopleConfig.LongSleeves, or it shows when the elbow bends)
LONG = dict(segs=[("UpperArm", 0.12, 1.04, None, 0.075), ("LowerArm", -0.04, 1.12, None, 0.07)],
            t_end={"UpperArm": 1.04, "LowerArm": 1.03}, slope=0.02, separate=True)
SHORT = dict(segs=[("UpperArm", 0.15, 0.94, 0.34, 0.065)], t_end={"UpperArm": 0.52}, slope=0.05, join=0.22, under=0.18, drape=0.5)


def paint(o, item, rgb, field):
    """The cloth where `field` (points -> numbers, or a number a point) is above 0 becomes a piece of its own colour, cut
    along the exact line (a panel sewn in): same cloth, same weights."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.verts.ensure_lookup_table()
    f = field(np.array([v.co[:] for v in bm.verts], np.float32)) if callable(field) else np.asarray(field)
    val = {v: float(x) if abs(x) > 1e-4 else 1e-4 for v, x in zip(bm.verts, f)}
    new_ = set()
    for e in list(bm.edges):
        a, b = e.verts
        if val[a] * val[b] < 0:
            _, v = bmesh.utils.edge_split(e, a, val[a] / (val[a] - val[b]))
            val[v] = 0.0
            new_.add(v)
    for fc in list(bm.faces):
        cut = [v for v in fc.verts if v in new_]
        if len(cut) == 2:
            try:
                bmesh.utils.face_split(fc, cut[0], cut[1])
            except ValueError:
                pass
    bmesh.ops.triangulate(bm, faces=[fc for fc in bm.faces if len(fc.verts) > 3])
    bm.faces.index_update()
    keep = np.array([sum(val[v] for v in fc.verts) > 0 for fc in bm.faces])
    bm.to_mesh(o.data)
    bm.free()
    if not keep.any():
        log("!! nothing to paint for", item)
        return None
    part = o.name.split("__")[1]
    new = o.copy()
    new.data = o.data.copy()
    new.name = "%s_%s__%s" % (NAME, item, part)
    o.users_collection[0].objects.link(new)
    for ob, drop in ((o, keep), (new, ~keep)):
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(drop)[0]], context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
    new.data.materials.clear()
    new.data.materials.append(G["mat"]("G_%s_%s" % (NAME, item), rgb))
    G["made"].append(new)
    log("painted", item, len(new.data.polygons))
    return new


def pants(item, rgb, waist, foot, ease, slope, follow, budget=3600, seat_ease=0.05, crease=False):
    """Trousers whose legs hang (follow=False) or lie on the leg like tights (follow=True). Returns the piece, the
    outside as a distance, and the leg tubes."""
    crotch = HJ - 0.30
    seat = torso_tube(NAME, crotch - 0.3, waist + 0.3, parts=("LowerTorso", "LeftUpperLeg", "RightUpperLeg"), avoid=())
    seat.shape(seat_ease, hang_from=(waist - (crotch - 0.3)) / seat.L, slope=0.05, drape=0.8, sides=0.8, close=0.3, smooth=3.0)
    legs = []
    for side in ("Left", "Right"):
        tb = leg_tube(NAME, side, HJ + 0.15, foot - 0.15, parts=[side + "UpperLeg", side + "LowerLeg"], inner_gap=0.02)
        if follow:
            tb.shape(ease, close=0.35, smooth=4.0)
        else:
            tb.shape(ease, hang_from=0.42 / tb.L, hang_dir=+1, slope=slope, drape=1.0, sides=1.0, close=0.30, smooth=4.0)
        legs.append(tb)
    hips = G["blurred_field"](lambda P: smax(smax(seat.sdf(P), crotch - P[:, 2], 0.20), P[:, 2] - waist - 0.3, 0.01),
                              np.array([-1.7, -1.4, foot - 0.2]), np.array([1.7, 1.4, waist + 0.2]), 0.085)

    def leg(tb, P):
        return smax(smax(tb.sdf(P), foot - P[:, 2], 0.012), P[:, 2] - (HJ + 0.12), 0.10)

    def outer(P):
        return smax(smin(hips(P), np.minimum(leg(legs[0], P), leg(legs[1], P)), 0.16), P[:, 2] - waist, 0.01)

    def fn(P):
        inside = None
        for tb in legs:
            e = smax(smax(tb.sdf(P, -THICK), (foot - 0.1) - P[:, 2], 0.01), P[:, 2] - (foot + 0.2), 0.02)
            inside = e if inside is None else np.minimum(inside, e)
        return shell(outer(P), inside)
    srcs = [["LowerTorso"], ["LeftUpperLeg", "LeftLowerLeg"], ["RightUpperLeg", "RightLowerLeg"]]
    mix = lambda P: share(seat.sdf(P) + np.maximum(0.0, HJ - 0.02 - P[:, 2]) * 3.0, legs[0].sdf(P), legs[1].sdf(P), k=0.06)
    o = piece(NAME, item, "LowerTorso", fn, (-1.6, -1.3, foot - 0.1), (1.6, 1.3, waist + 0.1), rgb, srcs, budget, 0.013,
              mix=mix, smooth=4)
    if o:
        soft_knees(o, K)
    return o, outer, legs


def skirt(item, rgb, edge, edge_rgb, waist, low):
    """A long wrap skirt: one cloth round the hips and both legs, hanging straight, its folded edge down the front."""
    parts = ("LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg")
    tb = torso_tube(NAME, low - 0.2, waist + 0.3, parts=parts, avoid=())
    tb.shape(0.06, close=1.6, hang_from=(HJ - 0.15 - (low - 0.2)) / tb.L, slope=0.03, drape=1.0, sides=1.0, smooth=5.0)

    def outer(P):
        # (soft folds, deeper toward the hem)
        fold = 0.018 * np.sin(tb.angle(P) * 9.0) * np.clip((HJ - 0.3 - P[:, 2]) / 1.0, 0, 1)
        return smax(smax(tb.sdf(P) + fold, low - P[:, 2], 0.01), P[:, 2] - waist, 0.01)

    def fn(P):
        return shell(outer(P), smax(tb.sdf(P, -THICK), P[:, 2] - (low + 0.45), 0.02))
    legs = [["LeftUpperLeg", "LeftLowerLeg"], ["RightUpperLeg", "RightLowerLeg"]]

    def mix(P):
        t = np.clip((HJ + 0.05 - P[:, 2]) / 1.0, 0, 1)
        s = np.clip(0.5 + P[:, 0] / 0.7, 0, 1)
        return np.stack([1 - t, t * s, t * (1 - s)], axis=1)
    o = piece(NAME, item, "LowerTorso", fn, (-1.5, -1.5, low - 0.1), (1.5, 1.4, waist + 0.1), rgb, [["LowerTorso"], *legs], 3000,
              0.013, mix=mix, smooth=3)
    line = lambda P: P[:, 0] - (0.30 - 0.22 * np.clip((waist - P[:, 2]) / (waist - low), 0, 1))
    piece(NAME, edge, "LowerTorso", lambda P: smax(smax(outer(P) - 0.016, -(outer(P) + 0.02), 0.006), smax(np.abs(line(P)) - 0.05, front(P) + 0.1, 0.01), 0.008),
          (-0.2, -1.6, low - 0.1), (0.6, 0.0, waist + 0.1), edge_rgb, [["LowerTorso"], *legs], 700, 0.009, mix=mix)
    return o


def no_crumbs():
    """Takes away scraps of cloth that hang in the air (a few faces not joined to the garment they came with), and the
    paper-thin slivers a merge leaves on the centre line (they turn the light round them: small dark creases)."""
    for o in G["made"]:
        if o.name.split("_")[1].split("__")[0] in ("Snaps", "Cord", "ChestPrint", "BackPrint", "ChestLetter"):
            continue
        bm = bmesh.new()
        bm.from_mesh(o.data)
        had = len(bm.faces)
        bmesh.ops.dissolve_degenerate(bm, dist=0.003, edges=bm.edges)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
        if len(bm.faces) != had:
            log("slivers off", o.name, had - len(bm.faces), "faces")
            bm.to_mesh(o.data)
        left, groups = set(bm.verts), []
        while left:
            todo, isle = [left.pop()], []
            while todo:
                v = todo.pop()
                isle.append(v)
                for e in v.link_edges:
                    w = e.other_vert(v)
                    if w in left:
                        left.discard(w)
                        todo.append(w)
            groups.append(isle)
        big = max(len(g) for g in groups)
        one = o.name.split("_")[1] in ("Sash", "HemBand", "HemRib", "HemStripe", "Collar", "Hood", "Skirt", "Bow")
        gone = [v for g in groups if len(g) < (big if one else 0.06 * big) for v in g]
        if gone:
            log("crumbs off", o.name, len(gone), "points")
            bmesh.ops.delete(bm, geom=gone, context="VERTS")
            bm.to_mesh(o.data)
        bm.free()


def side_stripe(o, item, rgb, legs, half, top_z, low_z, back=0.0):
    """A stripe down the outside of each leg."""
    def test(C):
        hit = np.full(len(C), -1.0)
        for tb, s in zip(legs, (1.0, -1.0)):
            th = tb.angle_of((s, back, 0.0))
            d = np.abs(np.angle(np.exp(1j * (tb.angle(C) - th)))) * np.maximum(tb.coords(C)[1], 0.1)
            hit = np.maximum(hit, np.min([half - d, C[:, 0] * s - 0.02, top_z - C[:, 2], C[:, 2] - low_z], axis=0))
        return hit
    return paint(o, item, rgb, test)


def trainers(upper, sole, laces=None):
    for side in ("Left", "Right"):
        dress_shoe(side)
    recolour("ShoeUpper", upper)
    recolour("ShoeSole", sole)


def recolour(item, rgb):
    G["mat"]("G_%s_%s" % (NAME, item), rgb)
    m = bpy.data.materials["G_%s_%s" % (NAME, item)]
    c = [((x / 255) / 12.92 if x / 255 <= 0.04045 else ((x / 255 + 0.055) / 1.055) ** 2.4) for x in rgb]
    m.diffuse_color = (*c, 1.0)


class Neck:
    """The neck's own oval: how far out from it a point is."""

    def __init__(self):
        self.nx, self.nf, self.nb = neck_size(NAME, N)

    def ring(self, P, grow=0.0):
        rx, ry = self.nx + 0.06 + grow, np.where(P[:, 1] < 0, self.nf, self.nb) + 0.06 + grow
        q = np.sqrt((P[:, 0] / rx) ** 2 + (P[:, 1] / ry) ** 2)
        return np.hypot(P[:, 0], P[:, 1]) * (1.0 - 1.0 / np.maximum(q, 0.2))


def neck_roll(J, neck, ease, along, up, r):
    """A round roll that follows the neck's opening on the cloth: `along` out from its edge, `up` off the cloth, r thick
    (r may be a function of the points)."""
    size = neck_size(NAME, N)

    def d(P):
        h = neck_hole(P, N, *neck, size=size, ease=ease)
        return np.sqrt((h - along) ** 2 + (J(P) - up) ** 2) - (r(P) if callable(r) else r)
    return d


def oval_roll(J, side, front_, back, up, r):
    """The same on an even oval of its own round the neck, this far outside it: for the thicker rolls, which would stand out
    as wings at the shoulders, where the opening's edge has its corners."""
    nx, nf, nb = neck_size(NAME, N)
    ox = nx + side

    def d(P):
        oy = np.where(P[:, 1] < 0, nf + front_, nb + back)
        out = (np.sqrt((P[:, 0] / ox) ** 2 + (P[:, 1] / oy) ** 2) - 1.0) * np.minimum(ox, oy)
        return np.sqrt(out ** 2 + (J(P) - up) ** 2) - (r(P) if callable(r) else r)
    return d


def stand_collar(item, rgb, J, neck, ease, r=0.055, along=0.03, up=0.0, gap=0.0, budget=1700):
    """A ribbed collar: a round roll along the neck's opening, where it can be seen (these heads leave no neck to stand a
    collar on); `neck` and `ease` as given to top(), `gap`: how far open it is in front."""
    roll = neck_roll(J, neck, ease, along, up, r)

    def fn(P):
        d = roll(P)
        if gap:
            d = np.where(P[:, 1] < 0, smax(d, gap - np.abs(P[:, 0]), 0.012), d)
        return d
    return piece(NAME, item, "UpperTorso", fn, (-1.1, -1.4, N - 0.6), (1.1, 1.2, N + 0.35), rgb, UT, budget, 0.009, smooth=3)


def cuffs(item, rgb, S, seg, t0, t1, thick=0.022, budget=700, tight=0.0):
    """A band round the end of each sleeve, along the arm's bone."""
    for side, tubes in S:
        tb = next(t[0] for t in tubes if t[1] == seg)

        def fn(P, tb=tb):
            along = np.maximum((t0 - tb.bt(P)) * tb.blen, (tb.bt(P) - t1) * tb.blen)
            return shell(smax(tb.sdf(P, thick - tight), along, 0.012), tb.sdf(P, -0.05))
        a, b = tb.bone_point(t0), tb.bone_point(t1)
        piece(NAME, item, side + seg, fn, np.minimum(a, b) - 0.6, np.maximum(a, b) + 0.6, rgb, [[side + seg]], budget, 0.008)


def hem_band(item, rgb, J, z0, z1, thick=0.02, budget=1500, parts=("UpperTorso", "LowerTorso")):
    piece(NAME, item, "LowerTorso", lambda P: smax(shell(smax(J(P) - thick, zband(P, z0, z1, 0.01), 0.012), J(P) + 0.04), np.abs(P[:, 0]) - (X["WR"] - (0.36 if WOMAN else 0.26)), 0.01),
          (-1.6, -1.5, z0 - 0.1), (1.6, 1.4, z1 + 0.1), rgb, [list(parts)], budget, 0.010)


def on_cloth(J, a, b):
    return lambda P: smax(J(P) - b, a - J(P), 0.006)


def zipper(J, z0, z1, rgb=(176, 180, 188)):
    on = on_cloth(J, -0.02, 0.016)
    piece(NAME, "Zip", "UpperTorso", lambda P: smax(smax(on(P), np.abs(P[:, 0]) - 0.022, 0.006), smax(zband(P, z0, z1), front(P) + 0.05, 0.01), 0.006),
          (-0.15, -1.6, z0 - 0.05), (0.15, 0.0, z1 + 0.05), rgb, [["UpperTorso", "LowerTorso"]], 700, 0.006)
    pull = on_cloth(J, 0.0, 0.045)
    piece(NAME, "ZipPull", "UpperTorso", lambda P: smax(smax(pull(P), np.abs(P[:, 0]) - 0.032, 0.006), smax(zband(P, z1 - 0.17, z1 - 0.03), front(P) + 0.05, 0.01), 0.006),
          (-0.12, -1.6, z1 - 0.25), (0.12, 0.0, z1 + 0.05), rgb, UT, 200, 0.005)


def print_on(o, item, words, z, width, back=False, x=0.0, rgb=None):
    """Printed letters (build_gym_staff_01.lettering), off the middle by x (toward the wearer's left)."""
    globals()["INK"] = rgb or (242, 238, 226)
    n = len(G["made"])
    shift = o.data.copy()
    ghost = bpy.data.objects.new("tmp_shift", shift)
    bpy.context.scene.collection.objects.link(ghost)
    for v in shift.vertices:
        v.co.x -= x
    for g in o.vertex_groups:
        ghost.vertex_groups.new(name=g.name)
    bpy.context.view_layer.update()
    lettering(item, words, ghost, z, width, back=back)
    for v in G["made"][n].data.vertices:
        v.co.x += x
    bpy.data.objects.remove(ghost, do_unlink=True)


def whole(o, *more):
    """One cloth again out of its painted panels, for the letters to lie on."""
    bm = bmesh.new()
    for p in (o, *more):
        if p:
            bm.from_mesh(p.data)
    me = bpy.data.meshes.new("tmp_whole")
    bm.to_mesh(me)
    bm.free()
    w = bpy.data.objects.new("tmp_whole", me)
    bpy.context.scene.collection.objects.link(w)
    for g in o.vertex_groups:
        w.vertex_groups.new(name=g.name)
    return w


def v_neck(zV, vw):
    """The neck's opening as a V down to zV, `vw` half wide at the neck."""
    round_hole = neck_hole

    def hole(P, N_, nw, fr, bk, size=None, ease=0.07, climb=True):
        d = round_hole(P, N_, nw, 0.05, bk, size=size, ease=ease, climb=climb)
        half = vw * np.clip((P[:, 2] - zV) / (N_ - 0.05 - zV), 0.0, 1.25)
        slope = math.cos(math.atan(vw / (N_ - zV)))
        v = smax((np.abs(P[:, 0]) - half) * slope, zV - P[:, 2], 0.02)
        return np.minimum(d, np.where(P[:, 1] < 0.05, v, 1.0))
    return hole


def segment(P, a, b, r):
    a, b = np.array(a, float), np.array(b, float)
    t = np.clip(((P - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * (b - a), axis=1) - r


# --------------------------------------------------------------------------------------------------- the six looks
def track_jacket():
    MAIN, PALE, DARK = (196, 40, 88), (246, 240, 238), (30, 30, 38)
    hem = W - 0.14
    o, T, S = top(NAME, SK, "Jacket", MAIN, hem, 0.055, (0.03, 0.05, 0.03), sleeves=LONG, hang_z=SH - 0.45, slope=0.0,
                  drape=0.25, sides=0.05, close=0.40, budget=5200, smooth=3.5)
    even_out(o, SH - 0.42 * (SH - E) - 0.12)
    J = lambda P: T.outer(P, cut=False)
    tights, _, legs = pants("Leggings", DARK, W + 0.02, A + 0.02, 0.028, 0, True)
    side_stripe(tights, "LegStripe", MAIN, legs, 0.055, HJ - 0.05, A)
    # the yoke over the shoulders and down the sleeves' outside, in white
    yoke = paint(o, "Yoke", PALE, lambda C: C[:, 2] - (SH - 0.16 + 0.16 * np.abs(C[:, 0])))
    bpy.context.view_layer.update()
    stand_collar("Collar", MAIN, J, (0.03, 0.05, 0.03), 0.055, gap=0.03)
    zipper(J, hem + 0.04, N - 0.06)
    hem_band("HemBand", PALE, J, hem - 0.02, hem + 0.09)
    cuffs("Cuff", PALE, S, "LowerArm", 0.88, 1.05)
    trainers((246, 240, 238), (196, 40, 88))
    cloth = whole(o, yoke)
    print_on(cloth, "ChestPrint", "CENTRAL", SH - 0.52, 0.42, x=0.36)
    print_on(cloth, "BackPrint", "CENTRAL", SH - 0.78, 0.95, back=True)


def scrubs():
    TEAL, DEEP, PALE, STEEL = (34, 148, 150), (18, 104, 110), (240, 244, 244), (186, 190, 198)
    zV = N - 0.56
    G["neck_hole"] = v_neck(zV, 0.26)
    o, T, S = top(NAME, SK, "ScrubTop", TEAL, HJ + 0.06, 0.075, (0.03, 0.05, 0.03), sleeves=SHORT, hang_z=SH - 0.45, slope=0.0,
                  drape=0.45, sides=0.10, close=0.45, budget=4600, smooth=4.0)
    G["neck_hole"] = neck_hole
    even_out(o, -9.0)
    J = lambda P: T.outer(P, cut=False)
    on = on_cloth(J, -0.02, 0.018)
    size = neck_size(NAME, N)
    hole = lambda P: v_neck(zV, 0.26)(P, N, 0.03, 0.05, 0.03, size=size, ease=0.075)
    # the V's edge in the deeper colour, a tee under it
    piece(NAME, "NeckTrim", "UpperTorso", lambda P: smax(on(P), np.abs(hole(P) - 0.045) - 0.050, 0.008),
          (-1.0, -1.5, zV - 0.2), (1.0, 1.2, N + 0.3), DEEP, UT, 1700, 0.009)
    k = Neck()
    piece(NAME, "Undershirt", "UpperTorso",
          lambda P: smax(smax(J(P) + 0.045, -(J(P) + 0.16), 0.01), smax(smax(P[:, 2] - (N - 0.02), zV - 0.15 - P[:, 2], 0.01), smax(np.abs(P[:, 0]) - 0.45, front(P) + 0.05, 0.02), 0.01), 0.01),
          (-0.6, -1.5, zV - 0.25), (0.6, 0.0, N + 0.05), PALE, UT, 700, 0.010)
    cuffs("CuffStripe", DEEP, S, "UpperArm", 0.44, 0.53)
    # a patch pocket on the wearer's left with a pen in it
    pocket = [(0.20, SH - 0.52), (0.58, SH - 0.52), (0.58, SH - 0.92), (0.50, SH - 1.0), (0.28, SH - 1.0), (0.20, SH - 0.92)]
    piece(NAME, "Pocket", "UpperTorso", lambda P: smax(smax(on(P), poly(P, pocket), 0.008), front(P) + 0.05, 0.01),
          (0.1, -1.6, SH - 1.1), (0.7, 0.0, SH - 0.4), DEEP, [["UpperTorso", "LowerTorso"]], 420, 0.007)
    pen = on_cloth(J, 0.0, 0.05)
    piece(NAME, "Pen", "UpperTorso", lambda P: smax(smax(pen(P), np.abs(P[:, 0] - 0.48) - 0.022, 0.008), smax(zband(P, SH - 0.62, SH - 0.42), front(P) + 0.05, 0.01), 0.008),
          (0.40, -1.6, SH - 0.7), (0.56, 0.0, SH - 0.35), (242, 190, 30), UT, 160, 0.005)
    legs, out, _ = pants("ScrubTrousers", TEAL, W + 0.02, A - 0.02, 0.060, 0.10, False)

    # the stethoscope: round the back of the neck, both tubes down the front, joined, and its disc
    def cord(P):
        r = k.ring(P, 0.03)
        lie = N + 0.02 + 0.06 * np.clip(P[:, 1] / 0.5, -1, 1)
        back = np.sqrt(np.maximum(r - 0.06, -r) ** 2 * (r > 0.06) + np.minimum(r - 0.03, 0) ** 2 * 0 + (P[:, 2] - np.maximum(lie, 0)) ** 2) - 0.036
        Q = P.copy()
        Q[:, 0] = np.abs(Q[:, 0])
        z = np.clip((N + 0.02 - P[:, 2]) / 0.95, 0, 1)
        x = 0.42 - 0.30 * z ** 1.3
        down = np.sqrt((Q[:, 0] - x) ** 2 + (J(P) - 0.045) ** 2) - 0.034
        down = smax(smax(down, P[:, 2] - (N + 0.05), 0.01), (N - 0.93) - P[:, 2], 0.01)
        return smin(np.where(P[:, 1] > -0.18, back, 1.0), np.where(P[:, 1] < 0.02, down, 1.0), 0.03)
    piece(NAME, "Stethoscope", "UpperTorso", cord, (-0.9, -1.6, N - 1.1), (0.9, 1.1, N + 0.3), DARKGREY, UT, 2200, 0.009)
    disc = on_cloth(J, 0.01, 0.10)
    piece(NAME, "StethoscopeDisc", "UpperTorso", lambda P: smax(disc(P), smax(np.hypot(P[:, 0], P[:, 2] - (N - 1.0)) - 0.115, front(P), 0.01), 0.02),
          (-0.25, -1.6, N - 1.2), (0.25, 0.0, N - 0.8), STEEL, UT, 420, 0.007)
    trainers((240, 244, 244), (24, 120, 124))
    bpy.context.view_layer.update()
    print_on(o, "BackPrint", "PHYSIO", SH - 0.60, 0.95, back=True)


DARKGREY = (40, 44, 54)


def spa_wrap():
    SAGE, CREAM, CLAY = (142, 176, 152), (247, 241, 226), (196, 122, 92)
    zV = W + 0.62
    G["neck_hole"] = v_neck(zV, 0.32)
    sl = dict(segs=[("UpperArm", 0.12, 1.04, None, 0.10), ("LowerArm", -0.04, 1.0, None, 0.13)],
              t_end={"UpperArm": 1.04, "LowerArm": 0.42}, slope=0.02, separate=True)
    o, T, S = top(NAME, SK, "Wrap", SAGE, W - 0.20, 0.075, (0.04, 0.05, 0.04), sleeves=sl, hang_z=SH - 0.45, slope=0.0,
                  drape=0.45, sides=0.25, close=0.55, budget=5400, smooth=4.0)
    G["neck_hole"] = neck_hole
    even_out(o, SH - 0.42 * (SH - E) - 0.12)
    J = lambda P: T.outer(P, cut=False)
    on = on_cloth(J, -0.03, 0.022)
    size = neck_size(NAME, N)
    hole = lambda P: v_neck(zV, 0.32)(P, N, 0.04, 0.05, 0.04, size=size, ease=0.075)
    # the inner layer in cream where the V opens, the wrap's folded edge round the neck, and its overlap to the hip
    piece(NAME, "InnerWrap", "UpperTorso",
          lambda P: smax(smax(J(P) + 0.045, -(J(P) + 0.16), 0.01), smax(smax(P[:, 2] - (N - 0.10), zV - 0.15 - P[:, 2], 0.01), smax(np.abs(P[:, 0]) - 0.5, front(P) + 0.05, 0.02), 0.01), 0.01),
          (-0.65, -1.5, zV - 0.25), (0.65, 0.0, N + 0.05), CREAM, UT, 700, 0.010)
    piece(NAME, "WrapEdge", "UpperTorso", lambda P: smax(on(P), np.abs(hole(P) - 0.06) - 0.066, 0.01),
          (-1.0, -1.5, zV - 0.25), (1.0, 1.2, N + 0.3), CREAM, UT, 2000, 0.009)
    line = lambda P: ((P[:, 0] + 0.0) * 0.86 + (P[:, 2] - zV) * 0.50)                 # (on down to the wearer's right... left hip)
    piece(NAME, "WrapOverlap", "UpperTorso",
          lambda P: smax(smax(on(P), np.abs(line(P)) - 0.055, 0.01), smax(smax(P[:, 2] - zV - 0.03, (W + 0.22) - P[:, 2], 0.01), front(P) + 0.02, 0.01), 0.01),
          (-0.2, -1.6, W + 0.1), (1.2, 0.2, zV + 0.1), CREAM, [["UpperTorso", "LowerTorso"]], 500, 0.008)
    # the sash, with a bow on the wearer's left
    z0, z1 = W + 0.02, W + 0.32
    piece(NAME, "Sash", "LowerTorso", lambda P: smax(shell(smax(J(P) - 0.035, zband(P, z0, z1, 0.02), 0.02) + 0.006 * np.sin(P[:, 2] * 70.0), J(P) + 0.04), np.abs(P[:, 0]) - (X["WR"] - (0.36 if WOMAN else 0.26)), 0.01),
          (-1.5, -1.5, z0 - 0.1), (1.5, 1.4, z1 + 0.1), CLAY, [["UpperTorso", "LowerTorso"]], 1700, 0.010)
    bx, bz = 0.42, (z0 + z1) / 2
    lift = lambda P: J(P) - 0.085

    def bow(P):
        d = None
        for s in (1, -1):
            x, z = P[:, 0] - bx - s * 0.17, P[:, 2] - bz - 0.03
            loop = np.sqrt((x / 1.5) ** 2 + (z / 0.85) ** 2 + (lift(P) / 0.55) ** 2) - 0.115
            d = loop if d is None else np.minimum(d, loop)
            hang = np.abs((P[:, 0] - bx) - s * (0.05 + 0.22 * np.clip(bz - P[:, 2], 0, 1))) - 0.055
            hang = smax(smax(hang, np.abs(J(P) - 0.055) - 0.02, 0.01), smax((bz - 0.62 - 0.08 * s) - P[:, 2], P[:, 2] - bz, 0.01), 0.01)
            d = smin(d, hang, 0.02)
        knot = np.sqrt((P[:, 0] - bx) ** 2 + (P[:, 2] - bz) ** 2 + (lift(P) / 0.9) ** 2) - 0.075
        return np.where(P[:, 1] < 0, smin(d, knot, 0.02), 1.0)
    piece(NAME, "Bow", "LowerTorso", bow, (bx - 0.6, -1.8, bz - 0.8), (bx + 0.6, 0.0, bz + 0.3), CLAY, [["LowerTorso"]], 1500, 0.008)
    cuffs("SleeveEdge", CREAM, S, "LowerArm", 0.34, 0.44)
    skirt("Skirt", SAGE, "SkirtEdge", CREAM, W + 0.05, A - 0.02)
    trainers((196, 122, 92), (247, 241, 226))


def jersey():
    LIME, VIOLET, DARK, PALE = (178, 224, 48), (86, 52, 168), (28, 28, 36), (246, 246, 240)
    hem = HJ + 0.30
    o, T, S = top(NAME, SK, "Jersey", LIME, hem, 0.040, (0.03, 0.05, 0.03), sleeves=dict(SHORT, segs=[("UpperArm", 0.15, 0.94, 0.34, 0.045)], drape=0.2),
                  hang_z=SH - 0.45, slope=0.0, drape=0.15, sides=0.0, close=0.35, budget=4600, smooth=3.5)
    even_out(o, -9.0)                       # (both shoulders the good one)
    J = lambda P: T.outer(P, cut=False)
    tights, _, legs = pants("Tights", DARK, hem + 0.07, A + 0.02, 0.022, 0, True, seat_ease=0.022)
    side_stripe(tights, "LegPanel", VIOLET, legs, 0.12, HJ - 0.05, K - 0.35)
    follows = lambda C: (np.abs(C[:, 0]) - 0.80) * 4 + 0.5              # (the body, not the sleeves)
    low = paint(o, "JerseyLow", VIOLET, lambda C: np.minimum((W + 0.72 + 0.55 * C[:, 0]) - C[:, 2], 0.5 - follows(C)))
    slash = paint(o, "JerseySlash", PALE, lambda C: np.minimum((W + 0.86 + 0.55 * C[:, 0]) - C[:, 2], 0.5 - follows(C)))
    bpy.context.view_layer.update()
    stand_collar("Collar", VIOLET, J, (0.03, 0.05, 0.03), 0.040, gap=0.03)
    zipper(J, W + 0.55, N - 0.06, PALE)
    hem_band("HemBand", DARK, J, hem - 0.03, hem + 0.08, thick=0.012)
    cuffs("CuffStripe", VIOLET, S, "UpperArm", 0.44, 0.53, thick=0.016)
    trainers((246, 246, 240), (178, 224, 48))
    cloth = whole(o, low, slash)
    print_on(cloth, "BackPrint", "CENTRAL", SH - 0.60, 0.95, back=True, rgb=(28, 28, 36))
    print_on(cloth, "ChestPrint", "CENTRAL", SH - 0.40, 0.40, x=0.36, rgb=(28, 28, 36))


def hoodie():
    MAIN, INNER, GREY_, PALE = (232, 120, 44), (190, 88, 26), (126, 130, 140), (250, 244, 232)
    hem = HJ + 0.14
    segs = dict(LONG, segs=[("UpperArm", 0.12, 1.04, None, 0.085), ("LowerArm", -0.04, 1.12, None, 0.085)])
    o, T, S = top(NAME, SK, "Hoodie", MAIN, hem, 0.10, (0.05, 0.08, 0.03), sleeves=segs, hang_z=SH - 0.45, slope=0.0,
                  drape=0.75, sides=0.35, close=0.80, budget=5200, smooth=4.5, blur=0.07)
    even_out(o, SH - 0.42 * (SH - E) - 0.12)
    J = lambda P: T.outer(P, cut=False)
    k = Neck()

    # the hood, down: a soft roll along the neck's opening, thicker toward the back, and its bag lying on the back
    roll = oval_roll(J, 0.17, 0.16, 0.20, 0.03, lambda P: 0.070 + 0.085 * np.clip(0.5 + P[:, 1] / 0.9, 0, 1))

    def hood(P):
        z = (P[:, 2] - (N - 0.34)) / 0.50
        wide = 0.60 * (1.0 - 0.32 * np.clip(-z, 0, 1) ** 2)                              # (narrower toward its point)
        lie = np.sqrt((P[:, 0] / wide) ** 2 + z ** 2 + ((J(P) - 0.04) / 0.20) ** 2)
        bag = np.where(P[:, 1] > 0.0, (lie - 1.0) * 0.20, 1.0)
        return smax(smin(roll(P), bag, 0.10), 0.10 - P[:, 1], 0.10)            # (it ends beside the neck, not in front)
    piece(NAME, "Hood", "UpperTorso", hood, (-1.3, -1.5, N - 1.1), (1.3, 1.5, N + 0.45), MAIN, UT, 3600, 0.012, smooth=5)
    # the two cords with their tips
    for i, (x, z) in enumerate(((0.12, 0.62), (-0.12, 0.54))):
        on = on_cloth(J, 0.0, 0.05)
        piece(NAME, "Cord", "UpperTorso", lambda P, x=x, z=z: smax(smax(on(P), np.abs(P[:, 0] - x) - 0.022, 0.012), smax(zband(P, N - z - 0.1, N - 0.24), front(P), 0.01), 0.012),
              (x - 0.1, -1.7, N - z - 0.2), (x + 0.1, 0.0, N + 0.08), PALE, UT, 260, 0.006)
    # the front pocket, open at both sides
    pocket = [(0.0, W + 0.30), (0.36, W + 0.30), (0.66, W - 0.12), (0.66, W - 0.22), (0.0, W - 0.22)]
    on = on_cloth(J, -0.02, 0.030)
    piece(NAME, "Pocket", "LowerTorso", lambda P: smax(smax(on(P), mirror_poly(P, [(-1.0, W + 0.30)] + pocket[1:4] + [(-1.0, W - 0.22)]), 0.012), front(P) + 0.05, 0.01),
          (-0.9, -1.7, W - 0.35), (0.9, 0.0, W + 0.45), INNER, [["UpperTorso", "LowerTorso"]], 900, 0.009)
    hem_band("HemBand", INNER, J, hem - 0.02, hem + 0.12, thick=0.012)
    cuffs("Cuff", INNER, S, "LowerArm", 0.88, 1.05, thick=0.012)
    pants("Joggers", GREY_, W, A + 0.02, 0.060, 0.16, False)
    trainers((250, 244, 232), (232, 120, 44))
    bpy.context.view_layer.update()
    print_on(o, "ChestPrint", "REST DAY", SH - 0.62, 0.95, rgb=PALE)


def varsity():
    MAIN, SLEEVE, TRIM_, JEANS = (24, 62, 48), (244, 236, 214), (242, 190, 30), (46, 62, 98)
    hem = HJ + 0.16
    segs = dict(LONG, segs=[("UpperArm", 0.12, 1.04, None, 0.085), ("LowerArm", -0.04, 1.12, None, 0.085)])
    o, T, S = top(NAME, SK, "Varsity", MAIN, hem, 0.08, (0.04, 0.06, 0.03), sleeves=segs, hang_z=SH - 0.45, slope=0.0,
                  drape=0.65, sides=0.30, close=0.80, budget=5600, smooth=4.5, blur=0.07)
    even_out(o, SH - 0.42 * (SH - E) - 0.12)
    J = lambda P: T.outer(P, cut=False)
    # pale sleeves, set in along the shoulder's seam
    # (a sleeve is whatever follows the arm more than the chest)
    arm = {g.index for g in o.vertex_groups if "Arm" in g.name}
    share_ = np.array([sum(g.weight for g in v.groups if g.group in arm) for v in o.data.vertices])
    ends = np.array([e.vertices[:] for e in o.data.edges])
    for _ in range(14):                                          # (a soft, straight seam, not a line of teeth)
        total, n = share_.copy(), np.ones(len(share_))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(total, ends[:, a], share_[ends[:, b]])
            np.add.at(n, ends[:, a], 1.0)
        share_ = total / n
    # ... and over the shoulder one straight cut, at the width where the arm takes over
    at = np.abs(np.array([v.co.x for v in o.data.vertices]))
    tall = np.array([v.co.z for v in o.data.vertices])
    high = tall > SH - 0.30
    seam = float(np.median(at[high & (np.abs(share_ - 0.5) < 0.12)]))
    sleeves_ = paint(o, "Sleeves", SLEEVE, np.minimum(at - seam + 0.8 * np.clip(SH - 0.18 - tall, 0, 1), (share_ - 0.35) * 0.5))
    bpy.context.view_layer.update()
    # the ribbed collar: a roll like the hood's, slimmer, in the trim's gold
    roll = oval_roll(J, 0.16, 0.15, 0.19, 0.02, lambda P: 0.075 + 0.055 * np.clip(0.5 + P[:, 1] / 0.9, 0, 1))
    piece(NAME, "Collar", "UpperTorso", lambda P: smax(roll(P), 0.02 - P[:, 1], 0.08), (-1.1, -1.4, N - 0.6), (1.1, 1.2, N + 0.35), TRIM_, UT, 1700, 0.009, smooth=4)
    hem_band("HemRib", MAIN, J, hem - 0.03, hem + 0.17, thick=0.014)
    hem_band("HemStripe", TRIM_, J, hem + 0.045, hem + 0.095, thick=0.026, budget=1000)
    cuffs("Cuff", MAIN, S, "LowerArm", 0.84, 1.05, thick=0.014)
    cuffs("CuffLine", TRIM_, S, "LowerArm", 0.925, 0.965, thick=0.026, budget=480)
    # the front's edge, its snaps, slanted pockets
    on = on_cloth(J, -0.02, 0.014)
    piece(NAME, "FrontEdge", "UpperTorso", lambda P: smax(smax(on(P), np.abs(P[:, 0] + 0.02) - 0.012, 0.004), smax(zband(P, hem, N - 0.08), front(P) + 0.05, 0.01), 0.006),
          (-0.12, -1.7, hem - 0.1), (0.1, 0.0, N), (14, 38, 30), [["UpperTorso", "LowerTorso"]], 500, 0.006)
    snaps = [hem + 0.32 + i * 0.36 for i in range(6)]
    dot = on_cloth(J, 0.0, 0.034)
    piece(NAME, "Snaps", "UpperTorso", lambda P: smax(dot(P), smax(np.min([np.hypot(P[:, 0] - 0.06, P[:, 2] - z) for z in snaps], axis=0) - 0.036, front(P), 0.01), 0.010),
          (-0.05, -1.7, hem), (0.2, 0.0, N), SLEEVE, [["UpperTorso", "LowerTorso"]], 900, 0.006)
    slot = [(0.40, W + 0.24), (0.47, W + 0.26), (0.66, W - 0.08), (0.59, W - 0.10)]
    piece(NAME, "PocketEdge", "LowerTorso", lambda P: smax(smax(on(P), mirror_poly(P, slot), 0.006), front(P) + 0.05, 0.01),
          (-0.8, -1.7, W - 0.25), (0.8, 0.0, W + 0.4), SLEEVE, [["UpperTorso", "LowerTorso"]], 500, 0.007)
    pants("Jeans", JEANS, W, A - 0.04, 0.055, 0.11, False)
    trainers((244, 236, 214), (242, 190, 30))
    cloth = whole(o, sleeves_)
    print_on(cloth, "ChestLetter", "C", SH - 0.56, 0.34, x=0.46, rgb=TRIM_)
    print_on(cloth, "BackPrint", "CENTRAL", SH - 0.62, 1.15, back=True, rgb=SLEEVE)


def shinobi():
    ORANGE, DEEP, BLACK, WRAP, STEEL = (240, 112, 18), (176, 66, 8), (22, 22, 26), (40, 39, 45), (196, 200, 208)
    hem = HJ + 0.22
    segs = dict(LONG, segs=[("UpperArm", 0.12, 1.04, None, 0.032), ("LowerArm", -0.04, 1.12, None, 0.035)])
    o, T, S = top(NAME, SK, "UnderLayer", BLACK, hem, 0.045, (0.03, 0.05, 0.03), sleeves=segs, hang_z=SH - 0.45, slope=0.0,
                  drape=0.20, sides=0.0, close=0.40, budget=5400, smooth=3.5)
    even_out(o, SH - 0.42 * (SH - E) - 0.12)
    J = lambda P: T.outer(P, cut=False)
    arm = {g.index for g in o.vertex_groups if "Arm" in g.name}
    share_ = np.array([sum(g.weight for g in v.groups if g.group in arm) for v in o.data.vertices])
    ends = np.array([e.vertices[:] for e in o.data.edges])
    for _ in range(16):
        total, n = share_.copy(), np.ones(len(share_))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(total, ends[:, a], share_[ends[:, b]])
            np.add.at(n, ends[:, a], 1.0)
        share_ = total / n
    zV, vw = W + 0.86, 0.30
    size = neck_size(NAME, N)
    hole = lambda P: v_neck(zV, vw)(P, N, 0.03, 0.05, 0.03, size=size, ease=0.05)
    # THE VEST: the body's cloth in orange, but for the V, the arms and a black panel down each side
    C = np.array([v.co[:] for v in o.data.vertices], np.float32)
    at, tall, y = np.abs(C[:, 0]), C[:, 2], C[:, 1]
    strap = 0.74 + 0.30 * np.clip((SH - 0.10 - tall) / 0.7, 0, 1)          # (narrow over the shoulders, wider at the chest)
    side = np.where(tall < SH - 0.35, np.abs(y - 0.02) - 0.20, 1.0)         # (the sides)
    vest = paint(o, "Vest", ORANGE, np.min([hole(C) - 0.03, strap - at, (0.42 - share_) * 0.6, np.where(at > 0.55, side, 1.0)], axis=0))
    bpy.context.view_layer.update()
    on = on_cloth(J, -0.03, 0.026)
    piece(NAME, "VestEdge", "UpperTorso", lambda P: smax(smax(on(P), np.abs(hole(P) - 0.055) - 0.048, 0.01), smax(front(P) + 0.12, P[:, 2] - (N - 0.03), 0.02), 0.01),
          (-1.0, -1.5, zV - 0.25), (1.0, 1.2, N + 0.3), DEEP, UT, 2000, 0.009)
    line = lambda P: P[:, 0] * 0.86 + (P[:, 2] - zV) * 0.50
    piece(NAME, "VestOverlap", "UpperTorso",
          lambda P: smax(smax(on(P), np.abs(line(P)) - 0.045, 0.01), smax(smax(P[:, 2] - zV - 0.03, (W + 0.22) - P[:, 2], 0.01), front(P) + 0.02, 0.01), 0.01),
          (-0.2, -1.6, W + 0.1), (1.3, 0.2, zV + 0.1), DEEP, [["UpperTorso", "LowerTorso"]], 500, 0.008)

    # THE MARK on his back: the headband's three gusts of wind (senpu_mark.py), read from behind
    zc, big = SH - 0.72, 0.40

    def whirl(P):
        x, z = -P[:, 0] / big, (P[:, 2] - zc) / big
        d = np.full(len(P), 0.5)
        near = np.flatnonzero((np.abs(x) < 1.7) & (np.abs(z) < 1.3) & (P[:, 1] > 0))   # (only the back's own points: quick)
        x, z, e = x[near], z[near], np.full(len(near), 9.0)
        for pts, wide in senpu_mark.strokes():
            pts, wide = pts[::2] + pts[-1:], wide[::2] + wide[-1:]
            for (xa, ya), (xb, yb), wa, wb in zip(pts, pts[1:], wide, wide[1:]):
                u = np.clip(((x - xa) * (xb - xa) + (z - ya) * (yb - ya)) / max(1e-9, (xb - xa) ** 2 + (yb - ya) ** 2), 0, 1)
                e = np.minimum(e, np.hypot(x - xa - u * (xb - xa), z - ya - u * (yb - ya)) - (wa + (wb - wa) * u))
        d[near] = e
        return d * big
    thin = on_cloth(J, -0.01, 0.014)
    piece(NAME, "BackWhirl", "UpperTorso", lambda P: smax(smax(thin(P), whirl(P), 0.004), 0.1 - P[:, 1], 0.01),
          (-0.6, 0.0, zc - 0.6), (0.6, 1.5, zc + 0.6), BLACK, UT, 1300, 0.007)

    # THE BELT: ten millimetres thick, black, its steel lever in front
    z0, z1 = W - 0.13, W + 0.27
    cut = X["WR"] - 0.26
    piece(NAME, "Belt", "LowerTorso", lambda P: smax(shell(smax(J(P) - 0.085, zband(P, z0, z1, 0.02), 0.025), J(P) + 0.03), np.abs(P[:, 0]) - cut, 0.01),
          (-1.6, -1.6, z0 - 0.1), (1.6, 1.5, z1 + 0.1), (16, 16, 19), [["UpperTorso", "LowerTorso"]], 1900, 0.010)
    lever = on_cloth(J, 0.07, 0.155)
    flat_ = [(-0.17, z0 + 0.07), (0.17, z0 + 0.07), (0.17, z1 - 0.07), (-0.17, z1 - 0.07)]
    piece(NAME, "Lever", "LowerTorso", lambda P: smax(smax(lever(P), poly(P, flat_), 0.02), front(P) + 0.05, 0.01),
          (-0.4, -1.8, z0), (0.4, 0.0, z1), STEEL, [["UpperTorso", "LowerTorso"]], 420, 0.008)
    arm_ = on_cloth(J, 0.14, 0.205)
    handle = [(-0.10, z0 + 0.13), (0.26, z0 + 0.13), (0.30, z0 + 0.20), (0.26, z1 - 0.13), (-0.10, z1 - 0.13)]
    piece(NAME, "LeverHandle", "LowerTorso", lambda P: smax(smax(arm_(P), poly(P, handle), 0.02), front(P) + 0.05, 0.01),
          (-0.4, -1.9, z0), (0.5, 0.0, z1), (232, 234, 240), [["UpperTorso", "LowerTorso"]], 300, 0.007)

    # FOREARMS wrapped: four turns, one over the other
    for i in range(4):
        cuffs("ArmWrap%s" % "ABCD"[i], WRAP if i % 2 else (54, 53, 60), S, "LowerArm", 0.55 + 0.12 * i, 0.69 + 0.12 * i, thick=0.020 + 0.006 * (i % 2), budget=460)
    legs_, _, tubes = pants("Trousers", ORANGE, W, A + 0.04, 0.045, 0.06, False)
    side_stripe(legs_, "LegPanel", BLACK, tubes, 0.075, HJ - 0.05, A)
    # SHINS wrapped: six turns over the trousers' ends
    low, high = A + 0.02, A + 0.92
    paint(legs_, "TrouserEnds", BLACK, lambda C: (high - 0.05) - C[:, 2])
    bpy.context.view_layer.update()
    for side, tb in zip(("Left", "Right"), tubes):
        for i in range(6):
            a, b = low + (high - low) * i / 6 - 0.012, low + (high - low) * (i + 1) / 6 + 0.02
            tilt = 0.07 * (1 if i % 2 else -1)
            mid = 1.0 if side == "Left" else -1.0

            def fn(P, tb=tb, a=a, b=b, tilt=tilt, i=i, mid=mid):
                z = P[:, 2] + tilt * (P[:, 0] - mid * X["K"])
                return shell(smax(tb.sdf(P, 0.020 + 0.007 * (i % 2)), smax(a - z, z - b, 0.006), 0.012), tb.sdf(P, -0.04))
            s_ = 1 if side == "Left" else -1
            piece(NAME, "ShinWrap%s" % "ABCDEF"[i], side + "LowerLeg", fn, np.array([min(0.02 * s_, 1.3 * s_), -1.0, a - 0.15]), np.array([max(0.02 * s_, 1.3 * s_), 1.0, b + 0.15]),
                  WRAP if i % 2 else (54, 53, 60), [[side + "LowerLeg", side + "Foot"] if i == 0 else [side + "LowerLeg"]], 380, 0.010)
    trainers((26, 26, 30), (240, 112, 18))


def king_jacket():
    CRIMSON, JADE, DARK, WHITE, WARM = (120, 20, 38), (34, 148, 104), (26, 26, 31), (240, 235, 222), (214, 205, 186)
    hem = HJ - 0.10                                              # (the skirt's; the jacket itself ends under the sash)
    arm_x = abs(float(G["bone"](NAME, "LeftUpperArm")[0][0]))
    ax_, az, rx, rz = holes = (arm_x + 0.24, SH + 0.05, 0.36, 0.64)
    o, T, _ = top(NAME, SK, "Jacket", CRIMSON, W + 0.02, 0.045, (0.03, 0.05, 0.03), armholes=holes, hang_z=SH - 0.45, slope=0.0,
                  drape=0.4, sides=0.3, close=0.40, budget=3700, smooth=3.5)
    J = lambda P: T.outer(P, cut=False)
    # the edges in jade: round the arms and along the hem
    round_arm = lambda C: np.minimum((np.sqrt(((np.abs(C[:, 0]) - ax_) / rx) ** 2 + ((C[:, 2] - az) / rz) ** 2) - 1.0) * rx,
                                     np.where(C[:, 2] > az, (ax_ - rx) - np.abs(C[:, 0]), 1.0))
    paint(o, "ArmEdge", JADE, lambda C: 0.075 - round_arm(C))
    bpy.context.view_layer.update()
    # THE COLLAR stands up round the neck on an even oval, open a finger wide in front, its top edge in jade
    nx, nf, nb = neck_size(NAME, N)

    def oval(P):
        ox, oy = max(nx + 0.10, 0.655), np.where(P[:, 1] < 0, max(nf + 0.13, 0.63), max(nb + 0.10, 0.70))
        return (np.sqrt((P[:, 0] / ox) ** 2 + (P[:, 1] / oy) ** 2) - 1.0) * np.minimum(ox, oy)
    slit = lambda P: np.where(P[:, 1] < 0, 0.03 - np.abs(P[:, 0]), -1.0)
    tall = 0.115                                                 # (above the cloth, all the way round: the cloth climbs at the sides)
    above = lambda P: (N - 0.55) - P[:, 2]
    for a in range(0, 181, 30):
        q = np.array([[0.655 * math.sin(math.radians(a)), -0.63 * math.cos(math.radians(a)), z] for z in np.arange(N - 0.6, N + 0.4, 0.02)], np.float32)
        log("collar at %d: cloth up to N%+.2f" % (a, float(q[J(q) < 0.03][-1, 2] - N) if (J(q) < 0.03).any() else -9))
    piece(NAME, "Collar", "UpperTorso", lambda P: smax(smax(np.abs(oval(P)) - 0.032, smax(np.abs(J(P) - 0.03) - (tall - 0.03), above(P), 0.01), 0.012), slit(P), 0.01),
          (-1.1, -1.4, N - 0.65), (1.1, 1.2, N + 0.55), CRIMSON, UT, 1500, 0.009, smooth=3)
    piece(NAME, "CollarEdge", "UpperTorso", lambda P: smax(smax(np.sqrt(oval(P) ** 2 + (J(P) - tall) ** 2) - 0.040, above(P), 0.01), slit(P), 0.01),
          (-1.1, -1.4, N - 0.65), (1.1, 1.2, N + 0.55), JADE, UT, 800, 0.009, smooth=2)
    # where it closes, and three knots across it
    on = on_cloth(J, -0.03, 0.016)
    piece(NAME, "Closing", "UpperTorso", lambda P: smax(smax(on(P), np.abs(P[:, 0]) - 0.022, 0.006), smax(smax(P[:, 2] - (N - 0.02), (W + 0.25) - P[:, 2], 0.01), front(P) + 0.05, 0.01), 0.006),
          (-0.15, -1.6, W + 0.15), (0.15, 0.0, N + 0.1), JADE, [["UpperTorso", "LowerTorso"]], 420, 0.008)
    for i, z in enumerate((N - 0.20, N - 0.52, N - 0.84)):
        def knot(P, z=z):
            x = np.abs(P[:, 0])
            lift = J(P) - 0.03
            bar = np.sqrt(np.maximum(np.abs(P[:, 2] - z) - 0.006, 0) ** 2 + lift ** 2) - 0.026
            bar = smax(bar, x - 0.23, 0.01)
            loop = np.abs(np.sqrt((x - 0.245) ** 2 + (P[:, 2] - z) ** 2) - 0.038)
            loop = np.sqrt(loop ** 2 + lift ** 2) - 0.022
            ball = np.sqrt(P[:, 0] ** 2 + (P[:, 2] - z) ** 2 + (lift - 0.01) ** 2) - 0.050
            return np.where(P[:, 1] < 0, smin(smin(bar, loop, 0.01), ball, 0.01), 1.0)
        piece(NAME, "Knot%s" % "ABC"[i], "UpperTorso", knot, (-0.36, -1.7, z - 0.12), (0.36, 0.0, z + 0.12), JADE, UT, 420, 0.007)

    # THE SASH: wound twice, knotted on his right, one long end hanging
    z0, z1 = W - 0.05, W + 0.27
    piece(NAME, "Sash", "LowerTorso", lambda P: smax(shell(smax(J(P) - 0.070, zband(P, z0, z1, 0.03), 0.02) + 0.010 * np.sin(P[:, 2] * 46.0 + P[:, 0] * 2), J(P) + 0.04), np.abs(P[:, 0]) - (X["WR"] - 0.26), 0.01),
          (-1.6, -1.6, z0 - 0.1), (1.6, 1.5, z1 + 0.1), JADE, [["UpperTorso", "LowerTorso"]], 1900, 0.010)
    bx, bz = -0.40, (z0 + z1) / 2
    piece(NAME, "SashKnot", "LowerTorso", lambda P: np.where(P[:, 1] < 0, np.sqrt(((P[:, 0] - bx) / 1.1) ** 2 + (P[:, 2] - bz) ** 2 + ((J(P) - 0.11) / 0.8) ** 2) - 0.115, 1.0),
          (bx - 0.3, -1.8, bz - 0.3), (bx + 0.3, 0.0, bz + 0.3), JADE, [["LowerTorso"]], 420, 0.008)

    def end(P):
        t = np.clip((bz - P[:, 2]) / 1.05, 0, 1)
        width = 0.085 + 0.055 * t
        wave = 0.018 * np.sin(P[:, 0] * 34.0) * t
        d = smax(np.abs(P[:, 0] - (bx - 0.05 * t)) - width, np.abs(J(np.stack([P[:, 0], P[:, 1], np.maximum(P[:, 2], W + 0.04)], 1)) - 0.105 - 0.05 * t - wave) - 0.017, 0.01)
        return np.where(P[:, 1] < 0, smax(d, smax((bz - 1.05 - (P[:, 0] - bx) * 0.35) - P[:, 2], P[:, 2] - bz, 0.01), 0.01), 1.0)
    piece(NAME, "SashEnd", "LowerTorso", end, (bx - 0.4, -1.9, bz - 1.25), (bx + 0.35, 0.0, bz + 0.05), JADE, [["LowerTorso"]], 900, 0.009)

    # FOREARMS in white cloth: five turns
    S = []
    for side in ("Left", "Right"):
        tb = G["arm_tube"](NAME, side, "LowerArm", 0.0, 1.12)
        tb.shape(0.020, close=0.3, smooth=3.0)
        S.append((side, [(tb, "LowerArm", 0.0, 1.12)]))
    for i in range(5):
        cuffs("ArmWrap%s" % "ABCDE"[i], WARM if i % 2 else WHITE, S, "LowerArm", 0.36 + 0.13 * i, 0.51 + 0.13 * i, thick=0.012 + 0.008 * (i % 2), budget=420)
    legs_, outer, tubes = pants("Trousers", DARK, W, A + 0.04, 0.055, 0.08, False, budget=3000)
    # THE SKIRT of the jacket: over the trousers (cut from their own shape, so nothing dark comes through), split at each side
    def flap(P):
        near = J(np.stack([P[:, 0], P[:, 1], np.maximum(P[:, 2], W)], 1))
        x = np.where(P[:, 0] < 0, -1, 1) * np.sqrt(P[:, 0] ** 2 + 0.24 ** 2)      # (straight across the cleft, as cloth hangs)
        Q = np.stack([x, P[:, 1], np.maximum(P[:, 2], HJ + 0.10)], 1)
        off = np.minimum(outer(Q), near + 0.02)
        t = np.clip((W - P[:, 2]) / (W - hem), 0, 1)
        side_ = np.abs(P[:, 1]) - 0.02
        d = smax(np.abs(off - 0.035 - 0.02 * t) - 0.020, smax(hem - P[:, 2], P[:, 2] - (W - 0.01), 0.01), 0.01)
        return smax(d, np.where(P[:, 2] < W - 0.06, -side_, -1.0), 0.01)
    flap_ = piece(NAME, "Flap", "LowerTorso", flap, (-1.6, -1.5, hem - 0.1), (1.6, 1.5, W + 0.2), CRIMSON,
                  [["LowerTorso"]], 2200, 0.011, smooth=3)
    # (it moves exactly as the trousers under it do, whatever the legs do: each point takes the weights of the nearest one)
    from mathutils.kdtree import KDTree
    tree = KDTree(len(legs_.data.vertices))
    for v in legs_.data.vertices:
        tree.insert(v.co, v.index)
    tree.balance()
    names = [g.name for g in legs_.vertex_groups]
    for o_ in (flap_, bpy.data.objects["%s_SashEnd__LowerTorso" % NAME]):
        o_.vertex_groups.clear()
        groups = {n: o_.vertex_groups.new(name=n) for n in names}
        for v in o_.data.vertices:
            c = v.co.copy()
            c.z = min(c.z, W - 0.02)
            total = {}
            for _, index, far in tree.find_n(c, 6):                       # (an even mean of the six nearest: no steps)
                for g in legs_.data.vertices[index].groups:
                    total[names[g.group]] = total.get(names[g.group], 0) + g.weight / (far + 0.02)
            whole_ = sum(total.values())
            for n, w in total.items():
                groups[n].add([v.index], w / whole_, "REPLACE")
    paint(flap_, "HemEdge", JADE, lambda C: (hem + 0.075) - C[:, 2])
    bpy.context.view_layer.update()
    low, high = A + 0.02, A + 0.82
    paint(legs_, "TrouserEnds", WARM, lambda C: (high - 0.05) - C[:, 2])
    bpy.context.view_layer.update()
    for side, tb in zip(("Left", "Right"), tubes):
        for i in range(6):
            a, b = low + (high - low) * i / 6 - 0.012, low + (high - low) * (i + 1) / 6 + 0.02
            tilt = 0.07 * (1 if i % 2 else -1)
            mid = 1.0 if side == "Left" else -1.0

            def fn(P, tb=tb, a=a, b=b, tilt=tilt, i=i, mid=mid):
                z = P[:, 2] + tilt * (P[:, 0] - mid * X["K"])
                return shell(smax(tb.sdf(P, 0.020 + 0.007 * (i % 2)), smax(a - z, z - b, 0.006), 0.012), tb.sdf(P, -0.04))
            s_ = 1 if side == "Left" else -1
            piece(NAME, "ShinWrap%s" % "ABCDEF"[i], side + "LowerLeg", fn, np.array([min(0.02 * s_, 1.3 * s_), -1.0, a - 0.15]), np.array([max(0.02 * s_, 1.3 * s_), 1.0, b + 0.15]),
                  WARM if i % 2 else WHITE, [[side + "LowerLeg", side + "Foot"] if i == 0 else [side + "LowerLeg"]], 380, 0.010)
    trainers((20, 20, 23), (214, 160, 58))


def queen_dress():
    """Brunhild off the platform (References/Brunhild Study.md): a training dress, wine red with an ivory front, a skirt of two rounds of
    petals edged in gold, a gold waist with an ivory bow behind, wine tights, ivory trainers. Nothing of her set shows: that is her secret."""
    WINE, IVORY, GOLD, DEEP = (150, 18, 44), (250, 242, 226), (224, 172, 70), (92, 12, 34)
    o, T, S = top(NAME, SK, "Bodice", WINE, W - 0.05, 0.040, (0.03, 0.05, 0.03), sleeves=dict(SHORT, segs=[("UpperArm", 0.15, 0.94, 0.34, 0.075)], drape=0.3),
                  hang_z=SH - 0.45, slope=0.0, drape=0.12, sides=0.0, close=0.35, budget=3600, smooth=3.5)
    even_out(o, -9.0)
    J = lambda P: T.outer(P, cut=False)
    tights, outer, legs = pants("Tights", DEEP, W + 0.02, A + 0.02, 0.022, 0, True, seat_ease=0.022, budget=2600)
    # the front in ivory, wide at the neck and narrow at the waist, a gold line down each edge
    side_ = lambda C: np.abs(C[:, 0]) - (0.15 + 0.17 * np.clip((C[:, 2] - W) / (SH - W), 0, 1.2) ** 1.5)
    ahead = lambda C: np.where(C[:, 1] < 0, 1.0, -1.0)
    line = paint(o, "FrontLine", GOLD, lambda C: np.where(C[:, 1] < 0, 0.045 - side_(C), -1.0))
    panel = paint(line, "FrontPanel", IVORY, lambda C: -side_(C)) if line else None
    bpy.context.view_layer.update()
    stand_collar("Collar", GOLD, J, (0.03, 0.05, 0.03), 0.040, r=0.034, gap=0.0)
    cuffs("CuffIvory", IVORY, S, "UpperArm", 0.40, 0.50, thick=0.045)
    cuffs("CuffGold", GOLD, S, "UpperArm", 0.475, 0.535, thick=0.058)
    hem_band("Waist", GOLD, J, W - 0.03, W + 0.13, thick=0.030)

    # how far out her hips and tights reach, all the way round and down (never less further down: cloth falls straight)
    TURNS, DOWNS = 96, 24
    levels = np.linspace(W + 0.12, HJ - 0.45, DOWNS)
    angles = np.linspace(-math.pi, math.pi, TURNS, endpoint=False)
    reach = np.linspace(1.9, 0.05, 260)
    outline = np.zeros((DOWNS, TURNS))
    for i, z in enumerate(levels):
        A2, R2 = np.meshgrid(angles, reach, indexing="ij")
        P = np.stack([np.sin(A2).ravel() * R2.ravel(), -np.cos(A2).ravel() * R2.ravel(), np.full(A2.size, max(z, HJ - 0.05))], 1).astype(np.float32)
        f = outer(P)
        if z > W - 0.10:
            f = np.minimum(f, J(P))
        hit = (f < 0).reshape(A2.shape)
        outline[i] = np.where(hit.any(1), reach[hit.argmax(1)], 0.1)
        if i:
            outline[i] = np.maximum(outline[i], outline[i - 1])
    ring = np.exp(-0.5 * (np.minimum(np.arange(TURNS), TURNS - np.arange(TURNS)) / 5.0) ** 2)
    ring /= ring.sum()
    for i in range(DOWNS):
        soft = np.real(np.fft.ifft(np.fft.fft(outline[i]) * np.fft.fft(ring)))
        outline[i] = np.maximum(soft, outline[i] - 0.02) if levels[i] < W - 0.12 else np.maximum(soft, outline[i])

    def body_out(a, z):
        u = ((a + math.pi) / (2 * math.pi) * TURNS) % TURNS
        v = np.clip((levels[0] - z) / (levels[0] - levels[-1]) * (DOWNS - 1), 0, DOWNS - 1.001)
        u0, v0 = np.floor(u).astype(int) % TURNS, np.floor(v).astype(int)
        fu, fv, u1 = u - np.floor(u), v - v0, (u0 + 1) % TURNS
        return (outline[v0, u0] * (1 - fu) + outline[v0, u1] * fu) * (1 - fv) + (outline[v0 + 1, u0] * (1 - fu) + outline[v0 + 1, u1] * fu) * fv

    def cloth_out(a, z, low, start, flare, count, turn):
        t = np.clip((W + 0.02 - z) / (W - low), 0, 1.3)
        on = np.clip(t / 0.22, 0, 1)
        return body_out(a, z) + 0.012 + (start - 0.012) * on * on * (3 - 2 * on) + flare * t ** 1.15 + 0.060 * t * np.cos((a + turn) * count)

    # the skirt: rounds of petals that stand away from her more and more
    def round_(item, rgb, low, start, flare, count, turn, budget):
        def petals(P):
            a = np.arctan2(P[:, 0], -P[:, 1]) + turn
            fold = np.cos(a * count)
            r = np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2)
            d = np.abs(r - cloth_out(a - turn, P[:, 2], low, start, flare, count, turn)) * 0.86 - 0.018
            hem = low + 0.13 * (1 - np.sqrt(np.clip(0.5 + 0.5 * fold, 0, 1)))
            return smax(d, smax(hem - P[:, 2], P[:, 2] - (W + (0.05 if turn == 0 else -0.14)), 0.01), 0.01)       # (the under one begins inside the upper one)
        return piece(NAME, item, "LowerTorso", petals, (-2.0, -1.9, low - 0.1), (2.0, 1.9, W + 0.15), rgb, [["LowerTorso"]], budget, 0.013, smooth=3), (low, count, turn)
    under, how1 = round_("SkirtUnder", IVORY, HJ - 0.44, 0.040, 0.26, 7, math.pi / 7, 2300)
    over, how2 = round_("SkirtOver", WINE, HJ - 0.18, 0.085, 0.26, 7, 0.0, 2300)
    # (it moves as the thighs under it do: each point takes the weights of the nearest ones of the tights)
    from mathutils.kdtree import KDTree
    tree = KDTree(len(tights.data.vertices))
    for v in tights.data.vertices:
        tree.insert(v.co, v.index)
    tree.balance()
    names = [g.name for g in tights.vertex_groups]
    for o_ in (under, over):
        o_.vertex_groups.clear()
        groups = {n: o_.vertex_groups.new(name=n) for n in names}
        for v in o_.data.vertices:
            c = v.co.copy()
            c.z = min(c.z + 0.10, W - 0.02)
            total = {}
            for _, index, far in tree.find_n(c, 10):
                for g in tights.data.vertices[index].groups:
                    total[names[g.group]] = total.get(names[g.group], 0) + g.weight / (far + 0.05)
            whole_ = sum(total.values())
            for n, w in total.items():
                groups[n].add([v.index], w / whole_, "REPLACE")
    for o_, item, (low, count, turn) in ((over, "OverEdge", how2), (under, "UnderEdge", how1)):
        def edge(C, low=low, count=count, turn=turn):
            fold = np.cos((np.arctan2(C[:, 0], -C[:, 1]) + turn) * count)
            return low + 0.13 * (1 - np.sqrt(np.clip(0.5 + 0.5 * fold, 0, 1))) + 0.050 - C[:, 2]
        paint(o_, item, GOLD, edge)
    bpy.context.view_layer.update()
    # the bow behind: two loops, a knot and two short ends
    bz = W + 0.05
    back = lambda P, far: np.where(P[:, 1] > 0, np.abs(J(np.stack([P[:, 0], P[:, 1], np.maximum(P[:, 2], W + 0.02)], 1)) - far), 9.0)

    def loops(P):
        x = np.abs(P[:, 0])
        tall = 0.05 + 0.13 * np.sin(np.clip(x / 0.44, 0, 1) * math.pi * 0.62)
        d = smax(np.abs(P[:, 2] - bz - 0.05 * x) - tall, smax(x - 0.44, 0.03 - x, 0.02), 0.04)
        return smax(d, back(P, 0.10 + 0.05 * np.sin(np.clip(x / 0.44, 0, 1) * math.pi)) - 0.032, 0.03)

    def ends(P):
        t = np.clip((bz - P[:, 2]) / 0.62, 0, 1)
        x = np.abs(P[:, 0]) - (0.05 + 0.12 * t)
        d = smax(np.abs(x) - (0.055 + 0.035 * t), smax((bz - 0.62 + np.abs(x) * 0.6) - P[:, 2], P[:, 2] - bz, 0.01), 0.01)
        a = np.arctan2(P[:, 0], -P[:, 1])
        r = np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2)
        gap = np.abs(r - (cloth_out(a, P[:, 2], HJ - 0.18, 0.085, 0.26, 7, 0.0) + 0.070)) * 0.86 - 0.018
        return np.where(P[:, 1] > 0, smax(d, gap, 0.01), 9.0)
    piece(NAME, "BowLoops", "LowerTorso", loops, (-0.6, 0.0, bz - 0.35), (0.6, 1.9, bz + 0.35), IVORY, [["LowerTorso"]], 900, 0.010)
    piece(NAME, "BowEnds", "LowerTorso", ends, (-0.5, 0.0, bz - 0.8), (0.5, 2.1, bz + 0.1), IVORY, [["LowerTorso"]], 600, 0.010)
    piece(NAME, "BowKnot", "LowerTorso", lambda P: np.where(P[:, 1] > 0, np.sqrt((P[:, 0] / 1.0) ** 2 + ((P[:, 2] - bz) / 1.15) ** 2 + ((J(P) - 0.11) / 0.9) ** 2) - 0.082, 9.0),
          (-0.25, 0.0, bz - 0.25), (0.25, 1.9, bz + 0.25), GOLD, [["LowerTorso"]], 320, 0.008)
    trainers((250, 242, 226), (224, 172, 70))
    cloth = whole(o, line, panel)
    print_on(cloth, "BackPrint", "CENTRAL", SH - 0.62, 0.85, back=True, rgb=(250, 242, 226))


BUILD = {"QueenDress": queen_dress, "KingJacket": king_jacket, "Shinobi": shinobi, "TrackJacket": track_jacket, "Scrubs": scrubs, "SpaWrap": spa_wrap, "Jersey": jersey, "Hoodie": hoodie, "Varsity": varsity}
body()
bpy.data.objects[NAME + "Rig"]["fit_scale"] = 1.0 / UP
BUILD[LOOK]()
no_crumbs()
exec(compile(tail, "staff_end", "exec"), globals())
