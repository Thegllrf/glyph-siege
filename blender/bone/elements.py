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


def plane(lean, foot):
    """The character leans back by `lean` degrees and meets the board at z = `foot`. (across, up along it, out of it) -> place."""
    a = radians(lean)
    return (lambda u, v, lift=0.: np.array((u, v*cos(a) + lift*sin(a), foot - v*sin(a) + lift*cos(a)))), np.array((0, sin(a), cos(a)))


def steel(w, d, ridge=.05, crest=.40, up=0, lite=False, burn=False):
    """The section of 尸 in metres: a low roof in front, a narrow polished bevel, flanks that run `d` to the back and a slot of
    light at their end. `up` is the side that looks to the sky (1 or -1): it is as bright as the front."""
    half = [(.80, 0., CUT), (1., -.036/d, FLANK), (.94, -max(.3, 1 - .045/d), LIGHT), (.80, -1., STEEL)]
    if lite:
        half = [(.80, 0., CUT), (1., -.034/d, FLANK), (.70, -1., STEEL)]
    paint = lambda side: [LACQUER if m == FLANK and side == up else m for _, _, m in half]
    right, left = paint(1), paint(-1)
    pts = [(ridge, crest*w/d, LACQUER)] + [(s, h, m) for (s, h, _), m in zip(half, right)]
    pts += [(-half[i][0], half[i][1], left[i - 1] if i else LACQUER) for i in range(len(half) - 1, -1, -1)]
    if burn:        # one face white-hot, the other glowing, so that the fold stays visible
        pts = [(s, h, CORE if i == 0 else LIGHT if m in (LACQUER, FLANK) else m) for i, (s, h, m) in enumerate(pts)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [0, 1, len(pts) - 1]


class Beast:
    """Pieces by the name of the joint that moves them."""

    def __init__(self, lean, foot):
        self.q, self.front = plane(lean, foot)
        self.pieces, self.flip = {}, None

    def put(self, name, soup):
        self.pieces.setdefault(name, Soup()).merge(soup, self.flip)

    def fold(self, name, rows, skew=(0, 0), phase=0., ridge=.05, lite=False, tips=(0, 0), front=None, crest=.40, swap=None, burn=False, caps=(FLANK, FLANK)):
        """A stroke or a part of one: rows (across, up, out, half width, depth), a fold at each of them."""
        p = [self.q(*r[:3]) for r in rows]
        way = np.concatenate(([0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(p, p[1:])])))
        way = way/way[-1]
        w, d = max(r[3] for r in rows), max(r[4] for r in rows)
        front = self.front if front is None else front
        sky = np.cross(unit(p[-1] - p[0]), front)[1]
        section = steel(w, d, ridge, crest, int(np.sign(sky)) if abs(sky) > .3 else 0, lite, burn)
        self.put(name, plate(p, w, d, front, [(t, r[3]/w) for t, r in zip(way, rows)], [(t, r[4]/d) for t, r in zip(way, rows)], skew,
                             section, 2, caps, phase, swap, sink=0, fine=1, tips=tips))

    def core(self, name, a, b, w, d=None, mat=STEEL):
        """The dark steel between two plates."""
        self.put(name, sweep([(*self.q(*a), w, d or w), (*((self.q(*a) + self.q(*b))/2), w, d or w), (*self.q(*b), w, d or w)],
                             (np.array([(-1, -.5), (-1, .5), (0, 1), (1, .5), (1, -.5), (0, -1)]), [mat]*6, [True]*6), self.front, 2, caps=(mat, mat), phase=PART))

    def claw(self, name, rows, mat=(SECOND, FLANK), phase=PART):
        """A limb that is no stroke: rows as in `fold`, but places on the board: (x, y, z, half width, depth)."""
        self.put(name, sweep(rows, (np.array([(-1, -.2), (0, 1), (1, -.2), (0, -.9)]), [mat[0], mat[0], mat[1], mat[1]], [True]*4), (0, .5, 1), len(rows)*2 - 1, phase=phase))

    def eyes(self, name, inner, outer, wide=.05, deep=.05):
        for e in (-1, 1):
            self.put(name, lamp(self.q(inner[0]*e, *inner[1:]), self.q(outer[0]*e, *outer[1:]), wide, deep, self.front, fine=4))

    def both(self):
        """The left half is the mirror of the right one."""
        for e, side in ((-1, 'L'), (1, 'R')):
            self.flip = MIRROR if e < 0 else None
            yield side
        self.flip = None

    def machine(self, name, high):
        m = Machine()
        s = m.node(name, character=[high, high], ground=0.)
        for soup in self.pieces.values():
            s.merge(soup)
        return m


