"""Shared by the two files of Santa's factory (build_santa_pole_01.py outside, build_santa_factory_01.py inside): a mesh whose
colours are painted on its points shape by shape, and the shapes both use. Picture: art/ui/winter/santa_factory_storyboard_01.png.

1 unit = 1 stud, Z up, +Y ahead of the player (Roblox -Z), the place the player starts at (0, 0, 0)."""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

TAU = 2 * math.pi
SNOW, SHADE = (0.93, 0.96, 1.0), (0.66, 0.77, 0.93)
RED, CREAM, GREEN = (0.78, 0.07, 0.09), (0.97, 0.95, 0.90), (0.06, 0.36, 0.18)
WOOD, DARKWOOD, PALEWOOD = (0.40, 0.23, 0.13), (0.24, 0.135, 0.08), (0.62, 0.42, 0.25)
GOLD, IRON, STEEL = (0.95, 0.69, 0.24), (0.17, 0.17, 0.21), (0.55, 0.57, 0.62)
BLUE, SKIN = (0.12, 0.30, 0.66), (0.93, 0.73, 0.57)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


class Kit:
    def __init__(self, collection, clear=True):
        if clear:
            for o in list(bpy.data.objects):
                bpy.data.objects.remove(o, do_unlink=True)
        self.build = ph.Builder(collection, sharp_angle=math.radians(38))
        self.mat = ph.material(collection + "_Paint", (1, 1, 1), roughness=0.7)
        node = self.mat.node_tree.nodes.new("ShaderNodeVertexColor")
        node.layer_name = "Col"
        bsdf = next(n for n in self.mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        self.mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
        self.placed = {}

    def part(self, name, make, placed=False, budget=None, smooth=True):
        """One object. make(p) draws with p, a Paint. `placed`: its centre goes in the .json for the scene's code."""
        p = Paint()
        make(p)
        obj = self.build.finish(name, p.bm, self.mat, smooth)
        mesh = obj.data
        src = mesh.attributes.get("Src")
        values = [tuple(d.color) for d in src.data]
        mesh.attributes.remove(src)
        mesh.attributes.remove(mesh.attributes["Painted"])
        layer = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for d, c in zip(layer.data, values):
            d.color_srgb = (c[0], c[1], c[2], 1)
        mesh.color_attributes.active_color = layer
        if budget:
            obj["tri_budget"] = budget
        self.placed[name] = {"centre": [round(obj.location.x, 3), round(obj.location.z, 3), round(-obj.location.y, 3)] if placed else None,
                             "size": [round(obj.dimensions.x, 3), round(obj.dimensions.z, 3), round(obj.dimensions.y, 3)]}
        return obj

    def save(self, name):
        for ob in list(self.build.coll.objects):
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            bmesh.ops.triangulate(bm, faces=bm.faces[:])
            bm.to_mesh(ob.data)
            bm.free()
        path = os.path.join(HERE, "..", "blender", name)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(path + ".blend"))
        with open(path + ".json", "w") as f:
            json.dump(self.placed, f, indent=1)
        for n, v in self.placed.items():
            print("PART", n, v["centre"], v["size"], len(bpy.data.objects[n].data.polygons))


