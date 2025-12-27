"""字骨變形: the enemies of the five elements 金 木 水 火 土 and the two big ones 炎 森.

One family: dark steel in the joints, slanted eyes, every stroke a chain of folded plates. Each has a stance of its own:
金 stamps under its helmet, 木 reaches out with two blades, 水 rears like a cobra, 火 runs, 土 rams.

    blender/bone/build.sh elements.py [金 木 水 火 土 炎 森] [draft]
"""
import sys
from math import cos, radians, sin
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *


def steel(w, d, ridge=.05, crest=.40, up=0, lite=False, burn=False, dark=False):
    """The section of 尸 in metres: a low roof in front, a narrow polished bevel, flanks that run `d` to the back and a slot of
    light at their end. `up` is the side that looks to the sky (1 or -1): it is as bright as the front."""
    half = [(.80, 0., CUT), (1., -.036/d, FLANK), (.94, -max(.3, 1 - .045/d), LIGHT), (.80, -1., FLANK)]
    if lite:
        half = [(.80, 0., CUT), (1., -.034/d, FLANK), (.70, -1., FLANK)]
    paint = lambda side: [LACQUER if m == FLANK and side == up else m for _, _, m in half]
    right, left = paint(1), paint(-1)
    pts = [(ridge, crest*w/d, LACQUER)] + [(s, h, m) for (s, h, _), m in zip(half, right)]
    pts += [(-half[i][0], half[i][1], left[i - 1] if i else LACQUER) for i in range(len(half) - 1, -1, -1)]
    if burn:        # one face white-hot, the other glowing, so that the fold stays visible
        pts = [(s, h, CORE if i == 0 else LIGHT if m in (LACQUER, FLANK) else m) for i, (s, h, m) in enumerate(pts)]
    if dark:        # only one face keeps the lacquer
        pts = [(s, h, FLANK if i and m == LACQUER else m) for i, (s, h, m) in enumerate(pts)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [0, 1, len(pts) - 1]


class Beast(Trooper):
    """The character leans back by `lean` degrees and meets the board at z = `foot`. `narrow` pulls it together sideways.
    A place on it is (across, up along it, out of it), see `q`."""

    def __init__(self, name, high, wide, lean, foot, narrow=1., **gait):
        super().__init__(name, (wide, high), **gait)
        a = radians(lean)
        self.front = np.array((0, sin(a), cos(a)))
        self.q = lambda u, v, lift=0.: np.array((u*narrow, v*cos(a) + lift*sin(a), foot - v*sin(a) + lift*cos(a)))
        self.narrow, self.flip, self.stands = narrow, None, {}

    def hinge(self, name, at, under='body', phase=0., stands=0., **poses):
        """A joint at a place on the character. `stands`: how high the hip of a leg is."""
        self.joint(name, self.q(*at), under, phase, **poses)
        if stands:
            self.stands[name] = self.stance(stands)

    def put(self, name, soup, foot=None, fine=False):
        self.add(soup, name, self.stands.get(name, 0.) if foot is None else foot, fine, self.flip)

    def fold(self, stroke, name, rows, skew=(0, 0), kind=0., ridge=.05, lite=False, tips=(0, 0), front=None, crest=.40, swap=None, burn=False, dark=False, foot=None, caps=(FLANK, FLANK)):
        """A stroke or a part of one: its number, its joint, and rows (across, up, out, half width, depth) with a fold at each."""
        p = [self.q(*r[:3]) for r in rows]
        way = np.concatenate(([0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(p, p[1:])])))
        way = way/way[-1]
        w, d = max(r[3] for r in rows), max(r[4] for r in rows)
        front = self.front if front is None else front
        sky = np.cross(unit(p[-1] - p[0]), front)[1]
        section = steel(w, d, ridge, crest, int(np.sign(sky)) if abs(sky) > .3 else 0, lite or dark, burn, dark)
        self.put(name, plate(p, w, d, front, [(t, r[3]/w) for t, r in zip(way, rows)], [(t, r[4]/d) for t, r in zip(way, rows)], skew,
                             section, 2, caps, stroke % 10 + kind, swap, sink=0, fine=1, tips=tips), foot)

    def core(self, name, a, b, w, d=None, mat=STEEL):
        """The dark steel or the light between two plates."""
        self.put(name, sweep([(*self.q(*a), w, d or w), (*((self.q(*a) + self.q(*b))/2), w, d or w), (*self.q(*b), w, d or w)],
                             (np.array([(-1, -.5), (-1, .5), (0, 1), (1, .5), (1, -.5), (0, -1)]), [mat]*6, [True]*6), self.front, 2, caps=(mat, mat), phase=PART), fine=mat == STEEL)

    def claw(self, name, rows, mat=(SECOND, FLANK), foot=None):
        """A limb that is no stroke: places on the board (x, y, z, half width, depth)."""
        rows = [(r[0]*self.narrow, *r[1:]) for r in rows]
        self.put(name, sweep(rows, (np.array([(-1, -.2), (0, 1), (1, -.2), (0, -.9)]), [mat[0], mat[0], mat[1], mat[1]], [True]*4), (0, .5, 1), len(rows)*2 - 1, phase=PART), foot)

    def eyes(self, stroke, name, inner, outer, wide=.05, deep=.05):
        for e in (-1, 1):
            self.put(name, lamp(self.q(inner[0]*e, *inner[1:]), self.q(outer[0]*e, *outer[1:]), wide, deep, self.front, phase=stroke % 10, fine=4))

    def both(self):
        """The left half is the mirror of the right one."""
        for e, side in ((-1, 'L'), (1, 'R')):
            self.flip = MIRROR if e < 0 else None
            yield e, side
        self.flip = None


