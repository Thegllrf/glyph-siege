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

LACQUER, IRON, EDGE, RUST = '0D0E12', '2B2E36', '62646C', '2A1410'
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
        self.enamel, self.size = (RED, LIT, DEEP), [0., 0.]
        self.parts, self.shade = [], .55        # shade: how far a corner looks for its neighbours

    def part(self, at, **notes):
        """From here on the faces belong to a piece of its own around `at`, modelled lying on its back:
        that is how it comes to rest when the machine falls apart."""
        self.parts.append((np.array(at, float), {'at': [float(v) for v in at], **notes}))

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
        self.faces.append((p, n, linear(paint), metal, glow, self.phase, reach, len(self.parts)))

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

    def bar(self, line, halves, back, front, bevel, face, rim, side, metal=.7, glow=0.):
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
            self.bar(q, w, base + .03, base + .150 - .012*(i % 2), .038, self.enamel[0], self.enamel[1:], self.enamel[2], .15, .12)
        q, w = piece(p, h, .07, .93)
        self.bar(q, w*0 + .017*(1 + (h.max() > .13)), base + .10, base + .158, .004, self.light, self.light, self.light, 0., 1.)
        for c in breaks:
            q, w = piece(p, h, c - gap*1.2, c + gap*1.2)
            self.bar(q, w*.8, base + .03, base + .075, .004, self.light, self.light, self.light, 0., 1.)

    def carry(self, lines, height, bold=1., x=0.):
        """Write a character: [(points, widths, breaks)], in any unit. It is centred and made `height` high."""
        probe = Machine('', 0)
        for p, w, _ in lines:
            probe.bar(p, np.array(w)*bold/2, 0, 1, .01, RED, RED, RED, 0)
        spots = np.concatenate([f[0] for f in probe.faces])[:, :2]
        low, high = spots.min(0), spots.max(0)
        scale = height/(high - low)[1]
        for i, (p, w, breaks) in enumerate(lines):
            self.stroke(np.array(p) - (low + high)/2 + (x/scale, 0), np.array(w)*bold, breaks, -.004*i, scale)
        self.size = [float(v) for v in (high - low)*scale]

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
        for k, (at, notes) in enumerate(self.parts or [(np.zeros(3), {'character': self.size})]):
            own = [f for f in self.faces if f[7] == k + bool(self.parts)]
            self.cast(self.name + ('_%02d' % k if self.parts else ''), own, at, notes, tree, local)

    def cast(self, name, faces, home, notes, tree, local):
        mesh, spots, polys = bpy.data.meshes.new(name), [], []
        for p, *_ in faces:
            polys.append(range(len(spots), len(spots) + len(p)))
            # Blender is Z up, the exporter turns it back. The game takes the bare mesh, not the node.
            spots += [Vector((x, -z, y) if not self.parts else (x, y, z)) for x, y, z in p - home]
        mesh.from_pydata(spots, [], [list(q) for q in polys])
        paint = mesh.color_attributes.new('Paint', 'FLOAT_COLOR', 'CORNER')
        uv, uv2 = mesh.uv_layers.new(name='Finish'), mesh.uv_layers.new(name='Step')
        k = 0
        for p, n, tint, metal, glow, phase, reach, _ in faces:
            x = unit(np.cross(n, (0, 1, 0) if abs(n[1]) < .9 else (1, 0, 0)))
            way = local @ np.stack([x, np.cross(n, x), n])
            middle = p.mean(0)
            for q, r in zip(p, reach):
                at = Vector(q + (middle - q)*.06 + n*.006)
                hits = [tree.ray_cast(at, Vector(w), self.shade)[3] for w in way]
                open_ = np.mean([1. if h is None else min(1., h/self.shade)**.8 for h in hits])
                paint.data[k].color = (*(tint*(1. if glow > .5 else .18 + .92*open_**1.4)), 1.)
                uv.data[k].uv = (metal, 1. - glow)          # glTF turns V over
                uv2.data[k].uv = (phase, 1. - r)
                k += 1
        mesh.materials.append(material())
        obj = bpy.data.objects.new(name, mesh)
        for key, value in notes.items():
            obj[key] = value
        bpy.context.scene.collection.objects.link(obj)
        print('%-14s %5d triangles' % (name, sum(len(f[0]) - 2 for f in faces)))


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
    size *= 1.22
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


