"""The cinnabar army: small war machines that carry their character.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/ranks.py -- [output.glb]

Every machine is one mesh with one material. Units are metres, the origin is the pivot of the game's
"Chassis", which the pilot tilts towards the camera. Vertex data, read by game/glyph/ranks.gdshader:
colour = paint with baked shadow, UV = (metallic, glow), UV2 = (phase of the step, how far the vertex
belongs to a foot that stays upright on the board).
"""
import sys
from math import cos, pi, radians, sin
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

LACQUER, IRON, EDGE, RUST = '08090C', '15181E', '3C424C', '2A1410'
RED, LIT, DEEP, EMBER, CORE = 'A3150A', 'E24A20', '4A0A06', 'FF5A18', 'FFC46A'
SUN = np.array((-.40, .80, .45)) / np.linalg.norm((-.40, .80, .45))


def linear(h):
    c = np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)])
    return np.where(c <= .04045, c/12.92, ((c + .055)/1.055)**2.4)


def unit(v):
    v = np.asarray(v, float)
    return v/np.linalg.norm(v)


def turn(axis, degrees):
    a, m = radians(degrees), np.eye(4)
    c, s, (i, j) = cos(a), sin(a), {'x': (1, 2), 'y': (2, 0), 'z': (0, 1)}[axis]
    m[i, i] = m[j, j] = c
    m[i, j], m[j, i] = -s, s
    return m


def move(x=0, y=0, z=0):
    m = np.eye(4)
    m[:3, 3] = x, y, z
    return m