# ------------------------------------------------------------ the small ones

def metal():
    """金: a guardian under a helmet. 人 is the helmet, the first bar holds the eyes, the dots are its fangs, the last bar its two feet."""
    b = Beast(12, .24)
    for s in b.both():
        b.fold('roof', [(.54, 1.21, .04, .110, .28), (.68, 1.10, .06, .135, .30), (.82, 1.05, .12, .080, .20), (.96, 1.12, .24, .006, .03)], ridge=-.15)
        b.fold('roof', [(.24, 1.50, .10, .105, .34), (.46, 1.29, .14, .160, .38), (.67, 1.13, .14, .120, .26)], (.0, -.6), ridge=-.15)
        b.fold('roof', [(-.03, 1.77, .12, .030, .24), (.14, 1.60, .21, .140, .42), (.38, 1.38, .24, .110, .32)], (.9, -.6), phase=.5, ridge=-.15)
        b.fold('fang' + s, [(.45, .53, .08, .070, .16), (.36, .40, .12, .078, .18), (.20, .23, .10, .008, .03)], (-.5, 0), lite=True, swap={LACQUER: CUT})
        b.fold('foot' + s, [(.02, .11, .02, .095, .30), (.44, .11, .10, .115, .40), (.68, .11, .14, .125, .36), (.92, .03, .28, .010, .05)], phase=.25, ridge=-.15)
        b.claw('back' + s, [(.08, .56, -.16, .11, .12), (.32, .50, -.44, .14, .15), (.38, .0, -.36, .07, .09)], (FLANK, FLANK))
        b.core('foot' + s, (.10, .10, -.14), (.50, .10, -.14), .05, .08)
    b.fold('brow', [(-.46, .97, -.02, .02, .12), (-.32, .96, .05, .085, .22), (.32, .96, .05, .085, .22), (.46, .97, -.02, .02, .12)], phase=.25, lite=True)
    b.eyes('brow', (.12, .930, .10), (.37, 1.015, .08), .046)
    b.fold('chest', [(-.66, .69, -.04, .01, .08), (-.48, .665, .05, .082, .26), (.48, .665, .05, .082, .26), (.66, .69, -.04, .01, .08)], phase=.25)
    b.fold('chest', [(0, 1.40, -.10, .075, .22), (0, .90, -.02, .080, .26), (0, .60, .07, .095, .32), (0, .17, .05, .080, .28)], phase=.75)
    return b.machine('金', 1.62)