def skull(m, size=1., fangs=True):
    """An iron muzzle facing +Z with a heavy brow, one burning eye and two fangs."""
    s = size
    m.loft([[(x*s, y*s, z*s) for x, y, z in ring] for ring in (
        [(-.20, -.10, -.30), (.20, -.10, -.30), (.26, .12, -.30), (.14, .24, -.30), (-.14, .24, -.30), (-.26, .12, -.30)],
        [(-.17, -.20, .06), (.17, -.20, .06), (.27, .06, .04), (.15, .21, .02), (-.15, .21, .02), (-.27, .06, .04)],
        [(-.10, -.21, .20), (.10, -.21, .20), (.17, -.03, .19), (.09, .06, .17), (-.09, .06, .17), (-.17, -.03, .19)])], (EDGE, LACQUER))
    for e in (-1, 1):
        # The brow overhangs the eye and runs back into a horn.
        m.limb((0, .055*s, .24*s), (e*.28*s, .19*s, .06*s), (.05*s,)*3, (.05*s,)*3, (EDGE, IRON), (0, 1, .3))
        m.spike((e*.24*s, .14*s, .06*s), (e*.44*s, .42*s, -.12*s), .07*s)
        if fangs:
            m.spike((e*.09*s, -.18*s, .15*s), (e*.13*s, -.40*s, .27*s), .05*s)
    eye(m, (0, -.045*s, .215*s), .115*s)


def eye(m, at, r, core=CORE):
    """One round lens in a dark socket; the brow cuts off its top."""
    x, y, z = at
    ring = lambda k, h: [(x + cos(a)*r*k, y + sin(a)*r*k, z + h) for a in (pi/8 + i*pi/4 for i in range(8))]
    m.loft([ring(1.45, -.05), ring(1.30, .03), ring(1., .0)], LACQUER, (False, False))
    m.face(ring(1., .0), m.light, 0., 1.)
    m.face(ring(.5, .012), core, 0., 1.)


# ------------------------------------------------------------ machines

def hump(m, w, h, deep, y=0., x=0.):
    """The mass behind the plate."""
    ring = lambda w, h, z: [(x_*w + x, y_*h + y, z) for x_, y_ in ((-.6, -1), (.6, -1), (1, -.4), (1, .5), (.6, 1), (-.6, 1), (-1, .5), (-1, -.4))]
    m.loft([ring(w*.5, h*.5, -deep), ring(w*.94, h*.9, -deep*.6), ring(w, h, -.14)], (IRON, LACQUER), (True, False))


def arm(m, shoulder, elbow, hand, size=1.):
    shoulder, elbow, hand = (np.array(v, float) for v in (shoulder, elbow, hand))
    m.limb(shoulder, elbow, (.11*size, .13*size, .09*size), (.10*size, .12*size, .08*size), (IRON, LACQUER))
    m.limb(elbow, hand, (.10*size, .15*size, .08*size), (.09*size, .13*size, .07*size), (EDGE, IRON))
    way = unit(hand - elbow)
    for a in (-30, 0, 30):
        m.spike(hand - way*.03, hand + turn('z', a)[:3, :3] @ way*.30*size, .05*size)


def guard(m, outline, x, y, z=-.10, out=30, roll=0., thick=.12):
    """The same armour plate on both sides, the outline drawn for the right one."""
    kept = m.frame
    for e in (-1, 1):
        m.frame = kept @ move(e*x, y, z) @ turn('y', e*out) @ turn('z', -e*roll)
        o = outline if e > 0 else [(-a, b) for a, b in outline[::-1]]
        m.plate(o, -thick/2, thick/2, .03, IRON, (EDGE, LACQUER))
    m.frame = kept