class Machine:
    def __init__(self, name, ground, light=EMBER):
        self.name, self.ground, self.light = name, ground, light
        self.faces = []
        self.frame = np.eye(4)
        self.phase, self.reach = 0., None

    def face(self, corners, paint, metal=.7, glow=0., facing=None):
        """A flat polygon, counter-clockwise from outside. reach: per corner, for legs."""
        p = np.array([(self.frame @ (*c, 1))[:3] for c in corners])
        n = np.zeros(3)
        for i in range(1, len(p) - 1):
            n += np.cross(p[i] - p[0], p[i+1] - p[0])
        if np.linalg.norm(n) < 1e-7:
            return
        n = unit(n)
        if isinstance(paint, tuple):        # (towards the light, away from it)
            paint = paint[0] if n @ SUN > .30 else paint[1]
        reach = [self.reach(q) for q in p] if self.reach else [0.]*len(p)
        self.faces.append((p, n, linear(paint), metal, glow, self.phase, reach))

    def loft(self, rings, paint, caps=(True, True), metal=.7, glow=0.):
        """Rings with the same number of corners, each counter-clockwise when seen from the last one."""
        for a, b in zip(rings, rings[1:]):
            for i in range(len(a)):
                j = (i + 1) % len(a)
                self.face([a[i], a[j], b[j], b[i]], paint, metal, glow)
        if caps[1]:
            self.face(rings[-1], paint, metal, glow)
        if caps[0]:
            self.face(rings[0][::-1], paint, metal, glow)

    def plate(self, outline, back, front, bevel=.03, face=LACQUER, rim=(EDGE, IRON), side=LACQUER, metal=.7, glow=0.):
        """A slab in the XY plane with a chamfered front."""
        o = np.array(outline, float)
        inner = inset(o, bevel)
        z = lambda ring, h: [(x, y, h) for x, y in ring]
        rings = [z(o, back), z(o, front - bevel*.8), z(inner, front)]
        self.loft(rings[:2], side, (True, False), metal, glow)
        self.loft(rings[1:], rim, (False, False), metal, glow)
        self.face(rings[2], face, metal, glow)

    def limb(self, a, b, wide, thick, paint=(EDGE, IRON), out=(0, 0, 1), metal=.7):
        """An armoured bone with six sides from a to b. wide and thick: at a, in the middle, at b."""
        a, b = np.array(a, float), np.array(b, float)
        y = unit(b - a)
        x = unit(np.cross(y, out))
        n = np.cross(x, y)
        rings = []
        for t, w, d in zip((0, .38, 1), wide, thick):
            c = a + (b - a)*t
            rings.append([tuple(c + x*u*w + n*v*d) for u, v in ((1, -.2), (.55, .8), (-.55, .8), (-1, -.2), (-.5, -.8), (.5, -.8))])
        self.loft([r[::-1] for r in rings], paint, metal=metal)

    def spike(self, a, b, wide, paint=(EDGE, IRON), metal=.7, glow=0.):
        a, b = np.array(a, float), np.array(b, float)
        y = unit(b - a)
        x = unit(np.cross(y, (0, 0, 1) if abs(y[2]) < .9 else (1, 0, 0)))
        n = np.cross(x, y)
        ring = [tuple(a + (x*u + n*v)*wide) for u, v in ((1, 0), (0, -1), (-1, 0), (0, 1))]
        for i in range(4):
            self.face([ring[i], ring[(i+1) % 4], tuple(b)][::-1], paint, metal, glow)

    # ------------------------------------------------------------ the character

    def bar(self, line, halves, back, front, bevel, face, rim, side, metal, glow=0.):
        p, h = np.array(line, float), np.array(halves, float)
        rings, last = [], len(p) - 1
        for i in range(last + 1):
            before = unit(p[max(i, 1)] - p[max(i, 1) - 1])
            after = unit(p[min(i, last - 1) + 1] - p[min(i, last - 1)])
            left = unit(before + after)[::-1]*(-1, 1)
            left = left/(left @ (before[::-1]*(-1, 1)))
            inner = max(h[i]*.35, h[i] - bevel)
            pull = after*min(bevel, h[i]) if i == 0 else -before*min(bevel, h[i]) if i == last else 0
            low = front - bevel*.8
            rings.append([(*q, z) for q, z in ((p[i] - left*h[i], back), (p[i] - left*h[i], low), (p[i] - left*inner + pull, front),
                                               (p[i] + left*inner + pull, front), (p[i] + left*h[i], low), (p[i] + left*h[i], back))])
        for a, b in zip(rings, rings[1:]):
            for k in range(5):
                self.face([a[k], b[k], b[k+1], a[k+1]], (side, rim, face, rim, side)[k], metal, glow)
        for r, flip in ((rings[0], 1), (rings[-1], -1)):
            self.face([r[4], r[1], r[2], r[3]][::flip], rim, metal, glow)
            self.face([r[5], r[0], r[1], r[4]][::flip], side, metal, glow)

    def stroke(self, line, wide, breaks=(), base=0., scale=1.):
        """Iron bed, thick enamel broken in places, light in the breaks and along the seam."""
        p, h = np.array(line, float)*scale, np.array(wide, float)*scale/2
        self.bar(p, h + .030, base - .03, base + .055, .02, LACQUER, (EDGE, LACQUER), LACQUER, .7)
        marks = [0, *breaks, 1]
        total = np.linalg.norm(np.diff(p, axis=0), axis=1).sum()
        gap = .014/total
        for i, (a, b) in enumerate(zip(marks, marks[1:])):
            q, w = piece(p, h, a + gap*(i > 0), b - gap*(i < len(marks) - 2))
            self.bar(q, w, base + .03, base + .150 - .012*(i % 2), .038, RED, (LIT, DEEP), DEEP, .15, .12)
        q, w = piece(p, h, .07, .93)
        self.bar(q, w*0 + .017*(1 + (h.max() > .13)), base + .10, base + .158, .004, self.light, self.light, self.light, 0., 1.)
        for c in breaks:
            q, w = piece(p, h, c - gap*1.2, c + gap*1.2)
            self.bar(q, w*.8, base + .03, base + .075, .004, self.light, self.light, self.light, 0., 1.)

    def write(self):
        """Shadow in the corners by casting rays, then one Blender mesh."""
        verts, polys = [], []
        for p, *_ in self.faces:
            polys.append(range(len(verts), len(verts) + len(p)))
            verts += [Vector(q) for q in p]
        g = -self.ground
        polys.append(range(len(verts), len(verts) + 4))
        verts += [Vector(q) for q in ((-4, g, -4), (-4, g, 4), (4, g, 4), (4, g, -4))]
        tree = BVHTree.FromPolygons(verts, [list(q) for q in polys])
        rng = np.random.default_rng(7)
        z = rng.random(40)
        a = rng.random(40)*2*pi
        local = np.stack([np.sqrt(z)*np.cos(a), np.sqrt(z)*np.sin(a), np.sqrt(1 - z)], 1)
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([v for v in verts[:-4]], [], [list(q) for q in polys[:-1]])
        paint = mesh.color_attributes.new('Paint', 'FLOAT_COLOR', 'CORNER')
        uv, uv2 = mesh.uv_layers.new(name='Finish'), mesh.uv_layers.new(name='Step')
        k = 0
        for p, n, tint, metal, glow, phase, reach in self.faces:
            x = unit(np.cross(n, (0, 1, 0) if abs(n[1]) < .9 else (1, 0, 0)))
            way = local @ np.stack([x, np.cross(n, x), n])
            middle = p.mean(0)
            for q, r in zip(p, reach):
                at = Vector(q + (middle - q)*.06 + n*.006)
                hits = [tree.ray_cast(at, Vector(w), .55)[3] for w in way]
                open_ = np.mean([1. if h is None else min(1., h/.55)**.8 for h in hits])
                paint.data[k].color = (*(tint*(1. if glow > .5 else .18 + .92*open_**1.4)), 1.)
                uv.data[k].uv = (metal, 1. - glow)          # glTF turns V over
                uv2.data[k].uv = (phase, 1. - r)
                k += 1
        mesh.materials.append(material())
        obj = bpy.data.objects.new(self.name, mesh)
        obj['character'] = self.size
        bpy.context.scene.collection.objects.link(obj)
        # Blender is Z up, the exporter turns it back. The game takes the bare mesh, not the node.
        mesh.transform(Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
        print('%-4s %5d triangles' % (self.name, sum(len(f[0]) - 2 for f in self.faces)))


def inset(o, by):
    out = []
    for i in range(len(o)):
        a, b, c = o[i-1], o[i], o[(i+1) % len(o)]
        d, e = unit(b - a), unit(c - b)
        n = np.array((-d[1], d[0])) + np.array((-e[1], e[0]))
        n = unit(n)
        out.append(b + n*by/max(.35, n @ (-d[1], d[0])))
    return np.array(out)


def piece(p, h, a, b):
    """The part of a line between two shares of its length."""
    s = np.concatenate([[0], np.linalg.norm(np.diff(p, axis=0), axis=1).cumsum()])
    s /= s[-1]
    t = [a, *[x for x in s if a + .02 < x < b - .02], b]
    return np.array([[np.interp(x, s, p[:, i]) for i in (0, 1)] for x in t]), np.interp(t, s, h)


def material():
    m = bpy.data.materials.get('Rank')
    if not m:
        m = bpy.data.materials.new('Rank')
        m.use_nodes = True
        n = m.node_tree.nodes.new('ShaderNodeVertexColor')
        n.layer_name = 'Paint'
        m.node_tree.links.new(n.outputs[0], m.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
    return m


# ------------------------------------------------------------ parts

def leg(m, hip, knee, foot, phase, size=1.):
    """Thigh, a shin like a blade, a claw on the board, fire in the knee."""
    hip, knee, foot = (np.array(v, float) for v in (hip, knee, foot))
    out = unit((knee[0], .25, .6))
    m.phase, m.reach = phase, lambda q: float(np.clip(np.linalg.norm(q - hip)/np.linalg.norm(foot - hip), 0, 1))
    m.limb(hip, knee, (.10*size, .13*size, .09*size), (.10*size, .12*size, .08*size), (IRON, LACQUER), out)
    m.limb(knee + (0, .06*size, 0), foot + (0, .08, 0), (.10*size, .15*size, .035*size), (.09*size, .13*size, .035*size), (EDGE, LACQUER), out)
    m.spike(knee + (0, .02, 0), knee + unit((knee[0]*.6, .9, -.1))*.32*size, .075*size)
    a, b = knee + (0, .02, 0) + out*.115*size, knee*.55 + foot*.45 + (0, .05, 0) + out*.118*size
    x = unit(np.cross(b - a, out))*.022*size
    m.face([a - x, b - x*.3, b + x*.3, a + x], m.light, 0., 1.)
    way = unit((foot[0]*.5, 0, .8 if foot[2] >= -.1 else -.8))
    for a in (-32, 32):
        toe = (turn('y', a)[:3, :3] @ way)*.24*size
        m.spike(foot + (0, .10, 0), foot + toe, .055*size)
    m.phase, m.reach = 0., None


def skull(m, size=1.):
    """An iron muzzle facing +Z with a heavy brow, one burning slit and two fangs."""
    s = size
    m.loft([[(x*s, y*s, z*s) for x, y, z in ring] for ring in (
        [(-.20, -.10, -.30), (.20, -.10, -.30), (.26, .12, -.30), (.14, .24, -.30), (-.14, .24, -.30), (-.26, .12, -.30)],
        [(-.17, -.20, .06), (.17, -.20, .06), (.27, .06, .04), (.15, .21, .02), (-.15, .21, .02), (-.27, .06, .04)],
        [(-.10, -.21, .20), (.10, -.21, .20), (.17, -.03, .19), (.09, .06, .17), (-.09, .06, .17), (-.17, -.03, .19)])], (EDGE, LACQUER))
    for e in (-1, 1):
        # The brow overhangs the eye and runs back into a horn.
        m.limb((0, .055*s, .24*s), (e*.28*s, .19*s, .06*s), (.05*s,)*3, (.05*s,)*3, (EDGE, IRON), (0, 1, .3))
        m.spike((e*.24*s, .14*s, .06*s), (e*.44*s, .42*s, -.12*s), .07*s)
        m.spike((e*.09*s, -.18*s, .15*s), (e*.13*s, -.40*s, .27*s), .05*s)
    eye(m, (0, -.045*s, .215*s), .115*s)


def eye(m, at, r):
    """One round lens in a dark socket; the brow cuts off its top."""
    x, y, z = at
    ring = lambda k, h: [(x + cos(a)*r*k, y + sin(a)*r*k, z + h) for a in (pi/8 + i*pi/4 for i in range(8))]
    m.loft([ring(1.45, -.05), ring(1.30, .03), ring(1., .0)], LACQUER, (False, False))
    m.face(ring(1., .0), m.light, 0., 1.)
    m.face(ring(.5, .012), CORE, 0., 1.)


# ------------------------------------------------------------ machines

def husk():
    """尸, the crawler: a hunched shell on four crooked legs, its head hanging where the character is open."""
    m = Machine('尸', .86)
    lean = move(0, .02, .06) @ turn('x', -12)
    m.frame = lean
    # The shell carries the character, a hump behind it holds the furnace.
    m.plate([(-.52, -.40), (-.20, -.24), (.30, -.20), (.60, -.02), (.68, .34), (.56, .72), (.20, .80), (-.44, .78), (-.68, .50), (-.68, -.10)], -.16, 0., .045)
    ring = lambda w, h, z, y=0.: [(x*w, y_*h + y, z) for x, y_ in ((-.6, -1), (.6, -1), (1, -.4), (1, .5), (.6, 1), (-.6, 1), (-1, .5), (-1, -.4))]
    m.loft([ring(.30, .26, -.74, .10), ring(.56, .50, -.50, .06), ring(.60, .56, -.14, .10)], (IRON, LACQUER), (True, False))
    for x, y, long in ((-.46, .66, .34), (-.02, .76, .50), (.42, .68, .36)):
        m.spike((x, y, -.18), (x*1.3, y + long*.62, -.24 - long*.60), .10)
    for e in (-1, 1):       # heat between the shell and the hump
        m.face([(e*.665, -.06, -.17), (e*.665, .40, -.17), (e*.60, .36, -.27), (e*.60, -.06, -.27)][::e], m.light, 0., 1.)
    m.frame = move(.20, -.36, .20) @ turn('x', -20)
    skull(m, 1.22)
    m.frame = np.eye(4)
    g = -m.ground
    for e in (-1, 1):
        leg(m, (e*.48, -.16, -.02), (e*.92, .02, .16), (e*.98, g, .50), 0. if e > 0 else pi)
        leg(m, (e*.48, -.10, -.36), (e*.92, .12, -.50), (e*1.06, g, -.66), pi if e > 0 else 0.)
    m.frame = lean
    m.stroke([(-.96, 1.16), (.98, 1.16), (.98, .26)], [.40, .46, .38], [.38], scale=.52)
    m.stroke([(-.78, .34), (.98, .34)], [.36, .42], [.62], scale=.52)
    m.stroke([(-.94, 1.12), (-.95, .10), (-1.08, -.56), (-1.52, -1.24)], [.42, .48, .50, .20], [.40, .68], scale=.52)
    m.size = 1.36, 1.36
    return m


ARMY = [husk]


def main():
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    path = Path(args[0]) if args else Path(__file__).resolve().parents[2]/'game/glyph/models/ranks.glb'
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for make in ARMY:
        make().write()
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=True, export_normals=True, export_tangents=False,
                              export_vertex_color='ACTIVE', export_extras=True, export_materials='EXPORT', export_animations=False)
    print(path, round(path.stat().st_size/1024), 'KB')


main()