def wood():
    """木: a walking tree. The vertical is the trunk, the bar two arms that end in scythes, the falling strokes two root legs."""
    b = Beast(12, .12)
    b.fold('head', [(0, 1.56, .30, .010, .05), (0, 1.38, .16, .115, .30), (0, 1.14, .08, .165, .42), (0, .96, .06, .135, .40)], phase=.5)
    b.fold('trunk', [(0, .90, .05, .120, .38), (0, .66, .08, .165, .46), (0, .34, .06, .115, .34), (0, .03, .06, .012, .06)], phase=0.)
    b.core('trunk', (0, 1.02, -.12), (0, .84, -.12), .10, .16, LIGHT)
    for s in b.both():
        b.fold('arm' + s, [(.15, 1.02, .02, .085, .30), (.32, 1.03, .06, .150, .38), (.50, 1.03, .03, .100, .28)], (0, -.5), ridge=-.1, phase=.25)
        b.core('arm' + s, (.05, 1.0, -.10), (.60, 1.02, -.06), .05, .08)
        b.fold('scythe' + s, [(.50, 1.04, .02, .075, .20), (.62, 1.03, .06, .130, .22), (.76, 1.0, .16, .085, .14), (.94, .90, .36, .006, .02)], (.4, 0), ridge=-.45, swap={FLANK: CUT})
        b.fold('leg' + s, [(.10, .88, .02, .085, .30), (.25, .69, .10, .145, .40), (.40, .47, .12, .095, .30)], (-.4, .4))
        b.core('leg' + s, (.08, .84, -.08), (.46, .36, .0), .05, .07, LIGHT)
        b.fold('foot' + s, [(.41, .43, .11, .080, .26), (.53, .27, .10, .130, .30), (.68, .12, .14, .075, .20), (.88, .02, .26, .006, .03)], (-.3, 0))
        # Side roots and the two behind it.
        b.claw('foot' + s, [(.56, .20, .10, .06, .06), (.62, .10, .30, .045, .05), (.60, .0, .46, .006, .01)])
        b.claw('back' + s, [(.08, .56, -.16, .08, .08), (.30, .50, -.44, .09, .10), (.44, .0, -.72, .010, .02)])
        # Broken boughs.
        b.claw('head', [(.08, 1.22, -.14, .07, .07), (.24, 1.36, -.26, .05, .06), (.30, 1.58, -.36, .006, .01)])
    b.eyes('head', (.185, .985, .20), (.42, 1.075, .20), .045)
    return b.machine('木', 1.5)


def water():
    """水: a cobra of steel that rears on its tail. Its body is the hook, the bent stroke and the two on the right are fins like blades."""
    b = Beast(8, .10)
    b.fold('head', [(0, 1.55, .46, .008, .04), (0, 1.40, .36, .125, .16), (0, 1.24, .20, .185, .24), (0, 1.02, .04, .080, .24)], phase=.5)
    b.fold('neck', [(0, 1.02, -.02, .075, .24), (0, .84, -.08, .115, .34), (0, .62, -.08, .080, .28)])
    b.fold('tail', [(0, .60, -.08, .080, .26), (0, .38, .0, .115, .32), (0, .13, .16, .080, .26)])
    b.core('neck', (0, 1.10, -.12), (0, .20, -.10), .05, .08, LIGHT)
    b.fold('sting', [(.07, .11, .16, .050, .20), (-.08, .07, .26, .090, .24), (-.24, .10, .40, .055, .14), (-.42, .27, .58, .005, .02)], ridge=.2)
    b.fold('finL', [(-.80, .98, .06, .006, .03), (-.56, 1.03, .06, .085, .22), (-.17, 1.06, .02, .070, .22)], (0, .6), ridge=-.2, phase=.25)
    b.fold('finL', [(-.17, 1.13, .08, .030, .16), (-.22, .94, .14, .115, .26), (-.35, .62, .12, .075, .22)], (-.8, .4))
    b.fold('footL', [(-.35, .59, .10, .060, .20), (-.45, .42, .10, .115, .24), (-.60, .22, .14, .065, .16), (-.86, .02, .28, .005, .02)], (-.3, 0))
    b.fold('finR', [(.80, 1.30, .18, .005, .02), (.58, 1.13, .12, .085, .18), (.15, .83, .02, .050, .18)], (0, -.3))
    b.fold('finR', [(.13, .84, .02, .055, .22), (.25, .66, .10, .110, .28), (.38, .48, .10, .080, .22)], (-.3, .4))
    b.fold('footR', [(.39, .44, .08, .065, .20), (.51, .29, .10, .120, .24), (.66, .15, .16, .070, .16), (.90, .02, .28, .006, .02)], (-.3, 0))
    b.core('neck', (-.26, .92, -.02), (.0, .84, -.14), .05, .07)
    b.core('neck', (.24, .72, -.04), (.0, .80, -.14), .05, .07)
    b.eyes('head', (.035, 1.20, .31), (.145, 1.33, .36), .038)
    return b.machine('水', 1.5)


