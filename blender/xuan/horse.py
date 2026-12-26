"""玄光 馬, the war horse: the character is the armour on its chest, the horse gallops out behind it.

The body runs back to the right in depth, the neck rises over the character and the head looks to
the left. In the high view the game leans Armor back: strokes 1 to 6, the chest, the neck and the
head. Everything below Cart stays level: the barrel, the tail, the hind legs LegL/R > ShinL/R
and the weapons. Dots 7 and 8 lie on the forelegs, which turn at the shoulder (Stroke_7/8) and at the
knee (Shin_7/8). Dots 9 and 10 hang from the belly armour in front of the hind legs.
There are no arms. ArmL > ForeL > RailL is a turret on the withers: a pedestal that stays, a yoke
that turns about Y and the lance with its four barrels, which tilts in the yoke. ArmR > ForeR >
RailR is a fixed guard on the left shoulder. FinL/R are the mane.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

KEEL = -.09                     # x of the middle vertical, the prow of the chest
FLOOR = -3.05
BACK = np.array((sin(radians(40)), 0, -cos(radians(40))))        # from the chest to the rump
SIDE = np.array((cos(radians(40)), 0, sin(radians(40))))         # to the flank that the player sees
HEART = np.array((-.02, .22, -.95))
HINGE = (0, -.60, -.10)          # Cart: here the level body meets the chest that leans back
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
    7: ((-1.12, -.52, -.62), (-2.18, -1.94, .72), (-3.02, -1.98, 1.42), (-3.40, -2.40, 1.74), (-1.46, -1.00), (-2.10, -2.04)),
    8: ((-.84, -.62, -.80), (-.74, -1.98, -.05), (-.86, -2.66, -.35), (-1.02, FLOOR + .06, .02), (-.96, -1.00), (-.74, -2.05)),
}
BELLY = {9: ((-.24, -1.00), (.06, -2.05)), 10: ((.46, -.98), (.78, -1.88))}


def dot(m, number, a, b, depth, o):
    k = dist(a, b)
    s = brush([a, b], prof((0, .16), (.35*k, .20), (.72*k, .255), (k, .21)), (.42*k, .17), slot=.024, res=3.4)
    m.put('Stroke_%d' % number, s.bend(drape(depth)), move(0, 0, .10*o))


def hoof(m, node, ankle, toe, o, k=1.):
    """A split wedge, wider at the ground, with a thin gold shoe, light in the split and a spur behind."""
    n = dist(ankle, toe)
    up = np.cross(unit(np.subtract(toe, ankle)), (1, 0, 0))
    h = bone(ankle, toe, up if up[2] > 0 or up[1] > .5 else -up)
    m.put(node, axle(.17*k, .44*k), move(*ankle))
    m.put(node, hull(((-.12, .15*k, .14*k, -.16*k, .02), (.30*n, .21*k, .20*k, -.22*k, .04))), h)
    m.put(node, wire([(0, -.24*n, .27*k), (0, -.9*n, .36*k)], .05, 'sun'), h)
    form = ((.26*n, .26*k, .25*k, -.27*k, .05), (.78*n, .36*k, .34*k, -.30*k, .06), (.92*n, .37*k, .34*k, -.31*k, .06))
    for s, e in zip(shells(form, .022, bevel=.02), (1, -1)):
        m.put(node, s, h @ move(e*.05*o, 0, 0))
    m.put(node, hull(((.93*n, .385*k, .355*k, -.32*k, .06), (n, .37*k, .34*k, -.31*k, .06)), 'gold', 'gold', 'gold', bevel=.012), h, texel=.6)
    m.put(node, hull(((n - .05, .31*k, .29*k, -.26*k, .05), (n + .014, .30*k, .28*k, -.25*k, .05)), 'frame', 'frame', trim=None, bevel=0), h, texel=.6)      # the sole stays dark
    m.put(node, hull(((.06*n, .10*k, .26*k, .10*k, .03), (.36*n, .20*k, .34*k, .12*k, .06), (.58*n, .05*k, .33*k, .15*k, .02)), 'jade', bevel=.014), h @ move(0, 0, .03*o))
    m.put(node, leaf(lambda t: (0, .02 - .10*t, -.16*k - .42*k*t), prof((0, .09*k), (1, .008)), prof((0, .07*k), (1, .008)), (1, 0, 0), DARK, stations=4, seam=0), h, texel=.6)


def cannon(m, node, knee, ankle, k, o, face):
    """The slim lower leg of a horse: two shells over a lit frame, tendons behind."""
    f, n = bone(knee, ankle, face), dist(knee, ankle)
    m.put(node, axle(.24*k, .56*k), f)
    m.put(node, hinge(.10*k), f @ move(.31*k, 0, 0) @ spin(90, 'y'), texel=.6)
    m.put(node, hinge(.10*k), f @ move(-.31*k, 0, 0) @ spin(90, 'y'), texel=.6)
    m.put(node, hull(((0, .15*k, .15*k, -.17*k, 0), (n, .12*k, .12*k, -.13*k, 0)), 'frame', 'frame', trim=None), f, texel=.6)
    m.put(node, wire([(0, -.16, .29*k), (0, -.5*n, .27*k), (0, -n + .05, .22*k)], .062, 'sun'), f)
    form = ((-.10, .16*k, .19*k, -.24*k, .03), (.22*n, .28*k, .26*k, -.34*k, .06), (.62*n, .20*k, .20*k, -.26*k, .04), (n - .02, .20*k, .19*k, -.22*k, .03))
    for s, side in zip(shells(form, .013, bevel=.02), (1, -1)):
        m.put(node, s, f @ move(side*.09*o, 0, .02*o))
    m.put(node, hull(((-.24*k, .05*k, .18*k, .0, .04), (.0, .20*k, .32*k, .0, .08), (.30*k, .04*k, .28*k, .10*k, .02)), 'jade', bevel=.018), f @ move(0, 0, .02 + .06*o))
    for x in (.10*k, -.10*k):
        strut(m, node, at(f, x, -.06, -.31*k), at(f, x*.6, -n, -.24*k), .034)


def forelegs(m, o):
    for number, (hip, knee, ankle, toe, a, b) in FORE.items():
        top, low = 'Stroke_%d' % number, 'Shin_%d' % number
        m.joint(top, hip), m.joint(low, knee, top)
        f, n = bone(hip, knee, (-.28, 0, 1)), dist(hip, knee)
        m.put(top, axle(.34, .74), f)
        plated(m, top, ((-.30, .28, .16, -.40, .03), (.20, .46, .22, -.70, .06), (.62*n, .33, .20, -.48, .05), (n - .06, .20, .17, -.24, .03)), f, (.45*n,))
        # A plate of muscle outside, open at its lower edge over a light.
        side = f @ move(-.40, 0, -.20) @ spin(-90, 'y')
        m.put(top, hull(((-.20, .10, .06, -.10, .02), (.22, .30, .12, -.10, .05), (.60*n, .22, .10, -.10, .04), (.80*n, .05, .04, -.06, .01)), 'jade', bevel=.018), side @ move(0, 0, .02 + .07*o))
        m.put(top, ticks(3, .085, light='sun'), side @ move(0, -.30*n, .19 + .07*o))
        slope = (knee[2] - hip[2])/(knee[1] - hip[1])
        dot(m, number, a, b, lambda x, y: hip[2] + slope*(y - hip[1]) + .40, o)
        strut(m, top, at(f, -.10, -.30, -.56), at(f, -.08, -n - .06, -.33), .05)
        cannon(m, low, knee, ankle, 1.05, o, (0, .3, 1) if number == 8 else (0, 1, .4))
        hoof(m, low, ankle, toe, o)


def hindlegs(m, o):
    rump = HEART + 3.45*BACK
    plan = (('R', rump + .86*SIDE, (.10, -1.05, .62), (1.16, -1.94, .02), (1.42, -2.66, -.36), (1.66, FLOOR - .20, -.06)),
            ('L', rump - .60*SIDE, (-.42, -1.00, .85), (-.42, -1.91, .55), (-1.05, -2.56, 1.35), (-1.22, FLOOR - .20, 1.75)))
    for side, hip, stifle, hock, ankle, toe in plan:
        base = np.array((hip[0], .26, hip[2]))
        stifle, hock, ankle, toe = (base + p for p in (stifle, hock, ankle, toe))
        top, low = 'Leg' + side, 'Shin' + side
        m.joint(top, hip, 'Cart'), m.joint(low, hock, top)
        f, n = bone(hip, stifle, SIDE), dist(hip, stifle)
        haunch = ((-.62, .40, .10, -.40, .04), (-.10, .74, .30, -.50, .10), (.60*n, .62, .30, -.46, .10), (n + .10, .30, .18, -.30, .04))
        plated(m, top, haunch, f, (.42*n,))
        m.put(top, hull(((-.42, .20, .32, .10, .04), (.02, .46, .43, .10, .07), (.34*n, .44, .43, .10, .06), (.39*n, .40, .40, .10, .05)), 'jade', bevel=.022), f @ move(0, 0, .02 + .08*o))
        m.put(top, hull(((.46*n, .40, .40, .10, .05), (.70*n, .33, .40, .10, .06), (n - .04, .06, .28, .06, .02)), 'obsidian', bevel=.022), f @ move(0, 0, .02 + .05*o))
        m.put(top, wire([(-.40, -.43*n, .37), (0, -.43*n, .47), (.40, -.43*n, .37)], .065, 'sun'), f)
        m.put(top, axle(.28, .62), move(*stifle) @ bone((0, 0, 0), (0, -1, 0), BACK))
        g, k = bone(stifle, hock, SIDE), dist(stifle, hock)
        plated(m, top, ((-.05, .38, .22, -.28, .04), (.35*k, .36, .24, -.28, .06), (k, .19, .17, -.18, .03)), g, (.5*k,))
        m.put(top, wire([(0, -.20, .31), (0, -.8*k, .25)], .062, 'sun'), g)
        strut(m, top, at(g, -.26, .1, -.20), at(g, -.10, -k, -.20), .05)
        cannon(m, low, hock, ankle, 1.05, o, -BACK)
        hoof(m, low, ankle, toe, o)


# ------------------------------------------------------------ the horse

def torso(m, o):
    """Chest armour behind the character, then the level body: ribs, barding, spine, engines."""
    f = bone((KEEL, 2.00, .16), (KEEL, -.75, -.42))
    plated(m, 'Armor', ((0, .50, .02, -.60, .03), (.40, 1.12, .06, -.80, .08), (1.15, 1.24, .10, -.85, .12), (2.05, 1.08, .06, -.80, .10), (2.80, .60, .0, -.55, .05)), f, (.80, 1.70), trim=None, core=.9)
    for s in (1, -1):
        for y in (1.62, 1.46, .78, .62, -.06, -.22):        # light inside the chest, hidden until the plates part
            z = lean(KEEL + .6*s, y) - .66 + .50*o
            m.put('Armor', wire([(KEEL + s*.30, y, z + .05), (KEEL + s*.64, y, z), (KEEL + s*.96, y, z - .07)], .040, 'sun'))
    m.joint('Cart', HINGE)
    b = bone(HEART, HEART + BACK, (0, 1, 0))
    barrel = ((-.20, .62, .62, -.86, .05), (.45, 1.04, 1.08, -1.24, .10), (1.10, 1.12, 1.14, -1.26, .10), (1.90, 1.04, 1.04, -1.02, .08), (2.50, .98, 1.02, -.80, .08), (3.40, 1.10, 1.14, -.78, .12), (4.15, .72, .84, -.60, .10), (4.45, .30, .45, -.30, .04))
    plated(m, 'Cart', barrel, b, (.55, 1.20, 1.72, 2.24, 2.76, 3.50), gap=.05, core=.9, side='obsidian')
    for d in (1.20, 1.72, 2.24):                             # light between the ribs
        w, up, low = (np.interp(d, [q[0] for q in barrel], [q[i] for q in barrel]) for i in (1, 2, 3))
        for e in (1, -1):
            m.put('Cart', wire([(e*w*.60, -d, up*.93), (e*w*.97, -d, up*.30), (e*w*.97, -d, low*.42)], .045, 'sun'), b)
    # Barding on both flanks and a ridge of plates along the spine.
    for e in (1, -1):
        for d, top, low, w, fin in ((.86, .80, -.92, .44, 'jade'), (1.78, .72, -.70, .40, 'obsidian'), (2.62, .76, -.48, .36, 'jade')):
            p = HEART + d*BACK + e*SIDE*1.08
            g = bone(p + (0, top, 0) - e*SIDE*.16, p + (0, low, 0), e*SIDE)
            n = top - low
            shape = ((0, w*.7, .10, -.12, .03), (.25*n, w, .16, -.12, .05), (.80*n, w*.9, .15, -.12, .05), (n, w*.3, .06, -.08, .01))
            m.put('Cart', hull(shape, 'frame', 'frame', trim=None), g @ move(0, -.10, -.05), texel=.6)
            m.put('Cart', hull(shape, fin), g @ move(0, 0, .02 + .10*o))
            m.put('Cart', ticks(3, .09, light='sun'), g @ move(0, -.30*n, .21 + .10*o))
            m.put('Cart', vents(3, .30, .10), g @ move(0, -.56*n, .18 + .10*o), texel=.6)
    for i, d in enumerate((.95, 1.50, 2.05, 2.60, 3.15, 3.65)):
        h = np.interp(d, [q[0] for q in barrel], [q[2] for q in barrel]) + .08
        m.put('Cart', hull(((-.10, .06, .08, -.10, .02), (.14, .20, .19, -.10, .06), (.52, .05, .24 + .10*o, -.04, .02)), 'jade' if i % 2 else 'obsidian', bevel=.016), b @ move(0, -d, h))
    for e in (1, -1):
        m.put('Cart', wire([(e*.44, -d, np.interp(d, [q[0] for q in barrel], [q[2] for q in barrel]) + .035) for d in (.60, 1.40, 2.20, 3.00, 3.70)], .050, 'sun'), b)
    # Two engines on the rump, they blow with the speed.
    for i, e in enumerate((1, -1)):
        root = HEART + 3.95*BACK + e*SIDE*.52 + (0, .50, 0)
        g = bone(root, root + BACK + (0, .16, 0), (0, 1, 0))
        m.put('Cart', nozzle(.21, .42), g)
        m.put('Cart', stack([(.13, .30), (.13, .34)], 10, 'sun', bevel=0), g @ spin(90, 'x'))
        m.joint('Jet_%d' % (i + 1), at(g, 0, -.36, 0), 'Cart')
        m.put('Jet_%d' % (i + 1), jet(.14, .55 + .35*o, 'sun'), g @ move(0, -.36, 0))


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
    """An arched neck in plates, a long face with muzzle and jaw, two ears, a slit of light on both sides."""
    root, mid, poll = np.array((-.02, 1.10, -1.00)), np.array((-.08, 2.04, -.92)), np.array((-.62, 2.74, -.42))
    way = np.array((-.78, -.32, .54))
    f, k = bone(root, mid, (-.5, .2, 1)), dist(root, mid)
    plated(m, 'Armor', ((-.10, .60, .62, -.72, .06), (.55, .50, .52, -.64, .08), (k + .06, .41, .43, -.56, .07)), f, (.42*k,))
    m.joint('Head', mid)
    g, n = bone(mid, poll, (-.6, -.1, .8)), dist(mid, poll)
    m.put('Head', axle(.40, .70), g)
    plated(m, 'Head', ((-.02, .37, .40, -.52, .07), (.5*n, .32, .36, -.46, .06), (n + .10, .27, .30, -.40, .05)), g, (.36*n, .72*n), core=.9)
    m.put('Head', wire([(0, -.05, .50), (0, -n, .38)], .05, 'sun'), g)
    for e in (1, -1):
        m.put('Head', wire([(e*.38, -.36*n, .06), (e*.36, -.36*n, -.24)], .05, 'sun'), g)
        strut(m, 'Head', at(g, e*.30, .10, .30), at(g, e*.20, -n - .05, .28), .045)
    h = bone(poll + (.10, .16, -.08), poll + (.10, .16, -.08) + unit(way), (-.30, .85, .25))
    m.put('Head', hull(((-.18, .18, .16, -.30, .04), (.10, .35, .25, -.62, .06), (.46, .38, .26, -.76, .06), (.80, .32, .22, -.62, .05), (.97, .27, .20, -.48, .05))), h)          # skull and jaw
    m.put('Head', hull(((.93, .24, .18, -.41, .04), (1.36, .195, .14, -.31, .03), (1.72, .23, .16, -.34, .04), (1.98, .21, .11, -.29, .03), (2.10, .13, .04, -.19, .01))), h)   # muzzle
    m.put('Head', hull(((1.42, .16, -.30, -.42, 0), (1.86, .17, -.28, -.40, 0), (1.96, .08, -.24, -.32, 0)), 'frame', 'frame', bevel=.012), h @ move(0, 0, -.03*o), texel=.7)      # lower lip
    m.put('Head', hull(((-.10, .07, .30, .18, .02), (.30, .25, .37, .16, .05), (1.10, .16, .28, .12, .04), (1.86, .06, .21, .10, .01)), 'jade', bevel=.014), h @ move(0, 0, .02 + .05*o))
    for e in (1, -1):
        # Cheek plate, brow over the eye, the eye, a nostril, a line of light along the jaw.
        cheek = h @ move(e*.37, -.52, -.34) @ spin(90*e, 'y')
        m.put('Head', stack([(.27, -.06), (.27, .02), (.20, .07)], 8, 'jade' if e < 0 else 'obsidian', turn=pi/8, edge='gold', bevel=.016), cheek @ move(0, 0, .04*o))
        m.put('Head', stack([(.075, .06), (.05, .10)], 8, 'sun', bevel=0), cheek @ move(0, 0, .04*o))
        m.put('Head', wire([(e*.36, -.28, .17), (e*.40, -.50, .06), (e*.33, -.86, .07)], .10, 'sun'), h)
        m.put('Head', wire([(e*.25, -.12, .33), (e*.275, -.36, .33), (e*.19, -1.10, .235), (e*.12, -1.80, .185)], .050, 'sun'), h)
        m.put('Head', wire([(e*.19, -.74, -.62), (e*.155, -1.02, -.45), (e*.13, -1.36, -.325)], .055, 'sun'), h)
        m.put('Head', hull(((.18, .05, .10, -.08, .01), (.42, .10, .12, -.08, .02), (.92, .03, .05, -.05, .01)), 'obsidian', bevel=.012), h @ move(e*.33, 0, .22))
        m.put('Head', stack([(.070, 0), (.046, .03)], 6, 'sun', bevel=0), h @ move(e*.215, -1.84, -.02) @ spin(90*e, 'y'))
        m.put('Head', wire([(e*.25, -1.08, -.10), (e*.22, -1.58, -.13)], .045, 'sun'), h)
        ear = at(h, e*.20, -.02, .20)
        m.put('Head', leaf(lambda t: ear + (.14*e*t + .12*t, .50*t, .08*t*e - .06*t), prof((0, .10), (.35, .15), (1, .01)), prof((0, .09), (1, .01)), (1, 0, .3), ('obsidian', 'jade', 'frame', 'frame'), stations=6, seam=.045, light='sun', fuller=(.15, .85)), texel=.7)


def mane(m, o):
    """Blades blown back from the crest of the neck, the longest behind the ears."""
    crest = [np.array(p) for p in ((-.42, 3.02, -.66), (-.26, 2.84, -.86), (-.10, 2.62, -1.06), (.04, 2.38, -1.24), (.14, 2.12, -1.38), (.20, 1.86, -1.48), (.24, 1.60, -1.54))]
    for name, part in (('FinL', (0, 1, 2)), ('FinR', (3, 4, 5, 6))):
        m.joint(name, crest[part[1]])
        for i in part:
            d = unit(np.array((.84, .20 - .06*i + (.42 - .08*i)*o, -.46)))
            n = (1.80, 1.72, 1.60, 1.36, 1.12, .92, .74)[i] + .25*o
            path = lambda t: crest[i] + d*n*t + np.array((0, .34, 0))*n*(t - t*t)*(1 - .5*o)
            m.put(name, leaf(path, prof((0, .10), (.2, .24), (.6, .18), (1, .008)), prof((0, .07), (.2, .08), (1, .01)), (-.35, 1., .1), DARK, stations=8, ridge=.2, light='ink' if i % 2 else 'sun', seam=.046))


def tail(m, o):
    """A band of light from the bent end of stroke 6 along the flank, then a tail of blades."""
    corner, hook = np.array((1.60, -.70, -.12)), np.array((1.52, -1.62, -.10))
    hip, end = HEART + 2.35*BACK + 1.26*SIDE + (0, -.62, 0), HEART + 4.30*BACK + (0, .78, 0)
    out = move(.08*o, -.06*o, .08*o)
    f, n = bone(corner - (0, 0, .16), hook, (0, 0, 1)), dist(corner, hook)
    m.put('Stroke_6', axle(.24, .46), out @ move(*(corner - (0, 0, .16))))
    m.put('Stroke_6', hull(((.0, .20, .10, -.26, .03), (.5*n, .25, .08, -.34, .04), (n, .15, .08, -.20, .02))), out @ f)
    path = lambda t: (1 - t)**2*(corner - (0, 0, .30)) + 2*t*(1 - t)*hip + t*t*end
    m.put('Cart', leaf(path, prof((0, .12), (.5, .17), (1, .14)), flat(.10), (0, 1, 0), ('jade', 'jade', 'frame', 'frame'), stations=8, ridge=.1, light='ink', fuller=(.0, 1.)))
    m.put('Cart', axle(.24, .50), move(*end) @ bone((0, 0, 0), (0, -1, 0), BACK))
    m.put('Cart', stack([(.30, .02), (.34, .10), (.26, .26)], 10, 'obsidian', edge='gold'), move(*end) @ bone((0, 0, 0), -(BACK + (0, .35, 0)), (0, 1, 0)) @ spin(-90, 'x'))
    for i, (rise, drop, long, wide) in enumerate(((.55, .25, 2.3, .20), (.42, .50, 2.8, .26), (.24, .70, 2.9, .27), (.02, .75, 2.5, .24), (-.20, .70, 1.9, .18))):
        d = unit(BACK*.62 + SIDE*(.46 + .09*i) + (0, rise + (.25 - .13*i)*o, 0))
        blade = lambda t: end + d*long*t - np.array((0, drop, 0))*long*t*t*.55
        m.put('Cart', leaf(blade, prof((0, .08), (.3, wide), (.65, wide*.8), (1, .008)), prof((0, .07), (1, .01)), (-.2, 1, .2), DARK, stations=9, ridge=.2, light='ink' if i % 2 else 'sun', seam=.050))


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
    base, pivot = np.array((1.14, 1.05, -1.62)), np.array((1.40, 2.16, -1.62))
    m.joint('ArmL', base, 'Cart'), m.joint('ForeL', pivot - (0, .42, 0), 'ArmL'), m.joint('RailL', pivot, 'ForeL')
    m.put('ArmL', hull(((-.12, .26, .24, -.26, .03), (.30, .36, .32, -.36, .05), (dist(base, pivot) - .30, .46, .42, -.46, .06))), bone(base - (0, .16, 0), pivot - (0, .30, 0)))
    turn = move(*pivot) @ spin(-90, 'x')
    m.put('ArmL', stack([(.52, -.62), (.60, -.54), (.60, -.44), (.50, -.40)], 14, 'obsidian', edge='gold'), turn)
    m.put('ArmL', stack([(.47, -.40), (.47, -.37)], 14, 'sun', bevel=0), turn)
    m.put('ForeL', stack([(.42, -.37), (.44, -.32), (.36, -.24)], 12, 'obsidian', edge='gold'), turn)
    way = unit((.78, .02, .62))
    y = bone(pivot, pivot + way, (0, 1, 0))
    for e in (1, -1):
        m.put('ForeL', hull(((-.30, .09, .16, -.36, .02), (.0, .10, .24, -.38, .03), (.34, .08, .10, -.36, .02)), 'jade'), y @ move(.34*e, 0, 0))
        m.put('ForeL', hinge(.13), y @ move(.46*e, 0, .02) @ spin(90, 'y'), texel=.6)
    m.put('RailL', axle(.20, .86), y)
    lance(m, pivot, way, o)


def guard(m, o):
    """A fixed shield on the left shoulder, three plates blown back like the mane."""
    root = np.array((-1.16, .80, -1.00))
    m.joint('ArmR', root, 'Cart'), m.joint('ForeR', root + (-.20, -.10, 0), 'ArmR'), m.joint('RailR', root + (-.34, -.20, 0), 'ForeR')
    m.put('ArmR', axle(.28, .60), move(*root))
    m.put('ForeR', strut_box(.18, .42), bone(root, root + (-1, -.4, .1)))
    for i, (top, low, fin) in enumerate((((-1.30, 1.36, -.86), (-1.86, .40, -1.06), 'obsidian'), ((-1.46, .78, -.82), (-1.96, -.30, -1.10), 'jade'), ((-1.44, .18, -.84), (-1.78, -.88, -1.14), 'obsidian'))):
        n = dist(top, low)
        g = bone(top, low, (-.75, .35, .65)) @ move(0, .04*o, (.05 + .06*i)*o)
        m.put('RailR', hull(((0, .30, .12, -.10, .04), (.30*n, .46, .20, -.10, .07), (.75*n, .36, .15, -.10, .05), (n, .06, .04, -.05, .01)), fin), g)
        m.put('RailR', ticks(3, .09, light='sun'), g @ move(0, -.34*n, .26))


def strut_box(w, n):
    return hull(((0, w, w, -w, 0), (n, w*.8, w*.8, -w*.8, 0)), 'frame', 'frame', trim=None, bevel=.01)


def make(o):
    m = Machine()
    character(m, o)
    forelegs(m, o)
    belly(m, o)
    torso(m, o)
    hindlegs(m, o)
    head(m, o)
    mane(m, o)
    tail(m, o)
    turret(m, o)
    guard(m, o)
    return m


if __name__ == '__main__':
    run('horse', make, strokes=10, side=-1, hover=0)