FLAT = (0, .04, 1)      # a foot lies level on the board, however the character leans


# ------------------------------------------------------------ the small ones

def metal():
    """金: a guardian under a helmet. 人 is the helmet, the first bar holds the eyes, the dots are its fangs, the last bar its two feet."""
    b = Beast('金', 1.62, 1.55, 12, .24, .84, tempo=7.5, stride=.11, step=.10, glance=.42)
    b.hinge('body', (0, .75, 0), None, bob=((0, 0, 0), (0, .04, 0)), sin=((0, 0, 5), (.02, 0, 0)), warn=((-12, 0, 0), (0, -.06, -.12)), strike=((20, 0, 0), (0, -.05, .30)),
            hit=((-13, 0, 6), (0, 0, -.10)), fall=((40, 0, 10), (0, -.36, .16)))
    # The helmet lifts and shows the eyes, then it comes down like a hammer.
    b.hinge('roof', (0, 1.35, -.10), bob=((0, 0, 0), (0, .025, 0)), idle=((1.5, 0, 0), (0, .01, 0)), warn=((-20, 0, 0), (0, .12, -.04)), strike=((24, 0, 0), (0, -.09, .14)), hit=((-10, 0, 8), (0, .05, 0)))
    b.hinge('jaw', (0, .60, .10), bob=((0, 0, 0), (0, -.015, 0)), warn=((0, 0, 0), (0, -.06, .03)), strike=((0, 0, 0), (0, .09, .05)))
    for e, s in b.both():
        no = int(e > 0)
        b.hinge('foot' + s, (.36*e, .50, .0), phase=0. if e > 0 else pi, stands=.42)
        b.hinge('back' + s, (.10*e, .52, -.16), phase=pi if e > 0 else 0., stands=.60)
        # Steep at the ridge and flat at the eaves, and the point leans back: seen from above it is still a roof.
        b.fold(no, 'roof', [(.52, 1.18, .05, .105, .28), (.68, 1.07, .08, .125, .28), (.83, 1.03, .16, .075, .18), (.96, 1.10, .28, .006, .03)], ridge=-.15)
        b.fold(no, 'roof', [(.21, 1.50, .05, .100, .32), (.40, 1.30, .12, .140, .36), (.62, 1.14, .15, .115, .26)], (.0, -.6), ridge=-.15)
        b.fold(no, 'roof', [(-.005, 1.97, -.09, .010, .08), (.095, 1.71, .08, .112, .34), (.27, 1.44, .17, .115, .34)], (0, -.6), kind=.5, ridge=-.15)
        b.fold(5 + no, 'jaw', [(.45, .53, .08, .070, .16), (.36, .40, .12, .078, .18), (.20, .23, .10, .008, .03)], (-.5, 0), lite=True, swap={LACQUER: CUT})
        b.fold(7, 'foot' + s, [(.02, .13, .02, .100, .30), (.44, .13, .10, .118, .40), (.68, .13, .14, .125, .36), (.93, .05, .28, .010, .05)], kind=.25, ridge=-.15, front=FLAT)
        b.claw('back' + s, [(.08, .56, -.16, .11, .12), (.32, .50, -.44, .14, .15), (.38, .0, -.36, .07, .09)], (FLANK, FLANK))
        b.core('foot' + s, (.10, .13, -.14), (.50, .13, -.14), .05, .08)
    b.fold(2, 'body', [(-.46, .97, -.02, .02, .12), (-.32, .96, .05, .085, .22), (.32, .96, .05, .085, .22), (.46, .97, -.02, .02, .12)], kind=.25, lite=True)
    b.eyes(2, 'body', (.12, .930, .095), (.39, 1.015, .065), .046)
    b.fold(3, 'body', [(-.66, .69, -.04, .01, .08), (-.48, .665, .05, .082, .26), (.48, .665, .05, .082, .26), (.66, .69, -.04, .01, .08)], kind=.25)
    b.fold(4, 'body', [(0, 1.40, -.10, .075, .22), (0, .90, -.02, .080, .26), (0, .60, .07, .095, .32), (0, .17, .05, .080, .28)], kind=.75)
    return b