def crown(m, y, light, r=.135, z=.02):
    """A hooded lamp above the character. The five elements carry their colour here."""
    m.plate([(-.17, y - .16), (.17, y - .16), (.25, y + .04), (.13, y + .20), (-.13, y + .20), (-.25, y + .04)], -.14, z, .03, LACQUER, (EDGE, IRON))
    kept, m.light = m.light, light
    eye(m, (0, y + .01, z + .05), r, CORE if light == EMBER else light)
    m.light = kept
    m.limb((-.27, y + .13, z + .06), (.27, y + .13, z + .06), (.045,)*3, (.06,)*3, (EDGE, IRON), (0, 0, 1))


def pair(m, spots, wide=.07):
    """Spikes on both sides: (from, to), drawn for the right one."""
    for a, b in spots:
        for e in (-1, 1):
            m.spike((e*a[0], a[1], a[2]), (e*b[0], b[1], b[2]), wide)


def husk():
    """尸, the crawler: a hunched shell on four crooked legs, its head hanging where the character is open."""
    m = Machine('尸', .86)
    lean = m.frame = move(0, .02, .06) @ turn('x', -12)
    m.plate([(-.44, -.20), (-.10, -.16), (.52, -.16), (.80, .04), (.86, .40), (.70, .74), (.34, .82), (-.30, .82), (-.60, .60), (-.62, .04)], -.16, 0., .045)
    hump(m, .66, .50, .74, .24, .10)
    for x, y, long in ((-.36, .70, .34), (.10, .78, .50), (.56, .70, .36)):
        m.spike((x, y, -.18), (x*1.3, y + long*.62, -.24 - long*.60), .10)
    m.frame = move(.24, -.32, .20) @ turn('x', -20)
    skull(m, 1.25)
    m.frame = np.eye(4)
    for e in (-1, 1):
        leg(m, (e*.52 + .06, -.10, -.02), (e*.94 + .06, .06, .16), (e*1.0 + .04, -.86, .50), 0. if e > 0 else pi)
        leg(m, (e*.52 + .06, -.04, -.36), (e*.94 + .06, .16, -.50), (e*1.08 + .04, -.86, -.66), pi if e > 0 else 0.)
    m.frame = lean
    m.carry([([(-1.0, 1.16), (1.30, 1.16), (1.30, .42)], [.40, .46, .38], [.38]),
             ([(-.84, .48), (1.30, .48)], [.36, .42], [.62]),
             ([(-.98, 1.12), (-1.0, .30), (-1.20, -.42), (-1.62, -1.02), (-2.22, -1.50)], [.42, .48, .48, .36, .05], [.34, .62])], 1.36, 1., -.14)
    return m


def runner():
    """刀, the blade runner: two long legs, the head thrown forward, one side is a sword."""
    m = Machine('刀', .80)
    lean = m.frame = turn('x', -6)
    m.plate([(-.22, -.62), (.10, -.70), (.36, -.52), (.46, .20), (.42, .62), (-.44, .62), (-.50, .36), (-.26, .02)], -.18, 0., .04)
    hump(m, .40, .50, .50, .06)
    # The sword along the right stroke, white hot at its edge.
    m.plate([(.44, -.52), (.62, -1.02), (.74, -.40), (.80, .30), (.74, .86), (.56, .62)], -.05, .03, .05, IRON, (EDGE, EDGE))
    m.face([(.655, -.96, .035), (.752, -.40, .035), (.812, .30, .035), (.765, .30, .035), (.71, -.40, .035)], m.light, 0., 1.)
    m.spike((-.50, .58, -.08), (-1.02, .86, -.20), .10)
    m.frame = lean @ move(-.16, .88, .06) @ turn('x', -8)
    skull(m, 1.12)
    m.frame = np.eye(4)
    for e in (-1, 1):
        leg(m, (e*.34, -.02, -.20), (e*.84, .10, -.02), (e*.74, -.80, .22), 0. if e > 0 else pi, 1.12)
    m.frame = lean
    m.carry([([(-1.02, .98), (.92, .98), (.72, -1.02), (.22, -.78)], [.40, .48, .46, .12], [.34, .70]),
             ([(-.06, .90), (-.30, -.20), (-1.12, -1.10)], [.42, .44, .14], [.45])], 1.47)
    return m


