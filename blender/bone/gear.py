"""What grows on the four machines: folded steel in the same lacquer, in few large shapes.

    build.sh gear.py [draft]    all.sh gear.py

Every shape stands on its origin and points along +Y, its face is +Z, in the units of the machines. Where they go is in
game/growth/spots.gd. The items wear our jade. A growth wears its element, SECOND and FLANK in it are jade: it comes
out of the machine, as the red comes out behind the seams of the enemies.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

DRAWN = 20.         # The phase of the few plates that have lines drawn on: + 0 a seam, + .25 a hairline, + .5 a cuff. All others are plain, PART.
Y, Z = (0, 1, 0), (0, 0, 1)
JADE = {LACQUER: SECOND}


def section(*rows):
    return np.array([r[:2] for r in rows], float), [r[2] for r in rows], [True]*len(rows), [0]


SHELL_ = section((.05, .50, LACQUER), (.74, .20, CUT), (.92, -.02, FLANK), (.60, -.60, FLANK), (-.60, -.60, FLANK), (-.92, -.02, CUT), (-.74, .20, LACQUER))    # one broad face
RIM = section((0, .55, LACQUER), (.90, .10, CUT), (.90, -.10, FLANK), (0, -.55, FLANK), (-.90, -.10, CUT), (-.90, .10, LACQUER))
TWO = section((.05, .50, LACQUER), (.62, .34, CUT), (.68, .10, LIGHT), (.76, .12, SECOND), (.97, -.06, CUT), (.92, -.36, FLANK), (.40, -.80, FLANK), (-.40, -.80, FLANK), (-.92, -.36, FLANK), (-.97, -.06, CUT), (-.76, .12, SECOND), (-.68, .10, LIGHT), (-.62, .34, LACQUER))      # two layers with light between them
LEAF = section((.05, .50, LACQUER), (.76, .20, CUT), (1, 0, CUT), (.76, -.20, LACQUER), (.05, -.50, LACQUER), (-.76, -.20, CUT), (-1, 0, CUT), (-.76, .20, LACQUER))    # two faces, two edges
EDGED = section((1, 0, CUT), (.36, .46, LIGHT), (.26, .50, LACQUER), (-.80, .34, FLANK), (-.80, -.34, LACQUER), (.26, -.50, LIGHT), (.36, -.46, CUT))      # a back and one edge, towards +X
SWORD = section((.13, .50, CUT), (1, 0, CUT), (0, -.50, CUT), (-1, 0, CUT), (-.13, .50, LIGHT))     # polished steel with a line of light in its middle
FLAME = section((.30, .20, CORE), (-.30, .20, CUT), (-.40, .50, LACQUER), (-1, 0, LACQUER), (0, -.50, LACQUER), (1, 0, LACQUER), (.40, .50, CUT))       # it burns in the middle
WAVE = section((1, 0, CUT), (.62, .44, LIGHT), (.52, .50, LACQUER), (-.70, .30, CUT), (-1, 0, LACQUER), (-.40, -.50, LACQUER), (.62, -.44, CUT))
CRYSTAL = section((.34, .94, LACQUER), (.94, .34, CUT), (.98, -.10, LACQUER), (.40, -.94, FLANK), (-.40, -.94, LACQUER), (-.98, -.10, CUT), (-.94, .34, LACQUER), (-.34, .94, CUT))


def fold(path, w, d, keys, thick=None, sect=SHELL_, crisp=True, stations=2, phase=PART, front=Z, skew=(0, 0), tips=(0, 0), swap=None, bevel=.018, root=True):
    """A plate that costs little: rings only where it is folded, no lid on a point, nor on a root that nobody sees."""
    thick = thick or [(t, .35 + .65*v) for t, v in keys]
    s, n = plate(path, w, d, front, keys, thick, skew, sect, stations, (FLANK, FLANK), phase, swap, 0, crisp, 0., 1, 0., tips, bevel), len(sect[0])
    first, last = range(len(s.f) - 2*n, len(s.f) - n), range(len(s.f) - n, len(s.f))
    gone = {*(first if keys[0][1] < .03 or not root else ()), *(last if keys[-1][1] < .03 else ())}
    for name in ('f', 'm', 'uv', 'uv2', 'size', 'hang'):
        setattr(s, name, [x for i, x in enumerate(getattr(s, name)) if i not in gone])
    return s


def loft(rings, paint, cap=(FLANK, FLANK), phase=PART):
    """Rings of the same count of corners, flat faces with hard edges. paint(i, j) is that of side j above ring i."""
    n, verts = len(rings[0]), [tuple(p) for r in rings for p in r]
    faces, mats, uv, uv2 = [], [], [], []
    for i in range(len(rings) - 1):
        for j in range(n):
            k, m = (j + 1) % n, paint(i, j)
            faces.append((i*n + j, i*n + k, (i + 1)*n + k, (i + 1)*n + j)), mats.append(m)
            a, b = i/(len(rings) - 1), (i + 1)/(len(rings) - 1)
            uv.append([(m, a), (m, a), (m, b), (m, b)]), uv2.append([(.5, phase)]*4)
    last = (len(rings) - 1)*n
    for mat, face in zip(cap, (tuple(range(n))[::-1], tuple(range(last, last + n)))):
        faces.append(face), mats.append(mat), uv.append([(mat, 0.)]*n), uv2.append([(.5, phase)]*n)
    s = Soup().add(verts, faces, mats, uv, uv2, {(f[i], f[i - 1]) for f in faces for i in range(len(f))})
    if volume(s) < 0:
        s.f, s.uv, s.uv2 = ([list(reversed(q)) if a else tuple(reversed(q)) for q in group] for a, group in ((0, s.f), (1, s.uv), (1, s.uv2)))
    return s


def ngon(r, y, n=6, at=(0, 0), off=0., flat=1.):
    return [(at[0] + r*cos(off + tau*i/n), y, at[1] + r*flat*sin(off + tau*i/n)) for i in range(n)]


def spin(degrees, at=(0, 0, 0), axis='z', size=1.):
    a = radians(degrees)
    c, s = cos(a), sin(a)
    x, y, z = {'z': ((c, s, 0), (-s, c, 0), Z), 'y': ((c, 0, -s), Y, (s, 0, c)), 'x': ((1, 0, 0), (0, c, s), (0, -s, c))}[axis]
    return place(at, x, y, z, size)


def ring_(profile, mats, sides):
    """A closed profile (radius, height) around +Y."""
    return Soup().merge(turn(profile, mats, [True]*len(profile), sides, PART), place(x=(1, 0, 0), y=(0, 0, -1), z=Y))


both = lambda s, piece: s.merge(piece).merge(piece, MIRROR)

# ------------------------------------------------------------ 甲: petals of armour, one over the other

def shield(s):
    """Two petals: a broad one at the root, out from under it a long one with a point."""
    s.merge(fold([(0, .30, -.02), (0, .78, .07), (0, 1.40, -.08)], .42, .22, ((0, .9), (.36, 1.), (1, .01))))
    s.merge(fold([(0, -.10, .02), (0, .34, .15), (0, .70, .13)], .54, .26, ((0, .22), (.60, 1.), (1, .86)), ((0, .5), (.6, 1.), (1, .8)), tips=(0, .42), phase=DRAWN + .5))


def skirt(s):
    """Three blades that hang from a hip."""
    for x, a, z, long in ((-.40, 13, .0, .84), (.40, -13, .0, .84), (0, 0, .07, 1.)):
        s.merge(fold([(0, -.04, 0), (0, .5*long, .06), (0, long, 0)], .27, .15, ((0, .62), (.55, 1.), (1, .02))), spin(a, (x, 0, z)))


def tower(s):
    """The great shield: one stroke from the ground to its point, two petals behind it."""
    both(s, fold([(.26, .10, -.05), (.52, .86, -.01), (.62, 1.72, -.12)], .30, .20, ((0, .40), (.45, 1.), (1, .01)), skew=(0, .2)))
    s.merge(fold([(0, -.02, .0), (0, .95, .16), (0, 2.34, -.02)], .45, .34, ((0, .24), (.36, 1.), (.62, .88), (1, .01)), sect=TWO, phase=DRAWN + .5))


# ------------------------------------------------------------ 攻: blades

def long_edge(s):
    """A slim blade, two units long, its edge towards +X."""
    s.merge(fold([(0, 0, 0), (.02, .5, 0), (.03, 1.3, 0), (-.08, 2.05, 0)], .17, .11, ((0, .55), (.12, 1.), (.68, .84), (1, .01)), sect=EDGED, crisp=False, stations=5))


def fang(s):
    """A short hooked one."""
    s.merge(fold([(0, -.08, 0), (.02, .34, 0), (.13, .70, 0), (.38, 1.04, 0)], .20, .16, ((0, .7), (.25, 1.), (.6, .72), (1, .01)), sect=LEAF, crisp=False, stations=6))


def brake(s):
    """The mouth of a heavy barrel, radius one inside: a folded collar with a burning slot, four wedges on it."""
    s.merge(ring_([(1.0, -.5), (1.22, -.5), (1.38, -.30), (1.38, -.08), (1.16, -.04), (1.16, .10), (1.42, .14), (1.52, .34), (1.30, .62), (1.0, .62)],
                  [FLANK, LACQUER, LACQUER, CUT, LIGHT, CUT, LACQUER, CUT, STEEL, STEEL], 8))
    for k in range(4):
        s.merge(fold([(0, -.80, 1.30), (0, -.10, 1.62), (0, .74, 1.42)], .26, .30, ((0, .02), (.5, 1.), (1, .40))), spin(45 + 90*k, axis='y'))


# ------------------------------------------------------------ 速: what feeds

def coil(s):
    """A ring of light around a barrel or an arm, radius one inside, between two folded collars."""
    s.merge(ring_([(1.0, -.28), (1.22, -.28), (1.36, -.12), (1.18, -.07), (1.18, .07), (1.36, .12), (1.22, .28), (1.0, .28)], [FLANK, LACQUER, CUT, LIGHT, CUT, LACQUER, FLANK, STEEL], 8))
    for k in range(3):
        s.merge(fold([(0, -.52, 1.22), (0, 0, 1.44), (0, .60, 1.22)], .20, .18, ((0, .02), (.46, 1.), (1, .02)), crisp=False), spin(120*k, axis='y'))


def feeder(s):
    """A drum that looks at the player: six cartridges in a ring, a petal over it."""
    disc = Soup().merge(turn([(.02, -.26), (.36, -.26), (.42, -.18), (.42, .16), (.34, .27), (.30, .27), (.28, .18), (.02, .18)], [FLANK, FLANK, LACQUER, CUT, CUT, FLANK, STEEL, STEEL], [True]*8, 8, PART), place((0, .40, 0)))
    s.merge(disc)
    for k in range(6):
        a = tau*k/6
        s.merge(loft([ngon(.082, .16, 4), ngon(.082, .26, 4), ngon(.02, .38, 4)], lambda i, j: CUT, (FLANK, CUT)), place((.175*cos(a), .40 + .175*sin(a), 0), (1, 0, 0), Z, (0, -1, 0)))
    s.merge(fold([(0, -.10, -.02), (0, .02, .16), (0, .30, .27)], .24, .14, ((0, .9), (.4, 1.), (1, .02))))
    s.merge(fold([(-.44, .52, 0), (0, .92, 0), (.44, .52, 0)], .27, .12, ((0, .35), (.5, 1.), (1, .35)), front=lambda p, t: (p[0], p[1] - .40, 0)))


# ------------------------------------------------------------ 炸: launchers

def pod(s):
    """Four heavy warheads in a folded box, a petal in front of it."""
    box = lambda k, y: [(x*k, y, z*k) for x, z in ((-.36, .26), (.36, .26), (.45, .17), (.45, -.17), (.36, -.26), (-.36, -.26), (-.45, -.17), (-.45, .17))]
    s.merge(loft([box(.70, 0), box(1., .20), box(1., .60), box(.92, .66)], lambda i, j: CUT if i == 2 else (FLANK if 1 < j < 7 else LACQUER), (FLANK, STEEL)))
    for x in (-.205, .205):
        for z in (-.115, .115):
            at = (x, z)
            s.merge(loft([ngon(.112, .60, 5, at), ngon(.112, .74, 5, at), ngon(.088, .76, 5, at), ngon(.010, 1.0, 5, at)], lambda i, j: (LIGHT, FLANK, CUT)[i], (STEEL, CUT)))
    s.merge(fold([(0, -.12, .20), (0, .22, .34), (0, .70, .30)], .30, .14, ((0, .02), (.45, 1.), (1, .55))))


# ------------------------------------------------------------ 疾: engines

def thruster(s):
    """A folded hull with a flat nozzle, two ears, and its flame."""
    s.merge(fold([(0, -.04, 0), (0, .30, .02), (0, .84, 0)], .28, .46, ((0, .40), (.40, 1.), (1, .74)), ((0, .5), (.40, 1.), (1, .72)), phase=DRAWN))
    mouth = lambda w, d, y: [(-w, y, d), (w, y, d), (w, y, -d), (-w, y, -d)]
    s.merge(loft([mouth(.17, .13, .78), mouth(.23, .15, .84), mouth(.19, .12, 1.04), mouth(.14, .08, 1.04), mouth(.14, .08, .95)], lambda i, j: (CUT, STEEL, CUT, LIGHT)[i], (FLANK, CORE)))
    both(s, fold([(.20, .10, 0), (.36, .60, 0), (.42, 1.18, 0)], .13, .08, ((0, .4), (.4, 1.), (1, .01)), sect=RIM, crisp=False, root=False))
    flame = section((0, 1, CORE), (1, 0, CORE), (0, -1, CORE), (-1, 0, CORE))
    s.merge(fold([(0, .94, 0), (0, 1.25, 0), (0, 2.1, 0)], .13, .09, ((0, .75), (.26, 1.), (1, .01)), ((0, .75), (.26, 1.), (1, .01)), sect=flame, crisp=False, phase=PART))


def fin(s):
    """A swept wing of two feathers."""
    s.merge(fold([(0, -.05, 0), (.12, .55, 0), (.42, 1.15, 0), (.94, 1.80, 0)], .27, .12, ((0, .62), (.34, 1.), (1, .01)), sect=LEAF, phase=DRAWN))
    s.merge(fold([(.10, .02, .04), (.34, .46, .04), (.68, .80, .04), (1.10, 1.08, .04)], .17, .10, ((0, .6), (.34, 1.), (1, .01)), sect=LEAF))


# ------------------------------------------------------------ 帅: the flags of a general, in steel

def flag(s):
    s.merge(loft([ngon(.055, 0, 4), ngon(.036, 2.30, 4)], lambda i, j: CUT))
    s.merge(fold([(0, 2.24, 0), (0, 2.42, 0), (0, 2.86, 0)], .10, .07, ((0, .3), (.3, 1.), (1, .01)), sect=LEAF, crisp=False))
    s.merge(fold([(.03, 1.62, 0), (.50, 1.78, 0), (1.30, 1.98, 0)], .40, .11, ((0, 1.), (.36, .72), (1, .01)), sect=LEAF, phase=DRAWN, skew=(.45, 0)))


# ------------------------------------------------------------ the five elements: a large and a small growth

def calyx(s, w=.20, high=.50, out=.20):
    """Two petals of our jade in front of every root."""
    both(s, fold([(.05, -.12, .10), (out*.8, high*.45, .17), (out*1.5, high, .10)], w, .12, ((0, .5), (.45, 1.), (1, .02)), swap=JADE, root=False, crisp=False))


def sword(long, wide):
    return fold([(0, 0, 0), (0, long*.5, 0), (0, long, 0)], wide, .10, ((0, .60), (.14, 1.), (.78, .82), (1, .01)), sect=SWORD, bevel=.03, root=False)


def metal_1(s):
    """金: a fan of three broad swords."""
    for a, long, wide, z in ((32, 1.72, .22, -.06), (-32, 1.72, .22, -.06), (0, 2.30, .27, .03)):
        s.merge(sword(long, wide), spin(a, (0, .06, z)))
    calyx(s, .22, .56, .24)


def metal_2(s):
    """Two of them."""
    s.merge(sword(1.24, .19), spin(-12))
    s.merge(sword(.90, .16), spin(26, (0, 0, -.04)))
    calyx(s, .15, .34, .13)


def leaf(at, way, long, wide=.21):
    up = unit(way)
    face = unit(np.array(Z) - up*up[2])
    return Soup().merge(fold([(0, 0, 0), (0, long*.45, .09), (0, long, -.12)], long*wide, .08, ((0, .10), (.36, 1.), (.66, .74), (1, .01)), sect=LEAF, crisp=False, stations=2, root=False), place(at, np.cross(up, face), up, face))


def wood_1(s):
    """木: a stem with two bends, and four large leaves."""
    stem = section((0, 1, LACQUER), (.9, .3, CUT), (.8, -.7, FLANK), (-.8, -.7, FLANK), (-.9, .3, LACQUER))
    s.merge(fold([(0, -.1, 0), (.14, .52, .02), (-.04, 1.10, 0), (.12, 1.66, 0)], .12, .12, ((0, 1.), (.36, .86), (.70, .66), (1, .30)), sect=stem, swap=JADE, root=False))
    s.merge(leaf((.11, 1.54, 0), (.18, 1, 0), 1.24))
    s.merge(leaf((.00, .98, .02), (-.80, 1, .10), 1.20))
    s.merge(leaf((.12, .54, .02), (1., .75, .12), 1.24))
    s.merge(leaf((.02, 1.24, .02), (.95, 1, .05), .84))
    calyx(s, .17, .42, .16)


def wood_2(s):
    """A shoot of three."""
    for a, long, z in ((52, .92, 0), (-52, .92, 0), (0, 1.30, .05)):
        s.merge(leaf((0, .02, z), (-sin(radians(a)), cos(radians(a)), .10), long, .26))
    calyx(s, .14, .30, .12)


def wave(size, at, z):
    """A crest that curls over towards +X, with a line of light under its lip."""
    return Soup().merge(fold([(0, -.08, 0), (-.16, .50, 0), (.02, 1.06, 0), (.44, 1.30, 0), (.82, 1.08, 0), (.76, .76, 0)], .30, .20, ((0, .80), (.30, 1.), (.66, .72), (1, .01)), sect=WAVE, crisp=False, stations=7, root=False),
                        place(at, z=Z, scale=size))


def shard(long, r):
    return fold([(0, -.1, 0), (0, long*.55, 0), (0, long, 0)], r, r, ((0, .70), (.62, 1.), (1, .02)), ((0, .70), (.62, 1.), (1, .02)), sect=CRYSTAL, root=False)


def water_1(s):
    """水: two waves run out, ice stands behind them."""
    s.merge(shard(2.10, .20), spin(4, (-.10, 0, -.10)))
    s.merge(shard(1.45, .16), spin(28, (-.16, 0, -.10)))
    s.merge(wave(1.22, (.06, 0, .06), .06))
    s.merge(wave(.80, (.12, 0, .16), .16))
    calyx(s, .17, .36, .16)


def water_2(s):
    s.merge(wave(1.0, (0, 0, 0), 0))
    s.merge(wave(.62, (.04, 0, .11), .11))


def tongue(path, w, long):
    return fold(path, w, .20, ((0, .45), (.28, 1.), (.62, .60), (1, .01)), sect=FLAME, crisp=False, stations=6, root=False)


def fire_1(s):
    """火: three tongues, each burns in its middle."""
    s.merge(tongue([(0, -.05, 0), (-.20, .55, 0), (.14, 1.20, 0), (-.06, 2.10, 0)], .30, 2.1), spin(0, (0, 0, .05)))
    s.merge(tongue([(.16, -.05, 0), (.52, .40, 0), (.44, .92, 0), (.86, 1.56, 0)], .25, 1.6))
    s.merge(tongue([(-.16, -.05, 0), (-.56, .36, 0), (-.46, .82, 0), (-.80, 1.36, 0)], .25, 1.4))
    calyx(s, .20, .40, .20)


def fire_2(s):
    s.merge(tongue([(0, -.05, 0), (-.12, .36, 0), (.12, .78, 0), (.0, 1.34, 0)], .23, 1.3), spin(0, (0, 0, .05)))
    s.merge(tongue([(.12, -.05, 0), (.42, .24, 0), (.44, .56, 0), (.84, .92, 0)], .19, 1.))
    calyx(s, .14, .30, .14)


def crag(at, high, r, lean, turn_):
    """A broken column of five sides, broad at its foot. It glows where it is cracked, the crack runs aslant."""
    def five(k, y, dx, slant=0.):
        a = [turn_ + tau*(i + .16*sin(3.7*i + turn_))/5 for i in range(5)]
        return [(at[0] + dx + r*k*cos(b), y + slant*r*cos(b + turn_), at[1] + r*k*.85*sin(b)) for b in a]
    c = high*.34
    return loft([five(1.15, -.15, 0), five(1.02, c, lean*.30, .5), five(.80, c + .02, lean*.30, .5), five(.80, c + .10, lean*.38, .5), five(1.0, c + .12, lean*.38, .5), five(.98, c + .18, lean*.44, .5), five(.66, high*.72, lean*.70, .7), five(.10, high, lean)],
                lambda i, j: (LACQUER, CUT, CORE, CUT, CUT, LACQUER, CUT if j == 1 else LACQUER)[i], (FLANK, CUT))


def earth_1(s):
    """土: three crags, fire deep in their cracks."""
    for q in (((.0, -.06), 2.15, .44, .10, .3), ((.52, .06), 1.40, .36, .40, 1.1), ((-.50, .06), 1.60, .36, -.42, 2.4)):
        s.merge(crag(*q))
    calyx(s, .22, .42, .26)


def earth_2(s):
    s.merge(crag((-.10, 0), 1.24, .34, -.06, .5))
    s.merge(crag((.32, .06), .84, .28, .30, 1.2))
    calyx(s, .16, .30, .14)


def arc(k):
    """混元: one of five blades that chase each other in a ring around +Z, radius one."""
    def make(s):
        a = pi/2 - tau*k/5
        at = lambda t: ((1. + .10*t)*cos(a - t*1.42), (1. + .10*t)*sin(a - t*1.42), .05*(.5 - t))
        s.merge(fold([at(t) for t in (0, .33, .66, 1)], .115, .10, ((0, .20), (.16, 1.), (.55, .74), (1, .01)), sect=RIM, crisp=False, stations=6))
        s.merge(ball((at(.0)[0], at(.0)[1], 0), .125, CORE, 4, 5))
    return make


SHAPES = dict(plate=shield, skirt=skirt, wall=tower, edge=long_edge, fang=fang, brake=brake, coil=coil, feeder=feeder, pod=pod, thruster=thruster, fin=fin,
              flag=flag, metal_1=metal_1, metal_2=metal_2, wood_1=wood_1, wood_2=wood_2, water_1=water_1, water_2=water_2, fire_1=fire_1, fire_2=fire_2,
              earth_1=earth_1, earth_2=earth_2, **{'halo_' + n: arc(k) for k, n in enumerate(('metal', 'water', 'wood', 'fire', 'earth'))})     # 金 feeds 水 feeds 木 feeds 火 feeds 土


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    m = Machine()
    for i, (name, make) in enumerate(SHAPES.items()):       # Far apart, so that none shades another one.
        made, at = Soup(), np.array((i*6., 0, 0))
        make(made)
        m.node(name, at).merge(made, place(at))
    build(m, 0 if 'draft' in args else 64, 1.)
    save(m, str(Path(args[0])/'gear.glb'), None, 8000)
