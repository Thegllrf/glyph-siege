"""The cinnabar army: every machine has the body of its character.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/army.py -- [output.glb]

One mesh and one material per kind, posed by game/foes/army.gdshader. A machine has two groups: the character
always faces the camera, the body below it stands on the board and turns to where it walks (+Z).
Units are metres, the origin is the pivot of the game's "Chassis".
Vertex data: colour = paint with baked shadow, UV = (material, glow), UV2 = (joint, how far the corner belongs
to a foot on the board; negative: how loose it is, for fire, leaves and rags), UV3 = (distance to the rim of
the plate, how far its middle is from the rim), from which the shader draws panel lines and worn edges.
Materials: up to 1 = how metallic, VENT = slats, then BARK, STONE, WATER, FLAME.
The joints with their poses go into the extra "joints" of each object.
"""
import json
import sys
from contextlib import contextmanager
from math import cos, pi, sin
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ranks import *  # noqa: E402,F403
from foes import BONE, FLAT, horn, tube  # noqa: E402

VENT, BARK, STONE, WATER, FLAME = 1., 2., 3., 4., 5.
STEEL, BRIGHT = '868B97', 'C3C8D2'
ARMOUR, FRAME, ROD = ('5E626D', '3A3D46'), ('23252B', LACQUER), ('D8DCE4', 'A0A5B0')
NARROW = .058       # Plates whose middle is nearer to the rim stay plain.
CHANNELS = ('sin', 'cos', 'bob', 'idle', 'warn', 'strike', 'hit', 'fall', 'roll')


class Trooper(Machine):
    """ground: height of the Chassis above the board. lift and ahead: where the character sits, so that no part
    of the body gets in front of it."""

    def __init__(self, name, ground, lift=0., ahead=0., light=EMBER, **gait):
        super().__init__(name, ground, light)
        self.board, self.chest = move(0, -ground, 0), move(0, lift, ahead)
        self.gait = {'tempo': 8.5, 'stride': .15, 'step': .12, 'flutter': .10, **gait}
        self.names, self.joints = [], []
        self.style, self.rims, self.pins = None, [], {}
        self.frame = self.board
        self.joint('body', (0, 0, 0), None)
        self.joint('face', (0, 0, 0), None)

    def joint(self, name, at, under='body', phase=0., **poses):
        """poses: channel = (turn in degrees x y z, shift x y z). Added up, so each may be left out."""
        assert not set(poses) - set(CHANNELS), poses
        spot = [float(v) for v in (self.frame @ (*at, 1))[:3]]
        if name in self.names:
            self.joints[self.names.index(name)].update(at=spot, poses=poses)
            return
        self.names.append(name)
        self.joints.append({'at': spot, 'under': -1 if under is None else self.names.index(under), 'phase': phase, 'poses': poses})

    @contextmanager
    def on(self, name, reach=None, frame=None):
        kept = self.phase, self.reach, self.frame
        self.phase, self.reach = float(self.names.index(name)), reach
        if frame is not None:
            self.frame = frame
        yield self
        self.phase, self.reach, self.frame = kept

    def face(self, corners, paint, metal=.7, glow=0., facing=None):
        """A metal plate becomes a fan around its middle, so that every corner knows how far the rim is."""
        p = np.array(corners, float)
        c = p.mean(0)
        n = sum((np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(p) - 1)), np.zeros(3))
        fans, far = [], []
        for a, b in zip(p, np.roll(p, -1, 0)):
            side = np.linalg.norm(b - a)
            if side > 1e-5:
                w = np.cross(a - c, b - c)
                fans.append((a, b, float(np.sign(w @ n))*np.linalg.norm(w)/side))
                far.append(fans[-1][2])
        split = .3 < metal <= VENT and glow < .5 and len(fans) > 2 and min(far) > NARROW
        for tri, rim in [((c, a, b), (d, 0., 0.)) for a, b, d in fans] if split else [(corners, [1.]*len(corners))]:
            before = len(self.faces)
            super().face(tri, paint, metal, glow, facing)
            if len(self.faces) > before:
                self.rims.append((rim, min(far) if split else 0.))

    def stroke(self, line, wide, breaks=(), base=0., scale=1.):
        if self.style:
            self.style(self, np.array(line, float)*scale, np.array(wide, float)*scale/2, breaks, base)
        else:
            super().stroke(line, wide, breaks, base, scale)

    def write(self):
        poses = [{**j, 'poses': {k: [float(x) for v in p for x in v] for k, p in j['poses'].items()}} for j in self.joints]
        self.notes = {'character': self.size, 'ground': float(self.ground), 'joints': json.dumps(poses), **self.gait}
        super().write()

    def cast(self, name, faces, home, notes, tree, local):
        super().cast(name, faces, home, {**notes, **self.notes}, tree, local)
        layer = bpy.data.objects[name].data.uv_layers.new(name='Rim')
        spots = [(r, 1. - deep) for rim, deep in self.rims for r in rim]
        for corner, spot in zip(layer.data, spots, strict=True):
            corner.uv = spot
        step, k = bpy.data.objects[name].data.uv_layers['Step'].data, 0
        for i, f in enumerate(faces):
            for j in range(len(f[0])):
                if i in self.pins:
                    step[k].uv[0] = self.names.index(self.pins[i][j])
                k += 1

    def pinned(self, corners, joints, paint, metal=0., glow=1.):
        """A small face whose corners hang on different joints, like a string."""
        super().face(corners, paint, metal, glow)
        self.rims.append(([1.]*len(corners), 0.))
        self.pins[len(self.faces) - 1] = joints


# ------------------------------------------------------------ parts

def blade(m, spine, wide, edge, thick=.05, steel=(BRIGHT, STEEL), hot=EMBER, bevel=.34):
    """A sabre: a thick back along `spine`, the ground edge towards `edge`, red hot."""
    p, rings = np.array(spine, float), []
    for i, w in enumerate(wide):
        t = unit(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])
        e = np.array(edge, float)
        e = unit(e - t*(e @ t))
        s, d = np.cross(t, e), thick*(1. if i < len(wide) - 1 else .25)
        rings.append([p[i] - s*d, p[i] + s*d, p[i] + e*w*(1 - bevel) + s*d*.8, p[i] + e*w, p[i] + e*w*(1 - bevel) - s*d*.8])
    for a, b in zip(rings, rings[1:]):
        for k in range(5):
            j, lit = (k + 1) % 5, k in (2, 3) and hot
            m.face([a[k], a[j], b[j], b[k]], hot if lit else (IRON, LACQUER) if k == 0 else steel, .8, 1. if lit else 0.)
    m.face(rings[0][::-1], (IRON, LACQUER))
    m.face(rings[-1], steel, .8)


def hull(m, stations, paint=(IRON, LACQUER), caps=(True, True), metal=.7, corners=.6):
    """A body along +Z: (z, height of its axis, half width, above the axis, below it)."""
    c = corners
    m.loft([[(x*w, y + (u if v > 0 else d)*v, z) for x, v in ((-c, -1), (c, -1), (1, -.35), (1, .45), (c, 1), (-c, 1), (-1, .45), (-1, -.35))]
            for z, y, w, u, d in stations], paint, caps, metal)


def stance(m, hip):
    """Weight of a corner on the board: 0 at the hip, 1 on the ground."""
    top = hip[1] - m.ground
    return lambda q: float(np.clip((top - q[1])/(top + m.ground), 0, 1))


def disc(m, at, axis, r, half, paint=ARMOUR, light=None, sides=8):
    """A joint: a flat drum with a pin, or a small lamp, on both sides."""
    at, w = np.array(at, float), unit(axis)
    out = (0, 1, 0) if abs(w[1]) < .8 else (0, 0, 1)
    tube(m, [at - w*half, at + w*half], [r, r], paint, sides, out, w)
    for e in (-1, 1):
        q = [at + w*e*half, at + w*e*(half + r*.18)]
        tube(m, q if e > 0 else q[::-1], [r*.5]*2, light or ROD, 6, out, w, (e < 0, e > 0), 0. if light else .9, 1. if light else 0.)


def piston(m, a, b, r=.035, share=.5):
    """A dark cylinder and its polished rod."""
    a, b = np.array(a, float), np.array(b, float)
    c = a + (b - a)*share
    out = (0, 0, 1) if abs(unit(b - a)[2]) < .8 else (0, 1, 0)
    tube(m, [a, c], [r, r], ARMOUR, 6, out)
    tube(m, [c, b], [r*.5, r*.5], ROD, 5, out, metal=.9, caps=(False, True))


def shell(m, a, b, wide, thick, out, off, paint=ARMOUR, crest=True):
    """An armour plate that rides `off` metres above the bone from a to b, with a raised strip on it."""
    a, b, o = np.array(a, float), np.array(b, float), np.array(out, float)
    o = unit(o - unit(b - a)*(o @ unit(b - a)))
    m.limb(a + o*off, b + o*off, wide, thick, paint, o)
    if crest:
        c, d, w = a + (b - a)*.12, a + (b - a)*.62, wide[1]*.34
        m.limb(c + o*(off + thick[1]*.62), d + o*(off + thick[1]*.62), (w, w, w*.5), (thick[1]*.42,)*3, (STEEL, ARMOUR[0]), o)


def vent(m, corners, frame=ARMOUR):
    """Slats, flat on the hull. Four corners, counter-clockwise from outside."""
    p = np.array(corners, float)
    n = unit(np.cross(p[1] - p[0], p[2] - p[0]))
    c = p.mean(0)
    q = [x + n*.012 for x in p]
    for i in range(4):
        j = (i + 1) % 4
        k = [q[t] + unit(c - q[t])*.03 for t in (i, j)]
        m.face([q[i], q[j], k[1], k[0]], frame)
    m.face([x + unit(c - x)*.03 for x in q], '15161A', VENT)


def nozzle(m, at, way, r, light=None):
    """A thruster bell with the glow inside."""
    at, w = np.array(at, float), unit(way)
    out = (0, 1, 0) if abs(w[1]) < .8 else (0, 0, 1)
    tube(m, [at - w*r*1.1, at, at + w*r*1.3, at + w*r*1.34, at + w*r*.4], [r*.7, r*.72, r*1.05, r*.90, r*.55], ARMOUR, 7, out, w, (True, False))
    tube(m, [at + w*r*.38, at + w*r*.40], [r*.62, r*.60], light or m.light, 7, out, w, (False, True), 0., 1.)


def visor(m, y, z, w, h, light=CORE, lens=.0):
    """A slit in a dark band with one small lens, looking along +Z."""
    m.face([(-w, y - h, z - .05), (w, y - h, z - .05), (w*1.04, y + h, z - .06), (-w*1.04, y + h, z - .06)], LACQUER, .2)
    m.face([(-w*.92, y - h*.35, z - .045), (w*.92, y - h*.35, z - .045), (w*.92, y + h*.35, z - .05), (-w*.92, y + h*.35, z - .05)], m.light, 0., 1.)
    q = [(lens + cos(a)*h*.95, y + sin(a)*h*.95, z - .035) for a in (pi/6 + k*pi/3 for k in range(6))]
    m.face(q, light, 0., 1.)


def mirror(points, e):
    """The outline of the right side for side e, still counter-clockwise."""
    q = [(e*p[0], *p[1:]) for p in points]
    return q if e > 0 else q[::-1]


def casing(m, outline, deep, back=.62, paint=ARMOUR, face='1A1C21', swell=1.07, up=.0, rim=(EDGE, IRON)):
    """The block of the machine whose front is the character: a dark face in a thick frame, sloped to the back."""
    o = np.array(outline, float)
    m.plate(outline, -.12, 0., .05, face, rim)
    ring = lambda k, z, y=0.: [(x*k, v*k + y, z) for x, v in o]
    m.loft([ring(back, -deep, up), ring((back + swell)/2 + .06, -deep*.72, up*.6), ring(swell, -.34), ring(swell, -.10), ring(.97, -.05)], paint, (True, False))


def box(m, low, high, paint=ARMOUR, slope=.88, metal=.7, glow=0.):
    """A block with a smaller top."""
    (x, y, z), (u, v, w) = low, high
    cx, cz = (x + u)/2, (z + w)/2
    rect = lambda k, h: [(cx + (a - cx)*k, h, cz + (b - cz)*k) for a, b in ((x, w), (u, w), (u, z), (x, z))]
    m.loft([rect(1., y), rect(1., y + (v - y)*.7), rect(slope, v)], paint, metal=metal, glow=glow)