def walker():
    """死, the walker: a tall brute with shoulder armour and hanging claws."""
    m = Machine('死', 1.11)
    m.plate([(-.46, -.86), (.46, -.86), (.66, -.30), (.74, .50), (.52, .86), (-.52, .86), (-.74, .50), (-.66, -.30)], -.20, 0., .05)
    hump(m, .66, .72, .62)
    guard(m, [(-.20, -.30), (.14, -.38), (.32, -.08), (.26, .24), (-.06, .36), (-.24, .20)], .98, .58, .02, 24, 12, .22)
    pair(m, [((1.02, .80, -.05), (1.34, 1.30, -.20)), ((1.18, .60, -.05), (1.62, .84, -.15))], .10)
    for e in (-1, 1):
        arm(m, (e*1.02, .36, -.06), (e*1.18, -.16, .08), (e*1.08, -.60, .34), 1.15)
        leg(m, (e*.44, -.46, -.20), (e*.78, -.46, .10), (e*.70, -1.11, .24), 0. if e > 0 else pi, 1.35)
    m.frame = move(0, 1.10, .04) @ turn('x', -8)
    skull(m, 1.35)
    m.frame = np.eye(4)
    m.carry([([(-1.36, 1.24), (1.36, 1.24)], [.30, .36], [.30, .74]),
             ([(-.72, 1.14), (-.98, .42), (-1.38, -.12)], [.30, .30, .12], []),
             ([(-.80, .56), (-.14, .56), (-.42, -.50), (-1.20, -1.34)], [.26, .32, .32, .12], [.55]),
             ([(-.82, .10), (-.50, -.22)], [.24, .18], []),
             ([(1.18, .60), (.44, .02)], [.30, .20], []),
             ([(.38, 1.04), (.38, -1.04), (1.24, -1.04), (1.34, -.46)], [.30, .34, .32, .12], [.42])], 1.86, 1.1)
    return m


def maw():
    """口, the mouth: a furnace with teeth on four short legs."""
    m = Machine('口', .80)
    ring = lambda k, z: [(x*k, y*k, z) for x, y in ((-.44, -.70), (.44, -.70), (.72, -.42), (.72, .42), (.44, .70), (-.44, .70), (-.72, .42), (-.72, -.42))]
    m.loft([ring(.6, -.62), ring(1., -.36), ring(1., -.04), ring(.62, .0), ring(.46, -.22)], (IRON, LACQUER), (True, False))
    m.face(ring(.46, -.22), DEEP, 0., .25)
    m.face([(-.17, -.02, -.20), (0, -.07, -.20), (.17, -.02, -.20), (.10, .04, -.20), (-.10, .04, -.20)], m.light, 0., 1.)
    for x in (-.24, 0., .24):
        m.spike((x, .44, .04), (x*.9, .10, .10), .085)
        m.spike((x*.8 + .06, -.44, .04), (x*.75 + .06, -.14, .10), .08)
    pair(m, [((.50, .66, -.10), (.86, 1.12, -.24)), ((.72, .30, -.16), (1.14, .50, -.28))], .10)
    crown(m, .82, EMBER, .115)
    for e in (-1, 1):
        leg(m, (e*.52, -.30, .0), (e*.96, -.18, .16), (e*.92, -.80, .42), 0. if e > 0 else pi)
        leg(m, (e*.52, -.26, -.36), (e*.94, -.10, -.50), (e*1.02, -.80, -.62), pi if e > 0 else 0.)
    m.carry([([(-.98, 1.05), (-.90, -1.10)], [.42, .40], [.5]),
             ([(-.98, 1.0), (.98, 1.0), (.88, -1.10)], [.42, .46, .40], [.30, .74]),
             ([(-.90, -.86), (.88, -.86)], [.38, .40], [.55])], 1.25)
    return m