class Paint:
    def __init__(self):
        self.bm = bmesh.new()
        self.layer = self.bm.verts.layers.float_color.new("Src")
        self.done = self.bm.verts.layers.int.new("Painted")

    def tint(self, colour):
        """Paints everything drawn since the last call: a colour, or a function of a point. (A mark on every painted point:
        Blender's own order of the points is not the order they were drawn in.)"""
        for v in self.bm.verts:
            if v[self.done]:
                continue
            c = colour(v.co) if callable(colour) else colour
            v[self.layer] = (c[0], c[1], c[2], 1)
            v[self.done] = 1

    def box(self, c, centre, size, bevel=0.0, turn=None, segments=1):
        turn = turn or Matrix.Identity(4)
        if bevel:
            ph.rounded_box(self.bm, Vector(centre), size, bevel, segments, turn)
        else:
            ph.box(self.bm, Vector(centre), size, turn)
        self.tint(c)

    def rod(self, c, a, b, r, sides=8, r2=None):
        a, b = Vector(a), Vector(b)
        way = b - a
        turn = Vector((0, 0, 1)).rotation_difference(way.normalized()).to_matrix().to_4x4()
        bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=sides, radius1=r, radius2=r if r2 is None else r2,
                              depth=way.length, matrix=Matrix.Translation((a + b) / 2) @ turn)
        self.tint(c)

    def ball(self, c, centre, r, scale=(1, 1, 1), segments=12, rings=8):
        ph.sphere(self.bm, Vector(centre), r, scale, segments, rings)
        self.tint(c)

    def ring(self, c, centre, r, tube, plane="XZ", segments=24, sides=8):
        ph.torus(self.bm, Vector(centre), r, tube, plane, segments, sides)
        self.tint(c)

    def lathe(self, c, outline, segments, centre=(0, 0, 0)):
        ph.lathe_z(self.bm, outline, segments, Vector(centre))
        self.tint(c)

    def slab(self, c, outline, y0, y1, holes=None):
        """A flat shape in XZ (any outline, anticlockwise or not), as thick as y0..y1."""
        front = [self.bm.verts.new((x, y0, z)) for x, z in outline]
        back = [self.bm.verts.new((x, y1, z)) for x, z in outline]
        n = len(outline)
        faces = [self.bm.faces.new(front), self.bm.faces.new(back[::-1])]
        for k in range(n):
            faces.append(self.bm.faces.new((front[(k + 1) % n], front[k], back[k], back[(k + 1) % n])))
        area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(outline, outline[1:] + outline[:1]))
        if (area > 0) != (y0 < y1):
            bmesh.ops.reverse_faces(self.bm, faces=faces)
        self.tint(c)

    def candy(self, centre, r, low, high, turns, lobes=6, rows=20, colours=(RED, CREAM), r2=None):
        """A candy cane pillar: twisted bands, each with its own points, so the colours meet in a sharp line."""
        cx, cy = centre
        r2 = r if r2 is None else r2
        for k in range(lobes):
            made = []
            for i in range(rows + 1):
                u = i / rows
                row = []
                for j in range(4):
                    a = TAU * ((k + j / 3) / lobes + turns * u)
                    rr = r + (r2 - r) * u
                    row.append(self.bm.verts.new((cx + rr * math.cos(a), cy + rr * math.sin(a), low + (high - low) * u)))
                made.append(row)
            for a, b in zip(made, made[1:]):
                for j in range(3):
                    self.bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
            self.tint(colours[k % 2])

    def hoop(self, c, centre, big, r, start, end, steps, sides=8):
        """A piece of a ring standing in XZ, from one angle to another, as one unbroken tube with its ends shut."""
        rows = []
        for k in range(steps + 1):
            a = start + (end - start) * k / steps
            rows.append([self.bm.verts.new((centre[0] + (big + r * math.cos(TAU * j / sides)) * math.cos(a), centre[1] + r * math.sin(TAU * j / sides),
                                            centre[2] + (big + r * math.cos(TAU * j / sides)) * math.sin(a))) for j in range(sides)])
        for one, two in zip(rows, rows[1:]):
            for j in range(sides):
                self.bm.faces.new((one[(j + 1) % sides], two[(j + 1) % sides], two[j], one[j]))
        self.bm.faces.new(rows[0][::-1])
        self.bm.faces.new(rows[-1])
        self.tint(c)

    def striped_hoop(self, centre, big, r, bands, sides=8, raised=0.07):
        """Half a ring of candy cane: cream, with red bands standing out from it a little. (Two rods of one thickness meeting
        at an angle lie in each other's surface, and flicker: user 2026-12-27.)"""
        self.hoop(CREAM, centre, big, r - raised, 0, math.pi, bands * 2, sides)
        for k in range(0, bands, 2):
            low, high = -0.012 if k == 0 else 0, 0.012 if k == bands - 1 else 0           # (past the cream at its two feet)
            self.hoop(RED, centre, big, r, math.pi * k / bands + low, math.pi * (k + 1) / bands + high, 2, sides)

    def arch(self, x, z, w, h, steps=10):
        """The outline of an arched opening: its middle x, its foot z, how wide, how high to the top of the arc."""
        r = w / 2
        up = [(x + r * math.cos(math.pi * k / steps), z + h - r + r * math.sin(math.pi * k / steps)) for k in range(steps + 1)]
        return [(x - r, z), (x + r, z)] + up
