"""Gear of the four mechs: what items and elements add to them. One atlas, shapes that the game places.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/gear.py -- [look|full] [output folder] [draft]

Every shape stands on its origin and points along +Y, its face is +Z, in the units of the mechs.
Where they go is in game/growth/spots.gd.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit  # noqa: E402

kit.HEX.update(steel='E6DDC2', ice='6FB6DC', leaf='1C8A4C', stone='51473D', frost='38B4FF', sprout='4CFF86', clay='F08A30', blaze='D2480C', plume='12A894')
kit.SURFACE.update(steel=(.9, .24), ice=(.2, .12), leaf=(.15, .34), stone=(.0, .80))
kit.SOLID = tuple(kit.SURFACE)
kit.LIGHTS = kit.LIGHTS + ('frost', 'sprout', 'clay', 'blaze', 'plume')
from kit import *  # noqa: E402,F403

FLIP = spin(180, 'z')               # What the kit builds downwards points up.
LIE = spin(-90, 'x')                # From an axis along Z to one along Y.


def tube(points, radii, fin, sides=6, edge='edge'):
    p, rings = np.array(points, float), []
    for i, r in enumerate(radii):
        t = unit(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])
        x = unit(np.cross(t, (0, 0, 1) if abs(t[2]) < .9 else (1, 0, 0)))
        y = np.cross(t, x)
        rings.append([p[i] + (x*cos(tau*k/sides) + y*sin(tau*k/sides))*r for k in range(sides)])
    return loft(Soup(), rings, fin, .006, edge=edge, crease=30)


def curve(*points):
    """A smooth path through points, for leaf()."""
    x, y, z = (prof(*[(i/(len(points) - 1), p[k]) for i, p in enumerate(points)]) for k in range(3))
    ends = np.array(points[0], float), np.array(points[-1], float)

    def path(t):
        if 0 <= t <= 1:
            return np.array((x(t), y(t), z(t)))
        e = 0. if t < 0 else 1.
        near = path(e + (.01 if t < 0 else -.01))
        return ends[int(e)] + (ends[int(e)] - near)*abs(t - e)*100
    return path


# ------------------------------------------------------------ 甲: armour

def sized(poly, k, lift=0.):
    """The outline drawn in towards its middle."""
    c = np.mean(poly, 0)
    return [tuple(c + (np.array(p) - c)*k + (0, lift)) for p in poly]


def plate_(m, n):
    """A kite of two overlapping plates on a gold rim."""
    low = [(-.28, 0), (.28, 0), (.54, .30), (.50, .66), (-.50, .66), (-.54, .30)]
    high = [(-.47, .56), (.47, .56), (.40, .86), (0, 1.28), (-.40, .86)]
    m.put(n, plate(high, -.07, .03, 'gold', 'frame', edge='gold', bevel=.02))
    m.put(n, plate(sized(high, .80), -.02, .08, 'jade', edge='edge', bevel=.02))
    m.put(n, plate(low, -.04, .10, 'gold', 'frame', edge='gold', bevel=.02))
    m.put(n, plate(sized(low, .82), .02, .16, 'jade', edge='edge', bevel=.03))
    m.put(n, plate([(-.15, .18), (0, .05), (.15, .18), (.15, .48), (0, .61), (-.15, .48)], .12, .22, 'obsidian', edge='gold'))
    m.put(n, wire([(0, .18, .23), (0, .48, .23)], .045, 'ink'))
    m.put(n, wire([(-.16, .80, .09), (0, .98, .09), (.16, .80, .09)], .035, 'ink'))


def skirt(m, n):
    """Two rows of lamellae."""
    scale = [(0., .17, .05, -.04, .02), (.34, .18, .06, -.04, .03), (.50, .08, .03, -.03, .01)]
    for row, z in ((0, .0), (1, .05)):
        for k in range(4 - row):
            at = move((k - (3 - row)/2)*.36, .42*(1 - row), z)
            m.put(n, hull(scale, 'jade' if (k + row) % 2 else 'obsidian', trim='gold'), at @ FLIP)
    m.put(n, wire([(-.76, .02, .06), (.76, .02, .06)], .09, 'gold'))


def wall(m, n):
    """A tower shield."""
    out = [(-.40, 0), (.40, 0), (.70, .38), (.70, 1.55), (0, 2.25), (-.70, 1.55), (-.70, .38)]
    m.put(n, plate(out, -.09, .04, 'gold', 'frame', edge='gold', bevel=.03))
    for e in (-1, 1):
        half = [(.10, .12), (.36, .12), (.58, .42), (.58, .98), (.10, .80)], [(.10, .88), (.58, 1.06), (.58, 1.48), (.10, 1.96)]
        for k, q in enumerate(half):
            m.put(n, plate([(e*x, y) for x, y in q][::e], .0, .15 - .04*k, 'jade', edge='edge', bevel=.03))
        m.put(n, wire([(e*.40, .36, .165), (e*.46, .50, .165), (e*.46, .82, .165)], .04, 'ink'))
    m.put(n, plate([(-.09, .06), (.09, .06), (.09, 1.92), (0, 2.02), (-.09, 1.92)], .0, .19, 'gold', edge='gold', bevel=.02))
    m.put(n, stack([(.27, .10), (.27, .24), (.19, .29)], 6, 'obsidian', turn=pi/6, edge='gold'), move(0, .95, 0))
    m.put(n, stack([(.13, .28), (.08, .35)], 6, 'arc', turn=pi/6, bevel=0), move(0, .95, 0))


# ------------------------------------------------------------ 攻: weapons

def edge_(m, n):
    """A slim blade, two units long."""
    m.put(n, leaf(curve((0, 0, 0), (.03, .7, 0), (.02, 1.4, 0), (-.06, 2., 0)), prof((0, .10), (.12, .17), (.7, .15), (1, .01)),
                  prof((0, .05), (.2, .07), (1, .01)), (1, 0, 0), ('obsidian', 'obsidian', 'frame', 'frame'), seam=.035))


def fang(m, n):
    """A short hooked one."""
    m.put(n, leaf(curve((0, -.05, 0), (.02, .35, 0), (.12, .68, 0), (.34, .98, 0)), prof((0, .16), (.25, .17), (1, .01)),
                  prof((0, .08), (.3, .08), (1, .01)), (1, 0, 0), ('obsidian', 'jade', 'frame', 'frame'), seam=.04, stations=7))


def brake(m, n):
    """The mouth of a heavy barrel: jaws around a hole, radius one inside."""
    ring_ = [(1.0, -.5), (1.30, -.5), (1.42, -.36), (1.42, -.12), (1.24, -.06), (1.24, .06), (1.42, .12), (1.50, .30), (1.36, .55), (1.0, .55)]
    fins = ['frame', 'obsidian', 'obsidian', 'frame', 'ember', 'frame', 'obsidian', 'obsidian', 'gold', 'frame']
    m.put(n, revolve((0, 0, 0), ring_, fins, 10, bevel=.02, edge='gold'), LIE, texel=.7)
    for k in range(4):
        m.put(n, hull([(0., .20, .16, -.10, .04), (.7, .17, .12, -.08, .04), (.95, .06, .04, -.04, .01)], trim='gold'),
              spin(45 + 90*k, 'y') @ move(0, -.25, 1.42) @ FLIP, texel=.7)


# ------------------------------------------------------------ 速: coils that feed

def coil(m, n):
    """A ring of light around a barrel or an arm, radius one inside."""
    ring_ = [(1.0, -.24), (1.20, -.24), (1.32, -.14), (1.32, -.08), (1.18, -.07), (1.18, .07), (1.32, .08), (1.32, .14), (1.20, .24), (1.0, .24)]
    fins = ['frame', 'obsidian', 'gold', 'frame', 'ink', 'frame', 'gold', 'obsidian', 'frame', 'frame']
    m.put(n, revolve((0, 0, 0), ring_, fins, 12, bevel=.012, edge='edge'), LIE, texel=.6)
    for k in range(3):
        m.put(n, plate([(-.16, -.30), (.16, -.30), (.16, .30), (-.16, .30)], 1.10, 1.44, 'obsidian', edge='gold'), spin(120*k, 'y'), texel=.6)


def feeder(m, n):
    """A drum of cartridges."""
    m.put(n, drum(.40, .56), move(0, .40, 0))
    for k in range(10):
        at = move(0, .40, 0) @ spin(36*k, 'x') @ move(0, .38, 0) @ spin(90, 'y')
        m.put(n, stack([(.065, -.18), (.065, .12)], 6, 'gold', bevel=.01), at)
        m.put(n, stack([(.050, .12), (.045, .20), (.01, .30)], 6, 'ember', bevel=0), at)
    m.put(n, hull([(0., .30, .16, -.16, .02), (.28, .22, .12, -.12, .02)], trim='gold'), move(0, .12, 0))


# ------------------------------------------------------------ 炸: launchers

def pod(m, n):
    """Six warheads in a box."""
    box = [(-.40, -.27), (.40, -.27), (.46, -.20), (.46, .20), (.40, .27), (-.40, .27), (-.46, .20), (-.46, -.20)]
    m.put(n, plate(box, 0, .62, 'frame', 'obsidian', edge='gold', bevel=.02), LIE)
    m.put(n, plate([(x*1.08, y*1.12) for x, y in box], .40, .56, 'frame', 'jade', edge='gold', bevel=.02), LIE)
    for x in (-.27, 0, .27):
        for y in (-.13, .13):
            m.put(n, stack([(.105, .60), (.105, .68), (.085, .68)], 8, 'frame', cap_fin='frame', bevel=.006), LIE @ move(x, y, 0))
            m.put(n, stack([(.075, .64), (.075, .74), (.012, .92)], 8, 'ember', bevel=0), LIE @ move(x, y, 0))


# ------------------------------------------------------------ 疾: engines

def thruster(m, n):
    m.put(n, hull([(0., .15, .13, -.13, .03), (.25, .25, .21, -.21, .04), (.62, .24, .20, -.20, .04), (.80, .19, .16, -.16, .02)], 'jade', trim='gold'), FLIP)
    m.put(n, nozzle(.22, .34), move(0, .74, 0) @ FLIP)
    m.put(n, jet(.17, 1.05, 'plume'), move(0, 1.0, 0) @ FLIP)
    m.put(n, jet(.10, .55, 'ink'), move(0, 1.02, .05) @ FLIP)
    for e in (-1, 1):
        m.put(n, wire([(e*.255, .22, 0), (e*.255, .62, 0)], .035, 'ink'))


def fin(m, n):
    """A swept wing."""
    m.put(n, leaf(curve((0, 0, 0), (.10, .55, 0), (.34, 1.15, 0), (.80, 1.75, 0)), prof((0, .22), (.3, .26), (1, .015)),
                  prof((0, .05), (1, .01)), (1, 0, 0), ('jade', 'obsidian', 'frame', 'frame'), ridge=-.3, seam=.035))


# ------------------------------------------------------------ 帅: the flags of a general

def flag(m, n):
    m.put(n, stack([(.05, 0), (.036, 2.35)], 6, 'gold', bevel=0), LIE)
    m.put(n, leaf(curve((0, 2.30, 0), (0, 2.45, 0), (0, 2.75, 0)), prof((0, .03), (.35, .09), (1, .005)), prof((0, .03), (1, .005)), (1, 0, 0),
                  ('gold',)*4, seam=0, stations=5))
    m.put(n, plate([(.04, 1.10), (.55, 1.26), (1.02, 1.70), (.52, 2.08), (.04, 2.22)], -.035, .035, 'gold', edge='gold'))
    m.put(n, plate([(.13, 1.24), (.50, 1.36), (.84, 1.69), (.48, 1.97), (.13, 2.08)], -.055, .055, 'jade', edge='edge'))
    for z in (-.06, .06):
        m.put(n, wire([(.22, 1.42, z), (.62, 1.68, z), (.22, 1.92, z)], .05, 'ink'))


# ------------------------------------------------------------ the five elements: a large and a small growth

def blade(length, width):
    return leaf(lambda t: np.array((0, t*length, 0)), prof((0, width*.6), (.10, width), (.72, width*.86), (1, .006)),
                prof((0, .04), (.2, .055), (1, .006)), (1, 0, 0), ('steel',)*4, edge='steel', seam=.03, light='arc', ridge=0., stations=8)


def metal_1(m, n):
    """金: a fan of swords."""
    m.put(n, hull([(-.10, .16, .12, -.12, .02), (.14, .30, .16, -.16, .03), (.26, .20, .10, -.10, .02)], 'gold', 'steel', trim='gold'), FLIP)
    for a, l, z in ((0, 2.1, .03), (24, 1.75, 0), (-24, 1.75, 0), (48, 1.25, -.03), (-48, 1.25, -.03)):
        m.put(n, blade(l, .15), spin(a, 'z') @ move(0, .12, z))
        m.put(n, plate([(-.17, .24), (.17, .24), (.11, .36), (-.11, .36)], -.07, .07, 'gold'), spin(a, 'z') @ move(0, .02, z))


def metal_2(m, n):
    """A crest of two."""
    for a, l in ((14, 1.15), (-22, .80)):
        m.put(n, blade(l, .13), spin(a, 'z'))
    m.put(n, hull([(-.08, .14, .12, -.10, .02), (.12, .20, .13, -.10, .03), (.24, .10, .08, -.06, .02)], 'gold', trim='gold'), FLIP)


def grown(at, way, size=1.):
    """Frame at a point, its Y axis along way."""
    turn = bone(np.array(at, float) + unit(way), at, (0, 0, 1))
    turn[:3, 3] = at
    return turn @ np.diag((size, size, size, 1.))


SPRIG = curve((0, 0, 0), (.02, .3, .03), (0, .62, -.02))


def sprig(m, n, at, way, size):
    """One leaf."""
    m.put(n, leaf(SPRIG, prof((0, .02), (.35, .15), (1, .004)), prof((0, .02), (.4, .03), (1, .004)),
                  (1, 0, 0), ('leaf',)*4, edge='jade', seam=.022, light='sprout', stations=6, ridge=0.), grown(at, way, size))


def wood_1(m, n):
    """木: a branch like an antler, with leaves of jade."""
    m.put(n, tube([(0, -.1, 0), (.10, .45, .03), (.02, .95, 0), (.22, 1.45, -.04), (.16, 1.95, 0)], [.13, .11, .085, .055, .015], 'jade'))
    for a, b, c, r in (((.08, .52, .02), (.42, .82, .04), (.52, 1.25, 0), .07), ((.03, .92, 0), (-.30, 1.18, .02), (-.36, 1.62, 0), .06), ((.18, 1.36, 0), (.46, 1.58, 0), (.58, 1.86, 0), .04)):
        m.put(n, tube([a, b, c], [r, r*.7, .012], 'jade'))
    for at, way, size in (((.52, 1.25, 0), (.5, 1, .1), .9), ((.42, .82, .04), (1, .3, .2), .8), ((-.36, 1.62, 0), (-.4, 1, .1), .9), ((-.30, 1.18, .02), (-1, .4, .2), .8),
                          ((.16, 1.95, 0), (-.1, 1, 0), 1.), ((.58, 1.86, 0), (.7, .8, 0), .8), ((.02, .95, 0), (.9, .7, .4), .7), ((.08, .45, .03), (-1, .6, .3), .8)):
        sprig(m, n, at, way, size)
    m.put(n, stack([(.03, -.09), (.09, 0), (.03, .09)], 6, 'sprout', bevel=0), move(.02, .95, .09))


def wood_2(m, n):
    """A shoot."""
    m.put(n, tube([(0, -.08, 0), (.02, .25, 0), (0, .5, 0)], [.12, .09, .03], 'jade'))
    for k, (a, l) in enumerate(((0, 1.35), (38, 1.1), (-38, 1.1), (74, .8), (-74, .8))):
        sprig(m, n, (0, .12, .02*k), (sin(radians(a)), cos(radians(a)), .15), l)
    m.put(n, stack([(.03, -.1), (.09, 0), (.02, .12)], 6, 'sprout', bevel=0), move(0, .34, .12) @ LIE)


def water_1(m, n):
    """水: a cluster of ice."""
    for way, l, r in (((.02, 1, 0), 1.95, .20), ((.42, 1, .05), 1.45, .15), ((-.40, 1, .05), 1.55, .16), ((.95, 1, 0), .95, .12), ((-1., 1, 0), .90, .12), ((.1, .8, .8), .80, .12)):
        turn = grown((0, 0, 0), way)
        m.put(n, stack([(r*.80, -.1), (r, l*.30), (r*.86, l*.74), (.012, l)], 6, 'ice', turn=pi/6, bevel=.012, edge='pale'), turn @ LIE)
        m.put(n, wire([(0, .12*l, r*.90), (0, .72*l, r*.80)], .33*r, 'frost'), turn)


def water_2(m, n):
    """A wave that curls."""
    path = curve((0, 0, 0), (-.10, .45, 0), (.06, .90, 0), (.42, 1.12, 0), (.74, .98, 0), (.76, .74, 0))
    for k, (s, x) in enumerate(((1., 0.), (.74, -.16), (.50, -.30))):
        m.put(n, leaf(path, prof((0, .20), (.35, .17), (.8, .08), (1, .01)), prof((0, .07), (1, .012)), (.8, -.6, 0), ('ice',)*4, edge='pale',
                      seam=.05, light='frost', stations=12, ridge=0.), move(x, 0, .07*k) @ np.diag((s, s, 1., 1.)))


def tongue(m, n, path, width, z=0., scale=1.):
    """A flame: hot inside, burning edges around it."""
    k = move(0, 0, z) @ np.diag((scale, scale, 1., 1.))
    m.put(n, leaf(path, width, prof((0, .05), (.3, .06), (1, .01)), (1, 0, 0), ('obsidian',)*4, edge='ember', seam=0, ridge=0., bevel=.035, stations=8), k)
    m.put(n, leaf(lambda t: path(t*.84 + .02), lambda t: width(t*.84)*.62, prof((0, .15), (.3, .15), (1, .03)), (1, 0, 0), ('blaze',)*4, edge='blaze', seam=0, ridge=0., bevel=.02, stations=7), k)
    m.put(n, leaf(lambda t: path(t*.52 + .03), lambda t: width(t*.52)*.30, prof((0, .18), (.3, .19), (1, .10)), (1, 0, 0), ('ember',)*4, edge='sun', seam=0, ridge=0., bevel=.02, stations=6), k)


def fire_1(m, n):
    """火: tongues of flame over a vent."""
    w = prof((0, .10), (.28, .22), (.6, .15), (1, .008))
    tongue(m, n, curve((0, 0, 0), (-.14, .55, 0), (.12, 1.15, 0), (-.04, 1.95, 0)), w)
    tongue(m, n, curve((.18, 0, 0), (.42, .40, 0), (.38, .85, 0), (.72, 1.40, 0)), w, -.05, .95)
    tongue(m, n, curve((-.18, 0, 0), (-.46, .38, 0), (-.40, .80, 0), (-.66, 1.30, 0)), w, -.05, .95)
    m.put(n, hull([(-.10, .30, .18, -.18, .02), (.12, .36, .20, -.20, .02), (.24, .24, .12, -.12, .02)], trim='gold'), FLIP)
    m.put(n, vents(3, .44, .09, light='ember'), move(0, .16, .18))


def fire_2(m, n):
    """A crest of flames."""
    w = prof((0, .12), (.28, .20), (.6, .13), (1, .008))
    tongue(m, n, curve((0, 0, 0), (-.08, .36, 0), (.10, .74, 0), (.02, 1.25, 0)), w)
    tongue(m, n, curve((.14, .02, 0), (.38, .24, 0), (.44, .52, 0), (.78, .82, 0)), w, -.05, .9)
    tongue(m, n, curve((-.14, .02, 0), (-.38, .24, 0), (-.42, .52, 0), (-.70, .78, 0)), w, -.05, .9)
    m.put(n, hull([(-.08, .20, .15, -.15, .02), (.08, .27, .17, -.17, .02), (.17, .18, .10, -.10, .02)], trim='gold'), FLIP)


def rock(m, n, x, z, high, r, lean, turn):
    """A crag: six sides, broken off at an angle."""
    ring_ = lambda k, y, dx: [(x + dx + r*k*cos(turn + tau*i/6)*(1 + .12*cos(2.6*i + turn)), y + .16*r/.3*sin(1.9*i + turn)*(y > .1), z + r*k*.8*sin(turn + tau*i/6)) for i in range(6)][::-1]
    split = high*.44
    m.put(n, loft(Soup(), [ring_(1., -.15, 0), ring_(1.04, high*.25, lean*.2), ring_(.98, split - .03, lean*.4)], 'stone', .025, edge='stone', crease=8))
    m.put(n, loft(Soup(), [ring_(.86, split - .06, lean*.4), ring_(.86, split + .06, lean*.5)], 'clay', 0, crease=8))
    m.put(n, loft(Soup(), [ring_(.98, split + .03, lean*.5), ring_(.80, high*.70, lean*.7), ring_(.40, high, lean)], 'stone', .025, edge='stone', crease=8))


def earth_1(m, n):
    """土: crags with fire deep between them."""
    for x, z, high, r, lean, turn in ((0, 0, 1.85, .36, .05, .3), (.44, .08, 1.25, .30, .20, 1.1), (-.42, .10, 1.40, .30, -.18, .7), (.78, .02, .78, .24, .26, .2), (-.76, .04, .85, .24, -.26, 1.5), (.10, .34, .72, .26, .02, .9)):
        rock(m, n, x, z, high, r, lean, turn)
    m.put(n, stack([(.62, -.1), (.55, .30), (.30, .55)], 6, 'clay', stretch=(1, .42), bevel=0), LIE)


def earth_2(m, n):
    """A slab that has cracked."""
    out = [(-.50, .02), (-.18, -.08), (.30, -.05), (.54, .22), (.50, .66), (.18, .96), (-.26, .92), (-.56, .52)]
    mid, right, top = (-.02, .40), (.16, .46), (-.08, .56)
    m.put(n, plate(sized(out, .93), -.12, .08, 'clay', 'stone', edge='stone', bevel=0))
    for poly, z in (([out[0], out[1], mid, top, out[7]], .20), ([out[1], out[2], out[3], right, mid], .16), ([right, out[3], out[4], out[5]], .22), ([top, mid, right, out[5], out[6], out[7]], .17)):
        if poly[0] == top:
            poly = [top, mid, right, out[5], out[6]]
        m.put(n, plate(sized(poly, .90), -.10, z, 'stone', edge='stone', bevel=.04))


def halo(m, n):
    """混元: the ring of all five, around +Z, radius one."""
    for k, light in enumerate(('sun', 'frost', 'sprout', 'ember', 'clay')):         # 金 feeds 水 feeds 木 feeds 火 feeds 土
        a = pi/2 - tau*k/5
        m.put(n, kit.ring(1., .085, .06, 6, start=a - tau/5 + .17, arc=tau/5 - .34))
        m.put(n, kit.ring(1.16, .03, .03, 5, 'gold', start=a - tau/5 + .24, arc=tau/5 - .48))
        at = move(cos(a), sin(a), 0)
        m.put(n, stack([(.15, -.07), (.17, 0), (.15, .07)], 6, 'obsidian', edge='gold'), at)
        for turn in (0, 180):
            m.put(n, stack([(.115, .0), (.115, .085), (.06, .13)], 6, light, bevel=0), at @ spin(turn, 'x'))


SHAPES = dict(plate=plate_, skirt=skirt, wall=wall, edge=edge_, fang=fang, brake=brake, coil=coil, feeder=feeder, pod=pod, thruster=thruster, fin=fin,
              flag=flag, metal_1=metal_1, metal_2=metal_2, wood_1=wood_1, wood_2=wood_2, water_1=water_1, water_2=water_2, fire_1=fire_1, fire_2=fire_2,
              earth_1=earth_1, earth_2=earth_2, halo=halo)


def make():
    m = Machine()
    for name, build in SHAPES.items():
        m.joint(name, (0, 0, 0))
        build(m, name)
    return m


def spread(m):
    """The same parts side by side, so that no shape shades another one in the bake."""
    out = Machine()
    for i, (name, pieces) in enumerate(m.nodes.items()):
        for p in pieces:
            q = object.__new__(type(p))
            q.__dict__ = dict(p.__dict__, verts=p.verts + np.array((i % 6*5., -(i // 6)*5., 0.)))
            out.nodes.setdefault(name, []).append(q)
    return out


def main():
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    stage, folder = args[0] if args else 'look', Path(args[1] if len(args) > 1 else '.')
    folder.mkdir(parents=True, exist_ok=True)
    draft = 'draft' in args
    bpy.context.scene.render.threads_mode, bpy.context.scene.render.threads = 'FIXED', 6
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    m = make()
    for name, pieces in m.nodes.items():
        v = np.vstack([p.verts for p in pieces])
        print('%-9s %5d triangles  x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f' % (name, sum(p.soup.triangles() for p in pieces), *np.ravel(np.column_stack([v.min(0), v.max(0)]))))
    if stage == 'look':
        mats = [solid_material(f)[0] for f in kit.SOLID] + [lamp_material(f) for f in kit.LIGHTS]
        _, objects = assemble(m, m, lambda _, mesh: [mesh.materials.append(x) for x in mats], label='Gear')
    else:
        chosen, images = bake(spread(m), 512 if draft else 1024, .25 if draft else 1.)
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o)
        final = baked_material('Gear', images['Obsidian'])

        def skins(_, mesh):
            mesh.materials.append(final)
            mesh.polygons.foreach_set('material_index', [0]*len(mesh.polygons))
            mesh.uv_layers.remove(mesh.uv_layers['flow'])
        _, objects = assemble(m, m, skins, chosen, 'Gear')
        path = folder / 'gear.glb'
        bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=False, export_image_format='JPEG', export_image_quality=92,
                                  export_jpeg_quality=92, export_animations=False, export_cameras=False, export_lights=False, export_vertex_color='NONE')
        print('GLB %.2f MB' % (path.stat().st_size/1e6))
        next(x for x in final.node_tree.nodes if x.type == 'BSDF_PRINCIPLED').inputs['Emission Strength'].default_value = 3.
    # One picture of everything, from the front and a little above.
    for i, name in enumerate(SHAPES):
        objects[name].location = (i % 8*2.6, -(i // 8)*3.4 + (1. if name == 'halo' else 0), 0)
        objects[name].rotation_euler = (radians(12), radians(-28 if name != 'halo' else 0), 0)
        if name in ('brake', 'coil'):
            objects[name].scale = (.6,)*3
    world = bpy.context.scene.world = bpy.data.worlds.new('Grey')
    world.use_nodes = True
    world.node_tree.nodes['Background'].inputs[0].default_value = (.12, .15, .155, 1)
    mid = (9.1, -2.4, 0)
    for at, power, tint in (((0, 9, 14), 5200, 'FFF4E4'), ((24, 2, 10), 2200, 'CDEBEE'), ((9, 4, -14), 4000, 'E2FFF8')):
        lamp('AREA', at, power, tint, 6, mid)
    img = shoot(folder, (9.1, -2.4, 40), mid, 50, (1800, 900) if draft else (2400, 1200), 16 if draft else 48, ortho=21.5)
    save(folder / 'gear.png', develop(img[..., :3]))


main()
