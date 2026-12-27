"""The crowd of 字骨變形: 刀, 口, 甲 and the small 死. Metres, the character has the height of Factory.HEIGHT,
the origin lies on the board. The pieces are kept apart by the joint that moves them.

    blender/bone/build.sh ranks.py [刀 口 甲 死] [draft]
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

SQUARE = np.array([(-1, 0), (0, 1), (1, 0), (0, -1)])


def eaves(w, d, slope=.25):
    """Across a bar: the broad face leans up by `slope` to the light and the high camera, the ridge lies low."""
    top = .46 - 1.2*w*slope/d
    pts = [(.45, .46, LACQUER), (.76, .22, CUT), (.92, -.04, FLANK), (.84, -.50, LIGHT), (.60, -.62, STEEL), (-.60, -.62, LIGHT), (-.84, -.50, LACQUER), (-.92, top - .18, CUT), (-.76, top, LACQUER)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [0, 1, 8]


def flip(section, side):
    """For a bar that is drawn from right to left."""
    pts, mats, hard, top = section
    if side > 0:
        return section
    order = [0] + list(range(len(pts) - 1, 0, -1))
    return np.array([(-pts[i][0], pts[i][1]) for i in order]), [mats[i - 1] for i in order], hard, top


class Body:
    """One machine: a soup for each joint, and the leaning plane its character is written on."""

    def __init__(self, tilt, back):
        lean = radians(tilt)
        self.parts, self.face = {}, np.array((0, sin(lean), cos(lean)))
        self.up, self.back = np.array((0, cos(lean), -sin(lean))), back

    def __call__(self, u, v, lift=0.):
        return np.array((u, 0, self.back)) + self.up*v + self.face*lift

    def on(self, name):
        return self.parts.setdefault(name, Soup())

    def plate(self, joint, path, w, d, keys, thick=None, **more):
        """Folded steel for the crowd: rings only where it is folded."""
        more = {'section': lean_tier(), 'sink': 0, 'stations': 2, 'fine': 1, 'tips': (0, .2), 'caps': (FLANK, FLANK), 'bevel': .016, 'front': self.face, **more}
        self.on(joint).merge(plate([self(*p) for p in path], w, d, keys=keys, thick=thick or ((0, .7), (keys[1][0], 1.), (1, .7)), **more))

    def bar(self, joint, path, w, d, keys, thick=None, **more):
        """A plate that lies across: its broad face looks up to the light."""
        self.plate(joint, path, w, d, keys, thick, **{'section': eaves(w, d), 'phase': .25, 'tips': (0, 0), **more})

    def tooth(self, joint, path, w, mat=CUT, phase=0.):
        rows = [(*self(*p), w*k, w*k) for p, k in zip(path, (1., .72, .04))]
        self.on(joint).merge(sweep(rows, (SQUARE, [mat]*4, [True]*4), self.face, 3, phase=phase))

    def skin(self, joint, u, v):
        """How far the pieces made so far stand out of the plane at this place."""
        soup, best = self.on(joint), 0.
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
        self.on(joint).merge(sweep([(*p, w*k, w*.5) for p, k in zip(ends, (.06, 1., .8, .06))], (SQUARE, [CORE]*4, [False]*4), self.face, 6, caps=(CORE, CORE)))

    def limb(self, joint, rows, phase=PART, paint=(SECOND, FLANK), front=(0, .4, 1), count=0):
        """A leg that is no stroke: rows (x, y, z, half width, depth), six sides, drawn in one curve."""
        ring = np.array([(1, 0), (.45, .9), (-.45, .9), (-1, 0), (-.5, -.9), (.5, -.9)])
        self.on(joint).merge(sweep(rows, (ring, [paint[0]]*3 + [paint[1]]*3, [True]*6), front, count or 2*len(rows) - 1, phase=phase, caps=(FLANK, FLANK)))

    def core(self, joint, a, b, w):
        """The lit bone that shows between two plates."""
        self.on(joint).merge(bone([a, b], w, w*1.3, self.face, 2))


    def sabre(self, joint, path, w, d, flat):
        """A curved blade: rows (u, v, lift, share of the half width). Lacquer, a line of light, a polished edge."""
        shape = [(-1, 0, FLANK), (-.90, .85, LACQUER), (.40, 1., LIGHT), (.47, .92, CUT), (1, 0, CUT), (.47, -.92, LIGHT), (.40, -1., LACQUER), (-.90, -.85, FLANK)]
        soup = sweep([(*self(*p[:3]), w*p[3], d*min(1, .25 + p[3])) for p in path], (np.array([p[:2] for p in shape]), [p[2] for p in shape], [True]*8), flat, 10, caps=(FLANK, CUT))
        for i, f in enumerate(soup.f):      # The lacquer is drawn on like a plate.
            if soup.m[i] == LACQUER and len(f) == 4:
                j = {round(c[0]*8) for c in soup.uv2[i]}
                inner = min(j) if j != {0, 7} else 7
                soup.uv2[i] = [(.345 if (round(c[0]*8) == inner) == (inner < 4) else .655, c[1]) for c in soup.uv2[i]]
        soup.size = [(1.6, w*.7, 0.)]*len(soup.f)
        self.on(joint).merge(soup)


def blade():
    """刀, the blade demon: 𠃌 is brow, shoulder and the leg it lunges with, 丿 the sword it carries for an arm."""
    b = Body(12, .24)
    # 𠃌: the brow, pointed and swept back on the left like the grip of a sword.
    b.bar('head', [(-.70, 1.13, -.10), (-.22, 1.23, .16), (.54, 1.28, .14)], .165, .60, ((0, .05), (.36, 1.), (1, .84)), ((0, .10), (.36, 1.), (1, .8)), skew=(0, -.2))
    # The corner is the shoulder, a horn grows out of it.
    b.plate('head', [(.62, 1.50, -.04), (.67, 1.14, .18), (.62, .82, .18)], .22, .66, ((0, .56), (.35, 1.08), (1, .74)), skew=(-.9, .5))
    b.plate('head', [(.70, 1.30, .0), (.90, 1.38, -.14), (1.16, 1.60, -.46)], .11, .20, ((0, .9), (.4, 1.), (1, .02)), ((0, 1.), (.4, 1.), (1, .05)), skew=(0, 0), tips=(0, 0), phase=PART)
    b.eye('head', (.23, 1.17), (.07, 1.30), .042)
    b.eye('head', (.31, 1.17), (.48, 1.32), .042)
    # Thigh, shin, and the hook as a claw.
    b.plate('leg1', [(.62, .85, .12), (.64, .62, .26), (.52, .40, .24)], .18, .52, ((0, .74), (.45, 1.08), (1, .80)), skew=(-.4, .5))
    b.plate('shin1', [(.54, .44, .20), (.47, .22, .12), (.36, .03, .16)], .155, .42, ((0, .72), (.35, 1.05), (1, .80)), skew=(-.4, .6))
    b.plate('shin1', [(.46, .07, .16), (.12, .10, .38), (-.18, .36, .58)], .13, .34, ((0, .80), (.40, 1.), (1, .02)), ((0, .9), (.40, 1.), (1, .05)), skew=(.5, 0), tips=(0, 0))
    b.core('leg1', b(.60, .92, .02), b(.58, .44, .10), .07)
    b.core('shin1', b(.56, .48, .08), b(.42, .10, .06), .06)
    # 丿: an arm, and the sword that is longer than the demon.
    b.plate('arm', [(-.10, 1.30, .22), (-.14, 1.10, .32), (-.20, .90, .32)], .155, .46, ((0, .74), (.4, 1.1), (1, .84)), skew=(-.4, .3))
    b.core('arm', b(-.12, 1.16, .1), b(-.26, .78, .26), .065)
    b.sabre('arm', [(-.14, 1.02, .32, .50), (-.24, .82, .40, .86), (-.44, .50, .54, 1.), (-.76, .16, .72, .84), (-1.20, -.10, .98, .02)], .225, .055, b.face + (.25, .10, 0))
    # The hind leg pushes.
    b.limb('leg0', [(.46, .96, -.04, .13, .16), (.36, .78, -.42, .16, .19), (.22, .42, -.62, .09, .11), (.14, .10, -1.02, .080, .10), (.12, .0, -.76, .012, .02)])
    return b, (1.30, 1.47)


def maw():
    """口, a trap that hops: four jaws of steel around an open mouth."""
    b = Body(22, .34)
    for e in (-1, 1):
        b.plate('body', [(.63*e, 1.28, -.04), (.62*e, .80, .14), (.51*e, .24, .06)], .165, .72, ((0, .62), (.35, 1.08), (1, .78)), skew=(-.9*e, .5*e))
    b.bar('jaw', [(-.54, 1.14, .02), (0, 1.10, .18), (.54, 1.16, .02)], .185, .84, ((0, .84), (.3, 1.), (.7, 1.), (1, .84)), ((0, .7), (.3, 1.), (.7, 1.), (1, .7)), skew=(0, 0))
    b.bar('chin', [(-.48, .29, .04), (0, .25, .18), (.48, .29, .04)], .150, .72, ((0, .90), (.5, 1.), (1, .90)), ((0, .8), (.5, 1.), (1, .8)), skew=(0, 0))
    for e in (-1, 1):
        b.eye('jaw', (.07*e, 1.05), (.38*e, 1.24), .058)
        b.tooth('jaw', [(.34*e, 1.0, .22), (.33*e, .82, .32), (.27*e, .60, .34)], .090)
        b.tooth('jaw', [(.12*e, .97, .26), (.12*e, .88, .34), (.11*e, .79, .35)], .058)
        b.tooth('chin', [(.22*e, .36, .24), (.22*e, .48, .32), (.20*e, .60, .34)], .068)
        # Short claws, tucked under the jaws, and two that push from behind.
        b.tooth('claw%d' % (e > 0), [(.45*e, .24, .10), (.52*e, .10, .24), (.46*e, -.06, .42)], .115, LACQUER)
        b.limb('hind%d' % (e > 0), [(.54*e, .60, -.24, .10, .15), (.60*e, .64, -.50, .14, .17), (.58*e, .28, -.62, .09, .10), (.60*e, .0, -.40, .012, .02)])
    # The ember on the inner side of the jaws.
    b.on('body').merge(lamp(b(-.45, .40, -.06), b(-.49, 1.0, -.06), .07, .06, (1, 0, 0), fine=5))
    b.on('body').merge(lamp(b(.45, .40, -.06), b(.49, 1.0, -.06), .07, .06, (-1, 0, 0), fine=5))
    b.on('chin').merge(lamp(b(-.42, .415, -.06), b(.42, .415, -.06), .09, .05, b.up, fine=5))
    b.on('jaw').merge(lamp(b(-.42, .93, -.06), b(.42, .93, -.06), .09, .05, -b.up, fine=5))
    return b, (1.30, 1.25)


def tortoise():
    """甲, the rhinoceros beetle: the box is its shell, a dome of ribs, the long stroke its spine and the horn it rams with."""
    b = Body(27, .16)
    dome = lambda u, v: .50 - .62*u*u - .55*(v - 1.26)**2
    at = lambda u, v, lift=0.: (u, v, dome(u, v) + lift)
    box = dict(skew=(0, 0))
    for e in (-1, 1):
        b.plate('body', [at(.62*e, 1.80, -.06), at(.72*e, 1.34, .02), at(.62*e, .80, .02)], .16, .78, ((0, .50), (.42, 1.08), (1, .70)), skew=(-1.1*e, .8*e))
    b.bar('body', [at(-.56, 1.66), at(0, 1.70, -.10), at(.56, 1.66)], .125, .60, ((0, .9), (.5, 1.), (1, .9)), **box)
    b.bar('body', [at(-.62, 1.28, -.04), at(0, 1.28, -.12), at(.62, 1.28, -.04)], .095, .46, ((0, 1.), (.5, .9), (1, 1.)), **box)
    b.bar('body', [at(-.56, .90), at(0, .88, -.08), at(.56, .90)], .120, .60, ((0, .95), (.5, 1.), (1, .95)), **box)
    # The spine: three plates from the neck to the horn.
    b.plate('body', [at(0, 1.90, -.10), at(0, 1.60, .10), at(0, 1.32, .10)], .155, .58, ((0, .46), (.45, 1.04), (1, .84)), skew=(0, .4))
    b.plate('body', [at(0, 1.30, .08), at(0, 1.08, .13), at(0, .84, .13)], .150, .58, ((0, .78), (.45, 1.04), (1, .92)), skew=(-.4, .4))
    b.plate('head', [at(0, .90, .13), (0, .56, .56), (0, -.10, 1.10)], .23, .56, ((0, .62), (.32, 1.05), (1, .02)), ((0, .9), (.32, 1.), (1, .05)), skew=(-.4, 0), tips=(0, 0))
    for e in (-1, 1):
        b.eye('head', (.04*e, .56), (.145*e, .73), .046)
        b.limb('leg%d' % (e > 0), [(.54*e, .62, .22, .13, .15), (.86*e, .60, .34, .17, .19), (.98*e, .28, .48, .11, .12), (.92*e, .0, .74, .012, .02)], front=(0, .8, .6))
        b.limb('hind%d' % (e > 0), [(.52*e, .80, -.26, .14, .16), (.90*e, .74, -.48, .17, .19), (.98*e, .32, -.64, .11, .12), (.92*e, .0, -.38, .012, .02)], front=(0, .8, .6))
    return b, (1.50, 1.75)


def reaper():
    """死, the small elite: the giant of machines.py grown lean."""
    b = Body(12, .20)
    # 一: brow and shoulders.
    b.bar('head', [(-.44, 1.68, .24), (0, 1.66, .34), (.44, 1.68, .24)], .19, .74, ((0, .80), (.3, 1.), (.7, 1.), (1, .80)), ((0, .8), (.3, 1.), (.7, 1.), (1, .8)), skew=(0, 0))
    for e in (-1, 1):
        b.plate('head', [(.30*e, 1.78, .24), (.76*e, 1.80, .14), (1.12*e, 1.62, -.14)], .225, .78, ((0, .76), (.40, 1.05), (1, .04)), ((0, .8), (.40, 1.), (1, .08)), skew=(-.2*e, 0), tips=(0, 0), section=flip(eaves(.225, .78), e))
        b.plate('head', [(.66*e, 1.86, .06), (.86*e, 1.94, -.04), (1.16*e, 1.98, -.26)], .110, .22, ((0, .9), (.4, 1.), (1, .02)), ((0, 1.), (.4, 1.), (1, .05)), skew=(0, 0), tips=(0, 0), phase=PART)
        b.eye('head', (.05*e, 1.61), (.31*e, 1.78), .048)
    # The short 丿: a forearm like a sickle.
    b.plate('arm0', [(-.38, 1.52, .20), (-.44, 1.36, .28), (-.52, 1.20, .32)], .135, .40, ((0, .76), (.4, 1.06), (1, .80)), skew=(-.4, .4))
    b.plate('arm0', [(-.50, 1.24, .34), (-.70, 1.0, .46), (-1.08, .68, .78)], .165, .36, ((0, .66), (.30, 1.08), (1, .02)), ((0, .9), (.30, 1.), (1, .05)), skew=(.4, 0), tips=(0, 0))
    # 乛 and 丿: hip and the left leg.
    b.bar('body', [(-.46, 1.12, .08), (-.22, 1.17, .10), (.06, 1.24, .08)], .090, .38, ((0, .8), (.5, 1.), (1, .9)), skew=(.5, 0))
    b.plate('leg0', [(.02, 1.36, .08), (-.02, 1.08, .24), (-.14, .80, .32)], .145, .50, ((0, .64), (.35, 1.05), (1, .76)), skew=(-.6, .5))
    b.plate('shin0', [(-.13, .82, .32), (-.26, .56, .28), (-.48, .30, .16)], .175, .48, ((0, .66), (.30, 1.10), (1, .62)), skew=(-.5, .5))
    b.plate('shin0', [(-.44, .36, .18), (-.62, .14, .32), (-1.04, -.06, .76)], .155, .32, ((0, .66), (.30, 1.08), (1, .02)), ((0, .9), (.30, 1.), (1, .05)), skew=(-.4, 0), tips=(0, 0))
    # 丶: the heart.
    b.plate('body', [(-.52, 1.00, .02), (-.41, .90, .12), (-.29, .76, .10)], .095, .16, ((0, .04), (.6, 1.), (1, .4)), ((0, .1), (.6, 1.), (1, .5)), skew=(0, .5), swap={LACQUER: CORE, FLANK: SHELL})
    # 匕: a raised cleaver, and the leg with its long foot and the hook.
    b.plate('arm1', [(.46, .92, .16), (.60, 1.0, .30), (.72, 1.08, .36)], .115, .34, ((0, .8), (.5, 1.05), (1, .8)), skew=(.3, -.3))
    b.plate('arm1', [(.70, 1.06, .38), (.94, 1.22, .50), (1.24, 1.44, .58)], .205, .28, ((0, .44), (.72, 1.12), (1, .70)), ((0, 1.), (.72, .8), (1, .4)), skew=(.4, -1.1), phase=.5)
    b.plate('leg1', [(.44, 1.56, .10), (.44, 1.20, .22), (.43, .86, .30)], .145, .50, ((0, .70), (.35, 1.05), (1, .76)), skew=(-.5, .5))
    b.plate('shin1', [(.43, .84, .30), (.44, .56, .22), (.48, .28, .06)], .175, .48, ((0, .66), (.30, 1.10), (1, .64)), skew=(-.5, .5))
    b.plate('shin1', [(.38, .20, .08), (.68, .11, .28), (1.0, .12, .46)], .135, .40, ((0, .74), (.4, 1.04), (1, .72)), skew=(.8, -.5))
    b.plate('shin1', [(.96, .10, .48), (1.08, .36, .52), (1.14, .84, .40)], .13, .32, ((0, .74), (.3, 1.06), (1, .02)), ((0, 1.), (.3, .95), (1, .05)), skew=(.6, 0), tips=(0, 0))
    b.core('leg0', b(.0, 1.30, .0), b(-.13, .76, .18), .075)
    b.core('shin0', b(-.12, .84, .18), b(-.46, .32, .06), .075)
    b.core('leg1', b(.44, 1.5, .0), b(.43, .80, .16), .075)
    b.core('shin1', b(.43, .88, .16), b(.48, .20, .0), .075)
    b.core('arm0', b(-.39, 1.56, .10), b(-.54, 1.14, .26), .065)
    b.core('arm1', b(.42, .90, .10), b(.76, 1.10, .32), .06)
    return b, (2.1, 1.86)


RANKS = {'刀': ('blade', blade, 2200), '口': ('maw', maw, 2200), '甲': ('tortoise', tortoise, 3200), '死': ('reaper', reaper, 3200)}


def forge(text):
    body, size = RANKS[text][1]()
    m = Machine()
    s = m.node(text, character=list(size), ground=0.)
    for part in body.parts.values():
        s.merge(part)
    v = np.array(s.v)
    print('GLB', text, 'from', v.min(0).round(2), 'to', v.max(0).round(2))
    return m


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    for text in [a for a in args[1:] if a in RANKS] or RANKS:
        name, _, limit = RANKS[text]
        machine = forge(text)
        build(machine, 0 if 'draft' in args else 64, .5)
        whole, loose = share(machine)
        print('GLB of the volume of', name, '%.0f%% are strokes' % (100*whole/(whole + loose)))
        save(machine, str(Path(args[0])/(name + '.glb')), None, limit)