def blaze_strokes(b, x, y, w, h, bold, tag='', reach=(-.44, .76, .92)):
    """火 in a field: 人 runs, the two dots burn in its fists."""
    at = lambda u, v, lift, wide, d: (x + u*w, y + v*h, lift, wide*bold, d*bold)
    b.fold('head' + tag, [at(.05, 1.02, .26, .008, .04), at(.03, .87, .18, .110, .24), at(0, .72, .12, .155, .34), at(-.02, .57, .08, .095, .30)], phase=.5)
    b.fold('legL' + tag, [at(-.03, .56, .06, .090, .30), at(-.11, .43, .14, .150, .38), at(-.27, .28, .20, .090, .28)], (-.3, .4))
    b.fold('footL' + tag, [at(-.28, .26, .20, .075, .24), at(-.40, .16, .18, .120, .28), at(-.56, .07, .20, .070, .18), at(-.84, .0, .32, .006, .03)], (-.3, 0))
    b.core('legL' + tag, at(.0, .60, -.02, 0, 0)[:3], at(-.33, .22, .08, 0, 0)[:3], .05*bold, .07*bold, LIGHT)
    b.fold('legR' + tag, [at(.09, .55, .0, .065, .26), at(.19, .42, .06, .140, .36), at(.33, .27, .06, .090, .28)], (-.4, .4))
    b.fold('footR' + tag, [at(.34, .25, .04, .075, .24), at(.46, .15, .02, .125, .28), at(.62, .07, .08, .075, .18), at(.88, .0, .20, .006, .03)], (-.3, 0))
    b.core('legR' + tag, at(.02, .60, -.04, 0, 0)[:3], at(.40, .20, -.04, 0, 0)[:3], .05*bold, .07*bold, LIGHT)
    b.fold('fistL' + tag, [at(reach[0], reach[2], .10, .005, .02), at((reach[0] - .60)/2, .72, .14, .075, .18), at(-.60, .57, .14, .115, .22), at(-.66, .47, .12, .030, .10)], (0, 0), lite=True, burn=True)
    b.fold('fistR' + tag, [at(reach[1], reach[2] + .02, .10, .005, .02), at((reach[1] + .46)/2, .74, .14, .085, .18), at(.48, .60, .14, .110, .22), at(.38, .49, .12, .030, .10)], (0, 0), lite=True, burn=True)
    for e, x1, v1 in ((-1, .60, .56), (1, .48, .58)):       # a dark arm from the shoulder to the fire
        b.claw('fist%s%s' % ('L' if e < 0 else 'R', tag), [(*b.q(*at(.02*e, .68, -.10, 0, 0)[:3]), .05*bold, .06*bold), (*b.q(*at(.32*e, .56, -.12, 0, 0)[:3]), .06*bold, .07*bold), (*b.q(*at(x1*e, v1, .06, 0, 0)[:3]), .05*bold, .05*bold)], (STEEL, STEEL))
    # The flame streams back from its neck.
    b.claw('head' + tag, [(*b.q(*at(.02, .74, -.12, 0, 0)[:3]), .11*bold, .10*bold), (*b.q(*at(.03, .80, -.36, 0, 0)[:3]), .10*bold, .09*bold), (*b.q(*at(.05, .92, -.66, 0, 0)[:3]), .006, .01)], (SECOND, LIGHT))


def fire():
    """火: a running flame."""
    b = Beast(4, .05)
    blaze_strokes(b, 0, 0, 1., 1.52, 1.)
    b.eyes('head', (.035, 1.06, .27), (.135, 1.16, .23), .038)
    return b.machine('火', 1.5)