def wood():
    """木: a walking tree of straight beams, sawn off at a slant. The vertical is the trunk, the bar two arms that end in
    blades, the falling strokes two legs on roots."""
    b = Beast('木', 1.5, 1.5, 12, .12, .86, tempo=5.6, stride=.24, step=.14)
    b.hinge('body', (0, .5, 0), None, bob=((0, 0, 0), (0, .03, 0)), sin=((0, 0, 5), (.03, 0, 0)), idle=((1.5, 0, 1.5), (0, 0, 0)), warn=((-16, 0, 0), (0, .02, -.12)), strike=((22, 0, 0), (0, -.06, .26)),
            hit=((-14, 0, 6), (0, 0, -.10)), fall=((62, 0, 6), (0, -.30, .10)))
    b.hinge('head', (0, .98, -.05), sin=((0, 0, -6), (0, 0, 0)), idle=((3, 0, 2), (0, 0, 0)), warn=((-14, 0, 0), (0, 0, 0)), strike=((22, 0, 0), (0, 0, 0)))
    for e, s in b.both():
        no = 2 + int(e > 0)
        b.hinge('arm' + s, (.12*e, 1.06, -.04), idle=((0, 0, 3*e), (0, 0, 0)), sin=((0, 7, 0), (0, 0, 0)), warn=((0, 22*e, 34*e), (0, 0, 0)), strike=((0, -46*e, -8*e), (0, 0, .04)), hit=((0, 12*e, 10*e), (0, 0, 0)))
        b.hinge('scythe' + s, (.55*e, 1.06, .0), 'arm' + s, cos=((0, 5, 0), (0, 0, 0)), warn=((0, 10*e, 34*e), (0, 0, 0)), strike=((0, -44*e, -10*e), (0, 0, 0)))
        b.hinge('leg' + s, (.08*e, .86, -.02), phase=0. if e > 0 else pi, stands=.86)
        b.hinge('back' + s, (.08*e, .56, -.16), phase=pi*(.5 if e > 0 else 1.5), stands=.60)
        b.fold(0, 'arm' + s, [(.13, 1.06, .02, .100, .30), (.34, 1.06, .05, .112, .34), (.56, 1.06, .04, .100, .26)], (0, -.5), ridge=-.1, kind=.25)
        b.core('arm' + s, (.05, 1.04, -.10), (.62, 1.05, -.06), .05, .08)
        b.fold(0, 'scythe' + s, [(.55, 1.06, .05, .092, .18), (.70, 1.06, .07, .118, .20), (.90, 1.06, .14, .080, .08)], (.5, 1.6), ridge=-.45, swap={FLANK: CUT})
        b.fold(no, 'leg' + s, [(.11, .87, .02, .095, .30), (.21, .66, .08, .112, .36), (.33, .42, .10, .095, .28)], (-.7, .5))
        b.core('leg' + s, (.08, .84, -.08), (.36, .34, .0), .05, .07, LIGHT)
        b.fold(no, 'leg' + s, [(.34, .40, .09, .088, .24), (.43, .24, .10, .110, .28), (.54, .05, .13, .098, .22)], (.5, -.95), kind=.5)
        # Side roots and the two behind it.
        b.claw('leg' + s, [(.46, .16, .16, .06, .06), (.50, .09, .34, .045, .05), (.48, .0, .48, .006, .01)])
        b.claw('back' + s, [(.08, .56, -.16, .08, .08), (.26, .50, -.44, .09, .10), (.36, .0, -.72, .010, .02)])
        b.put('arm' + s, lamp(b.q(.19, 1.020, .115), b.q(.43, 1.105, .120), .046, .05, b.front, fine=4))
    b.fold(1, 'head', [(0, 1.63, .14, .135, .26), (0, 1.26, .09, .155, .40), (0, .98, .06, .140, .40)], (-1.5, 0), kind=.5, caps=(CUT, FLANK))
    b.fold(1, 'body', [(0, .90, .05, .135, .38), (0, .64, .08, .155, .44), (0, .17, .05, .128, .30)], (0, 1.2))
    b.core('body', (0, 1.02, -.12), (0, .84, -.12), .10, .16, LIGHT)
    return b