def tortoise():
    """甲, the shield: a walking wall with a ram under it."""
    m = Machine('甲', 1.06)
    m.plate([(-.24, -.78), (.24, -.78), (.40, -.50), (.80, -.30), (.88, .40), (.66, .90), (-.66, .90), (-.88, .40), (-.80, -.30), (-.40, -.50)], -.22, 0., .06)
    hump(m, .78, .66, .70, .16)
    guard(m, [(-.20, -.70), (.16, -.52), (.30, .20), (.20, .74), (-.12, .90), (-.24, .50)], 1.04, .18, .06, 32, 0, .20)
    m.spike((0, -.74, .06), (0, -1.06, .30), .14)
    for e in (-1, 1):
        leg(m, (e*.40, -.44, -.02), (e*.74, -.46, .22), (e*.64, -1.06, .36), 0. if e > 0 else pi, 1.3)
        leg(m, (e*.60, -.34, -.44), (e*1.02, -.30, -.50), (e*1.10, -1.06, -.50), pi if e > 0 else 0., 1.2)
    m.frame = move(0, 1.02, .04) @ turn('x', -8)
    skull(m, 1.12)
    m.frame = np.eye(4)
    m.carry([([(-1.10, 1.34), (-1.10, -.62)], [.36, .36], [.5]),
             ([(-1.10, 1.34), (1.10, 1.34), (1.10, -.62)], [.38, .42, .38], [.28, .72]),
             ([(-1.10, .40), (1.10, .40)], [.34, .34], []),
             ([(-1.10, -.54), (1.10, -.54)], [.36, .36], []),
             ([(0, 1.34), (0, -1.62)], [.38, .44], [.62])], 1.75, 1.05)
    return m


GOLD, WOOD, WATER, FIRE, EARTH = 'FFE448', '10E040', '1080FF', 'FF1218', 'C4842E'


def metal():
    """金: a helmet on two stout legs."""
    m = Machine('金', .99)
    m.plate([(-.60, -.72), (.60, -.72), (.52, .10), (.80, .24), (.34, .62), (0, .84), (-.34, .62), (-.80, .24), (-.52, .10)], -.20, 0., .05)
    hump(m, .56, .60, .56)
    guard(m, [(-.12, -.34), (.14, -.22), (.20, .16), (-.02, .34), (-.16, .20)], .82, -.10, -.02, 36, 0, .16)
    pair(m, [((.66, .30, -.10), (1.14, .22, -.10))], .11)
    crown(m, .96, GOLD)
    for e in (-1, 1):
        leg(m, (e*.42, -.40, -.20), (e*.88, -.34, .04), (e*.82, -.99, .22), 0. if e > 0 else pi, 1.2)
    m.carry([([(0, 1.48), (-.60, .94), (-1.40, .52)], [.28, .36, .14], []), ([(0, 1.48), (.60, .94), (1.40, .52)], [.28, .36, .14], []),
             ([(-.64, .50), (.64, .50)], [.28, .30], []), ([(-1.0, -.06), (1.0, -.06)], [.30, .32], []),
             ([(0, .50), (0, -1.20)], [.32, .32], []),
             ([(-.74, -.34), (-.46, -.88)], [.28, .22], []), ([(.74, -.34), (.46, -.88)], [.28, .22], []),
             ([(-1.32, -1.24), (1.32, -1.24)], [.34, .38], [.30, .70])], 1.62)
    return m


def tree(x=0., y=0., w=1., h=1., wide=.44, breaks=True):
    at = lambda *q: [(x + a*w, y + b*h) for a, b in q]
    return [(at((-.10, .42), (-.52, -.28), (-1.36, -1.06)), [wide*.6, wide, wide*.36], []),
            (at((.10, .42), (.52, -.28), (1.36, -1.06)), [wide*.6, wide, wide*.36], []),
            (at((-1.22, .52), (1.22, .52)), [wide*.9, wide], [.28] if breaks else []),
            (at((0, 1.42), (0, -1.42)), [wide, wide*.9], [.66] if breaks else [])]