def shank(m, name, phase, points, wide, thick, toes=((-28, 0, 28), .28, .06), pump=True, lamp=True, out=None, size=1.):
    """A leg: a dark frame, armour on the outside, drums in the joints, a piston behind the shin. The last point
    is the foot on the board."""
    p = [np.array(q, float) for q in points]
    m.joint(name, p[0], 'body', phase)
    with m.on(name, stance(m, p[0]), m.board):
        o = unit(out if out is not None else (p[1][0]*.8, .15, .8))
        across = unit(np.cross(o, (0, 1, 0)))
        ankle = p[-1] + (0, .13*size, -.02)
        bones = [*p[:-1], ankle]
        for i, (a, b) in enumerate(zip(bones, bones[1:])):
            w, t = wide[i], thick[i]
            m.limb(a, b, (w*.45,)*3, (t*.45,)*3, FRAME, o)
            shell(m, a + (b - a)*.10, a + (b - a)*.93, (w*.80, w, w*.62), (t*.6, t*.7, t*.42), o, t*.40, crest=i == len(bones) - 2)
            disc(m, b, across, max(.05, w*(.62 if i < len(bones) - 2 else .42)), w*(.60 if i < len(bones) - 2 else .45), light=m.light if lamp and i == 0 else None, sides=7)
            if pump and i:
                piston(m, a + (b - a)*.12 - o*t*.95, a + (b - a)*.95 - o*t*.50, t*.24, .55)
        ahead = unit((p[-1][0]*.25, 0, 1.))
        for a in toes[0]:
            way = turn('y', a)[:3, :3] @ ahead
            m.limb(ankle - (0, .04*size, 0), p[-1] + way*toes[1]*.62 + (0, .05, 0), (toes[2]*.9, toes[2]*1.1, toes[2]*.8), (toes[2]*.8, toes[2], toes[2]*.7), ARMOUR, (0, 1, 0))
            m.spike(p[-1] + way*toes[1]*.55 + (0, .045, 0), p[-1] + way*toes[1]*1.05, toes[2]*.8, (BRIGHT, STEEL))


