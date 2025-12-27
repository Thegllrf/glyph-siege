"""The second weapons that hover over the machine, in the lacquer of what grows on it: 雷 a bolt that stands in its cup,
月 the character itself with crescents around it, 箭 a quiver. Each in three levels that differ from afar, then the
blade that circles the machine, one arrow, and the arm that carries a module.

    build.sh arms.py [draft]    all.sh arms.py

Metres, the origin in the middle of the module, face to +Z. Its foot is .52 below.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from gear import *

FOOT = -.52


def seat(s):
    """The cup below every module: a lit ring and four petals."""
    s.merge(ring_([(.03, -.05), (.15, -.05), (.19, 0), (.12, .02), (.12, .05), (.19, .07), (.13, .12), (.03, .12)], [FLANK, LACQUER, CUT, LIGHT, CUT, LACQUER, FLANK, FLANK], 8), place((0, FOOT + .04, 0)))
    for k in range(4):
        s.merge(fold([(0, -.04, .13), (0, .08, .23), (0, .26, .25)], .10, .05, ((0, .5), (.45, 1.), (1, .02)), crisp=False, root=False), spin(45 + 90*k, (0, FOOT + .04, 0), 'y'))


def bolt(size):
    """⚡ as a stroke with two breaks, it burns in its middle."""
    path = [(0, 0, 0), (.13, .34, 0), (-.11, .50, 0), (.10, .92, 0), (-.03, 1.04, 0), (.05, 1.62, 0)]
    turns = np.concatenate(([0], np.cumsum([np.linalg.norm(np.subtract(a, b)) for a, b in zip(path[1:], path)])))
    s = Soup()
    for k, (w, v) in enumerate(((.085, .125), (.115, .115), (.125, .10), (.10, .085), (.085, .003))):     # five straight pieces, one over the other
        a, b = np.array(path[k]), np.array(path[k + 1])
        reach = unit(b - a)*.05
        s.merge(fold([a - reach*(k > 0), b + reach*(k < 4)], 1., .13, ((0, w), (1, v)), ((0, 1.), (1, .10 if k == 4 else 1.)), sect=FLAME, crisp=False, root=False))
    return Soup().merge(s, place(scale=size))


def rod(level):
    def make(s):
        seat(s)
        s.merge(bolt((.78, .84, .92)[level - 1]), place((0, FOOT + .10, 0)))
        for k in range((0, 2, 4)[level - 1]):       # Prongs like a halberd.
            side = -1 if k % 2 else 1
            low = k > 1
            s.merge(fold([(.04, 0, 0), (.30, .10, 0), (.40, .34, 0), (.34, .74, 0)], .085, .09, ((0, .7), (.35, 1.), (1, .01)), sect=EDGED, crisp=False, stations=5, root=False),
                    place((0, FOOT + (.10 if low else .34), 0), (side*(.80 if low else 1.), 0, 0), Y, Z) @ spin(-24 if low else 0))
    return make


def crescent(r, wide, thick, sweep=2.5, sides=8):
    """A sickle around the origin: its bright edge outside, a line of light behind it."""
    a = np.linspace(-sweep/2, sweep/2, 7)
    return fold([(r*sin(t), r*cos(t), 0) for t in a], wide/2, thick, ((0, .02), (.28, .74), (.5, 1.), (.72, .74), (1, .02)), sect=EDGE_UP, crisp=False, stations=sides, root=False)


EDGE_UP = section((-1, 0, CUT), (-.42, .46, LIGHT), (-.28, .50, LACQUER), (.80, .32, FLANK), (.80, -.32, LACQUER), (-.28, -.50, LIGHT), (-.42, -.46, CUT))


def moon(level):
    def make(s):
        seat(s)
        look = dict(d=.20, phase=PART)
        k = (1.22, 1.27, 1.32)[level - 1]
        body = Soup()
        body.merge(fold([(-.19, .47, 0), (-.21, .0, .0), (-.38, -.44, .04)], .085, sect=SHELL_, keys=((0, .85), (.45, 1.), (1, .02)), thick=((0, .9), (.45, 1.), (1, .1)), skew=(.5, 0), crisp=False, stations=5, **look))       # 丿 is a leg and a blade
        body.merge(fold([(-.26, .43, .02), (.30, .43, .02)], .085, keys=((0, .8), (1, 1.)), skew=(.4, -.4), **look))
        body.merge(fold([(.25, .48, 0), (.26, .0, .0), (.25, -.40, .0)], .088, keys=((0, .8), (.45, 1.), (1, .9)), skew=(.5, 0), **look))
        body.merge(fold([(.29, -.36, .01), (.18, -.44, .02), (.05, -.33, .03)], .075, keys=((0, .9), (.4, 1.), (1, .02)), crisp=False, **look))     # the hook
        for y in (.17, -.09):
            body.merge(fold([(-.16, y, -.01), (.20, y, -.01)], .060, keys=((0, .9), (1, .9)), **dict(look, d=.15)))
        s.merge(body, place((0, .27, 0), scale=k))
        s.merge(ring_([(.001, -.03), (.40, -.03), (.46, 0), (.40, .03), (.001, .03)], [FLANK, CUT, CUT, LIGHT, LIGHT], 12), place((.01, .32, -.13), (1, 0, 0), (0, 0, 1), (0, -1, 0)))     # the full moon behind it
        for turn_ in ((), (-90,), (-90, 90))[level - 1]:
            s.merge(crescent(.74, .22, .10, 1.9), spin(turn_, (0, .30, -.10)))
    return make


def quiver(level):
    """A folded box that looks at the player. Its mouths are the arrows of a volley."""
    def make(s):
        seat(s)
        across, down = ((3, 1), (3, 2), (4, 2))[level - 1]
        step = .21
        w, h = across*step/2 + .05, down*step/2 + .05
        box = lambda k, z: [(x*k, y*k, z) for x, y in ((-w + .06, -h), (w - .06, -h), (w, -h + .06), (w, h - .06), (w - .06, h), (-w + .06, h), (-w, h - .06), (-w, -h + .06))]
        b = loft([box(.55, -.42), box(1., -.12), box(1., .26), box(.92, .30)], lambda i, j: CUT if i == 2 or j % 2 else LACQUER, (FLANK, FLANK))
        for i in range(across):
            for j in range(down):
                at = np.array(((i - (across - 1)/2)*step, (j - (down - 1)/2)*step, 0))
                b.merge(loft([[(at[0] + r*cos(a), at[1] + r*sin(a), z) for a in np.arange(4)*tau/4] for r, z in ((.075, .28), (.085, .36), (.006, .56))], lambda i, j: (LIGHT, CUT)[i], (STEEL, CUT)))
        for e in (-1, 1):       # Two petals hold it.
            b.merge(fold([(e*(w + .01), -.02, -.44), (e*(w + .06), 0, .0), (e*(w + .02), .02, .50)], h*.72, .10, ((0, .4), (.5, 1.), (1, .02)), front=(e, 0, 0), root=False))
        b.merge(fold([(0, h + .01, -.40), (0, h + .06, .0), (0, h + .03, .46)], w*.62, .10, ((0, .4), (.5, 1.), (1, .02)), front=Y, root=False))
        s.merge(b, spin(-14, (0, .06, 0), 'x'))
    return make


def blade(s):
    """The one that circles: flat on its way, the edge outside, 1.3 m from horn to horn."""
    lay = place((0, 0, -.52), (-1, 0, 0), (0, 0, 1), (0, 1, 0))
    s.merge(crescent(.70, .36, .15, 2.0, 10), lay)
    s.merge(ring_([(.02, -.09), (.08, -.09), (.12, 0), (.08, .09), (.02, .09)], [CORE, CUT, CUT, CORE, CORE], 6), place((0, 0, .16)))


def arrow(s):
    """One metre long, the head towards +Z."""
    along = place((0, 0, -.52), (1, 0, 0), (0, 0, 1), (0, -1, 0))
    s.merge(fold([(0, 0, 0), (0, .80, 0)], .026, .05, ((0, 1.), (1, 1.)), ((0, 1.), (1, 1.)), sect=section((0, .5, CUT), (1, -.4, CUT), (-1, -.4, CUT)), crisp=False), along)
    s.merge(fold([(0, .66, 0), (0, .80, 0), (0, 1.12, 0)], .105, .07, ((0, .05), (.30, 1.), (1, .01)), sect=section((0, .5, LIGHT), (1, 0, LIGHT), (0, -.5, LIGHT), (-1, 0, LIGHT)), crisp=False), along)
    for a in (0, 90):
        s.merge(fold([(0, -.02, 0), (0, .16, 0), (0, .36, 0)], .10, .02, ((0, .85), (.4, .8), (1, .02)), sect=section((0, .5, LACQUER), (1, 0, LACQUER), (0, -.5, LACQUER), (-1, 0, LACQUER)), crisp=False), along @ spin(a, axis='y'))


def bracket(s):
    """From the shoulder up to the cup, for the right side: an upper and a lower arm with a joint. One metre high, the
    game stretches it to what the machine needs."""
    root, elbow, top = np.array((-.30, -1.04, -.04)), np.array((.10, -.42, -.02)), np.array((0, .02, 0))
    s.merge(fold([root, (root + elbow)/2 + (.03, 0, .03), elbow], .13, .20, ((0, .8), (.4, 1.), (1, .5)), skew=(0, 0)))
    s.merge(fold([elbow, (elbow + top)/2 + (.02, 0, .02), top], .085, .15, ((0, 1.), (.5, .9), (1, .7))))
    s.merge(ring_([(.02, -.11), (.07, -.11), (.11, -.06), (.11, .06), (.07, .11), (.02, .11)], [FLANK, CUT, STEEL, CUT, LIGHT, FLANK], 8), place(elbow, (1, 0, 0), (0, 0, 1), (0, -1, 0)))


MODULES = {**{'%s_%d' % (n, k): f(k) for n, f in (('rod', rod), ('moon', moon), ('box', quiver)) for k in (1, 2, 3)}, 'blade': blade, 'arrow': arrow, 'bracket': bracket}

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    m = Machine()
    for i, (name, make) in enumerate(MODULES.items()):
        made, at = Soup(), np.array((i*6., 0, 0))
        make(made)
        m.node(name, at).merge(made, place(at))
    build(m, 0 if 'draft' in args else 64, .5)
    save(m, str(Path(args[0])/'arms.glb'), None, 6000)