def water():
    """水: a cobra of steel that rears on its tail. Its body is the hook, the bent stroke and the two on the right are fins like blades."""
    b = Beast('水', 1.5, 1.5, 8, .10, .88, tempo=5., stride=.13, step=.06)
    b.hinge('body', (0, .45, 0), None, sin=((0, 7, 6), (.05, 0, 0)), cos=((4, 0, 0), (0, .02, 0)), idle=((2, 0, 0), (0, .02, 0)), warn=((-20, 0, 0), (0, .08, -.14)), strike=((26, 0, 0), (0, -.06, .28)),
            hit=((-15, 0, 7), (0, 0, -.12)), fall=((50, 0, 24), (0, -.30, .10)))
    b.hinge('head', (0, 1.02, -.08), sin=((0, 0, -11), (0, 0, 0)), cos=((0, 9, 0), (0, 0, 0)), idle=((4, 0, 0), (0, 0, 0)), warn=((-18, 0, 0), (0, .04, -.04)), strike=((34, 0, 0), (0, -.02, .12)))
    b.hinge('tail', (0, .62, -.10), stands=.62, warn=((8, 0, 0), (0, 0, 0)), strike=((-14, 0, 0), (0, 0, 0)))
    # The sting lies on the board and lashes up when the head comes down.
    b.hinge('sting', (0, .12, .16), 'tail', cos=((0, 12, 0), (0, 0, 0)), warn=((0, 26, -16), (0, .04, -.06)), strike=((-34, -30, 0), (0, .26, .34)))
    b.hinge('finL', (-.15, 1.0, -.02), phase=0., stands=1.0, idle=((0, 0, -2), (0, 0, 0)), warn=((0, -14, -18), (0, 0, 0)), strike=((0, 34, 6), (0, 0, .06)))
    b.hinge('wing', (.08, .82, -.02), sin=((0, 0, 7), (0, 0, 0)), idle=((0, 0, 3), (0, 0, 0)), warn=((0, 16, 20), (0, 0, 0)), strike=((0, -52, -8), (0, 0, .06)))
    b.hinge('finR', (.10, .80, -.02), phase=pi, stands=.80, warn=((0, 10, 14), (0, 0, 0)), strike=((0, -24, 0), (0, 0, .04)))
    b.fold(0, 'head', [(0, 1.55, .46, .008, .04), (0, 1.40, .36, .125, .16), (0, 1.24, .20, .185, .24), (0, 1.02, .04, .080, .24)], kind=.5)
    b.fold(0, 'body', [(0, 1.02, -.02, .075, .24), (0, .84, -.08, .115, .34), (0, .62, -.08, .080, .28)])
    b.fold(0, 'tail', [(0, .60, -.08, .080, .26), (0, .38, .0, .115, .32), (0, .13, .16, .080, .26)])
    b.core('body', (0, 1.10, -.12), (0, .54, -.14), .05, .08, LIGHT)
    b.fold(0, 'sting', [(.07, .11, .16, .050, .20), (-.08, .08, .26, .090, .24), (-.24, .12, .40, .055, .14), (-.42, .30, .58, .005, .02)], ridge=.2, foot=.6)
    b.fold(1, 'finL', [(-.80, .98, .06, .006, .03), (-.56, 1.03, .06, .085, .22), (-.17, 1.06, .02, .070, .22)], (0, .6), ridge=-.2, kind=.25)
    b.fold(1, 'finL', [(-.17, 1.13, .08, .030, .16), (-.22, .94, .14, .115, .26), (-.35, .62, .12, .075, .22)], (-.8, .4))
    b.fold(1, 'finL', [(-.35, .59, .10, .060, .20), (-.45, .42, .10, .115, .24), (-.60, .22, .14, .065, .16), (-.86, .02, .28, .005, .02)], (-.3, 0))
    b.fold(2, 'wing', [(.80, 1.30, .18, .005, .02), (.58, 1.13, .12, .085, .18), (.15, .83, .02, .050, .18)], (0, -.3))
    b.fold(3, 'finR', [(.13, .84, .02, .055, .22), (.25, .66, .10, .110, .28), (.38, .48, .10, .080, .22)], (-.3, .4))
    b.fold(3, 'finR', [(.39, .44, .08, .065, .20), (.51, .29, .10, .120, .24), (.66, .15, .16, .070, .16), (.90, .02, .28, .006, .02)], (-.3, 0))
    b.core('body', (-.26, .92, -.02), (.0, .84, -.14), .05, .07)
    b.core('body', (.24, .72, -.04), (.0, .80, -.14), .05, .07)
    b.eyes(0, 'head', (.040, 1.20, .255), (.165, 1.34, .325), .040)
    return b


