"""The cinnabar army: every machine has the body of its character.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/army.py -- [output.glb]

One mesh and one material per kind, posed by game/foes/army.gdshader. A machine has two groups: the character
always faces the camera, the body below it stands on the board and turns to where it walks (+Z).
Units are metres, the origin is the pivot of the game's "Chassis".
Vertex data: colour = paint with baked shadow, UV = (material, glow), UV2 = (joint, how far the corner belongs
to a foot on the board; negative: how loose it is, for fire, leaves and rags).
Materials: up to 1 = how metallic, then BARK, STONE, WATER, FLAME.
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

BARK, STONE, WATER, FLAME = 2., 3., 4., 5.
STEEL, BRIGHT = '868B97', 'C3C8D2'
CHANNELS = ('sin', 'cos', 'bob', 'idle', 'warn', 'strike', 'hit', 'fall')


class Trooper(Machine):
    """ground: height of the Chassis above the board. lift and ahead: where the character sits, so that no part
    of the body gets in front of it."""

    def __init__(self, name, ground, lift=0., ahead=0., light=EMBER, **gait):
        super().__init__(name, ground, light)
        self.board, self.chest = move(0, -ground, 0), move(0, lift, ahead)
        self.gait = {'tempo': 8.5, 'stride': .15, 'step': .12, 'flutter': .10, **gait}
        self.names, self.joints = [], []
        self.style = None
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


def shank(m, name, phase, points, wide, thick, paint=((IRON, LACQUER), (EDGE, LACQUER)), claws=((-26, 0, 26), .26, .05), lamp=True, out=None):
    """A leg of any number of armoured bones on the board, the last point is the foot."""
    p = [np.array(q, float) for q in points]
    m.joint(name, p[0], 'body', phase)
    with m.on(name, stance(m, p[0]), m.board):
        for i, (a, b) in enumerate(zip(p, p[1:])):
            o = unit(out if out is not None else (p[1][0]*.8, .15, .8))
            w, t, last = wide[i], thick[i], i == len(p) - 2
            m.limb(a, b + (0, .07*last, 0), (w*.72, w, w*(.4 if last else .62)), (t*.8, t, t*(.4 if last else .6)), paint[min(i, len(paint) - 1)], o)
            if i:
                m.spike(a, a + unit(a - p[i-1])*w*1.9, w*.6, (EDGE, IRON))
            if lamp and i == 1:
                x = unit(np.cross(b - a, o))*w*.24
                q, r = a*.85 + b*.15 + o*t*.88, a*.4 + b*.6 + o*t*.90
                m.face([q - x, r - x*.3, r + x*.3, q + x], m.light, 0., 1.)
        ahead = unit((p[-1][0]*.25, 0, 1.))
        for a in claws[0]:
            m.spike(p[-1] + (0, .09, 0), p[-1] + (turn('y', a)[:3, :3] @ ahead)*claws[1], claws[2], (BRIGHT, STEEL))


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
    """A stroke like a forged blade: pale bevels around cinnabar."""
    m.bar(p, h + .035, base - .04, base + .07, .03, LACQUER, (BRIGHT, STEEL), LACQUER, .8)
    m.bar(p, h*.92, base + .03, base + .145, h.max()*.62, m.enamel[1], (m.enamel[1], m.enamel[0]), m.enamel[2], .15, .16)
    q, w = piece(p, h, .05, .95)
    m.bar(q, w*0 + .016, base + .10, base + .156, .004, m.light, m.light, m.light, 0., 1.)


# ------------------------------------------------------------ machines

def runner():
    """刀, the blade runner: a mantis of sabres. It draws both arms back and lets them fall forward."""
    m = Trooper('刀', .80, .20, .46, tempo=13., stride=.34, step=.24)
    m.joint('body', (0, .9, -.1), None, bob=((3, 0, 0), (0, .05, 0)), warn=((-12, 0, 0), (0, -.22, -.16)), strike=((26, 0, 0), (0, -.14, .20)),
            hit=((-16, 0, 0), (0, 0, -.08)), fall=((78, 0, 14), (0, -.62, .30)))
    m.joint('face', (0, 0, 0), None, bob=((2, 0, 0), (0, .05, 0)), warn=((-6, 0, 0), (0, -.18, -.12)), strike=((9, 0, 0), (0, -.08, .20)), hit=((-9, 0, 5), (0, 0, -.06)))
    # The body rises from the hips to broad shoulders and leans into the run.
    m.loft([[(x*w, y + dy, z + dz) for x, dy, dz in ((-.55, -.02, .16), (.55, -.02, .16), (1, 0, .02), (.75, .03, -.15), (-.75, .03, -.15), (-1, 0, .02))]
            for y, z, w in ((.74, -.24, .15), (.92, -.24, .25), (1.18, -.14, .24), (1.46, .0, .42), (1.66, .04, .36), (1.74, .05, .16))], (IRON, LACQUER))
    for y, z in ((1.02, -.40), (1.24, -.30), (1.46, -.16)):
        m.spike((0, y, z + .04), (0, y + .20, z - .24), .07, (BRIGHT, STEEL))
    m.joint('tail', (0, .92, -.40), sin=((0, 14, 0), (0, 0, 0)), warn=((-24, 0, 0), (0, 0, 0)), strike=((18, 0, 0), (0, 0, 0)))
    with m.on('tail'):
        blade(m, [(0, .92, -.38), (0, .96, -.70), (0, 1.12, -1.02), (0, 1.44, -1.28)], [.15, .21, .19, .01], (0, -1, -.3), .04)
    # Low between the shoulders: a visor under a crest that is a blade itself.
    m.joint('head', (0, 1.70, .10), cos=((3, 0, 0), (0, 0, 0)), warn=((14, 0, 0), (0, -.04, .03)), strike=((-18, 0, 0), (0, 0, .10)), hit=((-20, 14, 0), (0, 0, 0)))
    with m.on('head'):
        hull(m, [(-.12, 1.84, .15, .10, .14), (.08, 1.87, .22, .15, .16), (.34, 1.83, .19, .11, .14), (.64, 1.72, .045, .04, .06)], (STEEL, IRON))
        for e in (-1, 1):
            m.face([(e*.055, 1.775, .600), (e*.205, 1.905, .335), (e*.215, 1.815, .335)][::e], CORE, 0., 1.)
            m.spike((e*.18, 1.92, .02), (e*.42, 2.12, -.22), .06, (EDGE, IRON))
        blade(m, [(0, 1.92, .46), (0, 2.12, .22), (0, 2.32, -.12), (0, 2.42, -.56)], [.03, .19, .25, .01], (0, 1, .25), .035)
    for e in (-1, 1):
        name = 'arm%d' % (e > 0)
        m.joint(name, (e*.40, 1.56, .02), sin=((e*9, 0, 0), (0, 0, 0)), warn=((-34, 0, e*-30), (0, .06, 0)), strike=((122, e*-14, e*10), (0, 0, .16)), hit=((-24, 0, 0), (0, 0, 0)),
                fall=((60, 0, e*-50), (0, 0, 0)))
        with m.on(name):
            m.limb((e*.32, 1.52, .02), (e*.90, 1.62, -.14), (.12, .15, .10), (.12, .14, .10), (IRON, LACQUER))
            m.loft([[(e*x*k + e*.05*(1 - k), 1.62 + (y - 1.62)*k, z) for x, y in ((.36, 1.50), (.74, 1.56), (.82, 1.70), (.66, 1.92), (.38, 1.84))][::e] for k, z in ((.8, -.24), (1., -.10), (1., .10), (.74, .19))], (EDGE, IRON))
            tube(m, [(e*.88, 1.54, -.10), (e*.98, 1.70, -.18)], [.12, .14], (EDGE, IRON), 6)
            tube(m, [(e*.932, 1.624, -.142), (e*.952, 1.656, -.158)], [.155, .155], m.light, 6, metal=0., glow=1.)
            blade(m, [(e*.96, 1.62, -.08), (e*1.13, 1.94, -.36), (e*1.24, 2.30, -.66), (e*1.24, 2.62, -1.04)], [.20, .29, .33, .01], (e*.45, -.10, 1.), .045)
    for e in (-1, 1):
        shank(m, 'leg%d' % (e > 0), 0. if e > 0 else pi, [(e*.22, .88, -.24), (e*.52, .70, .20), (e*.50, .32, -.26), (e*.54, 0, .06)], (.16, .13, .08), (.16, .13, .07), claws=((-20, 20), .36, .055))
    with m.on('face', frame=m.chest @ turn('x', -4)):
        m.plate([(-.20, -.52), (.10, -.64), (.34, -.50), (.42, .18), (.40, .56), (-.42, .56), (-.46, .34), (-.22, .02)], -.16, 0., .04)
        hump(m, .32, .40, .40, .06)
        m.style = steeled
        m.carry([([(-1.02, .98), (.92, .98), (.72, -1.02), (.16, -.76)], [.40, .48, .46, .04], []),
                 ([(-.06, .90), (-.30, -.20), (-1.16, -1.14)], [.42, .44, .06], [])], 1.47)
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
    # The fire is highest at the back of the bowl.
    for a, r, h, w, lean in ((0, .02, 1.56, .27, -.10), (70, .30, 1.10, .21, .10), (145, .32, 1.34, .23, .16), (215, .32, 1.24, .22, .16), (290, .30, 1.14, .21, .10), (0, .34, .86, .17, .14), (180, .40, .98, .19, .24)):
        with m.on('body', frame=m.board @ turn('y', a)):
            tongue(m, (0, .98, r), h, w, (.10*sin(a), lean), tint=('FF9A2C', 'FF6410', 'D82C06'))
    for i, (x, z) in enumerate(((.66, .46), (.66, -.50), (-.66, -.50), (-.66, .46))):
        shank(m, 'leg%d' % i, pi*(i % 2), [(x*.62, .62, z*.62), (x*1.42, .86, z*1.30), (x*1.55, 0, z*1.7)], (.11, .13), (.11, .12), claws=((-30, 30), .24, .055))
    with m.on('face', frame=m.chest):
        m.plate([(-.34, -.62), (.34, -.62), (.62, -.24), (.60, .30), (.24, .70), (-.24, .70), (-.60, .30), (-.62, -.24)], -.16, -.02, .05)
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
    hull(m, [(-.98, .62, .40, .30, .26), (-.60, .64, .50, .36, .30), (.30, .66, .56, .42, .30), (.86, .62, .46, .34, .28)])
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
            tube(m, q, [.17, .21, .20, .17, .13, .09, .01], BONE, 6, (0, 0, 1))
            for i in (1, 2, 3):
                c, w = np.array(q[i])*.6 + np.array(q[i + 1])*.4, unit(np.array(q[i + 1]) - q[i])
                tube(m, [c - w*.03, c + w*.03], [(.225, .205, .175)[i - 1]]*2, (EDGE, LACQUER), 6, (0, 0, 1), w)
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
            shank(m, 'leg%d%d' % (i, e > 0), pi*((e > 0) ^ (i > 0)), [(e*.46, .62, z), (e*1.02, .74, z*1.1), (e*1.08, 0, f)], (.20, .20), (.20, .19), claws=((-34, 0, 34), .30, .09), lamp=False)
    with m.on('face', frame=m.chest):
        m.plate([(-1.02, -.74), (.02, -.58), (.14, -.86), (.58, -.86), (.70, -.56), (1.10, -.48), (1.20, .0), (1.14, .62), (.70, .72), (.58, .96), (.14, .96), (.0, .74), (-.90, .84), (-1.16, .54), (-1.14, -.46)], -.20, 0., .05)
        hump(m, .90, .60, .52, .04)
        m.limb((0, -.40, -.24), (0, -1.05, -.30), (.34, .30, .34), (.24, .22, .24), (IRON, LACQUER))
        m.carry([([(-1.02, .66), (-.70, .28)], [.30, .22], []), ([(-1.10, -.66), (-.86, -.42), (-.58, .02)], [.08, .24, .26], []),
                 ([(-.30, .50), (-.30, -.34)], [.27, .26], []), ([(-.42, .46), (1.02, .46), (1.02, -.34)], [.27, .29, .26], [.30]),
                 ([(-.30, -.24), (1.02, -.24)], [.25, .26], []), ([(.36, .95), (.36, -.95)], [.29, .33], [.64])], 1.92)
    return m


ARMY = [runner, ram, fire]

if __name__ == '__main__':
    forge(ARMY, 'game/foes/army.glb')
