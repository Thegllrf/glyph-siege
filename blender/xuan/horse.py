"""玄光 馬, the war horse: the character is the armour on its chest, the horse gallops out behind it.

The body runs back to the right in depth, the neck rises over the character and the head looks to
the left. Dots 7 and 8 lie on the forelegs: Stroke_7/8 turn at the shoulder, Shin_7/8 at the knee.
Dots 9 and 10 hang from the belly armour in front of the hind legs, which are LegL/R > ShinL/R.
There are no arms. ArmL > ForeL > RailL is a turret on the withers: a turntable that stays, a yoke
that turns about Y and the lance with its four barrels, which tilts in the yoke. ArmR > ForeR >
RailR is a fixed guard on the left shoulder. FinL/R are the mane, the tail belongs to Stroke_6.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

KEEL = -.09                     # x of the middle vertical, the prow of the chest
FLOOR = -3.15
BACK = np.array((sin(radians(40)), 0, -cos(radians(40))))        # from the chest to the rump
SIDE = np.array((cos(radians(40)), 0, sin(radians(40))))         # to the flank that the player sees
HEART = np.array((-.12, .30, -.75))
DARK = ('obsidian', 'obsidian', 'frame', 'frame')


def lean(x, y):
    """The front armour leans into the gallop and falls back to both sides like a prow."""
    return .16 + .24*(y + .64) - .20*abs(x - KEEL) - .05*max(0., abs(x) - 1.1)


def flank(x, y):
    """The bent end of stroke 6 stands in front of the hind leg."""
    return lean(x, max(y, -.64)) + .16*min(1., max(0., (-.7 - y)/.8))


def drape(depth):
    return lambda p: np.array((p[0], p[1], p[2] + depth(p[0], p[1])))


def at(f, *p):
    return (f @ (*p, 1))[:3]


def axle(radius, length):
    """A joint along X with gold rims, lighter than the drum of the kit: the machine has twelve."""
    h, s = length/2, Soup()
    s.join(stack([(radius*.80, -h), (radius, -h*.80), (radius, -h*.42), (radius*.84, -h*.36), (radius*.84, h*.36), (radius, h*.42), (radius, h*.80), (radius*.80, h)], 10, 'obsidian', bevel=0))
    for e in (1, -1):
        s.join(stack([(radius*1.035, e*h*.70), (radius*1.035, e*h*.52)], 10, 'gold', bevel=0), stack([(radius*.40, e*h*.98), (radius*.32, e*h*1.14)], 6, 'gold', bevel=0))
    turn = spin(90, 'y')[:3, :3]
    return s.bend(lambda p: turn @ p)


def strut(m, node, a, b, r):
    """A plain piston: gold rod, dark sleeve, one collar."""
    n, f = dist(a, b), bone(a, b) @ spin(90, 'x')
    for k, p, q, fin in ((1.7, 0, .55*n, 'frame'), (2.1, .45*n, .56*n, 'obsidian'), (1., .5*n, n, 'gold')):
        m.put(node, stack([(r*k, p), (r*k, q)], 7, fin, bevel=0), f, texel=.6)


def hinge(size):
    return stack([(size*.7, -size*.8), (size, -size*.5), (size, size*.5), (size*.7, size*.8)], 6, 'gold', bevel=0)


# ------------------------------------------------------------ strokes 1 to 6

def character(m, o):
    even, bent = dict(res=1.5), dict(res=2.4)
    bar = lambda n: prof((0, .180), (.5*n, .172), (.76*n, .215), (n, .17))
    hip = [(-1.70, -.64), (1.60, -.64), (1.58, -1.84), (1.48, -2.16), (1.22, -2.31), (.80, -2.10)]
    n = sum(dist(a, b) for a, b in zip(hip, hip[1:]))
    strokes = {
        1: (brush([(-1.30, 2.10), (-1.30, -.42)], prof((0, .20), (.4, .225), (1.2, .195), (2.5, .20)), (.45, None), (1.60,), z=.05, **even), (-.22, 0, .08)),
        2: (brush([(-1.07, 1.85), (1.68, 1.85)], bar(2.75), (None, .60), (1.80,), **even), (.12, .20, .05)),
        3: (brush([(-1.07, 1.05), (1.32, 1.05)], bar(2.39), (None, .52), (1.64,), **even), (.12, .07, .05)),
        4: (brush([(-1.07, .22), (1.28, .22)], bar(2.35), (None, .52), (1.62,), **even), (.12, -.05, .05)),
        5: (brush([(KEEL, 2.22), (KEEL, -.41)], prof((0, .19), (.7, .20), (2.6, .185)), (.62, None), z=.13, light='sun', **bent), (0, .05, .20)),
        6: (brush(hip, prof((0, .17), (.6, .215), (2.8, .20), (3.4, .235), (n - 1.1, .205), (n - .5, .17), (n, .15)), (.50, .66), (.98, 3.72), z=.02, **bent), (.08, -.12, .08)),
    }
    for i, (s, push) in strokes.items():
        m.put('Stroke_%d' % i, s.bend(drape(flank if i == 6 else lean)), move(*np.array(push)*o))
    # Reactor on the crossing of keel and third bar. Its core stays when the strokes fly off.
    c = np.array((KEEL, .22, lean(KEEL, .22) + .36))
    m.joint('Iris', c)
    up = move(0, .05*o, .20*o)
    m.put('Stroke_5', ring(.325, .13, .14, 24, face='pale'), up @ move(*c))
    m.put('Armor', stack([(.28, -.30), (.28, -.05)], 12, 'frame', bevel=0), up @ move(*c))
    iris(m, 'Iris', c + (0, .05*o, .20*o), .265, 7, 1.2, o, 'sun')


# ------------------------------------------------------------ the legs

FORE = {    # shoulder, knee, fetlock, tip of the hoof; the dot from and to
    7: ((-1.12, -.52, -.62), (-2.10, -2.10, .55), (-2.98, -2.30, 1.35), (-3.42, -2.72, 1.62), (-1.46, -1.00), (-2.02, -2.12)),
    8: ((-.84, -.62, -.80), (-.74, -1.98, -.05), (-.86, -2.66, -.35), (-1.02, FLOOR, .06), (-.96, -1.00), (-.74, -2.05)),
}
BELLY = {9: ((-.24, -1.00), (.06, -2.05)), 10: ((.46, -.98), (.78, -1.88))}


def dot(m, number, a, b, depth, o):
    k = dist(a, b)
    s = brush([a, b], prof((0, .16), (.35*k, .20), (.72*k, .255), (k, .21)), (.42*k, .17), slot=.024, res=3.4)
    m.put('Stroke_%d' % number, s.bend(drape(depth)), move(0, 0, .10*o))


def hoof(m, node, ankle, toe, k=1.):
    """A solid wedge, wider at the ground, with a gold shoe."""
    n = dist(ankle, toe)
    up = np.cross(unit(np.subtract(toe, ankle)), (1, 0, 0))
    h = bone(ankle, toe, up if up[2] > 0 or up[1] > .5 else -up)
    m.put(node, axle(.17*k, .44*k), move(*ankle))
    m.put(node, hull(((-.12, .15*k, .14*k, -.16*k, .02), (.30*n, .21*k, .20*k, -.22*k, .04))), h)
    m.put(node, hull(((.28*n, .26*k, .25*k, -.27*k, .05), (.80*n, .36*k, .34*k, -.30*k, .06), (.90*n, .37*k, .34*k, -.31*k, .06)), bevel=.022), h)
    m.put(node, hull(((.88*n, .39*k, .37*k, -.33*k, .06), (n, .39*k, .36*k, -.33*k, .06)), 'gold', 'gold', 'gold', bevel=.012), h, texel=.6)
    m.put(node, hull(((.10*n, .10*k, .26*k, .10*k, .03), (.42*n, .20*k, .34*k, .12*k, .06), (.62*n, .05*k, .33*k, .15*k, .02)), 'jade', bevel=.014), h)


def cannon(m, node, knee, ankle, k, o, face):
    """The slim lower leg of a horse: two shells over a lit frame, a tendon behind."""
    f, n = bone(knee, ankle, face), dist(knee, ankle)
    m.put(node, axle(.24*k, .56*k), f)
    m.put(node, hull(((0, .15*k, .15*k, -.17*k, 0), (n, .12*k, .12*k, -.13*k, 0)), 'frame', 'frame', trim=None), f, texel=.6)
    m.put(node, wire([(0, -.16, .27*k), (0, -.5*n, .25*k), (0, -n + .05, .20*k)], .040, 'sun'), f)
    form = ((-.10, .16*k, .19*k, -.24*k, .03), (.22*n, .28*k, .26*k, -.34*k, .06), (.62*n, .20*k, .20*k, -.26*k, .04), (n - .02, .20*k, .19*k, -.22*k, .03))
    for s, side in zip(shells(form, .013, bevel=.02), (1, -1)):
        m.put(node, s, f @ move(side*.09*o, 0, .02*o))
    m.put(node, hull(((-.24*k, .05*k, .18*k, .0, .04), (.0, .20*k, .32*k, .0, .08), (.30*k, .04*k, .28*k, .10*k, .02)), bevel=.018), f @ move(0, 0, .02 + .06*o))
    strut(m, node, at(f, 0, -.10, -.30*k), at(f, 0, -n, -.22*k), .036)


def forelegs(m, o):
    for number, (hip, knee, ankle, toe, a, b) in FORE.items():
        top, low = 'Stroke_%d' % number, 'Shin_%d' % number
        m.joint(top, hip), m.joint(low, knee, top)
        f, n = bone(hip, knee, (-.28, 0, 1)), dist(hip, knee)
        m.put(top, axle(.34, .74), f)
        plated(m, top, ((-.30, .28, .16, -.40, .03), (.20, .46, .22, -.70, .06), (.62*n, .33, .20, -.48, .05), (n - .06, .20, .17, -.24, .03)), f, (.45*n,))
        slope = (knee[2] - hip[2])/(knee[1] - hip[1])
        dot(m, number, a, b, lambda x, y: hip[2] + slope*(y - hip[1]) + .40, o)
        strut(m, top, at(f, -.10, -.30, -.56), at(f, -.08, -n - .06, -.33), .05)
        cannon(m, low, knee, ankle, 1.05, o, (0, .3, 1))
        hoof(m, low, ankle, toe)


def hindlegs(m, o):
    rump = HEART + 3.45*BACK
    plan = (('R', rump + .86*SIDE + (0, .05, 0), (.10, -1.05, .62), (1.16, -1.98, .02), (1.42, -2.72, -.36), (1.66, FLOOR - .30, -.06)),
            ('L', rump - .60*SIDE + (0, .05, 0), (-.42, -1.00, .85), (-.42, -1.95, .55), (-1.05, -2.62, 1.35), (-1.22, FLOOR - .30, 1.75)))
    for side, hip, stifle, hock, ankle, toe in plan:
        base = np.array((hip[0], .30, hip[2]))
        stifle, hock, ankle, toe = (base + p for p in (stifle, hock, ankle, toe))
        top, low = 'Leg' + side, 'Shin' + side
        m.joint(top, hip), m.joint(low, hock, top)
        f, n = bone(hip, stifle, SIDE), dist(hip, stifle)
        m.put(top, hull(((-.62, .40, .10, -.40, .04), (-.10, .74, .30, -.50, .10), (.60*n, .62, .30, -.46, .10), (n + .10, .30, .18, -.30, .04))), f)
        m.put(top, hull(((-.36, .22, .34, .10, .04), (.10, .44, .44, .10, .07), (.55*n, .34, .42, .10, .06), (n - .10, .08, .28, .06, .02)), 'jade', bevel=.022), f @ move(0, 0, .02 + .08*o))
        m.put(top, axle(.28, .62), move(*stifle) @ bone((0, 0, 0), (0, -1, 0), BACK))
        g, k = bone(stifle, hock, SIDE), dist(stifle, hock)
        plated(m, top, ((-.05, .38, .22, -.28, .04), (.35*k, .36, .24, -.28, .06), (k, .19, .17, -.18, .03)), g, (.5*k,))
        m.put(top, wire([(0, -.20, .30), (0, -.8*k, .24)], .04, 'sun'), g)
        cannon(m, low, hock, ankle, 1.05, o, -BACK)
        hoof(m, low, ankle, toe)


# ------------------------------------------------------------ the horse

def torso(m, o):
    """Chest armour behind the character, the barrel of the body, the rump."""
    f = bone((KEEL, 2.00, .16), (KEEL, -.75, -.42))
    plated(m, 'Armor', ((0, .50, .02, -.60, .03), (.40, 1.12, .06, -.85, .08), (1.15, 1.24, .10, -.95, .12), (2.05, 1.08, .06, -.85, .10), (2.80, .60, .0, -.55, .05)), f, (.80, 1.70), trim=None, core=.9)
    for s in (1, -1):
        for y in (1.62, 1.46, .78, .62, -.06, -.22):        # light inside the chest, hidden until the plates part
            z = lean(KEEL + .6*s, y) - .66 + .50*o
            m.put('Armor', wire([(KEEL + s*.30, y, z + .05), (KEEL + s*.64, y, z), (KEEL + s*.96, y, z - .07)], .040, 'sun'))
    b = bone(HEART, HEART + BACK, (0, 1, 0))
    barrel = ((-.10, .80, 1.05, -1.05, .06), (.55, 1.12, 1.22, -1.32, .10), (1.60, 1.08, 1.02, -1.12, .08), (2.50, .98, 1.00, -.80, .08), (3.40, 1.10, 1.14, -.78, .12), (4.15, .72, .84, -.60, .10), (4.45, .30, .45, -.30, .04))
    plated(m, 'Armor', barrel, b, (.95, 1.75, 2.55, 3.40), core=.9, side='obsidian')
    # Barding on both flanks and a ridge of plates along the spine.
    for e in (1, -1):
        for d, top, low, w, fin in ((1.02, .78, -.78, .44, 'jade'), (1.92, .70, -.62, .42, 'obsidian'), (2.76, .74, -.40, .38, 'jade')):
            p = HEART + d*BACK + e*SIDE*1.10
            g = bone(p + (0, top, 0) - e*SIDE*.16, p + (0, low, 0), e*SIDE)
            n = top - low
            m.put('Armor', hull(((0, w*.7, .10, -.12, .03), (.25*n, w, .16, -.12, .05), (.80*n, w*.9, .15, -.12, .05), (n, w*.3, .06, -.08, .01)), fin), g @ move(0, 0, .02 + .10*o))
            m.put('Armor', ticks(3, .09, light='sun'), g @ move(0, -.30*n, .21))
    for d, h in ((.75, 1.24), (1.45, 1.14), (2.15, 1.05), (2.85, 1.10), (3.50, 1.18)):
        m.put('Armor', hull(((-.10, .06, .08, -.10, .02), (.18, .20, .20, -.10, .06), (.62, .05, .26 + .10*o, -.04, .02)), 'gold' if d == 2.15 else 'obsidian', bevel=.016), b @ move(0, -d, h))


def belly(m, o):
    """Dots 9 and 10 on two straps of plate under the belly, in front of the hind legs."""
    for number, (a, b) in BELLY.items():
        name, x = 'Stroke_%d' % number, a[0]
        top = np.array((x, -.80, -.42))
        m.joint(name, top)
        low = np.array((*b, -.10))
        f, n = bone(top, low), dist(top, low)
        m.put(name, axle(.20, .50), move(*top))
        m.put(name, hull(((-.05, .20, .12, -.26, .03), (.5*n, .30, .14, -.30, .05), (n + .05, .16, .10, -.16, .02))), f)
        dot(m, number, a, b, lambda x, y: -.10 + .10*(y + 1), o)


def head(m, o):
    """An arched neck, a long face with muzzle and jaw, two ears, a slit of light on both sides."""
    root, mid, poll = np.array((-.08, 1.20, -1.05)), np.array((-.10, 2.20, -.92)), np.array((-.62, 3.02, -.42))
    way = np.array((-.76, -.36, .56))
    f = bone(root, mid, (-.5, .2, 1))
    m.put('Armor', hull(((-.10, .60, .62, -.75, .06), (.55, .50, .52, -.66, .08), (dist(root, mid) + .06, .40, .42, -.56, .07))), f)
    m.joint('Head', mid)
    g, n = bone(mid, poll, (-.6, -.1, .8)), dist(mid, poll)
    m.put('Head', axle(.40, .70), g)
    m.put('Head', hull(((-.02, .37, .40, -.52, .07), (.5*n, .32, .36, -.46, .06), (n + .10, .27, .30, -.40, .05))), g)
    m.put('Head', wire([(0, -.05, .50), (0, -n, .38)], .05, 'sun'), g)
    h = bone(poll + (.10, .16, -.08), poll + (.10, .16, -.08) + unit(way), (-.30, .85, .25))
    m.put('Head', hull(((-.18, .18, .16, -.30, .04), (.12, .36, .25, -.62, .06), (.55, .38, .26, -.72, .06), (.95, .28, .20, -.50, .05))), h)          # skull and jaw
    m.put('Head', hull(((.90, .24, .18, -.42, .04), (1.40, .20, .14, -.32, .03), (1.72, .23, .16, -.34, .04), (2.02, .20, .10, -.28, .03), (2.10, .12, .04, -.18, .01))), h)   # muzzle
    m.put('Head', hull(((.86, .30, .17, -.44, .02), (.98, .29, .16, -.42, .02)), 'gold', 'gold', trim=None, bevel=.01), h, texel=.6)
    m.put('Head', hull(((-.06, .05, .30, .18, .02), (.34, .17, .37, .16, .05), (1.10, .11, .28, .12, .04), (1.80, .03, .21, .10, .01)), 'jade', bevel=.014), h @ move(0, 0, .02 + .05*o))
    for s in (1, -1):
        m.put('Head', wire([(s*.33, -.36, .20), (s*.40, -.62, .12), (s*.33, -.88, .10)], .062, 'sun'), h)
        m.put('Head', stack([(.045, 0), (.030, .03)], 6, 'sun', bevel=0), h @ move(s*.21, -1.86, .0) @ spin(90*s, 'y'))
        ear = at(h, s*.20, -.02, .20)
        m.put('Head', leaf(lambda t: ear + (.16*s*t + .10*t, .74*t, .10*t*s - .06*t), prof((0, .10), (.35, .15), (1, .01)), prof((0, .09), (1, .01)), (1, 0, .3), ('obsidian', 'jade', 'frame', 'frame'), stations=6, seam=0), texel=.7)


def mane(m, o):
    """Blades blown back from the crest of the neck, the longest behind the ears."""
    crest = [np.array(p) for p in ((-.42, 3.34, -.66), (-.22, 3.08, -.94), (-.02, 2.76, -1.18), (.10, 2.40, -1.36), (.16, 2.04, -1.52), (.22, 1.70, -1.66))]
    for name, part in (('FinL', (0, 1, 2)), ('FinR', (3, 4, 5))):
        m.joint(name, crest[part[1]])
        for i in part:
            d = unit(np.array((.82, .50 - .10*i + (.42 - .10*i)*o, -.46)))
            n = 1.85 - .12*i + .25*o
            path = lambda t: crest[i] + d*n*t + np.array((0, .34, 0))*n*(t - t*t)*(1 - .5*o)
            m.put(name, leaf(path, prof((0, .10), (.2, .25), (.6, .19), (1, .008)), prof((0, .07), (.2, .08), (1, .01)), (-.35, 1., .1), DARK, stations=7, ridge=.2, light='ink' if i % 2 else 'sun'))


def tail(m, o):
    """The bent end of stroke 6 runs on as a band along the flank and ends in a tail of light."""
    name, out = 'Stroke_6', move(.08*o, -.06*o, .08*o)
    corner, hook = np.array((1.60, -.70, -.12)), np.array((1.52, -1.62, -.10))
    hip, end = HEART + 2.35*BACK + 1.22*SIDE + (0, -.52, 0), HEART + 4.30*BACK + (0, .82, 0)
    m.put(name, axle(.24, .46), out @ move(*(corner - (0, 0, .16))))
    f, n = bone(corner - (0, 0, .16), hook, (0, 0, 1)), dist(corner, hook)
    m.put(name, hull(((.0, .20, .10, -.26, .03), (.5*n, .25, .08, -.34, .04), (n, .15, .08, -.20, .02))), out @ f)
    path = lambda t: (1 - t)**2*(corner - (0, 0, .25)) + 2*t*(1 - t)*hip + t*t*end
    m.put(name, leaf(path, prof((0, .15), (.5, .20), (1, .16)), flat(.10), (0, 1, 0), ('jade', 'jade', 'frame', 'frame'), stations=7, ridge=.1, light='ink', fuller=(.0, 1.)), out)
    m.put(name, axle(.24, .50), out @ move(*end) @ bone((0, 0, 0), (0, -1, 0), BACK))
    for i, (rise, drop, long, wide) in enumerate(((.62, .2, 2.5, .22), (.42, .55, 2.9, .28), (.18, .75, 2.7, .26), (-.10, .75, 2.2, .20))):
        d = unit(BACK*.62 + SIDE*(.50 + .10*i) + (0, rise + (.25 - .15*i)*o, 0))
        blade = lambda t: end + d*long*t - np.array((0, drop, 0))*long*t*t*.55
        m.put(name, leaf(blade, prof((0, .08), (.3, wide), (.65, wide*.8), (1, .008)), prof((0, .07), (1, .01)), (-.2, 1, .2), DARK, stations=8, ridge=.2, light='ink' if i % 2 else 'sun', seam=.030), out)


# ------------------------------------------------------------ weapons

def lance(m, grip, way, o):
    """Four slim barrels around one long blade, behind a gold-edged guard."""
    f = bone(grip, grip + unit(way), (0, 1, .2)) @ np.diag((1.25, 1.18, 1.25, 1.))
    along = f @ spin(90, 'x')                       # +Z runs to the tip
    put = lambda s, a=f, **k: m.put('RailL', s, a, **k)
    put(stack([(.02, -1.30), (.10, -1.08), (.10, -.98), (.066, -.92), (.066, .40)], 8, 'obsidian', edge='gold'), along)
    put(stack([(.085, -.42), (.105, -.38), (.105, .20), (.085, .24)], 10, 'frame', bevel=.006), along, texel=.6)
    put(stack([(.16, .20), (.44, .10), (.46, .18), (.40, .24), (.17, .62), (.13, .68)], 8, 'obsidian', turn=pi/8, edge='gold', bevel=.02), along)
    put(hull(((.42, .05, .18, .02, .02), (.82, .17, .37, .04, .05), (1.62, .06, .23, .02, .02)), 'jade', 'jade', bevel=.018), f @ move(0, 0, .03*o))
    put(leaf(lambda t: (0, -.55 - 3.15*t, 0), prof((0, .06), (.12, .15), (.72, .125), (.86, .16), (1, .006)), prof((0, .06), (.8, .05), (1, .006)), (0, 0, 1), ('obsidian',)*4, stations=9, ridge=0., light='sun', fuller=(.78, .95)))
    gap = .15 + .09*o
    for i, (x, z) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))):
        reach, a = 2.75 - .16*i, f @ move(x*gap*.72, -.25*o, z*gap)
        put(stack([(.050, .50), (.066, .62), (.066, 1.26), (.044, 1.34), (.040, reach - .24), (.062, reach - .18), (.066, reach)], 6, 'frame', edge='gold', bevel=.006), a @ spin(90, 'x'))
        put(stack([(.046, reach + .002), (.036, reach + .06), (.008, reach + .22)], 6, 'sun', bevel=0), a @ spin(90, 'x'))
        put(stack([(.026, reach + .004), (.020, reach + .10), (.005, reach + .30)], 6, 'arc', bevel=0), a @ spin(90, 'x'))
        put(wire([(x*.034, -1.42, .040*z), (x*.034, -reach + .30, .040*z)], .026, 'sun'), a)
        put(vents(3, .07, .07), a @ move(0, -.72, .066*z) @ spin(0 if z > 0 else 180, 'y'), texel=.6)
    for y, fin in ((1.05, 'gold'), (1.95, 'obsidian')):
        r = .25 + .08*o
        put(stack([(r - .05, y), (r, y + .04), (r, y + .10), (r - .05, y + .14)], 8, fin, turn=pi/8, edge='gold'), along)


def turret(m, o):
    """A turntable on the withers. Its yoke carries the lance over the character, clear of the neck."""
    base, pivot = np.array((1.12, 1.30, -1.42)), np.array((1.38, 2.36, -1.42))
    m.joint('ArmL', base), m.joint('ForeL', pivot - (0, .42, 0), 'ArmL'), m.joint('RailL', pivot, 'ForeL')
    m.put('ArmL', hull(((-.12, .24, .22, -.24, .03), (.30, .34, .30, -.34, .05), (dist(base, pivot) - .30, .46, .42, -.46, .06))), bone(base - (.0, .16, 0), pivot - (0, .30, 0)))
    m.put('ArmL', stack([(.52, -.62), (.60, -.54), (.60, -.44), (.50, -.40)], 14, 'obsidian', edge='gold'), move(*pivot) @ spin(-90, 'x'))
    m.put('ArmL', stack([(.47, -.40), (.47, -.37)], 14, 'sun', bevel=0), move(*pivot) @ spin(-90, 'x'))
    way = unit((.50, .02, .86))
    y = bone(pivot, pivot + way, (0, 1, 0))
    for s in (1, -1):
        m.put('ForeL', hull(((-.30, .09, .16, -.36, .02), (.0, .10, .24, -.38, .03), (.34, .08, .10, -.36, .02))), y @ move(.34*s, 0, 0))
    m.put('RailL', axle(.20, .86), y)
    lance(m, pivot, way, o)


def guard(m, o):
    """A fixed shield on the left shoulder, blown back like the mane."""
    root = np.array((-1.22, .95, -.80))
    m.joint('ArmR', root), m.joint('ForeR', root + (-.20, -.10, 0), 'ArmR'), m.joint('RailR', root + (-.34, -.20, 0), 'ForeR')
    m.put('ArmR', axle(.28, .60), move(*root))
    m.put('ForeR', strut_box(.18, .42), bone(root, root + (-1, -.4, .1)))
    for i, (top, low, fin) in enumerate((((-1.30, 1.52, -.72), (-1.86, .52, -.92), 'obsidian'), ((-1.46, .92, -.70), (-1.96, -.18, -.98), 'jade'), ((-1.44, .30, -.72), (-1.78, -.80, -1.02), 'obsidian'))):
        n = dist(top, low)
        m.put('RailR', hull(((0, .30, .12, -.10, .04), (.30*n, .46, .20, -.10, .07), (.75*n, .36, .15, -.10, .05), (n, .06, .04, -.05, .01)), fin), bone(top, low, (-.75, .35, .65)) @ move(0, .04*o, (.05 + .06*i)*o))


def strut_box(w, n):
    return hull(((0, w, w, -w, 0), (n, w*.8, w*.8, -w*.8, 0)), 'frame', 'frame', trim=None, bevel=.01)


def make(o):
    m = Machine()
    character(m, o)
    forelegs(m, o)
    hindlegs(m, o)
    belly(m, o)
    torso(m, o)
    head(m, o)
    mane(m, o)
    tail(m, o)
    turret(m, o)
    guard(m, o)
    return m


if __name__ == '__main__':
    run('horse', make, strokes=10, side=-1, hover=0)