def flame(b, no, x, y, w, h, bold, reach=(-.44, .76, .92)):
    """火 in a field, its strokes from number `no` on: 人 runs, the two dots burn in its fists. Its joints exist already."""
    at = lambda u, v, lift, wide, d: (x + u*w, y + v*h, lift, wide*bold, d*bold)
    spot = lambda u, v, lift: b.q(x + u*w, y + v*h, lift)
    head, legs = 'head', ['legL', 'legR']
    b.fold(no + 2, head, [at(.05, 1.02, .26, .008, .04), at(.03, .87, .18, .110, .24), at(0, .72, .12, .155, .34), at(-.02, .57, .08, .095, .30)], kind=.5)
    b.fold(no + 2, legs[0], [at(-.03, .56, .06, .090, .30), at(-.11, .43, .14, .150, .38), at(-.27, .28, .20, .090, .28)], (-.3, .4))
    b.fold(no + 2, legs[0], [at(-.28, .26, .20, .075, .24), at(-.40, .16, .18, .120, .28), at(-.56, .08, .20, .070, .18), at(-.84, .01, .32, .006, .03)], (-.3, 0))
    b.core(legs[0], at(.0, .60, -.02, 0, 0)[:3], at(-.33, .22, .08, 0, 0)[:3], .05*bold, .07*bold, LIGHT)
    b.fold(no + 3, legs[1], [at(.09, .55, .0, .065, .26), at(.19, .42, .06, .140, .36), at(.33, .27, .06, .090, .28)], (-.4, .4))
    b.fold(no + 3, legs[1], [at(.34, .25, .04, .075, .24), at(.46, .16, .02, .125, .28), at(.62, .08, .08, .075, .18), at(.88, .01, .20, .006, .03)], (-.3, 0))
    b.core(legs[1], at(.02, .60, -.04, 0, 0)[:3], at(.40, .20, -.04, 0, 0)[:3], .05*bold, .07*bold, LIGHT)
    lick = lambda p: -max(0., (p[1] - spot(0, .66, 0)[1])/h)*1.6     # the tips flicker
    b.fold(no, 'fistL', [at(reach[0], reach[2], .10, .005, .02), at((reach[0] - .60)/2, .72, .14, .075, .18), at(-.60, .57, .14, .115, .22), at(-.66, .47, .12, .030, .10)], lite=True, burn=True, foot=lick)
    b.fold(no + 1, 'fistR', [at(reach[1], reach[2] + .02, .10, .005, .02), at((reach[1] + .46)/2, .74, .14, .085, .18), at(.48, .60, .14, .110, .22), at(.38, .49, .12, .030, .10)], lite=True, burn=True, foot=lick)
    for e, x1, v1 in ((-1, .60, .56), (1, .48, .58)):       # a dark arm from the shoulder to the fire
        rows = [(*spot(.02*e, .68, -.10), .05*bold, .06*bold), (*spot(.32*e, .56, -.12), .06*bold, .07*bold), (*spot(x1*e, v1, .06), .05*bold, .05*bold)]
        b.claw('fistL' if e < 0 else 'fistR', [(r[0]/b.narrow, *r[1:]) for r in rows], (STEEL, STEEL))
    # The flame streams back from its neck.
    rows = [(*spot(.02, .72, -.12), .11*bold, .10*bold), (*spot(.02, .74, -.32), .10*bold, .09*bold), (*spot(.03, .80, -.56), .006, .01)]
    b.claw(head, [(r[0]/b.narrow, *r[1:]) for r in rows], (SECOND, LIGHT), foot=lambda p: -max(0., -p[2] - .1)*1.4)


def fire():
    """火: a running flame."""
    b = Beast('火', 1.5, 1.5, 4, .05, .88, tempo=11., stride=.30, step=.20, flutter=.12)
    b.hinge('body', (0, .85, 0), None, bob=((0, 0, 0), (0, .07, 0)), sin=((0, 6, 3), (0, 0, 0)), idle=((2, 0, 0), (0, 0, 0)), warn=((-20, 0, 0), (0, -.08, -.18)), strike=((26, 0, 0), (0, .06, .42)),
            hit=((-17, 0, 8), (0, 0, -.14)), fall=((64, 0, 14), (0, -.36, .20)))
    b.hinge('head', (0, .92, -.02), cos=((6, 0, 0), (0, 0, 0)), sin=((0, -6, 0), (0, 0, 0)), warn=((-10, 0, 0), (0, 0, 0)), strike=((-14, 0, 0), (0, 0, 0)))
    b.hinge('fistL', (0, 1.02, -.12), sin=((0, -26, 0), (0, 0, 0)), warn=((0, -34, -14), (0, .05, 0)), strike=((0, 58, 0), (0, -.04, .16)), hit=((0, 0, -14), (0, 0, 0)))
    b.hinge('fistR', (0, 1.02, -.12), sin=((0, -26, 0), (0, 0, 0)), warn=((0, 34, 14), (0, .05, 0)), strike=((0, -58, 0), (0, -.04, .16)), hit=((0, 0, 14), (0, 0, 0)))
    b.hinge('legL', (0, .86, 0), phase=0., stands=.86)
    b.hinge('legR', (0, .86, 0), phase=pi, stands=.86)
    flame(b, 0, 0, 0, 1., 1.52, 1.)
    b.eyes(2, 'head', (.030, 1.05, .235), (.140, 1.16, .195), .040)
    return b


