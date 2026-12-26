"""Hard-edged scenery for the battlefields, one mesh per file, without textures.

Works in the axes of the game (X right, Y up, +Z to the camera) and in metres. Colour, metal and lamp light
travel with the vertices, as in game/scene/mason.gd. The shade in the corners is baked into the colour.

near: for scene/stone.gdshader. COLOR rgb, UV (metal, lamp), UV2.x phase of a floating piece.
far:  for scene/relic.gdshader. COLOR rgb and lamp share, UV.x snow, UV2 (phase, kind): 1 swings on a chain,
      2 flows like metal or a flame, and then the phase says how much it flutters.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

UP = Vector((0, 1, 0))


def rgb(text):
    return tuple(int(text[i:i + 2], 16) / 255 for i in (0, 2, 4))


def turn(angle):
    """Around the Y axis, the same way as Basis(Vector3.UP, angle)."""
    return Matrix.Rotation(angle, 4, "Y")


def move(x, y, z):
    return Matrix.Translation((x, y, z))


def middle(a, b):
    return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)


class Cast:
    def __init__(self, coats, seed=7):
        self.coats = {name: (rgb(c[0]), c[1], c[2]) for name, c in coats.items()}
        self.faces = []  # corners, rgb, metal, lamp, uv2
        self.frame = Matrix.Identity(4)
        self.mark = (0.0, 0.0)  # Or a function of the point.
        self.dice = random.Random(seed)

    def vary(self, amount=.12):
        return 1 + self.dice.uniform(-amount, amount)

    def face(self, coat, *corners, tint=1.0):
        """Any flat piece, corners counter-clockwise from outside."""
        colour, metal, lamp = self.coats[coat]
        points = [self.frame @ Vector(p) for p in corners]
        self.faces.append((points, tuple(min(1, c * tint) for c in colour), metal, lamp, [self.mark(p) if callable(self.mark) else self.mark for p in points]))

    def sheet(self, coat, rows, tint=1.0, close=False):
        """A grid of points. Rows go up, points in a row go left to right from outside."""
        for low, high in zip(rows, rows[1:]):
            n = len(low)
            for i in range(n if close else n - 1):
                j = (i + 1) % n
                t = tint(low[i], high[j]) if callable(tint) else tint
                self.face(coat, low[i], low[j], high[j], high[i], tint=t)

    def prism(self, coat, loop, low, high, bevel=0.0, taper=0.0, tint=1.0, floor=False):
        """A loop of (x, z), counter-clockwise from above, drawn up from low to high."""
        middle = Vector((sum(p[0] for p in loop) / len(loop), sum(p[1] for p in loop) / len(loop)))

        def ring(y, inset):
            points = []
            for p in loop:
                d = Vector(p) - middle
                far = max(abs(d.x), abs(d.y), .0001)
                q = middle + d * max(0, 1 - inset / far)
                points.append((q.x, y, q.y))
            return points
        rings = [ring(low, 0), ring(high - bevel, taper)]
        if bevel:
            rings.append(ring(high, taper + bevel))
        for a, b in zip(rings, rings[1:]):
            for i in range(len(loop)):
                j = (i + 1) % len(loop)
                self.face(coat, a[i], a[j], b[j], b[i], tint=tint)
        self.face(coat, *rings[-1], tint=tint)
        if floor:
            self.face(coat, *reversed(rings[0]), tint=tint)
        return rings[-1]

    def box(self, coat, at, size, bevel=0.0, taper=0.0, tint=1.0, floor=False, snow=0.0):
        """`at` is the middle, as in casting.gd."""
        x, y, z = at
        w, h, d = size[0] / 2, size[1] / 2, size[2] / 2
        loop = [(x - w, z + d), (x + w, z + d), (x + w, z - d), (x - w, z - d)]
        self.prism(coat, loop, y - h, y + h, bevel, taper, tint, floor)
        if snow:
            self.cap([(x - w + taper, z + d - taper), (x + w - taper, z + d - taper), (x + w - taper, z - d + taper), (x - w + taper, z - d + taper)], y + h, snow)

    def cap(self, loop, y, height, over=.035):
        """A cushion of snow on a flat top."""
        cx = sum(p[0] for p in loop) / len(loop)
        cz = sum(p[1] for p in loop) / len(loop)
        small = min(max(abs(p[0] - cx) for p in loop), max(abs(p[1] - cz) for p in loop))
        rings = []
        for out, up in ((over * .4, -.012), (over, height * .45), (-small * .22, height * .88), (-small * .55, height)):
            ring = []
            for x, z in loop:
                dx, dz = x - cx, z - cz
                ring.append((x + math.copysign(out, dx), y + up * self.vary(.18), z + math.copysign(out, dz)))
            rings.append(ring)
        self.sheet("snow", rings, close=True, tint=self.vary(.05))
        self.face("snow", *rings[-1])

    def lathe(self, coat, profile, n, at=(0, 0, 0), start=0.0, sweep=math.tau, tint=1.0, lid=False):
        """Profile of (radius, height) from below to above on the outer side."""
        steps = n + (0 if sweep >= math.tau else 1)
        rows = []
        for r, y in profile:
            rows.append([(at[0] + math.sin(start + sweep * i / n) * r, at[1] + y, at[2] + math.cos(start + sweep * i / n) * r) for i in range(steps)])
        self.sheet(coat, rows, close=sweep >= math.tau, tint=tint)
        if lid:
            self.face(coat, *rows[-1], tint=tint)

    def tube(self, coat, path, radius, n=6, tint=1.0, caps=True):
        path = [Vector(p) for p in path]
        rows = []
        side = None
        for i, p in enumerate(path):
            along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            if side is None:
                side = along.cross(UP if abs(along.y) < .95 else Vector((1, 0, 0))).normalized()
            side = (side - along * side.dot(along)).normalized()
            other = along.cross(side)
            r = radius[i] if isinstance(radius, (list, tuple)) else radius
            rows.append([p + (side * math.cos(math.tau * k / n) + other * math.sin(math.tau * k / n)) * r for k in range(n)])
        self.sheet(coat, rows, close=True, tint=tint)
        if caps:
            self.face(coat, *reversed(rows[0]), tint=tint)
            self.face(coat, *rows[-1], tint=tint)

    def chain(self, coats, a, b, sag, link=.92, thick=.13, wide=.22):
        """Links that stand crosswise in turn, as in rim.gd."""
        a, b = Vector(a), Vector(b)
        home = self.frame
        count = max(2, int((b - a).length / link))
        last = a
        for i in range(1, count + 1):
            t = i / count
            here = a.lerp(b, t) - UP * sag * math.sin(math.pi * t)
            along = (here - last).normalized()
            side = along.cross(UP).normalized()
            other = along.cross(side)
            basis = Matrix((side, other, along)).transposed().to_4x4()
            self.frame = home @ Matrix.Translation((last + here) / 2) @ basis @ Matrix.Rotation(math.pi / 2 * (i % 2), 4, "Z")
            for s in (-1, 1):
                self.box(coats[0], (s * wide, 0, 0), (thick, thick, link * 1.08), .02, floor=True)
                self.box(coats[1], (0, 0, s * link * .5), (wide * 2.36, thick, thick), .02, floor=True)
            last = here
        self.frame = home

    def drift(self, path, width, height, step=.5, coat="snow"):
        """A ridge of blown snow along a line."""
        path = [Vector(p) for p in path]
        rows = []
        for a, b in zip(path, path[1:]):
            n = max(1, round((b - a).length / step))
            side = (b - a).cross(UP).normalized()
            for i in range(n + (b is path[-1] or b == path[-1])):
                p = a.lerp(b, i / n)
                h = height * (1 + .45 * noise.noise(p * .9) + .25 * noise.noise(p * 2.7))
                w = width * (1 + .22 * noise.noise(p * 1.7 + Vector((9, 0, 0))))
                rows.append([p + side * w * k + UP * h * up for k, up in ((.5, -.02), (.42, .55), (.12, 1), (-.2, .92), (-.45, .45), (-.5, -.02))])
        for low, high in zip(rows, rows[1:]):
            for i in range(5):
                self.face(coat, low[i], high[i], high[i + 1], low[i + 1])

    def split(self, longest):
        """Large faces get more corners, so that the baked shade has somewhere to live."""
        done = []
        queue = self.faces
        while queue:
            more = []
            for face in queue:
                p = face[0]
                if len(p) == 4 and p[2] != p[3]:
                    a = max((p[1] - p[0]).length, (p[2] - p[3]).length)
                    b = max((p[2] - p[1]).length, (p[3] - p[0]).length)
                    if max(a, b) > longest:
                        if a >= b:
                            m, n = (p[0] + p[1]) / 2, (p[3] + p[2]) / 2
                            u, v = middle(face[4][0], face[4][1]), middle(face[4][3], face[4][2])
                            k = face[4]
                            more += [([p[0], m, n, p[3]],) + face[1:4] + ([k[0], u, v, k[3]],), ([m, p[1], p[2], n],) + face[1:4] + ([u, k[1], k[2], v],)]
                        else:
                            m, n = (p[1] + p[2]) / 2, (p[0] + p[3]) / 2
                            u, v = middle(face[4][1], face[4][2]), middle(face[4][0], face[4][3])
                            k = face[4]
                            more += [([p[0], p[1], m, n],) + face[1:4] + ([k[0], k[1], u, v],), ([n, m, p[2], p[3]],) + face[1:4] + ([v, u, k[2], k[3]],)]
                        continue
                done.append(face)
            queue = more
        self.faces = done

    def triangles(self):
        return sum(len(f[0]) - 2 for f in self.faces)

    def shade(self, reach, depth=.75, rays=24):
        """Ambient occlusion at every corner: how much of the sky is hidden within `reach` metres."""
        points, polygons = [], []
        for face in self.faces:
            polygons.append(range(len(points), len(points) + len(face[0])))
            points += face[0]
        tree = BVHTree.FromPolygons(points, [list(p) for p in polygons])
        dice = random.Random(3)
        sphere = []
        for i in range(rays):
            z = math.sqrt((i + .5) / rays)
            a = i * 2.399963
            r = math.sqrt(1 - z * z)
            sphere.append(Vector((math.cos(a) * r, math.sin(a) * r, z)))
        known = {}
        shades = []
        for corners, *_ in self.faces:
            normal = (corners[1] - corners[0]).cross(corners[2] - corners[0])
            if normal.length < 1e-9 and len(corners) > 3:
                normal = (corners[2] - corners[0]).cross(corners[3] - corners[0])
            normal = normal.normalized() if normal.length > 1e-9 else UP.copy()
            middle = sum(corners, Vector()) / len(corners)
            turned = normal.to_track_quat("Z", "Y").to_matrix()
            row = []
            for p in corners:
                key = (round(p.x, 2), round(p.y, 2), round(p.z, 2), round(normal.x, 1), round(normal.y, 1), round(normal.z, 1))
                if key not in known:
                    start = p.lerp(middle, .06) + normal * reach * .012
                    hidden = 0.0
                    for ray in sphere:
                        hit = tree.ray_cast(start, turned @ ray, reach)
                        if hit[0] is not None:
                            hidden += 1 - hit[3] / reach
                    known[key] = 1 - depth * hidden / rays
                row.append(known[key])
            shades.append(row)
        return shades

    def save(self, path, far, reach, longest, depth=.75):
        self.split(longest)
        shades = self.shade(reach, depth)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mesh = bpy.data.meshes.new("field")
        points, polygons = [], []
        for face in self.faces:
            polygons.append(tuple(range(len(points), len(points) + len(face[0]))))
            points += [(p.x, -p.z, p.y) for p in face[0]]
        mesh.from_pydata(points, [], polygons)
        colour = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        first = mesh.uv_layers.new(name="UVMap")
        second = mesh.uv_layers.new(name="UVMap2")
        k = 0
        for face, row in zip(self.faces, shades):
            _, tone, metal, lamp, _ = face
            for shade, mark in zip(row, face[4]):
                s = 1.0 if lamp else shade
                colour.data[k].color = (tone[0] * s, tone[1] * s, tone[2] * s, lamp if far else 1.0)
                first.data[k].uv = (metal, 1 - lamp)  # The exporter turns V around.
                second.data[k].uv = (mark[0], 1 - mark[1])
                k += 1
        thing = bpy.data.objects.new("Field", mesh)
        bpy.context.collection.objects.link(thing)
        bpy.context.view_layer.objects.active = thing
        thing.select_set(True)
        mesh.color_attributes.active_color = colour
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_materials="NONE",
            export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True, export_all_vertex_colors=False,
            export_animations=False, export_apply=False)
        print("%s: %d triangles" % (path, self.triangles()))