def tongue(m, root, height, wide, lean=(0, 0), sides=5, tint=('FFC04A', 'FF7A16', 'E03A08'), loose=1., glow=1.):
    """A flame: hot at the root, dark at the tip, looser the higher it gets."""
    root, steps = np.array(root, float), (0., .22, .5, .78, 1.)
    low = (m.frame @ (*root, 1))[1]
    curve = lambda t: root + (lean[0]*t*t + .10*height*sin(t*5.), height*t, lean[1]*t*t)
    m.reach = lambda q: -loose*max(0., min(1., (q[1] - low)/height))**1.3
    rings = []
    for t, k in zip(steps, (.62, 1., .80, .42, .02)):
        rings.append([tuple(curve(t) + (cos(a)*wide*k, 0, -sin(a)*wide*k*.8)) for a in (2*pi*i/sides for i in range(sides))])
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for k in range(sides):
            j = (k + 1) % sides
            m.face([a[k], a[j], b[j], b[k]], tint[min(2, (i + k % 2 + 1)//2)], FLAME, glow)
    m.reach = None


def flaming(m, p, h, breaks, base):
    """A stroke of fire: white hot in the middle, on a wide black bed so that it stays readable."""
    m.bar(p, h + .055, base - .04, base + .05, .02, LACQUER, (IRON, LACQUER), LACQUER, .7)
    m.bar(p, h, base + .03, base + .13, .045, 'FFB43C', ('FF7A16', 'FF5A0C'), 'B02A04', FLAME, 1.)
    q, w = piece(p, h, .04, .96)
    m.bar(q, w*.42, base + .10, base + .150, .02, 'FFF0B8', 'FFD468', 'FFB43C', FLAME, 1.)


def steeled(m, p, h, breaks, base):
    """A stroke like a forged blade: pale bevels around segments of cinnabar, light in the joints."""
    m.bar(p, h + .035, base - .04, base + .07, .03, LACQUER, (BRIGHT, STEEL), LACQUER, .8)
    marks, gap = [0, *breaks, 1], .016/np.linalg.norm(np.diff(p, axis=0), axis=1).sum()
    for i, (a, b) in enumerate(zip(marks, marks[1:])):
        q, w = piece(p, h, a + gap*(i > 0), b - gap*(i < len(marks) - 2))
        m.bar(q, w*.92, base + .03, base + .145, h.max()*.62, m.enamel[1], (m.enamel[1], m.enamel[0]), m.enamel[2], .15, .16)
    for c in breaks:
        q, w = piece(p, h, c - gap*1.2, c + gap*1.2)
        m.bar(q, w*.8, base + .03, base + .08, .004, m.light, m.light, m.light, 0., 1.)
    q, w = piece(p, h, .05, .95)
    m.bar(q, w*0 + .013, base + .10, base + .154, .004, m.light, m.light, m.light, 0., 1.)


def inlaid(face, lit, dark, side, seam, material, bed=(EDGE, LACQUER), glow=.12, width=.016):
    """A stroke of another material: bed, thick inlay with bevels, a seam of light."""
    def draw(m, p, h, breaks, base):
        m.bar(p, h + .035, base - .04, base + .06, .025, LACQUER, bed, LACQUER, .7)
        marks, gap = [0, *breaks, 1], .016/np.linalg.norm(np.diff(p, axis=0), axis=1).sum()
        for i, (a, b) in enumerate(zip(marks, marks[1:])):
            q, w = piece(p, h, a + gap*(i > 0), b - gap*(i < len(marks) - 2))
            m.bar(q, w, base + .03, base + .150 - .014*(i % 2), .045, face, (lit, dark), side, material, glow)
        if width:
            q, w = piece(p, h, .06, .94)
            m.bar(q, w*0 + width, base + .10, base + .160, .004, seam, seam, seam, 0., 1.)
    return draw


# ------------------------------------------------------------ machines

def runner():
    """刀, the blade runner: a light frame that is all blade, with thrusters for the dash. It draws both arms
    back and lets them fall forward."""
    m = Trooper('刀', .80, .13, .62, tempo=13., stride=.34, step=.24, flutter=.10)
    m.joint('body', (0, .9, -.1), None, bob=((3, 0, 0), (0, .05, 0)), warn=((-12, 0, 0), (0, -.22, -.16)), strike=((26, 0, 0), (0, -.14, .20)),
            hit=((-16, 0, 0), (0, 0, -.08)), fall=((78, 0, 14), (0, -.62, .30)))
    m.joint('face', (0, 0, 0), None, bob=((2, 0, 0), (0, .05, 0)), warn=((-6, 0, 0), (0, -.18, -.12)), strike=((9, 0, 0), (0, -.08, .20)), hit=((-9, 0, 5), (0, 0, -.06)))
    # Pelvis, a thin waist between two pistons, a chest like a wedge.
    hull(m, [(-.42, .90, .13, .10, .10), (-.26, .92, .22, .14, .14), (-.08, .92, .18, .12, .12)], ARMOUR)
    m.limb((0, .96, -.24), (0, 1.26, -.12), (.10,)*3, (.10,)*3, FRAME)
    for e in (-1, 1):
        piston(m, (e*.15, .98, -.30), (e*.21, 1.34, -.16), .04)
    level = lambda rows, paint, caps=(True, True): m.loft([[(x*w, y + dy, z + dz*k) for x, dy, dz in ((-.55, -.02, .20), (.55, -.02, .20), (1, 0, .02), (.75, .03, -.18), (-.75, .03, -.18), (-1, 0, .02))]
                                                           for y, z, w, k in rows], paint, caps)
    level([(1.20, -.12, .20, .8), (1.44, -.02, .40, 1.2), (1.60, .02, .42, 1.2), (1.72, .02, .26, .9)], ARMOUR)
    level([(1.70, .0, .16, .7), (1.80, .0, .13, .6)], FRAME)
    for e in (-1, 1):
        q = [(e*.10, 1.42, .232), (e*.30, 1.45, .150), (e*.31, 1.57, .165), (e*.10, 1.56, .262)]
        vent(m, q[::e] if e > 0 else [q[1], q[0], q[3], q[2]])
        # The backpack: two thrusters, their fire comes out in the dash.
        hull(m, [(-.44, 1.52, .10, .12, .16), (-.18, 1.52, .13, .14, .18)], ARMOUR) if e > 0 else None
        with m.on('body', frame=m.board @ move(e*.20, 1.44, -.36) @ turn('x', 32)):
            nozzle(m, (0, 0, -.06), (0, 0, -1), .105)
        m.joint('jet%d' % (e > 0), (e*.20, 1.44, -.30), strike=((0, 0, 0), (0, -.36, -.58)))
        with m.on('jet%d' % (e > 0), frame=m.board @ move(e*.20, 1.44, -.30) @ turn('x', 32) @ turn('x', -90) @ move(0, -.06, 0)):
            tube(m, [(0, -.02, 0), (0, .12, 0), (0, .46, 0)][::1], [.03, .055, .004], 'FF9A2C', 5, way=(0, 1, 0), metal=FLAME, glow=1.)
    m.joint('tail', (0, .92, -.40), sin=((0, 14, 0), (0, 0, 0)), warn=((-24, 0, 0), (0, 0, 0)), strike=((18, 0, 0), (0, 0, 0)))
    with m.on('tail'):
        disc(m, (0, .92, -.42), (1, 0, 0), .09, .07)
        blade(m, [(0, .92, -.46), (0, .96, -.74), (0, 1.12, -1.04), (0, 1.44, -1.30)], [.13, .20, .19, .01], (0, -1, -.3), .035)
    # The head sits low between the shoulders: a helmet with a slit, cheek guards, a blade for a crest.
    m.joint('head', (0, 1.80, -.05), cos=((3, 0, 0), (0, 0, 0)), warn=((14, 0, 0), (0, -.04, .03)), strike=((-18, 0, 0), (0, 0, .10)), hit=((-20, 14, 0), (0, 0, 0)))
    with m.on('head', frame=m.board @ move(0, 1.96, -.10)):
        hull(m, [(-.24, .0, .12, .10, .10), (-.10, .02, .19, .15, .14), (.12, .03, .18, .14, .13), (.20, .02, .15, .12, .10)], ARMOUR)
        visor(m, .035, .262, .145, .038)
        for e in (-1, 1):
            m.plate([(e*x, y) for x, y in ((.06, -.20), (.17, -.12), (.19, .0), (.12, -.02))][::e], .12, .26, .02, STEEL, (BRIGHT, EDGE))
            m.limb((e*.02, .12, .24), (e*.24, .13, .06), (.035,)*3, (.045,)*3, (STEEL, ARMOUR[0]), (0, 1, .4))
            m.spike((e*.19, .10, .0), (e*.40, .30, -.22), .045, (BRIGHT, STEEL))
        blade(m, [(0, .10, .24), (0, .24, .04), (0, .40, -.26), (0, .46, -.62)], [.04, .19, .24, .01], (0, 1, .25), .03)
    for e in (-1, 1):
        name = 'arm%d' % (e > 0)
        m.joint(name, (e*.42, 1.60, .0), sin=((e*9, 0, 0), (0, 0, 0)), warn=((-34, 0, e*-30), (0, .06, 0)), strike=((122, e*-14, e*10), (0, 0, .16)), hit=((-24, 0, 0), (0, 0, 0)),
                fall=((60, 0, e*-50), (0, 0, 0)))
        with m.on(name):
            disc(m, (e*.47, 1.60, .0), (1, 0, 0), .12, .07)
            m.limb((e*.46, 1.58, .0), (e*.92, 1.62, -.14), (.07,)*3, (.07,)*3, FRAME)
            piston(m, (e*.52, 1.50, .02), (e*.90, 1.53, -.12), .032)
            # Two layers of shoulder armour.
            m.frame = m.board @ move(e*.60, 1.76, -.02) @ turn('z', e*-14)
            m.loft([[(x*k, y, z*k) for x, z in ((-.17, .15), (.17, .12), (.22, -.02), (.15, -.17), (-.17, -.18))] for k, y in ((1.04, -.08), (1., .02), (.70, .09))], ARMOUR, (True, True))
            m.loft([[(x*k + e*.05, y, z*k) for x, z in ((-.17, .15), (.17, .12), (.22, -.02), (.15, -.17), (-.17, -.18))] for k, y in ((.86, .07), (.80, .13), (.50, .17))], (STEEL, ARMOUR[0]), (False, True))
            m.frame = m.board
            disc(m, (e*.94, 1.62, -.15), (0, 0, 1), .12, .09, light=m.light)
            # The sabre on its rail.
            m.limb((e*.92, 1.58, -.12), (e*1.10, 1.88, -.36), (.085, .10, .06), (.10, .12, .08), ARMOUR)
            blade(m, [(e*.96, 1.62, -.08), (e*1.13, 1.94, -.36), (e*1.24, 2.30, -.66), (e*1.24, 2.62, -1.04)], [.20, .29, .33, .01], (e*.45, -.10, 1.), .04)
    for e in (-1, 1):
        disc(m, (e*.22, .90, -.24), (1, 0, 0), .11, .06)
        shank(m, 'leg%d' % (e > 0), 0. if e > 0 else pi, [(e*.26, .90, -.24), (e*.50, .70, .18), (e*.50, .34, -.26), (e*.54, 0, .06)], (.15, .13, .09), (.15, .13, .09), toes=((-22, 22), .34, .055))
    with m.on('face', frame=m.chest @ turn('x', -4)):
        m.plate([(-.20, -.52), (.10, -.64), (.34, -.50), (.42, .18), (.40, .56), (-.42, .56), (-.46, .34), (-.22, .02)], -.13, 0., .04, '1A1C21')
        m.limb((0, .22, -.10), (0, .30, -.56), (.10, .08, .10), (.10, .08, .10), FRAME, (0, 1, 0))
        for e in (-1, 1):
            piston(m, (e*.20, .0, -.12), (e*.10, .24, -.54), .035)
        m.style = steeled
        m.carry([([(-1.02, .98), (.92, .98), (.72, -1.02), (.16, -.76)], [.40, .48, .46, .04], [.34, .62]),
                 ([(-.06, .90), (-.30, -.20), (-1.16, -1.14)], [.42, .44, .06], [.45])], 1.47)
    return m


def fire():
    """火, a brazier that got up and runs: iron claws, embers, and flames that stream behind it."""
    m = Trooper('火', .93, .10, .62, tempo=11., stride=.22, step=.20, flutter=.22)
    m.joint('body', (0, .5, 0), None, bob=((0, 0, 0), (0, .07, 0)), sin=((0, 0, 5), (0, 0, 0)), warn=((-10, 0, 0), (0, -.12, -.08)), strike=((24, 0, 0), (0, .10, .20)),
            hit=((-14, 0, 0), (0, 0, -.08)), fall=((74, 0, -20), (0, -.42, .20)))
    m.joint('face', (0, 0, 0), None, bob=((0, 0, 0), (0, .07, 0)), sin=((0, 0, 4), (0, 0, 0)), warn=((-6, 0, 0), (0, -.10, -.05)), strike=((10, 0, 0), (0, .06, .18)), hit=((-9, 0, 5), (0, 0, -.06)))
    ring = lambda r, y, n=8: [(cos(a)*r, y, -sin(a)*r) for a in (pi/n + 2*pi*i/n for i in range(n))]
    # The bowl, glowing between its staves.
    m.loft([ring(.26, .40), ring(.46, .50), ring(.62, .78)], (IRON, LACQUER), (True, False))
    m.loft([ring(.58, .78), ring(.64, .98)], 'E8480C', (False, False), FLAME, 1.)
    for a in range(8):
        with m.on('body', frame=m.board @ turn('y', 45*a)):
            m.limb((0, .46, .46), (0, 1.14, .72), (.05, .08, .06), (.04, .05, .04), (EDGE, IRON), (0, 0, 1))
            m.spike((0, 1.12, .70), (0, 1.44, .88), .06, (BRIGHT, STEEL))
    m.loft([ring(.70, .98), ring(.75, 1.05), ring(.68, 1.12), ring(.58, 1.06)], (EDGE, IRON), (False, False))
    m.face(ring(.60, 1.04), 'FFA030', FLAME, 1.)
    for i, (x, z) in enumerate(((.66, .46), (.66, -.50), (-.66, -.50), (-.66, .46))):
        shank(m, 'leg%d' % i, pi*(i % 2), [(x*.62, .62, z*.62), (x*1.42, .86, z*1.30), (x*1.55, 0, z*1.7)], (.11, .13), (.11, .12), toes=((-30, 30), .26, .055))
    with m.on('face', frame=m.chest):
        # The fire stands in the bowl but belongs to the face, so it never gets in front of the character.
        for x, y, z, h, w, lean in ((0, .10, -.62, 1.62, .27, .04), (-.30, .06, -.56, 1.26, .22, -.16), (.32, .06, -.58, 1.36, .23, .18), (-.52, .02, -.62, .92, .19, -.26), (.54, .02, -.60, .98, .19, .24),
                                    (-.16, .08, -.92, 1.30, .22, -.10), (.20, .08, -.94, 1.16, .21, .10)):
            tongue(m, (x, y, z), h, w, (lean, -.16), tint=('FF9A2C', 'FF6410', 'D82C06'))
        m.plate([(-.30, -.56), (.30, -.56), (.52, -.20), (.46, .30), (.20, .66), (-.20, .66), (-.46, .30), (-.52, -.20)], -.16, -.02, .05)
        m.limb((0, -.10, -.14), (0, -.14, -.62), (.16, .14, .16), (.16, .14, .16), (IRON, LACQUER), (0, 1, 0))
        for x, y, h, w, lean in ((-.66, -.16, .56, .11, -.22), (.66, -.16, .52, .11, .24)):
            tongue(m, (x, y, -.10), h, w, (lean, -.06), 4)
        m.style = flaming
        m.carry(flame(breaks=False), 1.50)
    return m


def ram():
    """冲, the ram: a wall of iron in front, an open furnace behind. The wall takes the shots, the furnace does not."""
    m = Trooper('冲', 1.62, -.12, .50, tempo=6., stride=.20, step=.13, flutter=.16)
    m.enamel = 'CC3E0A', 'FF8636', '5C1604'
    m.joint('body', (0, .45, -.6), None, bob=((1.5, 0, 0), (0, .035, 0)), sin=((0, 0, 2.5), (0, 0, 0)), warn=((-15, 0, 0), (0, .02, -.34)), strike=((13, 0, 0), (0, -.06, .16)),
            hit=((-3, 0, 3), (0, 0, -.05)), fall=((0, 0, 62), (0, -.36, 0)))
    m.joint('face', (0, 0, 0), None, bob=((0, 0, 0), (0, .035, 0)), sin=((0, 0, 1.5), (0, 0, 0)), warn=((-6, 0, 0), (0, .05, -.26)), strike=((7, 0, 0), (0, -.06, .16)), hit=((-4, 0, 3), (0, 0, 0)))
    hull(m, [(-.98, .62, .40, .30, .26), (-.60, .64, .50, .36, .30), (.30, .66, .56, .42, .30), (.86, .62, .46, .34, .28)], ARMOUR)
    for e in (-1, 1):
        q = [(e*.572, .60, .28), (e*.545, .60, -.20), (e*.545, .80, -.20), (e*.572, .82, .28)]
        vent(m, q[::e])
        disc(m, (e*.60, .62, .42), (1, 0, 0), .17, .08)
        disc(m, (e*.56, .62, -.52), (1, 0, 0), .16, .08)
    # In front: five thick slabs with studs and a keel, pale where shots have polished them.
    m.joint('wall', (0, .3, .9), warn=((9, 0, 0), (0, .10, .0)), strike=((-6, 0, 0), (0, -.10, .14)))
    with m.on('wall'):
        for i in range(5):
            m.frame = m.board @ turn('y', (i - 2)*25) @ move(0, 0, 1.24) @ turn('x', -14)
            tall = (.62, .86, 1.12)[abs(i - 2)]
            m.plate([(-.24, .05), (.24, .05), (.29, .34), (.29, tall - .12), (.18, tall), (-.18, tall), (-.29, tall - .12), (-.29, .34)], -.16, .08, .05, STEEL, (BRIGHT, EDGE))
            m.bar([(-.21, tall - .42), (0, tall - .22), (.21, tall - .42)], [.055]*3, .06, .13, .016, m.enamel[0], m.enamel[1:], m.enamel[2], .15, .30)
            for x, y in ((-.18, .13), (.18, .13), (-.19, tall - .13), (.19, tall - .13)):
                tube(m, [(x, y, .07), (x, y, .125)], [.045, .03], (BRIGHT, EDGE), 5, (0, 1, 0))
            m.limb((0, .44, -.14), (0, .44, -.70), (.07, .07, .06), (.07, .07, .06), (IRON, LACQUER), (0, 1, 0))
        m.frame = m.board
        # The head of the ram: a capped beam on the middle slab.
        tube(m, [(0, .34, 1.20), (0, .33, 1.44), (0, .325, 1.54)], [.25, .25, .18], (BRIGHT, STEEL), 8, (0, 1, 0))
        tube(m, [(0, .335, 1.32), (0, .332, 1.38)], [.275, .275], m.light, 8, (0, 1, 0), metal=0., glow=1.)
        m.spike((0, .325, 1.50), (0, .30, 1.92), .14, (BRIGHT, STEEL))
        # Horns that roll in like those of a real ram.
        for e in (-1, 1):
            q = [(e*.86, 1.02, .52), (e*1.16, 1.36, .40), (e*1.56, 1.48, .44), (e*1.82, 1.22, .66), (e*1.78, .84, .98), (e*1.54, .66, 1.30), (e*1.36, .74, 1.62)]
            # Plated in segments over a dark core.
            tube(m, q, [.12, .16, .15, .12, .09, .06, .01], FRAME, 6, (0, 0, 1))
            for i, r in enumerate((.20, .215, .19, .155, .115)):
                a, b = np.array(q[i], float), np.array(q[i + 1], float)
                tube(m, [a*.92 + b*.08, a*.45 + b*.55, a*.10 + b*.90], [r*.94, r, r*.80], (BRIGHT, STEEL), 6, (0, 0, 1), b - a)
            tube(m, [np.array(q[5])*.8 + np.array(q[6])*.2, q[6]], [.075, .004], (BRIGHT, STEEL), 6, (0, 0, 1))
            # The hydraulics that push the wall.
            piston(m, (e*.62, .78, .10), (e*.80, .74, .84), .085, .55)
            piston(m, (e*.58, .42, .10), (e*.74, .36, .92), .075, .55)
    # Behind: ribs over the fire, a grate, four pipes that blow when it charges.
    ring = lambda k, z: [(x*k, .54 + y*k*.92, z) for x, y in ((-.30, -.30), (.30, -.30), (.50, -.06), (.44, .30), (.22, .42), (-.22, .42), (-.44, .30), (-.50, -.06))]
    m.loft([ring(.86, -1.24), ring(1., -1.16), ring(1., -.98), ring(.9, -.96)], (EDGE, IRON), (False, False))
    m.face(ring(.88, -1.10)[::-1], m.light, 0., 1.)
    m.face(ring(.46, -1.115)[::-1], CORE, 0., 1.)
    for x in (-.24, 0., .24):
        m.limb((x, .30, -1.20), (x, .98, -1.20), (.035,)*3, (.035,)*3, (IRON, LACQUER), (0, 0, -1))
    for z in (-.80, -.54, -.28):
        tube(m, [(-.50, .52, z), (-.40, 1.00, z), (0, 1.12, z), (.40, 1.00, z), (.50, .52, z)], [.045, .06, .065, .06, .045], (EDGE, IRON), 5, (0, 0, 1))
    m.loft([ring(.80, -.92), ring(.94, -.80), ring(.94, -.24), ring(.80, -.14)], m.light, (False, False), 0., 1.)
    for e in (-1, 1):
        for x, y, z in ((.34, 1.02, -.92), (.56, .80, -.88)):
            tube(m, [(e*x, y, z), (e*x*1.12, y + .16, z - .26), (e*x*1.2, y + .36, z - .40)], [.075, .085, .115], (EDGE, IRON), 6, (1, 0, 0))
            tongue(m, (e*x*1.2, y + .34, z - .40), .46, .085, (e*.05, -.34), 4)
    for e in (-1, 1):
        for i, (z, f) in enumerate(((.42, .56), (-.52, -.72))):
            shank(m, 'leg%d%d' % (i, e > 0), pi*((e > 0) ^ (i > 0)), [(e*.46, .62, z), (e*1.02, .74, z*1.1), (e*1.08, 0, f)], (.20, .20), (.20, .19), toes=((-34, 0, 34), .34, .09))
    with m.on('face', frame=m.chest):
        casing(m, [(-1.02, -.76), (.62, -.92), (1.04, -.62), (1.20, .0), (1.14, .62), (.70, .92), (-.86, .92), (-1.16, .56), (-1.18, -.46)], 1.10, .60, swell=1.06, up=-.06)
        # A brow over the character, its lamps, and the vents behind them.
        m.limb((-.92, .98, .02), (.92, .98, .02), (.07, .09, .07), (.10, .12, .10), (STEEL, ARMOUR[0]), (0, 0, 1))
        for e in (-1, 1):
            for x in (.30, .54, .78):
                m.face(mirror([(x - .08, .955, .125), (x + .08, .955, .125), (x + .07, .995, .130), (x - .07, .995, .130)], e), m.light, 0., 1.)
            vent(m, mirror([(.16, .985, -.16), (.74, .985, -.16), (.70, .93, -.58), (.16, .93, -.58)], e))
            disc(m, (e*1.24, .30, -.22), (1, 0, 0), .20, .10, light=m.light)
        m.carry([([(-1.02, .66), (-.70, .28)], [.30, .22], []), ([(-1.10, -.66), (-.86, -.42), (-.58, .02)], [.08, .24, .26], []),
                 ([(-.30, .50), (-.30, -.34)], [.27, .26], []), ([(-.42, .46), (1.02, .46), (1.02, -.34)], [.27, .29, .26], [.30]),
                 ([(-.30, -.24), (1.02, -.24)], [.25, .26], []), ([(.36, .95), (.36, -.95)], [.29, .33], [.64])], 1.80)
    return m


def husk():
    """尸, the wreck: half its armour is gone, one arm is torn off, the other pulls the broken leg along."""
    m = Trooper('尸', .86, .06, .50, tempo=6.5, stride=.20, step=.10, flutter=.10)
    m.enamel = '8E331A', 'BE5A34', '2E0E06'
    m.joint('body', (0, .6, -.2), None, bob=((4, 0, 0), (0, .035, 0)), sin=((0, 0, 7), (.03, 0, 0)), warn=((-14, 10, 0), (0, .04, -.10)), strike=((26, -14, 0), (0, -.06, .18)),
            hit=((-14, 8, 0), (0, 0, -.08)), fall=((84, 10, 30), (0, -.44, .25)))
    m.joint('face', (0, 0, 0), None, bob=((3, 0, 0), (0, .035, 0)), sin=((0, 0, 5), (.03, 0, 0)), warn=((-7, 0, 5), (0, .05, -.08)), strike=((12, 0, -6), (0, -.05, .16)), hit=((-10, 0, 6), (0, 0, -.06)))
    # A bent back: bare frame with ribs, one plate left on it.
    m.limb((0, .62, -.42), (.04, 1.02, -.34), (.13,)*3, (.13,)*3, FRAME, (0, 0, -1))
    m.limb((.04, 1.0, -.36), (.0, 1.34, .02), (.12,)*3, (.12,)*3, FRAME, (0, 1, -1))
    hull(m, [(-.60, .62, .14, .10, .10), (-.42, .62, .26, .15, .14), (-.22, .64, .20, .12, .12)], (RUST, LACQUER))
    for i, (y, z, w) in enumerate(((.84, -.36, .30), (1.0, -.32, .38), (1.16, -.20, .42))):
        for e in (-1, 1):
            m.limb((e*.05, y, z - .06), (e*w, y - .03, z + .10), (.03,)*3, (.03,)*3, (IRON, LACQUER))
            m.limb((e*w, y - .03, z + .10), (e*w*.8, y - .10, z + .34), (.03, .03, .012), (.03, .03, .012), (IRON, LACQUER))
    m.frame = m.board @ move(.30, 1.36, -.16) @ turn('z', -16) @ turn('x', -10)
    m.loft([[(x*k, y, z*k) for x, z in ((-.24, .22), (.22, .20), (.28, -.06), (.16, -.28), (-.22, -.26))] for k, y in ((1.04, -.10), (1., .02), (.66, .12))], ('6A4636', '3A241C'))
    m.frame = m.board
    for x, z, h, bend in ((-.16, -.34, .44, -.14), (-.34, -.20, .30, -.22)):
        tube(m, [(x, 1.22, z), (x + bend*.3, 1.22 + h*.6, z - .06), (x + bend, 1.22 + h, z - .16)], [.05, .055, .07], (RUST, LACQUER), 6, (0, 0, 1), caps=(True, True))
    # The whole leg, and the one that only drags.
    shank(m, 'leg', 0., [(.22, .64, -.36), (.62, .66, -.02), (.60, 0, .10)], (.13, .13), (.13, .13), toes=((-26, 26), .28, .06))
    shank(m, 'drag', pi, [(-.20, .60, -.44), (-.44, .34, -.72), (-.50, 0, -1.06)], (.11, .09), (.11, .09), toes=((180,), .20, .05), pump=False, lamp=False)
    m.joint('claw', (-.42, 1.24, -.02), 'body', pi)
    with m.on('claw', stance(m, (-.42, 1.24, -.02))):
        disc(m, (-.50, 1.24, -.02), (1, 0, 0), .13, .08)
        m.limb((-.50, 1.24, -.02), (-1.02, .84, .20), (.07,)*3, (.07,)*3, FRAME)
        shell(m, (-.56, 1.20, .0), (-.96, .88, .18), (.11, .13, .10), (.09, .10, .07), (-.5, .7, .3), .05, ('6A4636', '3A241C'), False)
        disc(m, (-1.03, .83, .21), (0, 0, 1), .10, .08, light=m.light)
        m.limb((-1.03, .83, .21), (-1.0, .16, .58), (.10, .13, .08), (.10, .12, .08), ARMOUR, (-1, 0, .3))
        piston(m, (-.93, .74, .20), (-.93, .24, .46), .035)
        for a in (-34, 0, 34):
            way = turn('y', a)[:3, :3] @ np.array((-.1, 0, 1.))
            m.spike(np.array((-1.0, .15, .58)) - way*.04, np.array((-1.0, 0, .60)) + way*.34, .06, (BRIGHT, STEEL))
    # A stump with torn cables that still spark.
    disc(m, (.50, 1.22, -.04), (1, 0, 0), .12, .08)
    m.limb((.50, 1.22, -.04), (.80, 1.10, .06), (.08, .10, .12), (.08, .10, .12), (RUST, LACQUER))
    for i, (x, y, z) in enumerate(((.98, .66, .16), (1.06, .80, -.02), (.90, .56, .02))):
        m.reach = lambda q: -max(0., min(1., (1.06 - m.ground - q[1])/.5))
        tube(m, [(.78, 1.10 - .02*i, .05), (x*.97, (1.10 + y)/2 + .08, z), (x, y, z)], [.022, .020, .014], (LACQUER, LACQUER), 4, (0, 0, 1))
        m.spike((x, y + .02, z), (x + .02, y - .12, z), .032, m.light, 0., 1.)
        m.reach = None
    with m.on('face', frame=m.chest @ turn('z', -5) @ turn('x', -6)):
        casing(m, [(-.50, -.20), (-.10, -.16), (.50, -.16), (.78, .04), (.82, .40), (.66, .72), (.32, .80), (-.32, .80), (-.60, .58), (-.64, .02)], .46, .60, ('6A4636', '3A241C'), up=.08)
        # Under the open side of the character hangs the head on its last cables.
        m.joint('skull', (.22, -.16, .0), 'face', sin=((0, 0, 10), (0, 0, 0)), idle=((8, 6, 0), (0, 0, 0)), warn=((-24, 0, 0), (0, 0, 0)), strike=((20, 0, 0), (0, 0, .1)), hit=((-20, 24, 0), (0, 0, 0)))
        with m.on('skull'):
            m.limb((.20, -.12, -.12), (.24, -.34, .0), (.05,)*3, (.05,)*3, FRAME)
            m.frame = m.frame @ move(.25, -.42, .04) @ turn('z', 12) @ turn('x', 14)
            hull(m, [(-.20, .02, .12, .10, .10), (-.06, .03, .19, .14, .13), (.12, .0, .17, .12, .14), (.19, -.01, .13, .09, .12)], (EDGE, IRON))
            visor(m, .025, .250, .125, .036, lens=-.05)
            m.plate([(-.15, -.20), (.02, -.22), (.05, -.10), (-.14, -.08)], .10, .24, .02, ARMOUR[0], (EDGE, IRON))
        m.style = inlaid('9A3A1E', 'CC6A40', '5C200E', '2A0C05', EMBER, .15, (RUST, LACQUER), .10, .011)
        m.carry([([(-1.0, 1.16), (1.30, 1.16), (1.30, .42)], [.40, .46, .38], [.38, .82]),
                 ([(-.84, .48), (1.30, .48)], [.36, .42], [.62]),
                 ([(-.98, 1.12), (-1.0, .30), (-1.20, -.42), (-1.62, -1.02), (-2.22, -1.50)], [.42, .48, .48, .36, .05], [.34, .62])], 1.36, 1., -.14)
    return m


def reaper():
    """死, the reaper: tall and hooded, one arm is a scythe."""
    m = Trooper('死', 1.11, .10, .56, tempo=6., stride=.24, step=.16, flutter=.14)
    m.joint('body', (0, 1., -.1), None, bob=((2, 0, 0), (0, .04, 0)), sin=((0, 0, 3), (0, 0, 0)), warn=((-10, 16, 0), (0, .04, -.12)), strike=((18, -20, 0), (0, -.10, .18)),
            hit=((-12, 0, 0), (0, 0, -.08)), fall=((82, 0, 16), (0, -.78, .40)))
    m.joint('face', (0, 0, 0), None, bob=((1, 0, 0), (0, .04, 0)), sin=((0, 0, 2), (0, 0, 0)), warn=((-6, 0, 3), (0, .04, -.10)), strike=((9, 0, -4), (0, -.08, .18)), hit=((-8, 0, 4), (0, 0, -.06)))
    level = lambda rows, paint: m.loft([[(x*w, y, z + dz*k) for x, dz in ((-.6, .26), (.6, .26), (1, .02), (.7, -.24), (-.7, -.24), (-1, .02))] for y, z, w, k in rows], paint)
    level([(.92, -.16, .22, .7), (1.10, -.16, .30, .8)], ARMOUR)
    level([(1.10, -.14, .15, .5), (1.40, -.10, .15, .5)], FRAME)
    level([(1.38, -.10, .30, .9), (1.80, -.06, .56, 1.2), (2.02, -.06, .52, 1.1), (2.14, -.04, .28, .8)], ARMOUR)
    m.joint('head', (0, 2.10, -.04), idle=((3, 8, 0), (0, 0, 0)), warn=((10, 0, 0), (0, 0, 0)), strike=((-10, 0, 0), (0, 0, .06)))
    with m.on('head', frame=m.board @ move(0, 2.28, -.04)):
        # A hood of three plates around the slit.
        hull(m, [(-.26, .02, .14, .16, .16), (-.06, .04, .24, .22, .20), (.18, .04, .24, .20, .18), (.24, .02, .17, .13, .13)], ARMOUR)
        visor(m, .03, .300, .15, .036)
        for e in (-1, 1):
            m.plate(mirror([(.12, -.26), (.24, -.18), (.32, .08), (.20, .30), (.02, .40), (.02, .30), (.15, .20), (.19, .02)], e), .10, .34, .03, STEEL, (BRIGHT, EDGE))
    for e in (-1, 1):
        m.frame = m.board @ move(e*.78, 2.0, -.06) @ turn('z', e*-18)
        m.loft([[(x*k, y, z*k) for x, z in ((-.24, .24), (.24, .20), (.32, -.04), (.20, -.28), (-.24, -.28))] for k, y in ((1.04, -.16), (1., .02), (.62, .14))], ARMOUR)
        m.frame = m.board
        shank(m, 'leg%d' % (e > 0), 0. if e > 0 else pi, [(e*.26, 1.0, -.18), (e*.58, .66, .16), (e*.58, 0, -.04)], (.19, .20), (.19, .19), toes=((-26, 0, 26), .36, .075))
        for i in range(3):     # Torn skirts.
            m.reach = lambda q: -.5*max(0., min(1., (1.06 - m.ground - q[1])/.6))
            x = .12 + .16*i
            m.plate(mirror([(x, .42 + .06*i), (x + .13, .50 + .05*i), (x + .14, 1.06), (x, 1.08)], e), .10 - .10*i, .13 - .10*i, .015, RUST, (EDGE, IRON))
            m.reach = None
    m.joint('hand', (-.80, 1.90, -.06), sin=((8, 0, 0), (0, 0, 0)), warn=((-20, 0, 0), (0, 0, 0)), strike=((-50, 0, 0), (0, 0, 0)))
    with m.on('hand'):
        m.limb((-.82, 1.88, -.06), (-.98, 1.34, .06), (.10, .12, .09), (.10, .12, .09), ARMOUR)
        disc(m, (-.99, 1.32, .07), (1, 0, 0), .11, .08, light=m.light)
        m.limb((-.99, 1.32, .07), (-.92, .92, .40), (.10, .12, .08), (.10, .12, .08), ARMOUR)
        for a in (-24, 0, 24):
            m.spike((-.92, .92, .40), np.array((-.92, .92, .40)) + turn('y', a)[:3, :3] @ np.array((.05, -.22, .26)), .05, (BRIGHT, STEEL))
    m.joint('scythe', (.80, 1.92, -.06), sin=((-6, 0, 0), (0, 0, 0)), warn=((-52, 0, -14), (0, .05, 0)), strike=((74, -30, 0), (0, 0, .12)), fall=((50, 0, -40), (0, 0, 0)))
    with m.on('scythe'):
        m.limb((.82, 1.88, -.06), (1.04, 1.44, .10), (.10, .12, .09), (.10, .12, .09), ARMOUR)
        disc(m, (1.05, 1.42, .11), (1, 0, 0), .11, .08, light=m.light)
        tube(m, [(1.10, .74, .30), (1.06, 1.46, .12), (1.02, 2.66, -.18)], [.045, .055, .05], FRAME, 6, (1, 0, 0))
        tube(m, [(1.06, 1.36, .145), (1.055, 1.60, .085)], [.085, .085], ARMOUR, 6, (1, 0, 0))
        disc(m, (1.02, 2.62, -.17), (1, 0, 0), .13, .07, light=m.light)
        blade(m, [(1.02, 2.66, -.20), (1.02, 2.84, .22), (1.02, 2.74, .72), (1.02, 2.36, 1.12)], [.20, .27, .22, .01], (0, -1, -.35), .045)
    with m.on('face', frame=m.chest):
        casing(m, [(-.70, -.90), (.70, -.90), (.92, -.40), (.92, .52), (.62, .92), (-.62, .92), (-.92, .52), (-.92, -.40)], .52, .56, up=.10)
        m.style = steeled
        m.carry([([(-1.36, 1.24), (1.36, 1.24)], [.30, .36], [.30, .74]),
                 ([(-.72, 1.14), (-.98, .42), (-1.38, -.12)], [.30, .30, .12], []),
                 ([(-.80, .56), (-.14, .56), (-.42, -.50), (-1.20, -1.34)], [.26, .32, .32, .12], [.55]),
                 ([(-.82, .10), (-.50, -.22)], [.24, .18], []),
                 ([(1.18, .60), (.44, .02)], [.30, .20], []),
                 ([(.38, 1.04), (.38, -1.04), (1.24, -1.04), (1.34, -.46)], [.30, .34, .32, .12], [.42])], 1.86, 1.1)
    return m


# The five elements: each has a sign behind the character that says what it is before one reads it.
GILT, GILT_DARK = ('F2C453', 'A56F1C'), ('8A5A16', '4A2E0A')
TIMBER, LEAF = ('A8703C', '6A4322'), ('9BE24C', '4E9A24')
DEEP_SEA, GLASS, FOAM = ('3C5E8C', '1D2F4C'), '2F8CFF', 'CFEFFF'
CLAY, SLATE = ('D39A54', '8E5F2E'), ('7A5A38', '463220')


def metal():
    """金, the saw: polished gold plate, and a toothed ring that never stops turning."""
    m = Trooper('金', .99, .06, .56, light='FFE07A', tempo=8., stride=.20, step=.15)
    m.joint('body', (0, .8, 0), None, bob=((0, 0, 0), (0, .04, 0)), sin=((0, 4, 0), (0, 0, 0)), warn=((-10, 0, 0), (0, -.10, -.10)), strike=((18, 0, 0), (0, -.04, .22)),
            hit=((-12, 0, 0), (0, 0, -.08)), fall=((80, 0, -10), (0, -.66, .30)))
    m.joint('face', (0, 0, 0), None, bob=((0, 0, 0), (0, .04, 0)), warn=((-6, 0, 0), (0, -.08, -.08)), strike=((9, 0, 0), (0, -.02, .22)), hit=((-9, 0, 5), (0, 0, -.06)))
    hull(m, [(-.44, .82, .20, .14, .14), (-.10, .86, .34, .20, .20), (.16, .84, .24, .15, .15)], ARMOUR)
    level = lambda rows, paint: m.loft([[(x*w, y, z + dz*k) for x, dz in ((-.6, .24), (.6, .24), (1, .02), (.7, -.24), (-.7, -.24), (-1, .02))] for y, z, w, k in rows], paint, metal=.55)
    level([(1.0, -.10, .26, .8), (1.40, -.10, .50, 1.2), (1.58, -.10, .46, 1.1), (1.68, -.10, .22, .7)], GILT)
    hull(m, [(-.12, 1.78, .12, .10, .12), (.0, 1.79, .16, .12, .14), (.16, 1.77, .13, .09, .12)], GILT, metal=.55)
    visor(m, 1.79, .215, .105, .032, 'FFF6D0')
    m.spike((0, 1.86, .02), (0, 2.20, -.16), .06, GILT, .55)
    for e in (-1, 1):
        m.frame = m.board @ move(e*.66, 1.54, -.08) @ turn('z', e*-20)
        for k, y in ((1., -.06), (.78, .07)):
            m.loft([[(x*k*q, y + h, z*k*q) for x, z in ((-.20, .20), (.20, .16), (.26, -.04), (.16, -.24), (-.20, -.22))] for q, h in ((1.04, -.06), (1., .04), (.72, .10))], GILT, (True, True), .55)
        m.frame = m.board
        arm = 'arm%d' % (e > 0)
        m.joint(arm, (e*.66, 1.46, -.08), sin=((e*14, 0, 0), (0, 0, 0)), warn=((-30, 0, e*-14), (0, 0, 0)), strike=((-60, 0, 0), (0, 0, .1)))
        with m.on(arm):
            m.limb((e*.68, 1.44, -.08), (e*.94, 1.04, .0), (.09, .11, .08), (.09, .11, .08), FRAME)
            disc(m, (e*.95, 1.02, .01), (1, 0, 0), .11, .08, GILT_DARK, m.light)
            m.limb((e*.95, 1.02, .01), (e*.90, .66, .36), (.10, .14, .10), (.10, .13, .09), GILT, metal=.55)
            disc(m, (e*.90, .62, .40), (1, 0, 0), .15, .05, (BRIGHT, STEEL))
        disc(m, (e*.30, .84, -.10), (1, 0, 0), .15, .08, GILT_DARK)
        shank(m, 'leg%d' % (e > 0), 0. if e > 0 else pi, [(e*.36, .84, -.10), (e*.66, .56, .14), (e*.64, 0, -.02)], (.18, .19), (.18, .18), toes=((-28, 0, 28), .32, .07))
    with m.on('face', frame=m.chest):
        # The ring stands behind the character like a halo, its teeth flash as they pass.
        m.joint('ring', (0, .10, -.40), 'face', roll=((0, 0, 57.29578), (0, 0, 0)), strike=((0, 0, 0), (0, 0, .30)), fall=((0, 0, 0), (0, 0, 0)))
        with m.on('ring', frame=m.chest @ move(0, .10, -.40)):
            at = lambda a, r, z: (cos(a)*r, sin(a)*r, z)
            n = 20
            for i in range(n):
                a, b = 2*pi*i/n, 2*pi*(i + 1)/n
                q = lambda r, z, t: at(t, r, z)
                for (r0, z0), (r1, z1) in (((.80, .03), (.96, .05)), ((.96, .05), (.96, -.05)), ((.96, -.05), (.80, -.03)), ((.80, -.03), (.80, .03))):
                    m.face([q(r0, z0, a), q(r1, z1, a), q(r1, z1, b), q(r0, z0, b)], GILT if i % 4 else GILT_DARK, .55)
                if i % 2 == 0:
                    m.face([at(a, .95, .035), at(a + .30, 1.16, 0), at(b, .95, .035)], ('FFF1C0', GILT[0]), .55)
                    m.face([at(b, .95, -.035), at(a + .30, 1.16, 0), at(a, .95, -.035)], GILT, .55)
                    m.face([at(b, .95, .035), at(a + .30, 1.16, 0), at(b, .95, -.035)], GILT_DARK, .55)
            for i in range(4):
                a = pi/4 + i*pi/2
                m.limb(at(a, .10, 0), at(a, .84, 0), (.05,)*3, (.03,)*3, GILT_DARK, metal=.55)
        casing(m, [(-.70, -.74), (.70, -.74), (.62, .06), (.76, .22), (.40, .60), (0, .84), (-.40, .60), (-.76, .22), (-.62, .06)], .34, .60, GILT_DARK, rim=GILT)
        m.style = inlaid('FFD35C', 'FFF0B4', 'C98A22', '6A420C', 'FFFBE0', .15, (GILT_DARK[0], LACQUER), .22, .012)
        m.carry([([(0, 1.48), (-.60, .94), (-1.40, .52)], [.28, .36, .10], []), ([(0, 1.48), (.60, .94), (1.40, .52)], [.28, .36, .10], []),
                 ([(-.64, .50), (.64, .50)], [.28, .30], []), ([(-1.0, -.06), (1.0, -.06)], [.30, .32], []),
                 ([(0, .50), (0, -1.20)], [.32, .32], []),
                 ([(-.74, -.34), (-.46, -.88)], [.28, .22], []), ([(.74, -.34), (.46, -.88)], [.28, .22], []),
                 ([(-1.32, -1.24), (1.32, -1.24)], [.34, .38], [.30, .70])], 1.62)
    return m


def branch(m, points, radii, leaves, paint=TIMBER, size=.30):
    """A bough on iron joints, with blades of green light for leaves: (where on it, turn, size)."""
    tube(m, points, radii, paint, 5, (0, 0, 1), metal=BARK)
    p = np.array(points, float)
    for i in range(1, len(p) - 1):
        w = unit(p[i + 1] - p[i - 1])
        tube(m, [p[i] - w*.05, p[i] + w*.05], [radii[i]*1.35]*2, ARMOUR, 6, (0, 0, 1), w)
    s = np.linspace(0, 1, len(p))
    for t, angle, k in leaves:
        at = np.array([np.interp(t, s, p[:, j]) for j in range(3)])
        a, long = radians(angle), size*k
        w, n = np.array((cos(a), sin(a), 0)), np.array((-sin(a), cos(a), 0))*long*.30
        low = (m.frame @ (*at, 1))[:3]
        m.reach = lambda q: -min(1., float(np.linalg.norm(q - low))/long*.9)
        tip, mid = at + w*long, at + w*long*.42
        for e, z in ((1, LEAF[0]), (-1, LEAF[1])):
            m.face([tuple(at + (0, 0, .03)), tuple(mid + n*e), tuple(tip)][::e], z, BARK, .75 if e > 0 else .55)
        m.face([tuple(tip), tuple(mid - n), tuple(at - (0, 0, .03)), tuple(mid + n)][::-1], LEAF[1], BARK, .3)
        m.reach = None


def roots(m, name, phase, points, thick, paint=TIMBER):
    """A leg like a root: tapered timber with iron bands, it feels its way forward."""
    p = [np.array(q, float) for q in points]
    m.joint(name, p[0], 'body', phase)
    with m.on(name, stance(m, p[0]), m.board):
        tube(m, p, thick, paint, 5, (0, 0, 1), metal=BARK)
        for i in range(1, len(p) - 1):
            w = unit(p[i + 1] - p[i - 1])
            tube(m, [p[i] - w*.06, p[i] + w*.06], [thick[i]*1.3]*2, ARMOUR, 6, (0, 0, 1), w)
        side = unit(np.cross(p[-1] - p[-2], (0, 1, 0)))
        for e in (-1, 1):
            m.limb(p[-2]*.35 + p[-1]*.65, p[-1] + side*e*.16 + (0, .02, 0), (thick[-2]*.5, .03, .006), (thick[-2]*.5, .03, .006), paint, metal=BARK)


def wood():
    """木, the walking tree: timber armour on an iron frame, antlers of branches with leaves of light."""
    m = Trooper('木', .93, .08, .52, light='A6FF5E', tempo=6., stride=.24, step=.12, flutter=.07)
    m.joint('body', (0, .3, 0), None, bob=((0, 0, 0), (0, .025, 0)), sin=((0, 0, 5), (0, 0, 0)), idle=((3, 0, 3), (0, 0, 0)), warn=((-15, 0, 0), (0, 0, -.06)), strike=((28, 0, 0), (0, -.04, .16)),
            hit=((-13, 0, 6), (0, 0, -.06)), fall=((86, 0, 0), (0, -.20, .10)))
    m.joint('face', (0, -.6, 0), None, bob=((0, 0, 0), (0, .025, 0)), sin=((0, 0, 4), (0, 0, 0)), idle=((1, 0, 3), (0, 0, 0)), warn=((-8, 0, 0), (0, 0, -.06)), strike=((14, 0, 0), (0, -.03, .14)), hit=((-9, 0, 5), (0, 0, -.06)))
    # The trunk: staves of timber held by iron hoops.
    ring = lambda r, y, z=-.08, n=7: [(cos(a)*r, y, z - sin(a)*r) for a in (pi/n + 2*pi*i/n for i in range(n))]
    m.loft([ring(.30, .34), ring(.26, .62), ring(.24, 1.10), ring(.34, 1.52), ring(.20, 1.72)], TIMBER, metal=BARK)
    for y, r in ((.50, .315), (.98, .280), (1.44, .345)):
        m.loft([ring(r, y - .05), ring(r, y + .05)], ARMOUR)
    for a in range(7):
        x, z = cos(2*pi*a/7)*.262, -.08 - sin(2*pi*a/7)*.262
        m.face([(x*1.0 - .012*z/.26, .66, z), (x + .012*z/.26, .66, z), (x + .012*z/.26, .90, z), (x - .012*z/.26, .90, z)], m.light, 0., 1.)
    for i, (x, z) in enumerate(((.62, .52), (.74, -.40), (-.10, -.86), (-.74, -.40), (-.62, .52))):
        roots(m, 'leg%d' % i, 2*pi*i*2/5, [(x*.26, .52, z*.3 - .05), (x*.80, .46, z*.8), (x*1.10, .16, z*1.08), (x*1.40, 0, z*1.36)], [.13, .11, .075, .012])
    with m.on('face', frame=m.chest):
        m.joint('crown', (0, .4, -.30), 'face', sin=((0, 0, -4), (0, 0, 0)), idle=((0, 0, 4), (0, 0, 0)), warn=((-12, 0, 0), (0, 0, 0)), strike=((24, 0, 0), (0, 0, 0)))
        with m.on('crown', frame=m.chest @ move(0, 0, -.26)):
            for e in (-1, 1):
                branch(m, [(e*.16, .46, 0), (e*.44, .86, -.06), (e*.60, 1.26, -.02), (e*.96, 1.52, -.08)], [.10, .080, .055, .015], [(q, a if e > 0 else 180 - a, k) for q, a, k in ((.55, 118, .8), (.78, 100, 1.), (.90, -14, .9), (1., 34, 1.2))])
                branch(m, [(e*.42, .84, -.06), (e*.84, .92, -.02), (e*1.16, 1.14, -.10)], [.065, .050, .012], [(q, a if e > 0 else 180 - a, k) for q, a, k in ((.45, -40, .8), (.75, -30, .9), (1., 20, 1.1), (.7, 96, .9))])
                branch(m, [(e*.36, .10, 0), (e*.80, .22, -.06), (e*1.10, .06, .0)], [.075, .055, .012], [(q, a if e > 0 else 180 - a, k) for q, a, k in ((.6, 70, .8), (1., -20, 1.), (.8, -70, .8))])
            branch(m, [(0, .60, 0), (.02, 1.10, -.08), (-.04, 1.48, -.10)], [.08, .06, .012], [(.8, 130, .8), (.85, 40, .8), (1., 92, 1.2)])
        casing(m, [(-.30, -.74), (.30, -.74), (.56, -.34), (.50, .0), (.72, .12), (.72, .44), (.28, .72), (-.28, .72), (-.72, .44), (-.72, .12), (-.50, .0), (-.56, -.34)], .34, .60, TIMBER)
        m.style = inlaid('C98B4C', 'F0BC7A', '7E5128', '3A2210', 'B6FF6A', BARK, (ARMOUR[0], LACQUER), .10, .020)
        m.carry(tree(), 1.50)
    return m


def wave(m, points, wide, thick, foam=True):
    """A crest of water: a curved sheet with a pale lip, in the plane of the face."""
    p = np.array(points, float)
    m.bar(p[:, :2], wide, p[0, 2] - thick, p[0, 2] + thick, .05, GLASS, ('6FC2FF', '1A5FD0'), '123F94', WATER, .3)
    if foam:
        q, w = piece(p[:, :2], np.array(wide), .52, 1.)
        n = unit(q[-1] - q[0])
        m.bar(q + np.array((-n[1], n[0]))*w[:, None]*.75, w*.34 + .012, p[0, 2] - thick*.6, p[0, 2] + thick*1.25, .015, FOAM, FOAM, '7CC4FF', WATER, .7)


def water():
    """水, the skimmer: it has no legs. Pressure tanks of blue glass ride on four jets, a wave breaks over them."""
    m = Trooper('水', .93, .08, .56, light='7FD0FF', tempo=4.2, stride=.0, step=.0, flutter=.05)
    glide = dict(bob=((0, 0, 0), (0, .05, 0)), sin=((0, 0, 7), (.07, 0, 0)), cos=((5, 0, 0), (0, .03, 0)))
    m.joint('body', (0, .5, 0), None, **glide, idle=((0, 0, 0), (0, .05, 0)), warn=((-18, 0, 0), (0, .10, -.12)), strike=((22, 0, 0), (0, -.06, .24)), hit=((-12, 0, 6), (0, 0, -.08)), fall=((0, 0, 40), (0, -.40, 0)))
    m.joint('face', (0, -.4, 0), None, **glide, idle=((0, 0, 0), (0, .05, 0)), warn=((-8, 0, 0), (0, .08, -.10)), strike=((12, 0, 0), (0, -.04, .22)), hit=((-9, 0, 5), (0, 0, -.06)))
    ring = lambda r, y, n=8, k=1.: [(cos(a)*r, y, -sin(a)*r*k) for a in (pi/n + 2*pi*i/n for i in range(n))]
    # The hull is a flat boat with a glass belly.
    m.loft([ring(.30, .40), ring(.56, .50), ring(.70, .64), ring(.62, .76), ring(.44, .82)], DEEP_SEA)
    m.loft([ring(.715, .60), ring(.735, .64), ring(.70, .68)], m.light, (False, False), 0., 1.)
    hull(m, [(.50, .66, .30, .10, .10), (.80, .64, .18, .07, .08), (1.06, .58, .03, .02, .03)], DEEP_SEA)
    hull(m, [(-.92, .92, .05, .16, .04), (-.70, .84, .06, .14, .10), (-.40, .78, .07, .06, .08)], DEEP_SEA)
    for e in (-1, 1):
        # Tanks, banded, water moving inside.
        tube(m, [(e*.40, .94, -.52), (e*.40, .94, -.44), (e*.40, .94, .14), (e*.40, .94, .22)], [.10, .20, .20, .10], GLASS, 8, (0, 1, 0), metal=WATER, glow=.35)
        for z in (-.44, -.16, .12):
            tube(m, [(e*.40, .94, z - .025), (e*.40, .94, z + .025)], [.225, .225], ARMOUR, 8, (0, 1, 0))
        tube(m, [(e*.40, .94, .20), (e*.42, .90, .40), (e*.30, .74, .54)], [.045, .045, .045], ARMOUR, 6, (0, 1, 0))
        for z, x in ((.36, .58), (-.40, .60)):
            nozzle(m, (e*x, .46, z), (e*.35, -1, 0), .13)
            m.reach = lambda q: -max(0., min(1., (.36 - m.ground - q[1])/.36))
            tube(m, [(e*(x + .03), .36, z), (e*(x + .08), .18, z), (e*(x + .13), .02, z)], [.075, .12, .20], '9ED8FF', 6, (0, 0, 1), caps=(False, False), metal=WATER, glow=.65)
            m.reach = None
    with m.on('face', frame=m.chest):
        # The wave: it rises behind the character and curls over to both sides.
        m.joint('surf', (0, -.3, -.34), 'face', sin=((0, 0, 9), (0, 0, 0)), idle=((0, 0, 5), (0, .03, 0)), warn=((-16, 0, 0), (0, .12, 0)), strike=((30, 0, 0), (0, 0, .10)))
        with m.on('surf'):
            for pts, wide, z, t in (([(-.60, -.50), (-.98, .06), (-.92, .70), (-.44, 1.16), (.12, 1.30), (.46, 1.10), (.44, .86)], [.10, .20, .23, .22, .17, .10, .02], -.40, .06),
                                    ([(.56, -.50), (.92, -.10), (1.04, .40), (.90, .82), (.62, .92), (.52, .74)], [.10, .19, .20, .15, .09, .02], -.30, .055),
                                    ([(-.70, -.62), (-1.14, -.36), (-1.34, .06), (-1.22, .38), (-1.02, .36)], [.08, .15, .13, .08, .02], -.24, .05)):
                wave(m, [(x, y, z) for x, y in pts], wide, t)
        casing(m, [(-.30, -.72), (.26, -.72), (.54, -.36), (.56, .10), (.70, .44), (.36, .72), (-.36, .72), (-.70, .44), (-.62, .10), (-.52, -.36)], .30, .60, DEEP_SEA)
        m.style = inlaid('46A0FF', '9AD6FF', '1C62D8', '0E3480', 'E2F6FF', WATER, (DEEP_SEA[0], LACQUER), .45, .020)
        m.carry([([(0, 1.42), (0, -1.36), (-.52, -1.02)], [.42, .46, .06], [.60]),
                 ([(-1.22, .56), (-.44, .56), (-.70, -.14), (-1.34, -.90)], [.32, .38, .38, .08], [.40]),
                 ([(1.12, 1.02), (.24, .34)], [.38, .24], []),
                 ([(.20, .36), (.62, -.34), (1.42, -1.02)], [.28, .42, .10], [])], 1.50)
    return m


def earth():
    """土, the hill: slabs of rammed earth stacked on four pillars. Every step shakes it."""
    m = Trooper('土', .88, .06, .62, light='FFB648', tempo=5., stride=.16, step=.16)
    m.joint('body', (0, .5, 0), None, bob=((0, 0, 0), (0, .05, 0)), sin=((0, 0, 6), (0, 0, 0)), warn=((-16, 0, 0), (0, .10, -.10)), strike=((20, 0, 0), (0, -.14, .14)),
            hit=((-4, 0, 3), (0, 0, -.03)), fall=((14, 0, 10), (0, -.56, 0)))
    m.joint('face', (0, -.4, 0), None, bob=((0, 0, 0), (0, .05, 0)), sin=((0, 0, 5), (0, 0, 0)), warn=((-8, 0, 0), (0, .10, -.08)), strike=((10, 0, 0), (0, -.12, .12)), hit=((-4, 0, 3), (0, 0, -.03)))
    box(m, (-.62, .46, -.66), (.62, .72, .46), SLATE, .94, STONE)
    box(m, (-.70, .72, -.70), (.70, 1.02, .50), CLAY, .92, STONE)
    box(m, (-.56, 1.02, -.62), (.56, 1.30, .36), SLATE, .90, STONE)
    box(m, (-.42, 1.30, -.54), (.42, 1.56, .22), CLAY, .84, STONE)
    for y, w, z0, z1 in ((.72, .715, -.715, .515), (1.02, .575, -.635, .375)):     # Iron straps with light between the layers.
        m.loft([[(x*w, h, z) for x, z in ((-1, z1), (1, z1), (1, z0), (-1, z0))] for h in (y - .02, y + .02)], m.light, (False, False), 0., 1.)
    for e in (-1, 1):
        for z in (.10, -.34):
            m.limb((e*.71, .44, z), (e*.71, 1.10, z), (.05,)*3, (.03,)*3, ARMOUR, (e, 0, 0))
        arm = 'arm%d' % (e > 0)
        m.joint(arm, (e*.80, 1.20, -.08), sin=((e*12, 0, 0), (0, 0, 0)), warn=((-70, 0, 0), (0, .06, 0)), strike=((20, 0, 0), (0, 0, .10)))
        with m.on(arm):
            disc(m, (e*.76, 1.18, -.08), (1, 0, 0), .19, .12)
            m.frame = m.board @ move(e*1.02, 0, -.08)
            box(m, (-.17, .96, -.20), (.17, 1.42, .20), CLAY, .84, STONE)
            m.limb((0, .98, 0), (0, .62, .10), (.09,)*3, (.09,)*3, FRAME)
            box(m, (-.20, .30, -.10), (.20, .66, .32), SLATE, .90, STONE)
            for x in (-.12, 0., .12):
                m.face([(x - .03, .40, .325), (x + .03, .40, .325), (x + .03, .54, .325), (x - .03, .54, .325)], m.light, 0., 1.)
        for i, z in enumerate((.30, -.50)):
            name = 'leg%d%d' % (i, e > 0)
            m.joint(name, (e*.46, .56, z), 'body', pi*((e > 0) ^ (i > 0)))
            with m.on(name, stance(m, (e*.46, .56, z)), m.board @ move(e*.50, 0, z)):
                m.limb((0, .60, 0), (0, .20, 0), (.12,)*3, (.12,)*3, FRAME)
                box(m, (-.20, .0, -.20), (.20, .30, .22), CLAY if i else SLATE, .82, STONE)
    with m.on('face', frame=m.chest):
        # A range of peaks behind the character.
        for x, w, h, z in ((0, .40, 1.34, -.62), (-.46, .34, 1.02, -.52), (.48, .34, 1.08, -.54), (-.84, .26, .66, -.44), (.86, .26, .70, -.46)):
            for k, (a, b) in enumerate(((-.30, .30), (.30, .68), (.68, 1.))):
                g = lambda t: 1. - .62*max(0., t)
                lo, hi = a*h, b*h
                m.loft([[(x + q*w*k_, y, z + r*.17*k_) for q, r in ((-1, 1), (1, 1), (1, -1), (-1, -1))] for y, k_ in ((lo, g(a)), (hi - .05, g(a)*.96), (hi, g(b)*.96))], CLAY if (k + int(x*2 > 0)) % 2 else SLATE, metal=STONE)
        casing(m, [(-.74, -.74), (.74, -.74), (.78, -.42), (.58, -.10), (.64, .40), (.36, .72), (-.36, .72), (-.64, .40), (-.58, -.10), (-.78, -.42)], .34, .72, ARMOUR)
        m.style = inlaid('DDA45C', 'F6CD8E', '94642F', '4A3016', 'FFD27A', STONE, (ARMOUR[0], LACQUER), .16, .018)
        m.carry([([(-.96, .36), (.96, .36)], [.42, .46], [.26]), ([(0, 1.32), (0, -1.10)], [.44, .48], [.66]),
                 ([(-1.36, -1.14), (1.36, -1.14)], [.46, .52], [.30, .70])], 1.40)
    return m


def blaze():
    """炎, the walking furnace: chimneys, a crown of fire, two fists that are burning braziers."""
    m = Trooper('炎', 1.205, .20, .78, tempo=6., stride=.24, step=.18, flutter=.26)
    m.joint('body', (0, .8, 0), None, bob=((0, 0, 0), (0, .05, 0)), sin=((0, 0, 4), (0, 0, 0)), warn=((-12, 0, 0), (0, .06, -.12)), strike=((22, 0, 0), (0, -.10, .22)),
            hit=((-6, 0, 3), (0, 0, -.05)), fall=((80, 0, 10), (0, -.60, .20)))
    m.joint('face', (0, -.4, 0), None, bob=((0, 0, 0), (0, .05, 0)), sin=((0, 0, 3), (0, 0, 0)), warn=((-6, 0, 0), (0, .06, -.10)), strike=((10, 0, 0), (0, -.08, .20)), hit=((-6, 0, 3), (0, 0, -.04)))
    hull(m, [(-.86, .84, .44, .26, .26), (-.50, .88, .66, .36, .32), (.26, .88, .66, .36, .32), (.56, .84, .48, .26, .26)], ARMOUR)
    ring = lambda r, y, z=-.16, n=8: [(cos(a)*r, y, z - sin(a)*r) for a in (pi/n + 2*pi*i/n for i in range(n))]
    m.loft([ring(.52, 1.12), ring(.62, 1.40), ring(.68, 1.90), ring(.60, 2.16)], ARMOUR, (True, False))
    m.loft([ring(.70, 1.50), ring(.715, 1.74)], 'E8480C', (False, False), FLAME, 1.)
    for a in range(8):
        with m.on('body', frame=m.board @ move(0, 0, -.16) @ turn('y', 45*a + 22.5)):
            m.limb((0, 1.36, .66), (0, 1.88, .72), (.06, .07, .05), (.05, .06, .04), (EDGE, IRON), (0, 0, 1))
    m.loft([ring(.64, 2.12), ring(.72, 2.18), ring(.66, 2.26), ring(.54, 2.18)], (EDGE, IRON), (False, False))
    m.face(ring(.56, 2.17), 'FFA030', FLAME, 1.)
    for e in (-1, 1):
        # Chimneys behind the shoulders.
        tube(m, [(e*.52, 1.60, -.72), (e*.60, 2.20, -.80), (e*.62, 2.56, -.82), (e*.62, 2.58, -.82), (e*.62, 2.40, -.82)], [.15, .15, .20, .16, .12], ARMOUR, 7, (1, 0, 0), caps=(True, False))
        tube(m, [(e*.565, 1.92, -.76), (e*.57, 2.00, -.765)], [.175, .175], m.light, 7, (1, 0, 0), metal=0., glow=1.)
        tongue(m, (e*.62, 2.44, -.82), .86, .15, (e*.12, -.24), 5, ('FF9A2C', 'FF6410', 'D82C06'))
        disc(m, (e*.84, 1.74, -.12), (1, 0, 0), .24, .14, light=m.light)
        m.frame = m.board @ move(e*1.04, 1.96, -.12) @ turn('z', e*-20)
        m.loft([[(x*k, y, z*k) for x, z in ((-.28, .32), (.30, .26), (.38, -.04), (.26, -.34), (-.28, -.34))] for k, y in ((1.04, -.18), (1., .04), (.66, .18))], ARMOUR)
        m.loft([[(x*k + e*.04, y, z*k) for x, z in ((-.28, .32), (.30, .26), (.38, -.04), (.26, -.34), (-.28, -.34))] for k, y in ((.80, .10), (.74, .20), (.44, .26))], (STEEL, ARMOUR[0]))
        m.frame = m.board
        arm = 'arm%d' % (e > 0)
        m.joint(arm, (e*1.04, 1.70, -.12), sin=((e*12, 0, 0), (0, 0, 0)), warn=((-58, 0, e*-10), (0, .05, 0)), strike=((34, 0, 0), (0, 0, .14)))
        with m.on(arm):
            m.limb((e*1.04, 1.70, -.12), (e*1.26, 1.18, -.02), (.12, .14, .11), (.12, .14, .11), FRAME)
            shell(m, (e*1.06, 1.66, -.11), (e*1.25, 1.22, -.03), (.13, .16, .12), (.10, .12, .09), (e, .2, .2), .08)
            disc(m, (e*1.27, 1.16, -.01), (1, 0, 0), .15, .11, light=m.light)
            m.limb((e*1.27, 1.16, -.01), (e*1.24, .86, .24), (.14, .16, .16), (.14, .16, .16), ARMOUR)
            with m.on(arm, frame=m.board @ move(e*1.24, .70, .34)):
                cup = lambda r, y: [(cos(a)*r, y, -sin(a)*r) for a in (pi/6 + 2*pi*i/6 for i in range(6))]
                m.loft([cup(.12, -.20), cup(.24, -.06), cup(.27, .10)], (EDGE, IRON), (True, False))
                m.face(cup(.26, .06), 'FFA030', FLAME, 1.)
                for a in range(3):
                    x, z = cos(a*2.09)*.27, -sin(a*2.09)*.27
                    m.spike((x, .06, z), (x*1.3, .34, z*1.3), .05, (BRIGHT, STEEL))
                tongue(m, (0, .04, 0), .56, .17, (0, -.10), 5, ('FF9A2C', 'FF6410', 'D82C06'))
        for i, (z, f) in enumerate(((.40, .62), (-.56, -.80))):
            shank(m, 'leg%d%d' % (i, e > 0), pi*((e > 0) ^ (i > 0)), [(e*.54, .84, z*.8), (e*1.08, .82, z*1.1), (e*1.10, 0, f)], (.21, .22), (.21, .21), toes=((-32, 0, 32), .38, .09))
    with m.on('face', frame=m.chest):
        for x, y, z, h, w, lean in ((0, .74, -.92, 1.36, .28, .04), (-.34, .70, -.86, 1.06, .24, -.20), (.36, .70, -.88, 1.14, .24, .22), (-.16, .72, -1.16, 1.12, .24, -.12), (.20, .72, -1.18, 1.02, .22, .12)):
            tongue(m, (x, y, z), h, w, (lean, -.18), tint=('FF9A2C', 'FF6410', 'D82C06'))
        casing(m, [(-.56, -1.02), (.56, -1.02), (.94, -.62), (.84, .06), (.74, .66), (.36, 1.02), (-.36, 1.02), (-.74, .66), (-.84, .06), (-.94, -.62)], .60, .70)
        for e in (-1, 1):
            for y in (-.16, .02, .20):
                tube(m, [(e*.86, y, -.06), (e*.98, y + .02, -.10)], [.05, .06], ARMOUR, 6, (0, 0, 1))
        m.style = flaming
        m.carry(flame(0, .86, .86, .60, .32, False) + flame(0, -.86, 1.10, .62, .34, False), 2.05)
    return m


def grove():
    """森, the walking forest: three trunks on an iron beetle with six roots for legs."""
    m = Trooper('森', 1.205, .16, .78, light='A6FF5E', tempo=4.6, stride=.26, step=.12, flutter=.08)
    m.joint('body', (0, .6, 0), None, bob=((0, 0, 0), (0, .03, 0)), sin=((0, 0, 3), (0, 0, 0)), idle=((1.5, 0, 1.5), (0, 0, 0)), warn=((-14, 0, 0), (0, .06, -.10)), strike=((18, 0, 0), (0, -.10, .20)),
            hit=((-6, 0, 3), (0, 0, -.05)), fall=((20, 0, 30), (0, -.60, 0)))
    m.joint('face', (0, -.6, 0), None, bob=((0, 0, 0), (0, .03, 0)), sin=((0, 0, 2.5), (0, 0, 0)), idle=((1, 0, 1.5), (0, 0, 0)), warn=((-7, 0, 0), (0, .06, -.10)), strike=((9, 0, 0), (0, -.08, .18)), hit=((-6, 0, 3), (0, 0, -.04)))
    hull(m, [(-1.06, .76, .36, .22, .20), (-.60, .84, .74, .34, .28), (.10, .86, .82, .36, .30), (.56, .80, .58, .26, .24), (.78, .74, .34, .15, .16)], ARMOUR)
    for z, w in ((-.72, .66), (-.20, .80), (.32, .72)):      # Timber ribs over the shell.
        tube(m, [(-w, .84, z), (-w*.72, 1.20, z), (0, 1.28, z), (w*.72, 1.20, z), (w, .84, z)], [.08, .10, .11, .10, .08], TIMBER, 5, (0, 0, 1), metal=BARK)
    for e in (-1, 1):
        blade(m, [(e*.28, .74, .74), (e*.52, .72, 1.06), (e*.44, .70, 1.40), (e*.14, .70, 1.58)], [.12, .16, .13, .01], (-e, 0, .2), .05, hot='8CFF4A')
        vent(m, mirror([(.30, 1.205, -.44), (.62, 1.150, -.44), (.62, 1.150, -.04), (.30, 1.215, -.04)], e)[::-1])
        for i, (z, f) in enumerate(((.38, .74), (-.18, -.14), (-.66, -1.02))):
            roots(m, 'leg%d%d' % (i, e > 0), pi*((e > 0) ^ (i == 1)), [(e*.60, .84, z), (e*1.10, 1.02, z*1.1 + .02), (e*1.40, .50, f*.95), (e*1.62, 0, f*1.1)], [.15, .14, .10, .015])
    with m.on('face', frame=m.chest):
        for name, x, y, z, h in (('mid', 0, .50, -.70, 1.), ('left', -.72, -.10, -.56, .74), ('right', .72, -.10, -.56, .78)):
            m.joint(name, (x, y, z), 'face', sin=((0, 0, -3), (0, 0, 0)), idle=((0, 0, 4 if x >= 0 else -4), (0, 0, 0)), warn=((-10, 0, 0), (0, 0, 0)), strike=((22, 0, 0), (0, 0, 0)))
            with m.on(name, frame=m.chest @ move(x, y, z)):
                tube(m, [(0, -.50, 0), (0, .50*h, 0), (.02, 1.10*h, -.04)], [.20*h, .16*h, .09*h], TIMBER, 6, (0, 0, 1), metal=BARK)
                for t in (.10, .62):
                    tube(m, [(0, t*h - .05, 0), (0, t*h + .05, 0)], [.23*h]*2, ARMOUR, 6, (0, 0, 1))
                for e in (-1, 1):
                    branch(m, [(0, .56*h, 0), (e*.34*h, .92*h, -.04), (e*.66*h, 1.22*h, .0)], [.09*h, .06*h, .014], [(q, a if e > 0 else 180 - a, k*h) for q, a, k in ((.5, 110, 1.), (.75, -12, 1.), (.85, 96, 1.1), (1., 36, 1.4))], size=.36)
                branch(m, [(.02, 1.06*h, -.04), (.0, 1.30*h, -.06), (-.03, 1.56*h, -.08)], [.08*h, .05*h, .014], [(.4, 150, h), (.45, 26, h), (1., 92, 1.4*h)], size=.36)
        casing(m, [(-.98, -1.0), (.98, -1.0), (1.10, -.30), (.80, .16), (.80, .66), (.40, 1.02), (-.40, 1.02), (-.80, .66), (-.80, .16), (-1.10, -.30)], .56, .66, TIMBER)
        m.style = inlaid('C98B4C', 'F0BC7A', '7E5128', '3A2210', 'B6FF6A', BARK, (ARMOUR[0], LACQUER), .10, .018)
        m.carry(tree(0, .86, 1.18, .56, .31, False) + tree(-.84, -.86, .62, .62, .30, False) + tree(.84, -.86, .62, .62, .30, False), 2.05)
    return m


def crossbow():
    """弩, a bow that walks: the arms bend and the string comes back before the bolt leaves."""
    m = Trooper('弩', 1.44, .16, .42, tempo=7., stride=.18, step=.13)
    m.enamel = 'CC3E0A', 'FF8636', '5C1604'
    m.joint('body', (0, .5, 0), None, bob=((0, 0, 0), (0, .03, 0)), sin=((0, 0, 2), (0, 0, 0)), warn=((-3, 0, 0), (0, -.10, -.08)), strike=((-12, 0, 0), (0, .05, -.26)),
            hit=((-6, 0, 3), (0, 0, -.05)), fall=((24, 0, 40), (0, -.40, 0)))
    m.joint('face', (0, -.6, 0), None, bob=((0, 0, 0), (0, .03, 0)), sin=((0, 0, 1.5), (0, 0, 0)), warn=((-2, 0, 0), (0, -.10, -.06)), strike=((-8, 0, 0), (0, .04, -.24)), hit=((-6, 0, 3), (0, 0, -.04)))
    hull(m, [(-.92, .58, .22, .16, .14), (-.60, .60, .34, .22, .18), (.10, .60, .34, .20, .18), (.40, .56, .20, .13, .13)], ARMOUR)
    for e in (-1, 1):       # Rails for the bolt.
        m.limb((e*.13, .74, -.62), (e*.11, .66, 1.02), (.045,)*3, (.06,)*3, (STEEL, ARMOUR[0]), (0, 1, 0))
        vent(m, mirror([(.345, .52, .06), (.345, .52, -.44), (.345, .70, -.44), (.345, .70, .06)], e))
    m.limb((0, .58, .30), (0, .56, .96), (.16, .18, .12), (.12, .14, .10), ARMOUR, (0, 1, 0))
    for e in (-1, 1):
        name = 'bow%d' % (e > 0)
        m.joint(name, (e*.16, .62, .86), warn=((0, e*24, 0), (0, 0, 0)), strike=((0, e*-9, 0), (0, 0, 0)))
        with m.on(name):
            disc(m, (e*.20, .62, .86), (0, 1, 0), .15, .10, light=m.light)
            # Three leaves of spring steel, then the wheel of the string.
            q = [(e*.20, .62, .88), (e*.74, .66, 1.02), (e*1.30, .70, .84), (e*1.72, .72, .40)]
            m.limb(q[0], q[1], (.08, .10, .09), (.09, .11, .09), ARMOUR, (0, 0, 1))
            m.limb(q[1], q[2], (.09, .10, .08), (.08, .09, .07), (STEEL, ARMOUR[0]), (0, 0, 1))
            m.limb(q[2], q[3], (.08, .08, .05), (.06, .07, .04), (BRIGHT, STEEL), (0, 0, 1))
            m.limb((e*.34, .66, 1.02), (e*1.02, .70, 1.04), (.05, .06, .04), (.05, .05, .03), (BRIGHT, STEEL), (0, 0, 1))
            disc(m, (e*1.74, .72, .38), (0, 1, 0), .11, .05, light=m.light)
            piston(m, (e*.44, .56, .72), (e*1.02, .62, .90), .045)
    m.joint('nock', (0, .76, .30), warn=((0, 0, 0), (0, .02, -.46)), strike=((0, 0, 0), (0, 0, .10)))
    with m.on('nock'):
        m.limb((-.12, .76, .28), (.12, .76, .28), (.05,)*3, (.05,)*3, (STEEL, ARMOUR[0]), (0, 1, 0))
    for e in (-1, 1):
        far, near = 'bow%d' % (e > 0), 'nock'
        for up, side in ((1, 0), (0, 1)):
            a, b, w = np.array((e*1.70, .74, .36)), np.array((e*.06, .77, .28)), np.array((0, .018*up, .018*side))
            m.pinned([tuple(a - w), tuple(b - w), tuple(b + w), tuple(a + w)][::1], (far, near, near, far), CORE)
            m.pinned([tuple(a + w), tuple(b + w), tuple(b - w), tuple(a - w)], (far, near, near, far), CORE)
    for i, (z, f) in enumerate(((.22, .42), (-.66, -.94))):
        for e in (-1, 1):
            shank(m, 'leg%d%d' % (i, e > 0), pi*((e > 0) ^ (i > 0)), [(e*.30, .60, z), (e*.86, .74, z*1.2 + .02), (e*1.02, 0, f)], (.13, .14), (.13, .13), toes=((-30, 30), .28, .06))
    with m.on('face', frame=m.chest):
        casing(m, [(-.66, -.98), (.66, -.98), (.74, -.40), (.62, -.04), (.96, .14), (.98, .74), (.66, 1.0), (-.66, 1.0), (-.98, .74), (-.96, .14), (-.62, -.04), (-.74, -.40)], .56, .64, up=-.10)
        # The magazine: five bolts ready behind the character.
        box(m, (-.52, .86, -.52), (.52, 1.12, -.20), ARMOUR)
        for x in (-.40, -.20, 0., .20, .40):
            tube(m, [(x, 1.08, -.36), (x, 1.30, -.38)], [.045, .045], FRAME, 5, (0, 0, 1))
            tube(m, [(x, 1.28, -.38), (x, 1.36, -.385), (x, 1.60, -.41)], [.045, .085, .004], m.light, 4, (0, 0, 1), metal=0., glow=1.)
        for e in (-1, 1):
            disc(m, (e*.90, -.24, -.16), (1, 0, 0), .16, .09, light=m.light)
        m.carry([([(-.44, .90), (-.63, .40), (-.10, .08)], [.17]*3, []), ([(-.20, .64), (-.34, .32), (-.78, .06)], [.17, .17, .04], []),
                 ([(-.84, .59), (-.02, .59)], [.17]*2, []),
                 ([(.10, .78), (.72, .78), (.50, .38), (.02, .06)], [.17, .18, .17, .04], []), ([(.14, .58), (.42, .32), (.86, .06)], [.16, .18, .05], []),
                 ([(-.48, -.12), (.44, -.12), (.44, -.39), (-.42, -.39), (-.50, -.66), (.54, -.66), (.44, -.95), (.12, -.88)], [.16, .17, .16, .16, .16, .17, .16, .05], [])], 1.94)
    return m


def mortar():
    """砲, the siege gun: a tracked carriage that digs in its spades, a barrel that leaps back on its sledge."""
    m = Trooper('砲', 1.42, .04, .74, tempo=9., stride=.0, step=.0, flutter=.12)
    m.enamel = 'CC3E0A', 'FF8636', '5C1604'
    m.joint('body', (0, .4, -.4), None, sin=((1.5, 0, 1.5), (0, .02, 0)), warn=((-3, 0, 0), (0, -.07, 0)), strike=((-7, 0, 0), (0, .0, -.30)), hit=((-4, 0, 3), (0, 0, -.04)), fall=((0, 0, 50), (0, -.30, 0)))
    m.joint('face', (0, -.6, 0), None, sin=((.8, 0, 1.), (0, .02, 0)), warn=((-1, 0, 0), (0, -.07, 0)), strike=((-6, 0, 0), (0, .0, -.26)), hit=((-4, 0, 3), (0, 0, -.03)))
    hull(m, [(-1.10, .56, .52, .16, .18), (-.80, .60, .66, .24, .24), (.60, .60, .66, .24, .24), (1.02, .52, .50, .14, .16)], ARMOUR)
    for e in (-1, 1):
        # Tracks: a belt of plates around three wheels.
        belt = [(1.10, .34), (.92, .10), (.60, .03), (-.76, .03), (-1.08, .10), (-1.26, .36), (-1.12, .62), (-.80, .70), (.70, .70), (.98, .60)]
        x0, x1 = e*.70, e*1.10
        for i in range(len(belt)):
            (z, y), (w, v) = belt[i], belt[(i + 1) % len(belt)]
            cz, cy = -.08, .36
            for u in range(2 if abs(z - w) > .9 else 1):
                n = 2 if abs(z - w) > .9 else 1
                a, b = np.array((z, y))*(1 - u/n) + np.array((w, v))*u/n, np.array((z, y))*(1 - (u + 1)/n) + np.array((w, v))*(u + 1)/n
                q = [(x0, a[1], a[0]), (x1, a[1], a[0]), (x1, b[1], b[0]), (x0, b[1], b[0])]
                m.face(q if e > 0 else q[::-1], (IRON, LACQUER))
        side = [(x1, y, z) for z, y in belt]
        m.face(side if e < 0 else side[::-1], (IRON, LACQUER))
        for z, r in ((.72, .24), (-.08, .24), (-.88, .24)):
            disc(m, (e*1.10, .36, z), (1, 0, 0), r, .05, ARMOUR)
        box(m, (min(e*.62, e*1.16), .70, -1.02), (max(e*.62, e*1.16), .82, .92), (STEEL, ARMOUR[0]), .94)
        # Spades that bite into the board before it shoots.
        name = 'spade%d' % (e > 0)
        m.joint(name, (e*.44, .56, -1.06), warn=((-46, 0, 0), (0, 0, 0)))
        with m.on(name):
            m.limb((e*.44, .56, -1.06), (e*.44, .80, -1.62), (.08, .09, .08), (.08, .09, .08), ARMOUR, (0, 1, 0))
            m.plate(mirror([(.24, .66), (.64, .66), (.60, 1.04), (.28, 1.04)], e), -1.72, -1.62, .03, STEEL, (BRIGHT, EDGE))
    # The barrel on its sledge; the origin of its joint is the trunnion.
    m.limb((0, .80, -.20), (0, 1.30, -.42), (.40, .36, .30), (.30, .30, .26), ARMOUR, (0, 0, 1))
    m.joint('cradle', (0, 1.50, -.46), warn=((-34, 0, 0), (0, .16, 0)))
    m.joint('barrel', (0, 1.50, -.46), 'cradle', strike=((0, 0, 0), (0, -.50, -.10)))
    with m.on('cradle', frame=m.board @ move(0, 1.50, -.46) @ turn('x', 40)):
        for e in (-1, 1):
            disc(m, (e*.36, 0, 0), (1, 0, 0), .24, .07, light=m.light)
            m.limb((e*.33, -.20, -.02), (e*.33, .86, -.02), (.06, .07, .05), (.09, .10, .07), ARMOUR, (0, 0, 1))
            piston(m, (e*.33, -.30, .16), (e*.27, .72, .20), .06, .5)
    with m.on('barrel', frame=m.board @ move(0, 1.50, -.46) @ turn('x', 40)):
        up, at = (0, 1, 0), lambda *ys: [(0, y, 0) for y in ys]
        tube(m, at(-.46, -.34, .06), (.18, .32, .30), ARMOUR, 9, (0, 0, 1), up)
        tube(m, at(.06, .84), (.25, .23), m.enamel[:2][::-1], 9, (0, 0, 1), up, (False, False), .15, .12)
        for y in (.14, .42, .70):
            tube(m, at(y, y + .05), (.27, .27), m.light, 9, (0, 0, 1), up, metal=0., glow=1.)
            tube(m, at(y + .05, y + .13), (.30, .30), ARMOUR, 9, (0, 0, 1), up)
        tube(m, at(.84, 1.0, 1.18, 1.26, 1.26, .96), (.25, .29, .42, .42, .29, .22), ARMOUR, 9, (0, 0, 1), up, (False, False))
        m.face([(.23*cos(a), 1.0, -.23*sin(a)) for a in (k*2*pi/9 for k in range(9))], m.light, 0., 1.)
        m.face([(.11*cos(a), 1.01, -.11*sin(a)) for a in (k*2*pi/9 for k in range(9))], CORE, 0., 1.)
    with m.on('face', frame=m.chest):
        casing(m, [(-1.28, -.94), (1.30, -.94), (1.46, -.56), (1.44, .46), (1.22, .84), (.10, .84), (-.06, .98), (-1.24, .98), (-1.42, .70), (-1.46, -.56)], .52, .70, up=-.16)
        for e in (-1, 1):
            vent(m, mirror([(.30, .90, -.14), (1.10, .90, -.14), (1.06, .82, -.34), (.30, .82, -.34)], e)) if e > 0 else None
            disc(m, (e*1.52, -.10, -.20), (1, 0, 0), .20, .09, light=m.light)
        for i, (p, w, breaks) in enumerate((
                ([(-1.20, .78), (-.20, .78)], [.28, .30], [.5]), ([(-.70, .72), (-.86, .10), (-1.30, -.42)], [.26, .27, .06], []),
                ([(-.84, .10), (-.84, -.82)], [.24, .24], []), ([(-.94, .0), (-.28, .0), (-.28, -.82)], [.24, .26, .24], []), ([(-.84, -.74), (-.28, -.74)], [.24, .24], []),
                ([(.36, .90), (.24, .62), (.02, .36)], [.24, .26, .06], []),
                ([(.16, .62), (1.24, .62), (1.20, -.34), (.96, -.44)], [.27, .30, .28, .06], [.55]),
                ([(.18, .20), (.80, .20), (.80, -.30)], [.23, .25, .23], []), ([(.18, -.26), (.80, -.26)], [.22, .23], []),
                ([(.18, .30), (.18, -.82), (1.26, -.82), (1.32, -.48)], [.26, .28, .28, .06], [.55]))):
            m.stroke(p, w, breaks, .012 - .004*i)
        m.size = [2.6, 1.84]
    return m


ARMY = [husk, runner, reaper, metal, wood, water, fire, earth, blaze, grove, crossbow, ram, mortar]

if __name__ == '__main__':
    forge(ARMY, 'game/foes/army.glb')