def earth():
    """土: a golem of three blocks. The vertical is neck and head, the short bar its shoulders with the eyes, the long one its two fists."""
    b = Beast('土', 1.4, 1.58, 18, .34, .88, tempo=5., stride=.09, step=.10, glance=.42)
    b.hinge('body', (0, .45, -.1), None, bob=((0, 0, 0), (0, .05, 0)), sin=((0, 0, 7), (.03, 0, 0)), warn=((-16, 0, 0), (0, .08, -.14)), strike=((22, 0, 0), (0, -.12, .20)),
            hit=((-6, 0, 4), (0, 0, -.05)), fall=((26, 0, 14), (0, -.40, .10)))
    b.hinge('head', (0, .80, -.05), sin=((0, 0, -4), (0, 0, 0)), idle=((2, 0, 0), (0, 0, 0)), warn=((-12, 0, 0), (0, .05, 0)), strike=((16, 0, 0), (0, -.05, .08)))
    for e, s in b.both():
        # It lifts both fists and lets them fall.
        b.hinge('foot' + s, (.10*e, .42, -.05), phase=0. if e > 0 else pi, stands=.45, warn=((-26, 0, 12*e), (0, .34, -.04)), strike=((14, 0, 0), (0, -.02, .20)))
        b.hinge('back' + s, (.08*e, .56, -.24), phase=pi if e > 0 else 0., stands=.60)
        b.fold(0, 'head', [(.40, .87, .06, .155, .36), (.52, .87, .06, .165, .36), (.68, .90, .02, .050, .16)], (.3, 0), ridge=-.2, crest=.3)
        b.fold(2, 'foot' + s, [(.16, .22, .08, .165, .40), (.30, .22, .10, .175, .44), (.44, .22, .10, .175, .44)], ridge=-.2, crest=.3, kind=.25, front=FLAT)
        b.fold(2, 'foot' + s, [(.40, .23, .16, .180, .46), (.54, .23, .20, .215, .52), (.78, .23, .20, .215, .52), (.92, .21, .16, .130, .36)], ridge=-.2, crest=.3, kind=.5, front=FLAT)
        # Three knuckles, and a hind leg that hides behind the neck.
        for x in (.54, .67, .80):
            b.claw('foot' + s, [(x, .20, .50, .048, .08), (x, .12, .58, .044, .07), (x, .03, .58, .014, .02)], (CUT, SECOND))
        b.claw('back' + s, [(.08, .56, -.24, .15, .16), (.26, .50, -.52, .16, .18), (.28, .0, -.62, .10, .12)])
    b.fold(0, 'head', [(-.44, .87, .10, .165, .40), (-.34, .87, .16, .195, .46), (.34, .87, .16, .195, .46), (.44, .87, .10, .165, .40)], ridge=-.2, kind=.25, crest=.3)
    b.fold(1, 'head', [(0, 1.47, .22, .125, .26), (0, 1.38, .20, .185, .36), (0, 1.04, .10, .205, .46)], kind=.5, crest=.3)
    b.fold(1, 'body', [(0, .70, .04, .175, .44), (0, .52, .10, .205, .50), (0, .34, .06, .205, .48)], kind=.75, crest=.3)
    b.fold(2, 'body', [(-.34, .22, .13, .165, .44), (.34, .22, .13, .165, .44)], ridge=-.2, crest=.3, kind=.25, front=FLAT, foot=.5)
    b.core('body', (0, .95, -.22), (0, .25, -.18), .13, .12, LIGHT)
    b.eyes(0, 'head', (.11, .82, .225), (.39, .94, .185), .060)
    return b


# ------------------------------------------------------------ the big ones

