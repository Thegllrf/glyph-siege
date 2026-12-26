"""馬, the lancer: ten pale strokes over an obsidian machine in full gallop.

The four dots are four legs, each in a node of its own: Stroke_7 to Stroke_10 turn at the hip,
Shin_7 to Shin_10 at the knee. The lance in RailL carries four barrels.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

KEEL = -.09                     # x of the middle vertical, the prow of the chest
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
    even, bent = dict(res=1.5, clasp='gold'), dict(res=2.4, clasp='gold')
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


# ------------------------------------------------------------ strokes 7 to 10: the legs

LEGS = {    # hip, knee, fetlock, tip of the hoof; the dot from and to
    7: ((-1.20, -.66, -.60), (-2.04, -2.12, .28), (-2.46, -2.90, 1.00), (-2.68, -3.44, 1.74), (-1.46, -1.00), (-2.02, -2.12)),
    8: ((-.84, -.70, -.66), (-.80, -2.04, .22), (-.98, -2.56, -.92), (-1.10, -3.12, -1.72), (-.96, -1.00), (-.74, -2.05)),
    9: ((-.14, -.70, -.70), (.08, -2.00, .26), (.02, -2.74, -.30), (.05, -3.26, .02), (-.24, -1.00), (.06, -2.05)),
    10: ((.52, -.68, -.80), (.80, -1.90, .02), (1.52, -2.70, -1.34), (1.96, -3.44, -1.92), (.46, -.98), (.78, -1.88)),
}


def leg(m, number, o):
    hip, knee, ankle, toe, a, b = LEGS[number]
    top, low = 'Stroke_%d' % number, 'Shin_%d' % number
    e = 1 if number > 8 else -1
    m.joint(top, hip), m.joint(low, knee, top)
    face = (.28*e, 0, 1)
    # Haunch in overlapping plates, a jade flank outside, the pale dot of the character in front.
    f, n = bone(hip, knee, face), dist(hip, knee)
    m.put(top, axle(.30, .66), f)
    plated(m, top, ((-.26, .24, .16, -.32, .02), (.18, .40, .24, -.64, .06), (.62*n, .33, .22, -.48, .06), (n - .06, .20, .17, -.24, .03)), f, (.40*n, .74*n))
    m.put(top, hull(((-.14, .06, .10, -.42, .0), (.24, .10, .18, -.56, .03), (.74*n, .04, .06, -.30, .0)), 'jade', 'jade'), f @ move((.41 + .05*o)*e, 0, -.02))
    k = dist(a, b)
    slope = (knee[2] - hip[2])/(knee[1] - hip[1])
    dot = brush([a, b], prof((0, .16), (.35*k, .20), (.72*k, .255), (k, .21)), (.42*k, .17), slot=.010, res=3.4)
    m.put(top, dot.bend(drape(lambda x, y: hip[2] + slope*(y - hip[1]) + .40)), move(0, 0, .10*o))
    strut(m, top, at(f, .12*e, -.30, -.52), at(f, .10*e, -n - .06, -.33), .048)
    # Cannon bone: a lit frame between two shells, a knee cap and a spur.
    f, n = bone(knee, ankle, face), dist(knee, ankle)
    m.put(low, axle(.255, .64), f)
    m.put(low, hull(((0, .17, .16, -.19, 0), (n, .14, .13, -.15, 0)), 'frame', 'frame', trim=None), f, texel=.6)
    m.put(low, wire([(0, -.18, .285), (0, -.5*n, .30), (0, -n + .06, .225)], .040, 'ink'), f)
    m.put(low, wire([(0, -.18, -.38), (0, -.6*n, -.30)], .045, 'ink'), f)
    for s, side in zip(shells(((-.06, .17, .20, -.28, .03), (.24, .36, .27, -.50, .07), (.60*n, .30, .25, -.38, .06), (n - .04, .22, .20, -.22, .03)), .013, bevel=.022), (1, -1)):
        m.put(low, s, f @ move(side*.12*o, 0, .02*o))
    m.put(low, hull(((.02, .17, .27, -.02, .06), (.22, .19, .33, .06, .07), (.46, .03, .30, .12, .01)), 'obsidian', bevel=.022), f @ move(0, .0, .02 + .08*o))
    m.put(low, leaf(lambda t: (0, -.08 + .62*t, -.34 - .42*t - .10*o*t), prof((0, .06), (.3, .16), (1, .008)), flat(.045), (1, 0, 0), DARK, stations=5, seam=0), f)
    m.put(low, ticks(3, .07), f @ move((.33 + .12*o)*e, -.32, .06) @ spin(70*e, 'y'))
    m.put(low, stack([(.225, -.035), (.255, -.018), (.255, .018), (.225, .035)], 9, 'gold', bevel=0), f @ move(0, -n + .10, -.01) @ spin(90, 'x'))
    # Hoof: a solid block with two claws that dig in.
    n = dist(ankle, toe)
    up = np.cross(unit(np.subtract(toe, ankle)), (1, 0, 0))
    h = bone(ankle, toe, up if up[2] > 0 or up[1] > .5 else -up)
    m.put(low, axle(.19, .50), move(*ankle))
    m.put(low, hull(((-.14, .17, .16, -.18, .02), (.08, .27, .26, -.28, .05), (.36*n, .33, .27, -.32, .07)), bevel=.022), h)
    m.put(low, hull(((.40*n, .35, .28, -.35, .07), (.64*n, .38, .24, -.36, .07), (.82*n, .34, .15, -.32, .03)), bevel=.024), h)
    m.put(low, hull(((.34*n, .30, .23, -.29, .05), (.46*n, .31, .23, -.30, .05)), 'gold', 'gold', 'gold', bevel=.01), h, texel=.6)
    for side in (1, -1):
        m.put(low, leaf(lambda t: (side*(.18 + .06*t), -.18 - (n - .10)*t, .24 - .19*t), prof((0, .10), (.45, .18), (1, .012)), prof((0, .10), (1, .02)), (1, 0, 0),
                        ('gold', 'obsidian', 'frame', 'frame'), stations=4, seam=0), h)


# ------------------------------------------------------------ body and head

def torso(m, o):
    f = bone((KEEL, 2.02, .26), (KEEL, -.62, -.42))
    chest = ((0, .62, .02, -.70, .02), (.35, 1.22, .06, -.95, .08), (1.05, 1.20, .10, -.95, .12), (1.80, .82, .08, -.72, .10), (2.35, .50, .04, -.52, .05))
    plated(m, 'Armor', chest, f, (.78, 1.62), trim=None, core=.90)
    for i in range(3):
        m.put('Armor', hull(((0, .56 - .03*i, .14, -.56, .06), (.13, .56 - .03*i, .14, -.56, .06)), 'frame', 'frame', bevel=.012), f @ move(0, -2.20 - .17*i, -.02), texel=.6)
    m.put('Armor', hull(((2.66, .52, .10, -.60, .06), (2.90, .84, .12, -.72, .10), (3.10, .60, .08, -.60, .06))), f)
    for e in (False, True):
        s = -1 if e else 1
        side = bone((KEEL + 1.36*s, 1.62, -.22), (KEEL + .98*s, -.20, -.48), (.35*s, 0, 1)) @ move(.05*o*s, 0, 0)
        m.put('Armor', hull(((0, .14, .16, -.50, .04), (.40, .30, .24, -.62, .10), (1.10, .24, .20, -.52, .08), (1.75, .05, .08, -.24, .0)), 'jade', bevel=.026), side)
        m.put('Armor', vents(5, .22, .10), side @ move(.29*s, -.42, -.20) @ spin(90*s, 'y'), texel=.6)
        strut(m, 'Armor', (KEEL + .72*s, .04, -.34), (KEEL + .62*s, -.74, -.48), .052)
        m.put('Armor', ticks(4, .08), bone((KEEL + 1.06*s, 1.50, .10), (KEEL + 1.02*s, .8, -.02)))
        # Light inside the chest: hidden behind the plates, bright when they part.
        for y in (1.62, 1.46, .78, .62, -.06, -.22):
            z = lean(KEEL + .6*s, y) - .66 + .50*o
            m.put('Armor', wire([(KEEL + s*.30, y, z + .05), (KEEL + s*.64, y, z), (KEEL + s*.96, y, z - .07)], .040, 'sun'))
        m.put('Armor', hull(((0, .16, .12, -.28, .05), (.55, .24, .18, -.36, .07), (.95, .05, .05, -.10, .0)), bevel=.022), bone((KEEL + .22*s, 1.94, -.10), (KEEL + 1.08*s, 2.16, -.62)))
    # Rear body: a wedge over the hind legs with two engines.
    b = bone((-.05, -.42, -.34), (.02, -.08, -2.50), (0, 1, 0))
    plated(m, 'Armor', ((0, .80, .42, -.48, .05), (.55, 1.06, .54, -.56, .12), (1.30, .92, .52, -.50, .16), (2.10, .44, .30, -.28, .10)), b, (.62, 1.36), side='obsidian')
    m.put('Armor', vents(6, .34, .12, light='ink'), b @ move(0, -.70, .66) @ spin(-3, 'x'))
    for s in (1, -1):
        m.put('Armor', hull(((.15, .10, .20, -.20, .02), (.75, .25, .24, -.26, .08), (1.80, .06, .10, -.12, .02)), 'jade', bevel=.022), b @ move((.80 + .08*o)*s, 0, .22 + .05*o) @ spin(6*s))
        g = bone((.47*s, -.02, -1.70), (.60*s, .08, -2.62), (0, 1, 0))
        m.put('Armor', hull(((0, .18, .18, -.18, 0), (.36, .28, .28, -.28, 0), (.72, .27, .27, -.27, 0))), g)
        m.put('Armor', nozzle(.25, .26), g @ move(0, -.66, 0))
        m.put('Armor', jet(.17, .85 + .55*o, 'sun'), g @ move(0, -.74, 0))


def head(m, o):
    """A long warhorse helmet with one slit of light."""
    root = np.array((KEEL, 1.92, -.02))
    m.joint('Head', (KEEL, 2.40, .26))
    neck = bone(root, root + (0, .62, .42))
    plated(m, 'Armor', ((0, .32, .26, -.42, .05), (.30, .26, .22, -.38, .05), (.74, .18, .16, -.24, .03)), neck, (.24, .48), gap=.03)
    f = bone((KEEL, 2.70, .40), (KEEL, 2.38, 1.30), (0, .9, .4)) @ np.diag((1.2, 1., 1.2, 1.))
    skull = ((-.12, .15, .10, -.16, .02), (.14, .30, .20, -.34, .08), (.46, .28, .20, -.32, .08), (.90, .17, .13, -.20, .05), (1.22, .11, .06, -.12, .03))
    m.put('Head', hull(cut(skull, -.12, .56), bevel=.014), f)
    m.put('Head', hull(cut(skull, .60, 1.22), bevel=.014), f)
    m.put('Head', hull(cut(skull, .50, .66, -.03), 'frame', 'frame', trim=None, bevel=.01), f, texel=.6)
    m.put('Head', hull(((.84, .10, .21, .08, .04), (1.04, .07, .18, .05, .03), (1.28, .02, .09, .02, .0)), 'jade', 'jade', bevel=.014), f)
    m.put('Head', hull(((-.16, .03, .22, .06, .02), (.06, .14, .27, .08, .05), (.42, .11, .26, .08, .05)), 'jade', 'jade', bevel=.014), f)
    band = ((.305, -.04, -.02), (.300, -.40, .0), (.262, -.60, .07), (.150, -.70, .185), (0, -.72, .245))
    m.put('Head', wire([*band, *[(-x, y, z) for x, y, z in band[-2::-1]]], .060, 'sun'), f)
    for s in (1, -1):
        m.put('Head', hull(((-.06, .03, .07, -.12, .01), (.16, .05, .10, -.16, .02), (.42, .02, .04, -.08, 0)), 'jade', 'jade', bevel=.01), f @ move(s*.33, 0, -.06))
        m.put('Head', leaf(lambda t: (s*(.20 + .16*t), -.10 + .62*t, .10 - .10*t), prof((0, .04), (.3, .09), (1, .006)), flat(.03), (1, 0, 0), DARK, stations=5, bevel=.008, seam=0), f)


def mane(m, o):
    """Swept-back blades along the neck and the spine. Unfolded they rise and fan out."""
    #        root               closed: outward, up  open: outward, up  length width
    plan = (((.12, 2.40, .04), (.30, .72), (.62, 1.45), 2.05, .20), ((.20, 2.18, -.20), (.52, .56), (1.15, 1.00), 2.45, .24),
            ((.34, 1.90, -.50), (.70, .36), (1.50, .48), 2.65, .26), ((.46, 1.50, -.68), (.66, .08), (1.50, -.10), 2.50, .24))
    for s, name in ((1, 'FinR'), (-1, 'FinL')):
        m.joint(name, (KEEL + .30*s, 2.0, -.35))
        for i, (root, shut, wide, length, w) in enumerate(plan):
            x, y = (np.array(shut)*(1 - o) + np.array(wide)*o) * (1, 1 if s > 0 else .86)
            r, d = np.array((KEEL + root[0]*s, root[1], root[2])), unit((x*s, y, -1.))
            path = lambda t: r + d*length*t + np.array((0, .30, 0))*length*(t*t - t)*(1 - .4*o)
            m.put(name, leaf(path, prof((0, .06), (.15, w), (.55, w*.80), (1, .006)), prof((0, .05), (.2, .07), (1, .008)), (-.35*s, 1., 0), DARK, stations=7, ridge=.2, light='ink' if i % 2 else 'sun'))
            m.put(name, hinge(.12), move(*r) @ spin(90, 'y'))


def tail(m, o):
    """The bent end of stroke 6 is the armour of a hip arm: one axle at the hip, one at the tail."""
    out, name = move(.08*o, -.12*o, .08*o), 'Stroke_6'
    top, low, end = (1.52, -.66, -.52), (1.50, -1.62, -.62), (1.34, -2.12, -.42)
    # Axle through the hip of the machine.
    m.put('Armor', hull(((0, .24, .22, -.24, .03), (.62, .20, .19, -.20, .03), (.86, .16, .16, -.16, 0))), bone((.62, -.60, -.62), top, (0, .3, 1)))
    m.put(name, axle(.31, .54), out @ move(*top))
    # The arm fills the space behind the stroke.
    f, n = bone(top, low), dist(top, low)
    plated(m, name, ((.05, .20, .24, -.24, .04), (.40, .29, .30, -.40, .07), (n - .04, .23, .24, -.30, .05)), out @ f, (.52,))
    m.put(name, hull(((.06, .05, .16, -.22, .02), (.44, .09, .22, -.36, .03), (n + .06, .03, .06, -.16, 0)), 'jade', 'jade'), out @ f @ move(.28, 0, 0))
    m.put(name, vents(3, .20, .09), out @ f @ move(.32, -.62, -.16) @ spin(90, 'y'), texel=.6)
    m.put(name, axle(.23, .50), out @ move(*low))
    # A finger to the hook, clamps and pistons that hold the armour.
    m.put(name, hull(((0, .17, .17, -.18, .03), (.34, .15, .16, -.16, .03), (dist(low, end) + .04, .08, .10, -.10, .01))), out @ bone(low, end))
    for y, x in ((-1.02, 1.56), (-1.50, 1.56), (-2.18, 1.34)):
        m.put(name, stack([(.075, -.20), (.095, -.12), (.095, .10), (.065, .16)], 8, 'frame', edge='gold'), out @ move(x, y, flank(x, y) - .14))
    strut(m, name, at(out, 1.52, -.86, -.72), at(out, 1.44, -1.72, -.98), .05)
    strut(m, 'Armor', (.86, -.34, -1.20), (1.36, -.62, -.84), .055)
    for i, (root, way, length) in enumerate((((1.50, -1.36, -.84), (.62, .18, -1.), 2.3), ((1.50, -1.62, -.86), (.52, -.10, -1.), 2.7), ((1.46, -1.86, -.78), (.38, -.36, -1.), 2.2))):
        r, d = np.array(root), unit(np.array(way) + np.array((.5, .15 - .1*i, 0))*o)
        path = lambda t: r + d*length*t + np.array((0, .28, 0))*length*(t*t - t)
        m.put(name, leaf(path, prof((0, .07), (.2, .19), (.6, .15), (1, .006)), prof((0, .06), (1, .01)), (-.3, 1, 0), DARK, stations=6, ridge=.2), out)
        m.put(name, hinge(.13), out @ move(*r) @ spin(90, 'y'))


# ------------------------------------------------------------ arms and weapons

def arm(m, s, shoulder, elbow, wrist, along, up, o):
    side, sh = 'R' if s > 0 else 'L', np.array(shoulder)
    m.joint('Arm' + side, shoulder), m.joint('Fore' + side, elbow, 'Arm' + side)
    pauldron(m, 'Arm' + side, sh + (-.40*s, .22, .10), sh + (1.12*s, up, -.72), 1.02, o, light='sun')
    # A second scale under the shoulder, blown back like the first.
    root = sh + (-.10*s, -.10, .04)
    tip = root + unit((1.*s, up*.35 + .2*o, -.62))*1.20
    m.put('Arm' + side, hull(((0, .22, .20, -.26, .04), (.45, .36, .28, -.38, .07), (.86, .22, .18, -.26, .04), (1.20, .03, .03, -.05, 0)), bevel=.022), bone(root, tip, (.25*s, .55, 1)))
    m.put('Arm' + side, ticks(4, .09), bone(sh + (.06*s, .46, .56), sh + (.60*s, .60, .30)))
    f, n = bone(shoulder, elbow), dist(shoulder, elbow)
    m.put('Arm' + side, axle(.29, .66), move(*shoulder))
    plated(m, 'Arm' + side, ((.05, .21, .21, -.22, .03), (.5*n, .28, .26, -.29, .05), (n - .08, .19, .19, -.20, .02)), f, (.45*n,))
    strut(m, 'Arm' + side, at(f, 0, -.12, -.31), at(f, 0, -n + .04, -.28), .042)
    forearm(m, 'Fore' + side, elbow, wrist, 1.05, o, light='sun', front='obsidian')
    f, n = bone(elbow, wrist), dist(elbow, wrist)
    m.put('Fore' + side, stack([(.27, -.045), (.31, -.02), (.31, .02), (.27, .045)], 9, 'gold', bevel=0), f @ move(0, -n + .02, 0) @ spin(90, 'x'))
    grip = hand(m, 'Fore' + side, wrist, along, 1.15)
    m.joint('Rail' + side, grip, 'Fore' + side)
    return grip, f


def lance(m, grip, way, o):
    """Four slim barrels around one long blade, behind a gold-edged guard."""
    f = bone(grip, grip + unit(way), (0, 1, .2)) @ np.diag((1.25, 1.18, 1.25, 1.))
    along = f @ spin(90, 'x')                       # +Z runs to the tip
    put = lambda s, a=f, **k: m.put('RailL', s, a, **k)
    put(stack([(.02, -1.30), (.10, -1.08), (.10, -.98), (.066, -.92), (.066, .40)], 8, 'obsidian', edge='gold'), along)
    put(stack([(.085, -.42), (.105, -.38), (.105, .20), (.085, .24)], 10, 'frame', bevel=.006), along, texel=.6)
    put(stack([(.16, .20), (.44, .10), (.46, .18), (.40, .24), (.17, .62), (.13, .68)], 8, 'obsidian', turn=pi/8, edge='gold', bevel=.02), along)
    put(hull(((.42, .05, .18, .02, .02), (.82, .17, .37, .04, .05), (1.62, .06, .23, .02, .02)), 'jade', 'jade', bevel=.018), f @ move(0, 0, .03*o))
    put(leaf(lambda t: (0, -.55 - 3.55*t, 0), prof((0, .06), (.12, .15), (.72, .125), (.86, .16), (1, .006)), prof((0, .06), (.8, .05), (1, .006)), (0, 0, 1), ('obsidian',)*4, stations=9, ridge=0., light='sun', fuller=(.78, .95)))
    gap = .15 + .09*o
    for i, (x, z) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))):
        reach, a = 3.05 - .16*i, f @ move(x*gap*.72, -.25*o, z*gap)
        put(stack([(.050, .50), (.066, .62), (.066, 1.26), (.044, 1.34), (.040, reach - .24), (.062, reach - .18), (.066, reach)], 6, 'frame', edge='gold', bevel=.006), a @ spin(90, 'x'))
        put(stack([(.046, reach + .002), (.036, reach + .06), (.008, reach + .22)], 6, 'sun', bevel=0), a @ spin(90, 'x'))
        put(stack([(.026, reach + .004), (.020, reach + .10), (.005, reach + .30)], 6, 'arc', bevel=0), a @ spin(90, 'x'))
        put(wire([(x*.034, -1.42, .040*z), (x*.034, -reach + .30, .040*z)], .026, 'sun'), a)
        put(vents(3, .07, .07), a @ move(0, -.72, .066*z) @ spin(0 if z > 0 else 180, 'y'), texel=.6)
    for y, fin in ((1.05, 'gold'), (1.95, 'obsidian')):
        r = .25 + .08*o
        put(stack([(r - .05, y), (r, y + .04), (r, y + .10), (r - .05, y + .14)], 8, fin, turn=pi/8, edge='gold'), along)


def shield(m, f, o):
    """A swept guard on the other forearm, its blades run back past the elbow."""
    plate_ = f @ move(.38 + .06*o, 0, .06) @ spin(62, 'y')
    m.put('RailR', hull(((-.60, .05, .10, .0, .02), (-.05, .36, .17, -.02, .09), (.30, .36, .17, -.02, .09)), 'jade', bevel=.022), plate_)
    m.put('RailR', hull(((.35, .35, .18, -.02, .09), (.62, .30, .16, -.02, .08), (1.42, .02, .04, .0, .0)), 'obsidian', bevel=.022), plate_ @ move(0, -.10*o, 0))
    m.put('RailR', wire([(0, .40, .165), (0, .05, .265), (0, -.30, .265)], .03, 'sun'), plate_)
    for i in range(3):
        path = lambda t: (.42 + (.16 + .30*o)*i*t + .10*i, .28 - .16*i + (1.75 - .25*i)*t, .06 - .16*i - (.55 + .30*i)*t*t)
        m.put('RailR', leaf(path, prof((0, .05), (.2, .17), (.6, .13), (1, .006)), flat(.045), (0, 0, 1), DARK, stations=6), f)


def make(o):
    m = Machine()
    character(m, o)
    for number in LEGS:
        leg(m, number, o)
    torso(m, o)
    head(m, o)
    mane(m, o)
    tail(m, o)
    grip, _ = arm(m, -1, (-1.98, 1.36, -.20), (-2.72, .40, -.56), (-2.84, -.56, .20), (-.10, -.34, .22), .60, o)
    lance(m, grip, (-.45, -.33, .83), o)
    _, f = arm(m, 1, (1.98, 1.40, -.36), (2.74, .60, -.94), (3.08, -.32, -.44), (.10, -.36, .14), .86, o)
    shield(m, f, o)
    return m


if __name__ == '__main__':
    run('horse', make, strokes=10, side=1, hover=0)
