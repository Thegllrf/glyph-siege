"""The crowd of 字骨變形: 刀, 口, 甲 and the small 死. Metres, the character has the height of Factory.HEIGHT.

    blender/bone/build.sh ranks.py [刀 口 甲 死] [draft]
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

SQUARE = np.array([(-1, 0), (0, 1), (1, 0), (0, -1)])


def eaves(w, d, slope=.25):
    """Across a bar: the broad face leans up by `slope` to the light and the high camera, the ridge lies low. The top
    falls off to the back, so that it is no white patch under the lamp of the studio."""
    top = .46 - 1.2*w*slope/d
    pts = [(.45, .46, LACQUER), (.76, .22, CUT), (.92, -.04, FLANK), (.84, -.50, LIGHT), (.60, -.62, STEEL), (.05, -.62, LIGHT), (-.12, -.50, SECOND), (-.92, top - .18, CUT), (-.76, top, LACQUER)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [0, 1, 8]


def flip(section, side):
    """For a bar that is drawn from right to left."""
    pts, mats, hard, top = section
    if side > 0:
        return section
    order = [0] + list(range(len(pts) - 1, 0, -1))
    return np.array([(-pts[i][0], pts[i][1]) for i in order]), [mats[i - 1] for i in order], hard, top


class Body:
    """One machine and the leaning plane its character is written on. `stroke` is the number of the one being drawn."""

    def __init__(self, name, size, tilt, back, **gait):
        lean = radians(tilt)
        self.m = Trooper(name, size, **gait)
        self.parts, self.feet, self.stroke = {}, {}, 0
        self.face, self.up, self.back = np.array((0, sin(lean), cos(lean))), np.array((0, cos(lean), -sin(lean))), back

    def __call__(self, u, v, lift=0.):
        return np.array((u, 0, self.back)) + self.up*v + self.face*lift

    def joint(self, name, at, under='body', phase=0., hip=0., **poses):
        """hip: height of a leg that walks."""
        self.m.joint(name, at, under, phase, **poses)
        self.feet[name] = self.m.stance(hip) if hip else 0.

    def add(self, joint, soup, fine=False):
        self.parts.setdefault(joint, Soup()).merge(soup)
        self.m.add(soup, joint, self.feet[joint], fine)

    def plate(self, joint, path, w, d, keys, thick=None, **more):
        """Folded steel for the crowd: rings only where it is folded."""
        more = {'section': lean_tier(), 'phase': self.stroke + more.pop('kind', 0.), 'sink': 0, 'stations': 2, 'fine': 1, 'tips': (0, .2), 'caps': (STEEL, STEEL), 'bevel': .016, 'front': self.face, **more}
        self.add(joint, plate([self(*p) for p in path], w, d, keys=keys, thick=thick or ((0, .7), (keys[1][0], 1.), (1, .7)), **more))

    def bar(self, joint, path, w, d, keys, thick=None, slope=.25, **more):
        """A plate that lies across: its broad face looks up to the light."""
        self.plate(joint, path, w, d, keys, thick, **{'section': eaves(w, d, slope), 'kind': .25, 'tips': (0, 0), **more})

    def tooth(self, joint, path, w, mat=CUT):
        rows = [(*self(*p), w*k, w*k) for p, k in zip(path, (1., .72, .04))]
        self.add(joint, sweep(rows, (SQUARE, [mat]*4, [True]*4), self.face, 3, phase=PART))

    def skin(self, joint, u, v):
        """How far the pieces made so far stand out of the plane at this place."""
        soup, best = self.parts[joint], 0.
        flat = np.linalg.inv(np.array(((1, 0, 0), self.up, self.face)).T)
        v3 = (np.array(soup.v) - self(0, 0)) @ flat.T
        for f in soup.f:
            for i in range(1, len(f) - 1):
                a, b, c = v3[f[0]], v3[f[i]], v3[f[i + 1]]
                m = np.array((b - a, c - a))[:, :2].T
                if abs(np.linalg.det(m)) > 1e-9:
                    s, t = np.linalg.solve(m, np.array((u, v)) - a[:2])
                    if s >= 0 and t >= 0 and s + t <= 1:
                        best = max(best, a[2] + s*(b - a)[2] + t*(c - a)[2])
        return best

    def eye(self, joint, a, b, w):
        """A slit of light on the skin, from the corner by the nose to the outer one."""
        a, b = np.array(a, float), np.array(b, float)
        ends = [self(*p, self.skin(joint, *p)) for p in (a, a*.67 + b*.33, a*.33 + b*.67, b)]
        self.add(joint, sweep([(*p, w*k, w*.5) for p, k in zip(ends, (.06, 1., .8, .06))], (SQUARE, [CORE]*4, [False]*4), self.face, 6, caps=(CORE, CORE), phase=float(self.stroke)))

    def limb(self, joint, rows, front=(0, .4, 1)):
        """A leg that is no stroke: rows (x, y, z, half width, depth), six sides, drawn in one curve."""
        ring = np.array([(1, 0), (.45, .9), (-.45, .9), (-1, 0), (-.5, -.9), (.5, -.9)])
        self.add(joint, sweep(rows, (ring, [SECOND]*3 + [FLANK]*3, [True]*6), front, 2*len(rows) - 1, phase=PART, caps=(FLANK, FLANK)))

    def ember(self, joint, a, b, w, d, front):
        """The light on the inner side of a jaw."""
        self.add(joint, lamp(self(*a), self(*b), w, d, front, fine=5, phase=float(self.stroke)))

    def core(self, joint, a, b, w):
        """The lit bone that shows between two plates."""
        soup = bone([a, b], w, w*1.3, self.face, 2)
        soup.uv2 = [[(x, float(self.stroke)) for x, _ in u] for u in soup.uv2]      # It flies with its stroke.
        self.add(joint, soup, True)


    def sabre(self, joint, path, w, d, flat):
        """A curved blade: rows (u, v, lift, share of the half width). Lacquer, a line of light, a polished edge."""
        shape = [(-1, 0, FLANK), (-.90, .85, LACQUER), (.40, 1., LIGHT), (.47, .92, CUT), (1, 0, CUT), (.47, -.92, LIGHT), (.40, -1., LACQUER), (-.90, -.85, FLANK)]
        soup = sweep([(*self(*p[:3]), w*p[3], d*min(1, .25 + p[3])) for p in path], (np.array([p[:2] for p in shape]), [p[2] for p in shape], [True]*8), flat, 10, caps=(FLANK, CUT), phase=float(self.stroke))
        for i, f in enumerate(soup.f):      # The lacquer is drawn on like a plate.
            if soup.m[i] == LACQUER and len(f) == 4:
                j = {round(c[0]*8) for c in soup.uv2[i]}
                inner = min(j) if j != {0, 7} else 7
                soup.uv2[i] = [(.345 if (round(c[0]*8) == inner) == (inner < 4) else .655, c[1]) for c in soup.uv2[i]]
        soup.size = [(1.6, w*.7, 0.)]*len(soup.f)
        self.add(joint, soup)


def blade():
    """刀, the blade demon: 𠃌 is brow, shoulder and the leg it lunges with, 丿 the sword it carries for an arm."""
    b = Body('刀', (1.30, 1.47), 12, .24, tempo=13., stride=.34, step=.22, glance=.45)
    # It crouches and draws the sword up to the side, then throws itself behind the point.
    b.joint('body', (0, .8, -.1), None, bob=((3, 0, 0), (0, .05, 0)), sin=((0, 0, 3), (0, 0, 0)), warn=((-14, 0, 5), (0, -.10, -.24)), strike=((24, 0, -4), (0, -.12, .40)),
            hit=((-18, 0, 6), (0, 0, -.12)), fall=((30, 0, 14), (0, -.30, .10)))
    b.joint('arm', b(-.10, 1.22, .20), sin=((9, 0, 0), (0, 0, 0)), idle=((0, 0, 2), (0, 0, 0)), warn=((16, 0, -62), (0, .06, -.04)), strike=((-46, 0, 12), (0, .02, .18)), hit=((-20, 0, -14), (0, 0, 0)))
    b.joint('leg1', b(.62, .92, .06), hip=1.0, strike=((-16, 0, 0), (0, 0, .10)), warn=((6, 0, 0), (0, 0, 0)))
    b.joint('leg0', (.42, .92, -.10), phase=pi, hip=.92)
    # 𠃌: the brow, pointed and swept back on the left like the grip of a sword.
    b.stroke = 1
    b.bar('body', [(-.70, 1.13, -.10), (-.22, 1.23, .16), (.54, 1.28, .14)], .165, .60, ((0, .05), (.36, 1.), (1, .84)), ((0, .10), (.36, 1.), (1, .8)), skew=(0, -.2))
    b.eye('body', (.23, 1.17), (.07, 1.30), .042)
    b.eye('body', (.31, 1.17), (.48, 1.32), .042)
    # The corner is the shoulder, a horn grows out of it.
    b.plate('body', [(.62, 1.50, -.04), (.67, 1.14, .18), (.62, .82, .18)], .22, .66, ((0, .56), (.35, 1.08), (1, .74)), skew=(-.9, .5))
    b.plate('body', [(.70, 1.30, .0), (.87, 1.36, -.05), (1.10, 1.45, -.20)], .11, .20, ((0, .9), (.4, 1.), (1, .02)), ((0, 1.), (.4, 1.), (1, .05)), skew=(0, 0), tips=(0, 0), phase=PART)
    # Thigh, shin, and the hook as a claw.
    b.plate('leg1', [(.62, .85, .12), (.64, .62, .26), (.52, .40, .24)], .18, .52, ((0, .74), (.45, 1.08), (1, .80)), skew=(-.4, .5))
    b.plate('leg1', [(.54, .44, .20), (.47, .22, .12), (.36, .03, .16)], .155, .42, ((0, .72), (.35, 1.05), (1, .80)), skew=(-.4, .6))
    b.plate('leg1', [(.46, .11, .16), (.12, .15, .38), (-.18, .42, .58)], .14, .22, ((0, .80), (.40, 1.), (1, .02)), ((0, .9), (.40, 1.), (1, .05)), skew=(.5, 0), tips=(0, 0), front=b.face + (.5, .8, 0))
    b.core('leg1', b(.60, .92, .02), b(.58, .44, .10), .07)
    b.core('leg1', b(.56, .48, .08), b(.42, .10, .06), .06)
    # 丿: an arm, and the sword that is longer than the demon.
    b.stroke = 2
    b.plate('arm', [(-.10, 1.30, .22), (-.14, 1.10, .32), (-.20, .90, .32)], .155, .46, ((0, .74), (.4, 1.1), (1, .84)), skew=(-.4, .3))
    b.core('arm', b(-.12, 1.16, .1), b(-.26, .78, .26), .065)
    b.sabre('arm', [(-.14, 1.02, .32, .50), (-.24, .82, .40, .86), (-.44, .50, .54, 1.), (-.76, .16, .72, .84), (-1.20, -.10, .98, .02)], .225, .055, b.face + (.25, .10, 0))
    # The hind leg pushes.
    b.limb('leg0', [(.46, .96, -.04, .13, .16), (.36, .78, -.42, .16, .19), (.22, .42, -.62, .09, .11), (.14, .10, -1.02, .080, .10), (.12, .0, -.76, .012, .02)])
    return b.m


def maw():
    """口, a trap that hops: four jaws of steel around an open mouth."""
    b = Body('口', (1.30, 1.25), 22, .34, tempo=9., stride=.24, step=.16, glance=.5)
    # It bounds like a frog. The jaws spring open and snap.
    b.joint('body', (0, .55, -.2), None, bob=((0, 0, 0), (0, .06, 0)), sin=((7, 0, 0), (0, .03, 0)), warn=((-20, 0, 0), (0, .06, -.18)), strike=((26, 0, 0), (0, .04, .40)),
            hit=((-16, 0, 8), (0, 0, -.12)), fall=((26, 0, 14), (0, -.24, .10)))
    b.joint('jaw', b(0, 1.0, -.55), idle=((-3, 0, 0), (0, 0, 0)), warn=((-20, 0, 0), (0, .05, 0)), strike=((13, 0, 0), (0, -.12, 0)), hit=((-10, 0, 0), (0, 0, 0)))
    b.joint('chin', b(0, .40, -.45), idle=((3, 0, 0), (0, 0, 0)), warn=((12, 0, 0), (0, -.02, 0)), strike=((-14, 0, 0), (0, .06, 0)), hit=((8, 0, 0), (0, 0, 0)))
    for e, name in ((-1, 'left'), (1, 'right')):
        b.joint('claw' + name, b(.45*e, .30, .06), hip=.42)
        b.joint('hind' + name, (.54*e, .60, -.24), phase=pi, hip=.62)
        b.stroke = 1 if e < 0 else 2
        b.plate('body', [(.63*e, 1.28, -.04), (.62*e, .80, .14), (.51*e, .24, .06)], .165, .72, ((0, .62), (.35, 1.08), (1, .78)), skew=(-.9*e, .5*e), caps=(SECOND, FLANK))
        b.ember('body', (.45*e, .40, -.06), (.49*e, 1.0, -.06), .07, .06, (-e, 0, 0))
        # Short claws, tucked under the jaws, and two that push from behind.
        b.tooth('claw' + name, [(.45*e, .24, .10), (.52*e, .10, .24), (.46*e, -.06, .42)], .115, LACQUER)
        b.limb('hind' + name, [(.54*e, .60, -.24, .10, .15), (.60*e, .64, -.50, .14, .17), (.58*e, .28, -.62, .09, .10), (.60*e, .0, -.40, .012, .02)])
    b.stroke = 2
    b.bar('jaw', [(-.54, 1.14, .02), (0, 1.10, .18), (.54, 1.16, .02)], .185, .84, ((0, .84), (.3, 1.), (.7, 1.), (1, .84)), ((0, .7), (.3, 1.), (.7, 1.), (1, .7)), skew=(0, 0))
    b.ember('jaw', (-.42, .93, -.06), (.42, .93, -.06), .09, .05, -b.up)
    b.stroke = 3
    b.bar('chin', [(-.48, .29, .04), (0, .25, .18), (.48, .29, .04)], .150, .72, ((0, .90), (.5, 1.), (1, .90)), ((0, .8), (.5, 1.), (1, .8)), skew=(0, 0))
    b.ember('chin', (-.42, .415, -.06), (.42, .415, -.06), .09, .05, b.up)
    b.stroke = 2
    for e in (-1, 1):
        b.eye('jaw', (.07*e, 1.05), (.38*e, 1.24), .058)
        b.tooth('jaw', [(.34*e, 1.0, .22), (.33*e, .82, .32), (.27*e, .60, .34)], .090)
        b.tooth('jaw', [(.12*e, .97, .26), (.12*e, .88, .34), (.11*e, .79, .35)], .058)
        b.tooth('chin', [(.22*e, .36, .24), (.22*e, .48, .32), (.20*e, .60, .34)], .068)
    return b.m


def tortoise():
    """甲, the rhinoceros beetle: the box is its shell, a dome of ribs, the long stroke its spine and the horn it rams with."""
    b = Body('甲', (1.50, 1.75), 27, .16, tempo=6., stride=.20, step=.14, glance=.4)
    # It draws back, puts the horn down, rams and tosses it.
    b.joint('body', (0, .8, -.1), None, bob=((2, 0, 0), (0, .03, 0)), sin=((0, 0, 3), (.02, 0, 0)), warn=((14, 0, 0), (0, -.06, -.26)), strike=((-10, 0, 0), (0, .04, .44)),
            hit=((-7, 0, 4), (0, 0, -.07)), fall=((24, 0, 12), (0, -.36, .10)))
    dome = lambda u, v: .50 - .62*u*u - .55*(v - 1.26)**2
    at = lambda u, v, lift=0.: (u, v, dome(u, v) + lift)
    b.joint('horn', b(*at(0, .90, -.05)), cos=((3, 0, 0), (0, 0, 0)), warn=((8, 0, 0), (0, -.02, .04)), strike=((-30, 0, 0), (0, .04, .10)), hit=((8, 7, 0), (0, 0, 0)))
    box = dict(skew=(0, 0), slope=.5)
    for e, name in ((-1, 'left'), (1, 'right')):
        b.stroke = 1 if e < 0 else 2
        b.plate('body', [at(.62*e, 1.80, -.06), at(.72*e, 1.34, .02), at(.62*e, .80, .02)], .16, .78, ((0, .50), (.42, 1.08), (1, .70)), skew=(-1.1*e, .8*e), caps=(SECOND, FLANK))
        b.joint('leg' + name, (.54*e, .62, .22), phase=pi if e < 0 else 0., hip=.66)
        b.joint('hind' + name, (.52*e, .80, -.26), phase=0. if e < 0 else pi, hip=.84)
        b.limb('leg' + name, [(.54*e, .62, .22, .13, .15), (.86*e, .60, .34, .17, .19), (.98*e, .28, .48, .11, .12), (.92*e, .0, .74, .012, .02)], (0, .8, .6))
        b.limb('hind' + name, [(.52*e, .80, -.26, .14, .16), (.90*e, .74, -.48, .17, .19), (.98*e, .32, -.64, .11, .12), (.92*e, .0, -.38, .012, .02)], (0, .8, .6))
    b.bar('body', [at(-.56, 1.66), at(0, 1.70, -.10), at(.56, 1.66)], .140, .60, ((0, .9), (.5, 1.), (1, .9)), **box)
    b.stroke = 3
    b.bar('body', [at(-.62, 1.28, -.04), at(0, 1.28, -.12), at(.62, 1.28, -.04)], .112, .46, ((0, 1.), (.5, .9), (1, 1.)), **box)
    b.stroke = 4
    b.bar('body', [at(-.56, .90), at(0, .88, -.08), at(.56, .90)], .138, .60, ((0, .95), (.5, 1.), (1, .95)), **box)
    # The spine: three plates from the neck to the horn.
    b.stroke = 5
    b.plate('body', [at(0, 1.90, -.10), at(0, 1.60, .10), at(0, 1.32, .10)], .172, .58, ((0, .46), (.45, 1.04), (1, .84)), skew=(0, .4))
    b.plate('body', [at(0, 1.30, .08), at(0, 1.08, .13), at(0, .84, .13)], .165, .58, ((0, .78), (.45, 1.04), (1, .92)), skew=(-.4, .4))
    b.plate('horn', [at(0, .90, .13), (0, .56, .56), (0, -.10, 1.10)], .23, .56, ((0, .62), (.32, 1.05), (1, .02)), ((0, .9), (.32, 1.), (1, .05)), skew=(-.4, 0), tips=(0, 0))
    for e in (-1, 1):
        b.eye('horn', (.04*e, .56), (.145*e, .73), .046)
    return b.m


def reaper():
    """死, the small elite: the giant of machines.py grown lean."""
    b = Body('死', (2.1, 1.86), 12, .20, tempo=6., stride=.26, step=.18, glance=.4)
    # It lifts the cleaver behind its head and brings it down, the sickle follows.
    b.joint('body', (0, 1., -.1), None, bob=((2, 0, 0), (0, .04, 0)), sin=((0, 0, 4), (.03, 0, 0)), warn=((-14, 0, 5), (0, .05, -.18)), strike=((22, 0, -5), (0, -.12, .34)),
            hit=((-12, 0, 5), (0, 0, -.09)), fall=((28, 0, 14), (0, -.44, .12)))
    b.joint('brow', b(0, 1.62, .0), idle=((2, 3, 0), (0, 0, 0)), warn=((10, 0, 0), (0, 0, 0)), strike=((-10, 0, 0), (0, 0, .05)), hit=((-8, 8, 0), (0, 0, 0)))
    b.joint('sickle', b(-.38, 1.52, .16), sin=((10, 0, 0), (0, 0, 0)), warn=((26, 0, -14), (0, 0, 0)), strike=((-58, 0, 0), (0, 0, .06)))
    b.joint('cleaver', b(.46, .92, .16), sin=((-7, 0, 0), (0, 0, 0)), warn=((-34, 0, 40), (0, .10, 0)), strike=((66, 0, -30), (0, .04, .16)))
    b.joint('leg0', b(.02, 1.32, .08), phase=pi, hip=1.34)
    b.joint('leg1', b(.44, 1.50, .10), hip=1.50)
    # 一: brow and shoulders.
    b.stroke = 1
    b.bar('brow', [(-.44, 1.68, .24), (0, 1.66, .34), (.44, 1.68, .24)], .19, .74, ((0, .80), (.3, 1.), (.7, 1.), (1, .80)), ((0, .8), (.3, 1.), (.7, 1.), (1, .8)), skew=(0, 0))
    for e in (-1, 1):
        b.plate('brow', [(.30*e, 1.78, .24), (.76*e, 1.80, .14), (1.12*e, 1.62, -.14)], .225, .78, ((0, .76), (.40, 1.05), (1, .04)), ((0, .8), (.40, 1.), (1, .08)), skew=(-.2*e, 0), tips=(0, 0), section=flip(eaves(.225, .78), e))
        b.plate('brow', [(.66*e, 1.86, .10), (.92*e, 1.92, .04), (1.32*e, 1.92, -.12)], .105, .22, ((0, .9), (.4, 1.), (1, .02)), ((0, 1.), (.4, 1.), (1, .05)), skew=(0, 0), tips=(0, 0), phase=PART)
        b.eye('brow', (.05*e, 1.61), (.31*e, 1.78), .048)
    # The short 丿: a forearm like a sickle.
    b.stroke = 2
    b.plate('sickle', [(-.38, 1.52, .20), (-.44, 1.36, .28), (-.52, 1.20, .32)], .135, .40, ((0, .76), (.4, 1.06), (1, .80)), skew=(-.4, .4))
    b.plate('sickle', [(-.50, 1.24, .34), (-.70, 1.0, .46), (-1.08, .68, .78)], .165, .36, ((0, .66), (.30, 1.08), (1, .02)), ((0, .9), (.30, 1.), (1, .05)), skew=(.4, 0), tips=(0, 0))
    # 乛 and 丿: hip and the left leg.
    b.stroke = 3
    b.bar('body', [(-.46, 1.12, .08), (-.22, 1.17, .10), (.06, 1.24, .08)], .090, .38, ((0, .8), (.5, 1.), (1, .9)), skew=(.5, 0))
    b.plate('leg0', [(.02, 1.36, .08), (-.02, 1.08, .24), (-.14, .80, .32)], .145, .50, ((0, .64), (.35, 1.05), (1, .76)), skew=(-.6, .5))
    b.plate('leg0', [(-.13, .82, .32), (-.26, .56, .28), (-.48, .30, .16)], .175, .48, ((0, .66), (.30, 1.10), (1, .62)), skew=(-.5, .5))
    b.plate('leg0', [(-.44, .36, .18), (-.62, .14, .32), (-1.04, -.06, .76)], .155, .32, ((0, .66), (.30, 1.08), (1, .02)), ((0, .9), (.30, 1.), (1, .05)), skew=(-.4, 0), tips=(0, 0))
    # 丶: the heart.
    b.stroke = 4
    b.plate('body', [(-.52, 1.00, .02), (-.41, .90, .12), (-.29, .76, .10)], .095, .16, ((0, .04), (.6, 1.), (1, .4)), ((0, .1), (.6, 1.), (1, .5)), skew=(0, .5), swap={LACQUER: CORE, FLANK: SHELL})
    # 匕: a raised cleaver, and the leg with its long foot and the hook.
    b.stroke = 5
    b.plate('cleaver', [(.46, .92, .16), (.60, 1.0, .30), (.72, 1.08, .36)], .115, .34, ((0, .8), (.5, 1.05), (1, .8)), skew=(.3, -.3))
    b.plate('cleaver', [(.70, 1.06, .38), (.94, 1.22, .50), (1.24, 1.44, .58)], .205, .28, ((0, .44), (.72, 1.12), (1, .70)), ((0, 1.), (.72, .8), (1, .4)), skew=(.4, -1.1), kind=.5)
    b.stroke = 6
    b.plate('leg1', [(.44, 1.56, .10), (.44, 1.20, .22), (.43, .86, .30)], .145, .50, ((0, .70), (.35, 1.05), (1, .76)), skew=(-.5, .5))
    b.plate('leg1', [(.43, .84, .30), (.44, .56, .22), (.48, .28, .06)], .175, .48, ((0, .66), (.30, 1.10), (1, .64)), skew=(-.5, .5))
    b.plate('leg1', [(.38, .20, .08), (.68, .11, .28), (1.0, .12, .46)], .135, .40, ((0, .74), (.4, 1.04), (1, .72)), skew=(.8, -.5), front=b.face - (0, .35, 0))
    b.plate('leg1', [(.96, .10, .48), (1.08, .36, .52), (1.14, .84, .40)], .13, .32, ((0, .74), (.3, 1.06), (1, .02)), ((0, 1.), (.3, .95), (1, .05)), skew=(.6, 0), tips=(0, 0))
    for stroke, joint, from_, to, wide in ((2, 'sickle', (-.39, 1.56, .10), (-.54, 1.14, .26), .065), (3, 'leg0', (.0, 1.30, .0), (-.13, .76, .18), .075), (3, 'leg0', (-.12, .84, .18), (-.46, .32, .06), .075),
                                           (5, 'cleaver', (.42, .90, .10), (.76, 1.10, .32), .06), (6, 'leg1', (.44, 1.5, .0), (.43, .80, .16), .075), (6, 'leg1', (.43, .88, .16), (.48, .20, .0), .075)):
        b.stroke = stroke
        b.core(joint, b(*from_), b(*to), wide)
    return b.m


RANKS = {'刀': ('blade', blade, 2200), '口': ('maw', maw, 2200), '甲': ('tortoise', tortoise, 3200), '死': ('reaper', reaper, 3200)}

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    for text in [a for a in args[1:] if a in RANKS] or RANKS:
        name, make, limit = RANKS[text]
        machine = make()
        build(machine, 0 if 'draft' in args else 64, .5)
        whole, loose = share(machine)
        print('GLB of the volume of', name, '%.0f%% are strokes' % (100*whole/(whole + loose)))
        save(machine, str(Path(args[0])/(name + '.glb')), None, limit)