def blaze():
    """炎: a brazier on two wide legs, and a tall flame that grows out of it. The dots are the fires it carries."""
    b = Beast('炎', 2.05, 1.9, 12, .30, .96, tempo=5.6, stride=.24, step=.16, flutter=.16, glance=.42)
    b.hinge('body', (0, .60, 0), None, bob=((0, 0, 0), (0, .05, 0)), sin=((0, 0, 4), (.02, 0, 0)), warn=((-13, 0, 0), (0, -.06, -.14)), strike=((18, 0, 0), (0, -.08, .26)),
            hit=((-7, 0, 3), (0, 0, -.06)), fall=((56, 0, 12), (0, -.34, .24)))
    b.hinge('head', (0, .60, -.02), sin=((0, -5, 0), (0, 0, 0)), warn=((-6, 0, 0), (0, .03, 0)), strike=((4, 0, 0), (0, 0, 0)))
    for e, s in ((-1, 'L'), (1, 'R')):
        b.hinge('fist' + s, (.20*e, .78, -.12), sin=((0, 0, -3), (0, 0, 0)), warn=((0, 14*e, 14*e), (0, .04, 0)), strike=((0, -38*e, -6*e), (0, -.02, .16)))
        b.hinge('leg' + s, (.10*e, .58, 0), phase=0. if e < 0 else pi, stands=.58)
    # The flame draws itself up, then it falls forward over the brazier.
    b.hinge('body2', (0, 1.02, .02), 'head', sin=((0, 0, 6), (0, 0, 0)), idle=((2, 0, 2), (0, .02, 0)), warn=((-18, 0, 0), (0, .08, -.04)), strike=((14, 0, 0), (0, .04, .16)), hit=((-10, 0, 7), (0, 0, 0)))
    b.hinge('head2', (0, 1.46, -.02), 'body2', cos=((4, 0, 0), (0, 0, 0)), sin=((0, 0, -7), (0, 0, 0)), warn=((-10, 0, 0), (0, .05, 0)), strike=((8, 0, 0), (0, 0, .04)))
    for e, s in ((-1, 'L'), (1, 'R')):
        b.hinge('fist%s2' % s, (0, 1.50, -.12), 'body2', sin=((0, -12, 0), (0, 0, 0)), warn=((0, 26*e, 16*e), (0, .05, 0)), strike=((0, -50*e, 0), (0, 0, .12)))
    lick = lambda low, high: lambda p: -max(0., (p[1] - low)/high)*1.4      # the tips flicker
    for e, s in b.both():
        up = int(e > 0)
        # The brazier: legs like beams, a fire on either side.
        b.fold(6 + up, 'leg' + s, [(.10, .60, .04, .150, .42), (.30, .44, .13, .200, .50), (.52, .27, .16, .150, .38)], (-.5, .5))
        b.fold(6 + up, 'leg' + s, [(.52, .28, .15, .140, .34), (.70, .20, .18, .172, .36), (.88, .115, .24, .110, .26), (1.06, .02, .36, .006, .03)], (-.4, 0))
        b.core('leg' + s, (.06, .60, -.06), (.62, .20, .02), .08, .10, LIGHT)
        b.fold(4 + up, 'fist' + s, [(.90, 1.20, .08, .005, .03), (.80, .96, .14, .115, .24), (.70, .76, .15, .165, .30), (.62, .60, .12, .040, .12)], lite=True, burn=True, foot=lick(.80, .35))
        b.claw('fist' + s, [(.16, .74, -.16, .09, .10), (.42, .62, -.22, .10, .11), (.72, .68, -.06, .07, .08)], (STEEL, STEEL))
        # The flame: its legs are rooted between the breast and the fires.
        b.fold(2 + up, 'body2', [(.05, 1.44, .06, .085, .28), (.17, 1.25, .13, .135, .36), (.33, 1.08, .15, .100, .28), (.56, .98, .22, .006, .03)], (-.3, 0))
        b.fold(up, 'fist%s2' % s, [(.50, 2.00, .06, .005, .02), (.55, 1.76, .12, .100, .20), (.50, 1.55, .14, .130, .24), (.40, 1.40, .12, .035, .10)], lite=True, burn=True, foot=lick(1.6, .35))
        b.claw('fist%s2' % s, [(.02, 1.50, -.18, .06, .07), (.28, 1.40, -.20, .06, .07), (.48, 1.48, -.06, .045, .05)], (STEEL, STEEL))
    b.fold(6, 'head', [(0, 1.03, .18, .090, .26), (0, .84, .22, .270, .50), (0, .60, .14, .200, .46)], kind=.5)
    b.fold(2, 'head2', [(.05, 2.20, .22, .006, .04), (.03, 1.96, .20, .105, .26), (0, 1.70, .15, .165, .38), (0, 1.44, .08, .095, .32)], kind=.5)
    b.core('body2', (0, 1.50, -.10), (0, 1.00, -.06), .09, .12, LIGHT)
    b.eyes(2, 'head2', (.028, 1.63, .335), (.125, 1.73, .285), .036)
    b.eyes(6, 'head', (.045, .775, .455), (.205, .885, .375), .052)
    return b


