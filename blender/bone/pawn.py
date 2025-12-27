"""字骨變形 卒: the foot soldier of the player's side. 亠 is its helmet, the two 人 are its arms in broad shoulder plates,
the long stroke of 十 the pole across its hips and the last one the leg it stands on. It carries a lance.

    blender-slots.sh blender/bone/build.sh pawn.py [draft]

One GLB with three meshes, in metres, for game/ally/pawn.gd: "pawn" stands on the board, "lance" turns about its own
origin and points to +Z, "flash" is the light at its mouth. In UV2.y: below 10 a stroke, 10 and more all the rest;
the two feet are 12 (left) and 13 (right).
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

SCALE = 1.34/1.74          # it is modelled larger than it is
LEAN = radians(20)
FACE = np.array((0, sin(LEAN), cos(LEAN)))
RING = np.array([(cos(t), sin(t)) for t in np.linspace(0, tau, 6, endpoint=False)])


def q(u, v, lift=0.):
    """The character leans back a little: v is the way up along it."""
    return np.array((u, v*cos(LEAN), .30 - v*sin(LEAN))) + FACE*lift


def pawn(m):
    s = m.node('pawn')
    slim = dict(front=FACE, section=lean_tier(), sink=0, stations=3, fine=1, tips=(0, .2), caps=(FLANK, FLANK))
    bar = dict(slim, section=low_tier(), tips=(0, 0), fine=2)
    point = ((0, .72), (.35, 1.04), (1, .04))
    # 亠: the crest and the brim of the helmet, two eyes below it.
    s.merge(plate([q(-.11, 1.74, .0), q(-.01, 1.58, .08), q(.09, 1.42, .10)], .125, .34, keys=((0, .10), (.5, 1.), (1, .85)), skew=(0, .4), phase=.25, **slim))
    s.merge(plate([q(-.66, 1.27, -.10), q(0, 1.31, .16), q(.66, 1.27, -.10)], .110, .50, keys=((0, .45), (.5, 1.10), (1, .45)), thick=((0, .5), (.5, 1), (1, .5)), skew=(.4, -.4), phase=.25, **bar))
    # The two 人: an arm that falls to a point and a shorter one that leans on it.
    for x, k in ((-.33, 0), (.33, 1)):
        s.merge(plate([q(x + .02, 1.11, .02), q(x - .04, .91, .12), q(x - .28, .62, .10)], .110, .36, keys=point, thick=((0, .7), (.35, 1), (1, .1)), skew=(-.4, 0), phase=.0, **slim))
        s.merge(plate([q(x + .03, .94, .0), q(x + .13, .79, .08), q(x + .29, .62, .06)], .100, .32, keys=((0, .35), (.6, 1.), (1, .55)), skew=(.3, -.7), phase=.25, **slim))
    # 十: the pole, and the leg.
    s.merge(plate([q(-.74, .45, -.02), q(0, .46, .14), q(.74, .45, -.02)], .105, .44, keys=((0, .60), (.5, 1.08), (1, .60)), thick=((0, .6), (.5, 1), (1, .6)), skew=(.5, -.5), phase=.25, **bar))
    s.merge(plate([q(0, .74, .02), q(0, .40, .16), q(0, -.01, .12)], .115, .44, keys=((0, .70), (.45, 1.05), (1, .10)), thick=((0, .7), (.45, 1), (1, .3)), skew=(-.4, 0), phase=.25, **slim))
    return s


def rest(m):
    s = m.soups['pawn']
    for e in (-1, 1):
        s.merge(lamp(q(.06*e, 1.15, .14), q(.23*e, 1.20, .11), .035, .03, FACE, fine=4, phase=PART))
    # What carries it: a neck, a spine, two legs behind that run.
    tube = lambda keys, mat, phase=PART: sweep(keys, (RING, [mat]*6, [False]*6), (0, .3, 1), len(keys), phase=phase, caps=(mat, mat))
    s.merge(tube([(*q(0, 1.32, -.14), .10, .10), (*q(0, .9, -.18), .13, .13), (*q(0, .50, -.16), .11, .11)], STEEL))
    greave = (np.array([(-1, -.2), (0, 1), (1, -.2), (.5, -1), (-.5, -1)]), [FLANK, FLANK, STEEL, STEEL, STEEL], [True]*5)
    for e, k in ((-1, 12.), (1, 13.)):
        s.merge(sweep([(.15*e, .60, -.04, .08, .10), (.26*e, .42, .05, .12, .13), (.31*e, .31, .09, .08, .09)], greave, (.2*e, .3, 1), 3, phase=k, caps=(STEEL, CUT)))
        s.merge(sweep([(.31*e, .35, .06, .07, .08), (.32*e, .20, -.02, .10, .12), (.33*e, .03, -.10, .06, .07)], greave, (.2*e, .2, 1), 3, phase=k, caps=(CUT, STEEL)))
        s.merge(sweep([(.33*e, .035, -.17, .06, .04), (.34*e, .045, .0, .09, .06), (.37*e, .015, .24, .02, .015)], greave, (0, 1, 0), 3, phase=k, caps=(STEEL, CUT)))


def lance(m):
    s = m.node('lance')
    a = dict(phase=PART, sink=0, stations=3, fine=1, section=lean_tier(), tips=(0, .3), caps=(FLANK, FLANK))
    ring = lambda keys, mats: sweep(keys, (RING, [mats]*6, [False]*6), (0, 1, 0), len(keys), phase=PART, caps=(mats, mats))
    s.merge(ring([(0, 0, -.62, .02, .02), (0, 0, -.45, .045, .045), (0, 0, .10, .045, .045)], STEEL))
    s.merge(ring([(0, .0, .08, .075, .075), (0, 0, .16, .075, .075)], CUT))
    s.merge(ring([(0, 0, .16, .055, .055), (0, 0, .62, .05, .05)], FLANK))
    s.merge(ring([(0, 0, .60, .07, .07), (0, 0, .70, .07, .07)], LIGHT))
    s.merge(edge_blade((0, -.05, .58), (0, .02, 1.42), (1, 0, 0), .16, .035, phase=PART + 10.5, count=12))
    s.merge(plate([(0, .06, -.30), (0, .09, -.05), (0, .06, .22)], .09, .10, (0, 1, 0), ((0, .5), (.5, 1.), (1, .4)), **a))


def flash(m):
    s = m.node('flash')
    star = (np.array([(-1, 0), (0, 1), (1, 0), (0, -1)]), [LIGHT]*4, [False]*4)
    for k in range(6):
        a = k*pi/3
        s.merge(sweep([(0, 0, 0, .05, .05), (cos(a)*.26, sin(a)*.26, .06, .004, .004)], star, (0, 0, 1), 2, phase=PART, caps=(LIGHT, LIGHT)))
    s.merge(sweep([(0, 0, -.05, .02, .02), (0, 0, .10, .08, .08), (0, 0, .62, .004, .004)], star, (0, 1, 0), 3, phase=PART, caps=(CORE, CORE)))


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    machine = Machine()
    pawn(machine)
    rest(machine)
    whole, loose = share(machine)
    print('GLB of the volume of pawn %.0f%% are strokes' % (100*whole/(whole + loose)))
    lance(machine)
    flash(machine)
    for soup in machine.soups.values():
        soup.v = [tuple(np.array(p)*SCALE) for p in soup.v]
        soup.size = [(a*SCALE, b*SCALE, c) for a, b, c in soup.size]
    if 'body' in args:      # to look at it with show.gd
        machine.soups['pawn'].merge(machine.soups['lance'], place((.51, .79, -.32)))
        for name in ('lance', 'flash'):
            del machine.soups[name], machine.parent[name]
    build(machine, 0 if 'draft' in args else 64, .5)
    save(machine, str(Path(args[0])/('pawn_body.glb' if 'body' in args else 'pawn.glb')), limit=2200)