def wood():
    """木: a tall strider with antlers."""
    m = Machine('木', .93)
    m.plate([(-.20, -.70), (.20, -.70), (.44, -.34), (.40, .0), (.68, .10), (.68, .44), (.26, .62), (-.26, .62), (-.68, .44), (-.68, .10), (-.40, .0), (-.44, -.34)], -.18, 0., .045)
    hump(m, .44, .52, .50)
    crown(m, .92, WOOD)
    pair(m, [((.20, 1.02, -.04), (.62, 1.42, -.10)), ((.36, 1.14, -.05), (.76, 1.12, -.02)), ((.66, .34, -.08), (1.06, .56, -.14))], .075)
    for e in (-1, 1):
        leg(m, (e*.36, -.04, -.22), (e*.92, .12, -.08), (e*.90, -.93, .16), 0. if e > 0 else pi, 1.1)
    m.carry(tree(), 1.50)
    return m


def water():
    """水: a skimmer on four thin, high legs."""
    m = Machine('水', .93)
    m.plate([(-.24, -.70), (.18, -.70), (.44, -.36), (.50, .10), (.62, .50), (.22, .68), (-.22, .68), (-.64, .44), (-.58, .10), (-.42, -.36)], -.18, 0., .045)
    hump(m, .46, .54, .50)
    crown(m, .92, WATER)
    pair(m, [((.20, .92, -.08), (.50, 1.34, -.30))], .085)
    for e in (-1, 1):
        leg(m, (e*.40, .06, -.10), (e*.90, .44, .10), (e*1.06, -.93, .46), 0. if e > 0 else pi, .88)
        leg(m, (e*.40, .10, -.36), (e*.94, .54, -.46), (e*1.20, -.93, -.62), pi if e > 0 else 0., .88)
    m.carry([([(0, 1.42), (0, -1.36), (-.52, -1.02)], [.42, .46, .12], [.60]),
             ([(-1.22, .56), (-.44, .56), (-.70, -.14), (-1.34, -.90)], [.32, .38, .38, .14], [.40]),
             ([(1.12, 1.02), (.24, .34)], [.38, .24], []),
             ([(.20, .36), (.62, -.34), (1.42, -1.02)], [.28, .42, .18], [])], 1.50)
    return m


def flame(x=0., y=0., w=1., h=1., wide=.44, breaks=True):
    at = lambda *q: [(x + a*w, y + b*h) for a, b in q]
    return [(at((-.72, .88), (-1.16, .06)), [wide*.95, wide*.5], []), (at((1.16, .94), (.62, .20)), [wide*.95, wide*.5], []),
            (at((.08, -.06), (.54, -.74), (1.40, -1.40)), [wide*.65, wide, wide*.36], []),
            (at((0, 1.44), (0, -.02), (-.50, -.72), (-1.40, -1.40)), [wide*.9, wide, wide, wide*.36], [.42] if breaks else [])]


def fire():
    """火: a running brazier, its back full of spikes."""
    m = Machine('火', .93)
    m.plate([(-.30, -.56), (.30, -.56), (.62, -.10), (.66, .34), (.44, .64), (-.44, .64), (-.66, .34), (-.62, -.10)], -.18, 0., .045)
    hump(m, .56, .50, .52)
    crown(m, .92, FIRE)
    pair(m, [((.22, .80, -.14), (.42, 1.46, -.26)), ((.44, .62, -.14), (.80, 1.18, -.26)), ((.62, .36, -.14), (1.06, .74, -.26))], .10)
    for e in (-1, 1):
        leg(m, (e*.42, -.10, -.22), (e*.92, -.04, .06), (e*.86, -.93, .20), 0. if e > 0 else pi, 1.1)
    m.carry(flame(), 1.50)
    return m