def forest():
    """森: a tree with a broad crown stands on two that are its legs. Those are bark: one dark face, no light."""
    b = Beast('森', 2.05, 2.1, 12, .30, .98, tempo=4.6, stride=.22, step=.14, glance=.42)
    b.hinge('body', (0, .60, 0), None, bob=((0, 0, 0), (0, .03, 0)), sin=((0, 0, 3), (.03, 0, 0)), idle=((1, 0, 1), (0, 0, 0)), warn=((-13, 0, 0), (0, .02, -.14)), strike=((17, 0, 0), (0, -.08, .24)),
            hit=((-6, 0, 3), (0, 0, -.05)), fall=((44, 0, 16), (0, -.34, .20)))
    for e, tag in ((-1, 'A'), (1, 'B')):
        no, x = 4 if e < 0 else 8, .40*e
        b.hinge('tree' + tag, (x, .55, 0), sin=((0, 0, -4), (0, 0, 0)), idle=((0, 0, 1.5*e), (0, 0, 0)), warn=((0, 10*e, 0), (0, 0, 0)), strike=((6, -16*e, 0), (0, 0, .06)))
        b.fold(no, 'tree' + tag, [(x - .355, .70, .04, .080, .20), (x, .70, .10, .095, .30), (x + .355, .70, .04, .080, .20)], (-.8, .8), ridge=.1, kind=.25, dark=True)
        b.fold(no + 1, 'tree' + tag, [(x, 1.02, .08, .110, .28), (x, .60, .05, .125, .36), (x, .10, .04, .105, .28)], (-1.2, 1.2), ridge=.1, kind=.25, dark=True, caps=(CUT, FLANK))
        for g, s in ((-1, 'L'), (1, 'R')):
            b.hinge('leg' + tag + s, (x + .05*g, .58, 0), phase=pi*(e*g > 0), stands=.60)
            b.fold(no + 2 + (g > 0), 'leg' + tag + s, [(x + .08*g, .58, .03, .080, .28), (x + .20*g, .36, .09, .098, .32), (x + .34*g, .06, .13, .090, .24)], (-.7*g, .7*g), ridge=.1, kind=.25, dark=True)
    b.hinge('treeT', (0, 1.02, 0), sin=((0, 0, 4), (0, 0, 0)), idle=((1.5, 0, -1.5), (0, 0, 0)), warn=((-14, 0, 0), (0, .04, -.04)), strike=((22, 0, 0), (0, -.04, .22)), hit=((-6, 0, 5), (0, 0, 0)))
    for e, s in b.both():
        b.hinge('arm' + s, (.14*e, 1.68, -.04), 'treeT', idle=((0, 0, 3*e), (0, 0, 0)), warn=((0, 18*e, 28*e), (0, 0, 0)), strike=((0, -52*e, -10*e), (0, 0, .05)))
        b.fold(0, 'arm' + s, [(.15, 1.67, .02, .150, .34), (.52, 1.70, .08, .185, .40), (.94, 1.76, .18, .130, .16)], (0, 1.5), ridge=-.1, kind=.25)
        b.fold(2 + int(e > 0), 'treeT', [(.12, 1.54, .02, .120, .32), (.27, 1.33, .10, .145, .38), (.46, 1.07, .13, .125, .28)], (-.7, .7), kind=.25)
        b.put('arm' + s, lamp(b.q(.20, 1.64, .135), b.q(.48, 1.75, .150), .056, .05, b.front, fine=4))
    b.fold(1, 'treeT', [(0, 2.17, .12, .155, .30), (0, 1.88, .10, .175, .42), (0, 1.60, .06, .155, .38)], (-1.5, 0), kind=.5, caps=(CUT, FLANK))
    b.fold(1, 'treeT', [(0, 1.56, .05, .145, .36), (0, 1.36, .08, .165, .42), (0, 1.02, .05, .130, .28)], (0, 1.2), kind=.25)
    b.core('treeT', (0, 1.66, -.12), (0, 1.50, -.12), .10, .15, LIGHT)
    return b


MODELS = {'金': ('metal', metal, 2200), '木': ('wood', wood, 2200), '水': ('water', water, 2200), '火': ('fire', fire, 2200), '土': ('earth', earth, 2200),
          '炎': ('blaze', blaze, 3200), '森': ('forest', forest, 3200)}

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    for text in [a for a in args[1:] if a in MODELS] or MODELS:
        name, make, limit = MODELS[text]
        machine = make()
        build(machine, 0 if 'draft' in args else 64, .5)
        whole, loose = share(machine)
        size = np.array(machine.soups[text].v)
        print('GLB of the volume of', name, '%.0f%% are strokes,' % (100*whole/(whole + loose)), 'from', np.round(size.min(0), 2), 'to', np.round(size.max(0), 2), len(machine.names), 'joints')
        save(machine, str(Path(args[0])/(name + '.glb')), None, limit)
