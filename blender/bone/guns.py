"""The siege beasts of the enemy: 冲 the ram, 弩 the crossbow, 砲 the mortar, and what they shoot.

    $S/blender-slots.sh blender/bone/build.sh guns.py [冲 弩 砲] [draft]
"""
import sys
from contextlib import contextmanager
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *  # noqa: E402

DIAMOND = np.array([(-1, 0), (0, 1), (1, 0), (0, -1)])


class Beast(Trooper):
    """The character lies on a plane that leans back by `lean` degrees; `q` puts a point on it. `base` lifts it until
    its lowest stroke stands on the board. What is added inside `on` hangs on that joint."""

    def __init__(self, name, character, lean, ahead, base, **gait):
        super().__init__(name, character, **gait)
        a = radians(lean)
        self.up, self.face, self.start = np.array((0, cos(a), -sin(a))), np.array((0, sin(a), cos(a))), np.array((0, base, ahead))
        self.hook = dict(joint='body')
        self.marks = {}     # places that the game has to know
        self.count = -1     # the number of the stroke, by which the strokes fly in and break

    @contextmanager
    def on(self, joint=None, **more):
        kept, self.hook = self.hook, {**self.hook, **({'joint': joint} if joint else {}), **more}
        yield self
        self.hook = kept

    def put(self, soup, matrix=None):
        self.add(soup, matrix=matrix, **self.hook)

    def strokes(self):
        return np.array([self.whole.v[i] for f, u in zip(self.whole.f, self.whole.uv2) if u[0][1] < 9.5 for i in f])

    def scale(self, k):
        for soup in (self.whole, self.minor):
            soup.v = [tuple(np.array(p)*k) for p in soup.v]
            soup.size = [(a*k, b*k, c) for a, b, c in soup.size]
        for joint in self.joints:
            joint['at'] = [v*k for v in joint['at']]
            joint['poses'] = {c: p[:3] + [v*k for v in p[3:]] for c, p in joint['poses'].items()}
        for name, at in self.marks.items():
            print('GLB', self.name, name, 'is at', (at*k).round(2))
        return self

    def q(self, u, v, lift=0.):
        return self.start + np.array((u, 0, 0)) + self.up*v + self.face*lift

    def bar(self, path, w, d, keys=((0, .72), (.3, 1.), (1, .72)), thick=None, low=0, rich=False, new=True, dress=0., world=False, **more):
        """A stroke, or with new=False the rest of it. The path is on the plane, or anywhere with `world`. `low` puts the
        ridge to one side, `rich` is two layers of armour, `dress` see lacquer.gdshaderinc."""
        self.count += new
        thick = thick or tuple((k, .75 if k in (0, 1) else 1.) for k, _ in keys)
        q = dict(front=self.face, section=tier() if rich else low_tier(low) if low else lean_tier(), sink=0, stations=2, fine=1, tips=(.15, .2), caps=(FLANK, FLANK), skew=(0, 0), bevel=.018, phase=self.count + dress)
        q.update(more)
        self.put(plate(path if world else [self.q(*p) for p in path], w, d, keys=keys, thick=thick, **q))

    def limb(self, rows, sides=6, count=7, mats=(SECOND, FLANK), front=(0, .4, 1)):
        """A leg, a horn or a claw: rows of x, y, z, half width, depth."""
        ring = (np.array([(cos(t), sin(t)) for t in np.linspace(0, tau, sides, endpoint=False)]), [mats[0]]*(sides//2) + [mats[-1]]*(sides - sides//2), [False]*sides)
        self.put(sweep(rows, ring, front, count, phase=PART))

    def rod(self, a, b, r, mat=STEEL, to=None):
        """A straight bar with four sides."""
        self.put(sweep([(*a, r, r), (*((np.array(a) + b)/2), r, r), (*b, to or r, to or r)], (DIAMOND, [mat]*4, [True]*4), (0, .1, 1) if abs(unit(np.subtract(b, a))[2]) < .9 else (0, 1, 0), 2, caps=(mat, mat), phase=PART))

    def eyes(self, x, v, lift, far=.54, near=.17, rise=.14, w=.055):
        for e in (-1, 1):
            self.put(lamp(self.q(x + near*e, v, lift), self.q(x + far*e, v + rise, lift - .08), w, .05, self.face, fine=5, phase=self.count))

    def round(self, profile, mats, at, axis, sides=12, up=(0, 1, 0)):
        """A turned part: profile of (radius, way along the axis)."""
        z = unit(axis)
        x = unit(np.cross(up if abs(np.dot(z, up)) < .9 else (0, 0, 1), z))
        self.put(turn(profile, mats, [True]*len(profile), sides, PART), place(at, x=x, y=np.cross(z, x), z=z))

    def drum(self, at, axis, r, half, sides=9, light=LIGHT):
        """A joint: dark steel with a ring of light."""
        self.round([(.02, half), (r*.85, half), (r, half*.75), (r, half*.2), (r, -half*.2), (r, -half*.75), (r*.85, -half), (.02, -half)],
                   [STEEL, CUT, STEEL, light, STEEL, CUT, STEEL, STEEL], at, axis, sides)


def ram(base):
    """冲: 中 is the skull of a bull and the beam that runs through it, 冫 are two engines that throw it forward."""
    m = Beast('冲', (2.2, 1.7), 24, .55, base, tempo=6., stride=.22, step=.13, flutter=.16, glance=.38)
    m.joint('body', (0, .5, -.6), None, bob=((1.5, 0, 0), (0, .03, 0)), sin=((0, 0, 2.5), (0, 0, 0)), warn=((-13, 0, 0), (0, -.02, -.30)), strike=((9, 0, 0), (0, .02, .22)),
            hit=((-4, 0, 3), (0, 0, -.06)), fall=((14, 0, 38), (0, -.30, 0)))
    # 冫: from the front two strokes, from the side two long tubes with fire behind.
    engines = (m.q(-.86, 1.45, -.46), .15), (m.q(-.89, .50, -.36), .16)
    m.bar([(-1.06, 1.70, -.20), (-.86, 1.46, .0), (-.56, 1.16, .06)], .165, .72, ((0, .26), (.45, 1.), (1, .58)), ((0, .5), (.45, 1.), (1, .7)), rich=True)
    m.bar([(-1.14, .20, .12), (-.88, .50, .12), (-.46, 1.0, .0)], .175, .72, ((0, .74), (.35, 1.), (1, .04)), ((0, .7), (.35, 1.), (1, .3)), rich=True)
    for i, (at, r) in enumerate(engines):
        with m.on(fine=True):
            m.round([(r*.7, .16), (r*.8, .0), (r*1.15, -.16), (r*.95, -.17), (r*.55, -.02), (.02, -.02)], [STEEL, SECOND, CUT, LIGHT, CORE, STEEL], at, (0, .12, 1), 9)
        # The fire lies in the tube and comes out in the charge.
        m.joint('jet%d' % i, at, warn=((0, 0, 0), (0, -.02, -.16)), strike=((0, 0, 0), (0, -.06, -.72)))
        with m.on('jet%d' % i, foot=lambda p, z=at[2]: -.5*(p[2] < z - .1)):
            m.put(sweep([(*(at + (0, .01, .40)), r*.4, r*.4), (*(at + (0, .03, .16)), r*.75, r*.75), (*(at + (0, 0, -.14)), .01, .01)], (DIAMOND, [CORE]*4, [False]*4), (0, 1, 0), 3, caps=(CORE, CORE), phase=PART))
    with m.on(fine=True):
        m.drum(m.q(-.52, 1.20, -.14), (1, 0, 0), .12, .16)
        m.drum(m.q(-.52, .74, -.12), (1, 0, 0), .12, .18)
    # 口: brow, cheeks and jaw of the skull.
    m.bar([(-.30, 1.34, .04), (-.29, .95, .14), (-.22, .54, .06)], .165, .95, ((0, .80), (.4, 1.), (1, .66)), ((0, .8), (.4, 1.), (1, .5)), rich=True)
    m.bar([(-.38, 1.40, .0), (.30, 1.44, .12), (1.0, 1.40, .0)], .175, .64, ((0, .80), (.5, .92), (1, .90)), low=1)
    m.eyes(.31, 1.36, .40)
    m.bar([(.94, 1.38, .04), (.94, .95, .14), (.86, .50, .06)], .175, .95, ((0, .80), (.4, 1.), (1, .66)), ((0, .8), (.4, 1.), (1, .5)), rich=True, new=False)
    m.bar([(-.22, .62, .04), (.30, .60, .08), (.86, .62, .04)], .135, .50, ((0, .95), (.5, .8), (1, .95)), low=1)
    # The beam: a crest behind, the shaft, and the head of the ram, that shoots out on its rod.
    m.bar([(.31, 1.98, -.34), (.31, 1.66, .04), (.31, 1.30, .22)], .175, .66, ((0, .06), (.6, 1.), (1, .88)), ((0, .2), (.6, 1.), (1, .9)), rich=True)
    m.bar([(.31, 1.27, .22), (.31, .90, .27), (.31, .48, .31)], .155, .60, ((0, .92), (.5, .86), (1, 1.)), rich=True, new=False)
    neck, nose = m.q(.31, .55, .26), np.array((.31, .29, 1.24))
    way = unit(nose - neck)
    m.joint('ram', neck, warn=((0, 0, 0), tuple(way*-.12)), strike=((-8, 0, 0), (0, .10, .50)))
    with m.on('ram'):
        m.round([(.12, -.50), (.12, .26), (.02, .26), (.02, -.50)], [CUT, STEEL, STEEL, STEEL], neck, way, 8)
        m.round([(.15, .10), (.21, .12), (.21, .20), (.15, .22)], [STEEL, LIGHT, STEEL, STEEL], neck, way, 9)
        a = neck + way*.20
        m.bar([a, a + way*.30, nose], .30, .60, ((0, .58), (.5, 1.), (1, .42)), ((0, .7), (.5, 1.), (1, .55)), rich=True, new=False, dress=.25, world=True, front=unit((0, .80, .60)), sink=.04, tips=(.1, .35), caps=(FLANK, CUT))
    # Haunches of a bull behind the skull.
    for x, name in ((-.24, 'left'), (.86, 'right')):
        o = 1 if x > .3 else -1
        m.joint(name, (x, .95, -.3), 'body', pi*(o > 0))
        with m.on(name, foot=m.stance(.9)):
            m.limb([(x, .90, -.10, .20, .24), (x + .08*o, 1.12, -.52, .24, .30), (x + .08*o, .74, -.96, .13, .17), (x + .06*o, .30, -.78, .09, .10), (x + .06*o, .07, -.62, .13, .17)], 7)
    return m


def crossbow(base):
    """弩: 弓 is the bow, three limbs in one, with steel horns and a string. 奴 crouches on the stock and draws."""
    m = Beast('弩', (1.8, 1.72), 24, .42, base, tempo=7., stride=.18, step=.13, glance=.38)
    m.joint('body', (0, .4, -.2), None, bob=((0, 0, 0), (0, .03, 0)), sin=((0, 0, 2), (0, 0, 0)), warn=((-4, 0, 0), (0, -.03, -.06)), strike=((-10, 0, 0), (0, .03, -.20)),
            hit=((-6, 0, 3), (0, 0, -.05)), fall=((24, 0, 30), (0, -.30, 0)))
    # The bolt flies just above the middle of the bow.
    y, z = m.q(0, .94, .17)[1], m.q(0, .80, .17)[2]
    tip = lambda e: np.array((1.16*e, y - .01, z - .40))
    nock = np.array((0, y, z - .52))
    m.joint('archer', (0, y + .05, z - .30), warn=((-11, 0, 0), (0, 0, -.05)), strike=((12, 0, 0), (0, 0, .05)))
    m.joint('hold', m.q(-.2, 1.6, .1), 'archer', warn=((-14, 12, 0), (0, 0, 0)), strike=((10, 0, 0), (0, 0, 0)))
    m.joint('pull', m.q(.2, 1.6, .1), 'archer', warn=((-14, -12, 0), (0, 0, 0)), strike=((10, 0, 0), (0, 0, 0)))
    for e, side in ((-1, 'left'), (1, 'right')):
        m.joint('bow_' + side, (.12*e, .6, z - .1), warn=((0, 10*e, 0), (0, 0, 0)), strike=((0, -7*e, 0), (0, 0, 0)))
        m.joint('horn_' + side, m.q(.70*e, .80, -.16), 'bow_' + side, warn=((0, 28*e, 0), (0, 0, 0)), strike=((0, -16*e, 0), (0, 0, 0)))
    m.joint('nock', nock, warn=((0, 0, 0), (0, 0, -.46)), strike=((0, 0, 0), (0, 0, .14)))
    # 奴: 女 and 又, two pairs of claws.
    with m.on('archer'):
        m.bar([(-.46, 1.94, -.04), (-.58, 1.70, .10), (-.72, 1.44, .10)], .110, .60, ((0, .40), (.5, 1.), (1, .95)))
        m.bar([(-.73, 1.49, .10), (-.44, 1.24, .12), (-.10, 1.06, .02)], .112, .58, ((0, .85), (.5, 1.), (1, .55)), new=False)
        with m.on('hold'):
            m.bar([(-.12, 1.78, .10), (-.36, 1.34, .22), (-.90, 1.04, .10)], .110, .56, ((0, .75), (.4, 1.), (1, .04)))
        m.bar([(-1.02, 1.62, -.06), (-.50, 1.65, .20), (.01, 1.67, .06)], .098, .54, ((0, .45), (.5, 1.), (1, .7)), low=1)
        m.bar([(.12, 1.84, .02), (.52, 1.86, .12), (.92, 1.86, .02)], .108, .58, ((0, .55), (.5, 1.), (1, .9)), low=1)
        m.bar([(.90, 1.90, .02), (.62, 1.40, .14), (.08, 1.04, .02)], .114, .58, ((0, .75), (.4, 1.), (1, .30)), new=False)
        with m.on('pull'):
            m.bar([(.16, 1.68, .08), (.48, 1.34, .26), (.96, 1.04, .10)], .118, .56, ((0, .30), (.6, 1.), (1, .05)))
        # The yoke between the stock and the crossings of the claws.
        for e in (-1, 1):
            m.rod((.05*e, y + .02, z - .34), m.q(.43*e, 1.36, -.12), .10, FLANK, .08)
    # 弓: every limb is bent, its middle to the front.
    half = lambda p: 'body' if abs(p[0]) < .10 else 'bow_left' if p[0] < 0 else 'bow_right'
    bow = lambda l, r, v, b: [(l, v + .02, -.20 + b), (l*.55, v, .06 + b), (0, v - .01, .17 + b), (r*.55, v, .06 + b), (r, v + .02, -.18 + b)]
    keys = lambda a, b: ((0, a), (.25, .95), (.5, 1.), (.75, .95), (1, b))
    with m.on(half):
        m.bar(bow(-.80, .76, .80, .0), .104, .56, keys(.6, .85), low=1)
        m.eyes(0, .74, .43, .47, .15, .10, .038)
        m.bar([(.77, .87, -.18), (.80, .66, -.08), (.76, .43, -.12)], .115, .56, ((0, .7), (.5, 1.), (1, .7)), new=False)
        m.bar(bow(-.72, .76, .48, .02), .104, .54, keys(.85, .85), low=1)
        m.bar([(-.72, .55, -.14), (-.79, .35, -.04), (-.78, .12, -.10)], .115, .56, ((0, .7), (.5, 1.), (1, .7)))
        m.bar(bow(-.80, .80, .16, .04), .106, .56, keys(.85, .85), low=1, new=False)
        m.bar([(.81, .23, -.10), (.77, .0, .02), (.44, -.16, .12)], .115, .50, ((0, .7), (.5, 1.), (1, .08)), new=False)
    for e, side in ((-1, 'left'), (1, 'right')):
        with m.on('horn_' + side):
            m.limb([(*m.q(.62*e, .82, -.12), .09, .11), (.94*e, y - .10, z - .32, .085, .10), (*tip(e), .05, .07), (1.30*e, y + .04, z - .28, .008, .02)], 6, 6, (CUT, STEEL), front=(0, 1, 0))
        # The string hangs on the horn at one end and on the nock at the other.
        with m.on(lambda p, s=side: 'nock' if abs(p[0]) < .3 else 'horn_' + s):
            m.rod(tip(e) + (0, .02, -.03), nock, .020, LIGHT)
    # The stock with the groove of the bolt.
    m.put(sweep([(0, y - .13, z - 1.12, .11, .10), (0, y - .12, z - .55, .13, .11), (0, y - .10, z - .04, .08, .06)], (np.array([(-1, -.6), (-.6, 1), (.6, 1), (1, -.6)]), [FLANK, SECOND, FLANK, FLANK], [True]*4), (0, 1, 0), 3, caps=(FLANK, FLANK), phase=PART))
    with m.on('nock'):
        m.rod(nock + (-.10, 0, 0), nock + (.10, 0, 0), .05, SECOND)
    for e, name in ((-1, 'left'), (1, 'right')):
        m.joint(name, (.30*e, .66, -.2), 'body', pi*(e > 0))
        with m.on(name, foot=m.stance(.7)):
            m.limb([(.26*e, .66, -.05, .13, .16), (.58*e, .90, -.50, .14, .18), (.70*e, .46, -.86, .085, .11), (.72*e, .0, -.70, .015, .02)], 6)
    m.marks['the bolt'] = nock + (0, .0, .62)
    return m


def mortar(base):
    """砲: 石 is the block that holds it down, its slanting stroke the trail; 包 is the turret around the barrel."""
    m = Beast('砲', (2.5, 1.62), 24, .50, base, tempo=5., stride=.0, step=.0, glance=.5)
    m.joint('body', (0, .4, -.4), None, sin=((2.5, 0, 1.), (0, 0, .05)), cos=((0, 0, 0), (0, .02, 0)), warn=((-3, 0, 0), (0, -.03, -.03)), strike=((-6, 0, 0), (0, .0, -.24)),
            hit=((-4, 0, 3), (0, 0, -.05)), fall=((10, 0, 26), (0, -.26, 0)))
    # 石
    m.bar([(-1.14, 1.58, -.06), (-.68, 1.60, .10), (-.20, 1.62, .0)], .120, .60, ((0, .55), (.5, 1.), (1, .85)), low=1)
    # The trail reaches the board far behind and stays there when the shot throws the gun back.
    with m.on(foot=lambda p: float(np.clip((.55 - p[1])/.5, 0, 1))):
        m.bar([(-.62, 1.60, .02), (-.78, 1.10, -.02), (-1.22, .54, -1.10)], .135, .52, ((0, .80), (.4, 1.), (1, .16)), ((0, .8), (.4, 1.), (1, .4)))
    m.bar([(-.78, .94, .04), (-.79, .50, .12), (-.76, .02, .06)], .125, .85, ((0, .72), (.5, 1.), (1, .9)), rich=True)
    m.bar([(-.72, .90, .04), (-.46, .92, .10), (-.16, .90, .04)], .115, .66, ((0, .9), (.5, .9), (1, .95)), low=1)
    m.bar([(-.18, .94, .04), (-.17, .50, .12), (-.20, .02, .06)], .125, .85, ((0, .80), (.5, 1.), (1, .9)), rich=True, new=False)
    m.bar([(-.74, .14, .06), (-.46, .12, .10), (-.20, .14, .06)], .115, .66, ((0, .95), (.5, .85), (1, .95)), low=1, new=False)
    # 包
    m.bar([(.40, 1.94, -.14), (.24, 1.60, .08), (-.06, 1.24, .04)], .125, .52, ((0, .45), (.45, 1.), (1, .05)))
    m.bar([(.20, 1.52, .02), (.70, 1.54, .12), (1.20, 1.52, .0)], .130, .70, ((0, .7), (.5, 1.), (1, .95)), low=1)
    m.eyes(.72, 1.48, .40, .40, .12, .11, .042)
    m.bar([(1.17, 1.56, .0), (1.20, 1.02, .14), (1.10, .52, .08)], .135, .80, ((0, .75), (.4, 1.), (1, .70)), rich=True, new=False)
    m.bar([(1.12, .60, .08), (1.00, .50, .14), (.82, .47, .18)], .09, .44, ((0, .9), (.5, .8), (1, .06)), new=False)
    m.bar([(.18, 1.16, .02), (.52, 1.18, .08), (.88, 1.16, .02)], .100, .50, ((0, .8), (.5, .95), (1, .95)), low=1)
    m.bar([(.86, 1.20, .02), (.87, .90, .08), (.84, .60, .02)], .100, .50, ((0, .75), (.5, 1.), (1, .8)), new=False)
    m.bar([(.20, .64, .02), (.52, .62, .08), (.84, .64, .02)], .095, .50, ((0, .9), (.5, .9), (1, .9)), low=1)
    m.bar([(.19, 1.24, .02), (.16, .66, .12), (.19, .08, .06)], .130, .80, ((0, .66), (.5, 1.), (1, .85)), rich=True)
    m.bar([(.12, .13, .08), (.70, .11, .14), (1.28, .15, .08)], .130, .70, ((0, .85), (.5, 1.), (1, .9)), low=1, new=False)
    m.bar([(1.28, .08, .08), (1.35, .28, .10), (1.35, .54, .02)], .10, .46, ((0, .9), (.4, .95), (1, .05)), new=False)
    # The barrel comes through the inner frame of 包. It rises before the shot and leaps back.
    rest, rise, r = radians(36), 34, .21
    way, at = np.array((0, sin(rest), cos(rest))), m.q(.52, .90, -.34)
    m.joint('cradle', at, warn=((-rise, 0, 0), (0, .10, 0)))
    m.joint('barrel', at, 'cradle', strike=((0, 0, 0), tuple(way*-.34)))
    with m.on('barrel'):
        m.round([(.02, -.40), (r*.8, -.36), (r*1.2, -.12), (r*1.2, .10), (r, .14), (r*.94, .60), (r*1.14, .62), (r*1.14, .70), (r*.94, .72), (r*.94, .82), (r*1.26, .86), (r*1.30, 1.08), (r*1.12, 1.14), (r*.84, 1.14), (r*.78, .70), (r*.40, .66), (.02, .66)],
                [STEEL, SECOND, SECOND, CUT, LACQUER, STEEL, LIGHT, STEEL, LACQUER, STEEL, LACQUER, CUT, CUT, STEEL, STEEL, CORE, CORE], at, way, 14, (1, 0, 0))
    with m.on('cradle', fine=True):
        m.drum(at, (1, 0, 0), .15, .42)
    up = rest + radians(rise)
    m.marks['the raised muzzle'] = at + (0, .10, 0) + np.array((0, sin(up), cos(up)))*1.14
    for e, name in ((-1, 'left'), (1, 'right')):
        axis, r = np.array((e, 0, 0.)), .46
        hub = np.array((.06 + .66*e, r, -.62))
        m.joint(name, hub, sin=((14, 0, 0), (0, 0, 0)))
        with m.on(name):
            m.round([(r, -.09), (r, .09), (r*.84, .11), (r*.78, .0), (r*.84, -.11)], [RUBBER, CUT, SECOND, LIGHT, STEEL], hub, axis, 16)
            for i in range(3):
                a = pi*i/3
                d = np.array((0, cos(a), sin(a)))*r*.84
                m.put(sweep([(*(hub - d), .055, .05), (*(hub + d), .055, .05)], (DIAMOND, [SECOND]*4, [True]*4), axis, 2, phase=PART))
            with m.on(fine=True):
                m.drum(hub, axis, .13, .13, 8)
    return m


def shots():
    """What they shoot. The bolt points along +Z, its middle in the origin; the shell flies along +Y; the plume are the
    splinters that an impact throws up from the origin."""
    m = Machine()
    s = m.node('bolt')
    square = (DIAMOND, [LIGHT]*4, [True]*4)
    s.merge(sweep([(0, 0, -.70, .02, .02), (0, 0, -.30, .055, .055), (0, 0, .30, .05, .05)], square, (0, 1, 0), 3, phase=PART))
    s.merge(plate([(0, 0, .24), (0, 0, .42), (0, 0, .92)], .20, .15, (0, 1, 0), ((0, .35), (.30, 1.), (1, .02)), ((0, .7), (.30, 1.), (1, .05)), section=lean_tier(), sink=0, stations=2, fine=1, tips=(0, .3), skew=(0, 0), bevel=.012, phase=.25))
    s.merge(sweep([(0, .09, .34, .02, .02), (0, .10, .50, .05, .03), (0, .03, .84, .004, .004)], (DIAMOND, [CORE]*4, [True]*4), (0, 1, 0), 3, phase=PART))
    for e in (-1, 1):
        s.merge(plate([(.03*e, 0, -.30), (.13*e, 0, -.50), (.20*e, 0, -.78)], .055, .04, (0, 1, 0), ((0, .6), (.5, 1.), (1, .05)), ((0, .7), (.5, 1.), (1, .1)), section=lean_tier(), sink=0, stations=2, fine=1, skew=(0, 0), bevel=.01, phase=.25))
    s = m.node('shell')
    s.merge(turn([(.02, -.30), (.15, -.26), (.26, -.04), (.27, .02), (.27, .09), (.25, .14), (.15, .36), (.02, .50)], [STEEL, SECOND, CUT, LIGHT, CUT, LACQUER, LACQUER, STEEL], [True]*7 + [False], 9, PART), place(x=(0, 0, 1), y=(1, 0, 0), z=(0, 1, 0)))
    s.merge(sweep([(0, -.24, 0, .14, .14), (0, -.80, 0, .10, .10), (0, -1.90, 0, .008, .008)], (DIAMOND, [LIGHT]*4, [False]*4), (0, 0, 1), 3, caps=(LIGHT, LIGHT), phase=PART))
    s = m.node('plume')
    for i in range(12):
        ring, a = i % 3, i*tau/12
        lean = radians(7 + 21*ring)
        out_ = np.array((sin(a), 0, cos(a)))
        foot, way = out_*(.12 + .26*ring), out_*sin(lean) + np.array((0, cos(lean), 0))
        if ring == 1:       # a broken plate
            s.merge(plate([foot, foot + way*.5, foot + way*1.25], .17, .16, out_, ((0, .5), (.4, 1.), (1, .03)), ((0, .7), (.4, 1.), (1, .1)), section=lean_tier(), sink=0, stations=2, fine=1, skew=(.6, 0), phase=.25))
        else:
            s.merge(sweep([(*foot, .14, .14), (*(foot + way*(.85 - .22*ring)), .09, .09), (*(foot + way*(1.7 - .45*ring)), .004, .004)], (DIAMOND, [LIGHT]*4, [False]*4), out_, 3, phase=PART))
    return m


MODELS = {'冲': ('ram', ram, 3200), '弩': ('crossbow', crossbow, 3200), '砲': ('mortar', mortar, 3200)}

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    if not [a for a in args[1:] if a in MODELS]:
        machine = shots()
        build(machine, 0)
        save(machine, str(Path(args[0])/'shots.glb'), None, 1000)
    for text in [a for a in args[1:] if a in MODELS] or MODELS:
        name, make, limit = MODELS[text]
        machine = make(-make(0.).strokes()[:, 1].min())     # the lowest stroke stands on the board
        machine.scale(machine.character[1]/machine.strokes()[:, 1].max())
        print('GLB', name, 'strokes from', machine.strokes().min(0).round(2), 'to', machine.strokes().max(0).round(2))
        build(machine, 0 if 'draft' in args else 64, .6)
        whole, loose = share(machine)
        print('GLB of the volume of', name, '%.0f%% are strokes' % (100*whole/(whole + loose)))
        save(machine, str(Path(args[0])/(name + '.glb')), None, limit)