def earth():
    """土: a squat block on four pillars."""
    m = Machine('土', .88)
    m.plate([(-.70, -.70), (.70, -.70), (.74, -.40), (.56, -.10), (.62, .40), (.34, .66), (-.34, .66), (-.62, .40), (-.56, -.10), (-.74, -.40)], -.22, 0., .05)
    hump(m, .70, .62, .60)
    guard(m, [(-.20, -.22), (.18, -.22), (.18, .22), (-.20, .22)], .74, .36, -.10, 14, 0, .30)
    crown(m, .84, EARTH)
    for e in (-1, 1):
        leg(m, (e*.50, -.34, -.04), (e*.92, -.36, .12), (e*.86, -.88, .26), 0. if e > 0 else pi, 1.35)
        leg(m, (e*.56, -.24, -.44), (e*1.02, -.22, -.44), (e*1.08, -.88, -.44), pi if e > 0 else 0., 1.25)
    m.carry([([(-.96, .36), (.96, .36)], [.42, .46], [.26]), ([(0, 1.32), (0, -1.10)], [.44, .48], [.66]),
             ([(-1.36, -1.14), (1.36, -1.14)], [.46, .52], [.30, .70])], 1.40)
    return m


def blaze():
    """炎, the elite of fire: spikes and shields on four heavy legs."""
    m = Machine('炎', 1.205)
    m.plate([(-.46, -.90), (.46, -.90), (.86, -.50), (.80, .10), (.70, .70), (.40, .98), (-.40, .98), (-.70, .70), (-.80, .10), (-.86, -.50)], -.24, 0., .06)
    hump(m, .74, .84, .74)
    guard(m, [(-.20, -.40), (.12, -.30), (.28, .10), (.16, .40), (-.16, .30)], 1.02, .22, .0, 30, 10, .20)
    crown(m, 1.20, FIRE, .16)
    pair(m, [((.24, 1.10, -.14), (.46, 1.90, -.30)), ((.52, .92, -.14), (.96, 1.66, -.30)), ((.76, .60, -.14), (1.34, 1.20, -.30)), ((1.10, .44, -.06), (1.62, .72, -.10))], .13)
    for e in (-1, 1):
        leg(m, (e*.52, -.40, .0), (e*1.06, -.30, .20), (e*1.02, -1.205, .46), 0. if e > 0 else pi, 1.4)
        leg(m, (e*.56, -.30, -.46), (e*1.14, -.12, -.52), (e*1.24, -1.205, -.62), pi if e > 0 else 0., 1.3)
    m.carry(flame(0, .86, .86, .60, .32, False) + flame(0, -.86, 1.10, .62, .34, False), 2.05)
    return m


def grove():
    """森, the elite of wood: three trees on a carrier with six legs."""
    m = Machine('森', 1.205)
    m.plate([(-.90, -.86), (.90, -.86), (1.0, -.20), (.72, .20), (.74, .66), (.36, .98), (-.36, .98), (-.74, .66), (-.72, .20), (-1.0, -.20)], -.24, 0., .06)
    hump(m, .84, .84, .74)
    crown(m, 1.20, WOOD, .16)
    pair(m, [((.22, 1.30, -.06), (.74, 1.86, -.16)), ((.46, 1.54, -.08), (1.02, 1.52, -.04)), ((.70, .70, -.10), (1.30, 1.16, -.20)), ((.92, .90, -.12), (1.44, .84, -.08))], .11)
    for e in (-1, 1):
        for z, k, f in ((.10, 0, .46), (-.30, 1, -.10), (-.62, 0, -.70)):
            leg(m, (e*.72, -.34 + .1*k, z - .1), (e*1.24, -.16 - z*.3, z), (e*(1.22 - z*.2), -1.205, f), pi*((e > 0) ^ (k > 0)), 1.1)
    m.carry(tree(0, .86, 1.18, .56, .31, False) + tree(-.84, -.86, .62, .62, .30, False) + tree(.84, -.86, .62, .62, .30, False), 2.05)
    return m


ARMY = [husk, runner, walker, maw, tortoise, metal, wood, water, fire, earth, blaze, grove]


def forge(army, path):
    """Write the machines into one GLB, or into the first argument after --."""
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    path = Path(args[0]) if args else Path(__file__).resolve().parents[2]/path
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for make in army:
        make().write()
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=True, export_normals=True, export_tangents=False,
                              export_vertex_color='ACTIVE', export_extras=True, export_materials='EXPORT', export_animations=False)
    print(path, round(path.stat().st_size/1024), 'KB')


if __name__ == '__main__':
    forge(ARMY, 'game/glyph/models/ranks.glb')