def earth():
    """土: a golem of three blocks. The vertical is neck and head, the short bar its shoulders with the eyes, the long one its two fists."""
    b = Beast(18, .34)
    b.fold('head', [(0, 1.47, .22, .125, .26), (0, 1.38, .20, .185, .36), (0, 1.04, .10, .205, .46)], phase=.5, crest=.3)
    b.fold('neck', [(0, .70, .04, .175, .44), (0, .52, .10, .205, .50), (0, .34, .06, .205, .48)], phase=.75, crest=.3)
    b.core('neck', (0, .95, -.22), (0, .25, -.18), .13, .12, LIGHT)
    for s in b.both():
        b.fold('head', [(.40, .87, .06, .155, .36), (.52, .87, .06, .165, .36), (.68, .90, .02, .050, .16)], (.3, 0), ridge=-.2, crest=.3)
        b.fold('foot' + s, [(.02, .20, .02, .160, .40), (.34, .20, .08, .170, .44), (.44, .20, .08, .170, .44)], ridge=-.2, crest=.3, phase=.25)
        b.fold('foot' + s, [(.40, .20, .16, .180, .52), (.54, .20, .20, .215, .60), (.78, .20, .20, .215, .60), (.92, .18, .16, .130, .42)], ridge=-.2, crest=.3, phase=.5)
        # Three knuckles, and a hind leg that hides behind the neck.
        for x in (.54, .67, .80):
            b.claw('foot' + s, [(x, .24, .50, .055, .10), (x, .16, .62, .050, .08), (x, .03, .64, .014, .02)], (CUT, SECOND))
        b.claw('back' + s, [(.08, .56, -.24, .15, .16), (.26, .50, -.52, .16, .18), (.28, .0, -.62, .10, .12)])
    b.fold('head', [(-.44, .87, .10, .165, .40), (-.34, .87, .16, .195, .46), (.34, .87, .16, .195, .46), (.44, .87, .10, .165, .40)], ridge=-.2, phase=.25, crest=.3)
    b.eyes('head', (.10, .82, .24), (.35, .94, .23), .060)
    return b.machine('土', 1.4)


# ------------------------------------------------------------ the big ones

def blaze():
    """炎: a small flame stands on the fists of a large one."""
    b = Beast(12, .30)
    blaze_strokes(b, 0, 0, 1.12, 1.02, 1.10, reach=(-.58, .72, .97))
    blaze_strokes(b, 0, 1.03, .84, 1.03, .88, '2')
    b.eyes('head2', (.032, 1.745, .235), (.125, 1.835, .20), .034)
    b.eyes('head', (.040, .71, .29), (.155, .80, .25), .040)
    return b.machine('炎', 2.05)


def tree(b, x, y, w, h, bold, tag='', eyes=True):
    at = lambda u, v, lift, wide, d: (x + u*w, y + v*h, lift, wide*bold, d*bold)
    b.fold('head' + tag, [at(0, 1.02, .24, .010, .05), at(0, .90, .14, .115, .28), at(0, .75, .08, .160, .38), at(0, .62, .05, .130, .34)], phase=.5)
    b.fold('trunk' + tag, [at(0, .59, .05, .110, .34), at(0, .42, .07, .150, .40), at(0, .18, .05, .100, .28), at(0, .0, .05, .012, .06)])
    b.core('trunk' + tag, at(0, .68, -.12, 0, 0)[:3], at(0, .54, -.12, 0, 0)[:3], .09*bold, .14*bold, LIGHT)
    for e, s in ((-1, 'L'), (1, 'R')):
        b.flip = None
        k = lambda *r: at(r[0]*e, *r[1:])
        b.fold('arm' + s + tag, [k(.16, .67, .02, .080, .28), k(.40, .68, .06, .135, .34), k(.62, .67, .06, .095, .24), k(.92, .62, .28, .006, .03)], ridge=.2*e*-1, phase=.25)
        b.fold('leg' + s + tag, [k(.12, .58, .02, .070, .28), k(.28, .43, .10, .130, .34), k(.44, .28, .10, .090, .26)], (-.4*e, .4*e))
        b.fold('foot' + s + tag, [k(.45, .26, .09, .075, .22), k(.57, .16, .10, .115, .26), k(.70, .08, .14, .070, .16), k(.90, .0, .28, .006, .03)], (-.3*e, 0))


def forest():
    """森: one tree stands on the arms of two others."""
    b = Beast(12, .30)
    tree(b, -.54, 0, .56, 1.04, .84, 'A')
    tree(b, .54, 0, .56, 1.04, .84, 'B')
    tree(b, 0, 1.0, 1.08, 1.05, 1.10)
    b.eyes('head', (.20, 1.67, .22), (.46, 1.77, .22), .050)
    return b.machine('森', 2.05)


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
        print('GLB of the volume of', name, '%.0f%% are strokes,' % (100*whole/(whole + loose)), 'from', np.round(size.min(0), 2), 'to', np.round(size.max(0), 2))
        save(machine, str(Path(args[0])/(name + '.glb')), None, limit)
