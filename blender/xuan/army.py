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
CHANNELS = ('sin', 'cos', 'bob', 'idle', 'warn', 'strike', 'hit', 'fall')


class Trooper(Machine):
    """ground: height of the Chassis above the board. lift and ahead: where the character sits, so that no part
    of the body gets in front of it."""

    def __init__(self, name, ground, lift=0., ahead=0., light=EMBER, **gait):
        super().__init__(name, ground, light)
        self.board, self.chest = move(0, -ground, 0), move(0, lift, ahead)
        self.gait = {'tempo': 8.5, 'stride': .15, 'step': .12, 'flutter': .10, **gait}
        self.names, self.joints = [], []
        self.style, self.rims = None, []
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
    m = Trooper('冲', 1.62, .12, .10, tempo=6., stride=.20, step=.13, flutter=.16)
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
            tall = 1.12 - .10*abs(i - 2)
            m.plate([(-.24, .05), (.24, .05), (.30, .50), (.29, tall - .16), (.16, tall), (-.16, tall), (-.29, tall - .16), (-.30, .50)], -.16, .08, .05, STEEL, (BRIGHT, EDGE))
            m.bar([(-.21, .28), (0, .48), (.21, .28)], [.055]*3, .06, .13, .016, m.enamel[0], m.enamel[1:], m.enamel[2], .15, .30)
            for x, y in ((-.18, .14), (.18, .14), (-.18, tall - .24), (.18, tall - .24)):
                tube(m, [(x, y, .07), (x, y, .125)], [.045, .03], (BRIGHT, EDGE), 5, (0, 1, 0))
            m.limb((0, .60, -.14), (0, .50, -.70), (.07, .07, .06), (.07, .07, .06), (IRON, LACQUER), (0, 1, 0))
        m.frame = m.board
        # The head of the ram: a capped beam on the middle slab.
        tube(m, [(0, .66, 1.20), (0, .65, 1.42), (0, .645, 1.52)], [.27, .27, .20], (BRIGHT, STEEL), 8, (0, 1, 0))
        tube(m, [(0, .655, 1.30), (0, .652, 1.36)], [.295, .295], m.light, 8, (0, 1, 0), metal=0., glow=1.)
        m.spike((0, .645, 1.48), (0, .62, 1.92), .15, (BRIGHT, STEEL))
        # Horns that roll in like those of a real ram.
        for e in (-1, 1):
            q = [(e*.34, .96, .98), (e*.78, 1.12, .82), (e*1.22, 1.08, .62), (e*1.48, .80, .66), (e*1.44, .50, .94), (e*1.20, .42, 1.24), (e*1.06, .56, 1.48)]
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
    ring = lambda k, z: [(x*k, .60 + y*k, z) for x, y in ((-.30, -.30), (.30, -.30), (.50, -.06), (.44, .30), (.22, .42), (-.22, .42), (-.44, .30), (-.50, -.06))]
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
        m.plate([(-1.02, -.74), (.02, -.58), (.14, -.86), (.58, -.86), (.70, -.56), (1.10, -.48), (1.20, .0), (1.14, .62), (.70, .72), (.58, .96), (.14, .96), (.0, .74), (-.90, .84), (-1.16, .54), (-1.14, -.46)], -.16, 0., .05, '1A1C21')
        hump(m, .84, .56, .46, .04)
        m.limb((0, -.40, -.24), (0, -1.05, -.36), (.20,)*3, (.20,)*3, FRAME)
        for e in (-1, 1):
            piston(m, (e*.34, -1.02, -.40), (e*.60, -.40, -.18), .07)
        m.carry([([(-1.02, .66), (-.70, .28)], [.30, .22], []), ([(-1.10, -.66), (-.86, -.42), (-.58, .02)], [.08, .24, .26], []),
                 ([(-.30, .50), (-.30, -.34)], [.27, .26], []), ([(-.42, .46), (1.02, .46), (1.02, -.34)], [.27, .29, .26], [.30]),
                 ([(-.30, -.24), (1.02, -.24)], [.25, .26], []), ([(.36, .95), (.36, -.95)], [.29, .33], [.64])], 1.92)
    return m


ARMY = [runner, ram, fire]

if __name__ == '__main__':
    forge(ARMY, 'game/foes/army.glb')
