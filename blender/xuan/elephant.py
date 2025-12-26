"""玄光 象, the stamper: a war elephant that rears on two pillars and pounds with the other two.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/elephant.py -- [look|bake|full] [output folder] [draft]

The character is the face: 8, the bent hook, is the trunk, 9 and 10 run out into two tusks of jade.
LegL/R > ShinL/R are the hind pillars. ArmL/R > ForeL/R > RailL/R are the front ones; RailL/R are the
feet with the stamp ring, the pivot is the wrist and the sole looks along the limb. FinL/R are the ears.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *
from horse import at, axle, hinge, strut

FLOOR = -3.55
JEWEL = (-.20, -.06)            # the reactor sits at the root of the trunk


def curve(points, steps=2):
    """More corners on a smooth line through the points."""
    p = np.array(points, float)
    q = np.vstack([2*p[0] - p[1], p, 2*p[-1] - p[-2]])
    out = [p[0]]
    for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
        out += [.5*(2*b + (c-a)*t + (2*a-5*b+4*c-d)*t*t + (3*b-a-3*c+d)*t**3) for t in np.linspace(0, 1, steps + 1)[1:]]
    return out


def face(x, y):
    """The strokes lie on a forehead: full at the root of the trunk, falling back to the crown."""
    return .16 + prof((-2.5, .34), (-1.3, .18), (0, .34), (1.1, .24), (2.5, -.06))(y) - .15*abs(x)


def tusked(x, y):
    """The strokes 9 and 10 sweep forward to the lower left."""
    return face(x, y) + .55*min(1., max(0., (-.7 - x)/1.4))**2


# ------------------------------------------------------------ the character

TRUNK = curve(((-.10, -.22), (.24, -.82), (.36, -1.50), (.14, -2.12), (-.56, -2.10)))
TUSKS = {9: curve(((-.08, -.62), (-.78, -1.12), (-2.10, -1.48))), 10: curve(((.12, -1.10), (-.68, -1.74), (-2.14, -2.26)))}


def character(m, o):
    """Twelve strokes in writing order."""
    lines = {   # points, half width, taper, cuts, where it goes when open
        1: (curve(((-.62, 2.42), (-1.12, 1.76), (-2.14, 1.10))), prof((0, .17), (.6, .215), (2., .16)), (.35, .85), (), (-.16, .16, .04)),
        2: (((-.80, 1.80), (1.00, 1.80), (.42, 1.10)), .165, (None, .40), (), (.02, .18, .10)),
        3: (((-1.44, 1.26), (-1.44, .10)), prof((0, .175), (1.16, .19)), (None, None), (), (-.20, .04, .06)),
        4: (((-1.22, 1.09), (1.49, 1.09), (1.46, .10)), prof((0, .16), (2.5, .165), (3.0, .19)), (None, None), (), (.10, .07, .10)),
        5: (((.02, .97), (.02, .43)), .155, (None, None), (), (0, .04, .16)),
        6: (((-1.22, .32), (1.25, .32)), .165, (None, None), (), (.0, .0, .14)),
        7: (curve(((-.40, -.12), (-.98, -.44), (-1.96, -.68))), prof((0, .16), (.6, .20), (1.7, .15)), (.25, .80), (), (-.14, .02, .10)),
        8: (TRUNK, prof((0, .16), (1.0, .215), (2.1, .22), (3.0, .17)), (.25, .55), (1.46,), (.03, -.05, .16)),
        9: (TUSKS[9], prof((0, .15), (.9, .215), (2.2, .16)), (.35, .95), (), (-.10, -.02, .14)),
        10: (TUSKS[10], prof((0, .15), (1.0, .215), (2.5, .16)), (.35, 1.0), (), (-.10, -.08, .14)),
        11: (curve(((1.44, -.16), (1.02, -.64), (.46, -.98))), prof((0, .17), (.5, .21), (1.3, .14)), (.35, .60), (), (.10, .02, .12)),
        12: (curve(((.86, -.86), (1.28, -1.50), (2.32, -2.04))), prof((0, .15), (1.0, .215), (1.5, .25), (1.95, .20)), (.35, .60), (), (.14, -.08, .12))}
    for number, (points, width, taper, cuts, push) in lines.items():
        depth = tusked if number in TUSKS else face
        z = {5: -.02, 11: .02}.get(number, 0.)
        m.put('Stroke_%d' % number, brush(points, width, taper, cuts, z=z, res=2.4).bend(lambda p: (p[0], p[1], p[2] + depth(p[0], p[1]))), move(*np.multiply(push, o)))
    trunk(m, move(*np.multiply(lines[8][-1], o)), o)
    for number in TUSKS:
        tusk(m, number, move(*np.multiply(lines[number][-1], o)), o)
    c = np.array((*JEWEL, face(*JEWEL) + .28))
    m.joint('Iris', c)
    m.put('Stroke_8', ring(.255, .11, .14, 20, face='pale'), move(*np.multiply(lines[8][-1], o)) @ move(*c))
    m.put('Armor', stack([(.22, -.36), (.22, -.05)], 12, 'frame', bevel=0), move(*c))
    iris(m, 'Iris', c, .205, 6, 1.2, o, 'sun')


def trunk(m, shift, o):
    """Dark rings behind stroke 8. The last ones curl forward to a mouth that glows when open."""
    way = [np.array((x, y, face(x, y) - .30)) for x, y in TRUNK] + [np.array(p) for p in ((-.76, -2.36, .36), (-.78, -2.52, .74))]
    for i, (a, b) in enumerate(zip(way, way[1:])):
        r, n = .36 - .017*i, dist(a, b)
        m.put('Stroke_8', stack([(r*.84, 0), (r, .05), (r, n*.62), (r*.84, n*.80)], 9, 'obsidian', edge='gold' if i % 2 else 'edge', bevel=0), shift @ bone(a, b) @ spin(90, 'x'), texel=.7)
        m.put('Stroke_8', stack([(r*.72, n*.7), (r*.72, n*1.15)], 9, 'frame', bevel=0), shift @ bone(a, b) @ spin(90, 'x'), texel=.5)
    f = shift @ bone(way[-2], way[-1]) @ spin(90, 'x') @ move(0, 0, dist(way[-2], way[-1]))
    m.put('Stroke_8', stack([(.17, 0), (.23, .05), (.23, .12), (.17, .15)], 9, 'obsidian', edge='gold', bevel=.012), f)
    m.put('Stroke_8', stack([(.13, .10), (.09, .13)], 9, 'sun', bevel=0), f @ move(0, 0, .05*o))


def tusk(m, number, shift, o):
    """The blade that carries the stroke and runs on past its tip, forward and up."""
    a, b = TUSKS[number][2], TUSKS[number][-1]
    low = number == 10
    start, end = np.array((*a, tusked(*a) - .36)), np.array((*b, tusked(*b) - .34))
    tip = end + (-.74 - .05*low, .66 + .06*low, 1.55 + .30*o)
    path = lambda t: (1 - t)**2*start + 2*t*(1 - t)*(end + (-.10, -.10, -.02)) + t*t*tip
    name = 'Stroke_%d' % number
    m.put(name, leaf(path, prof((0, .16), (.35, .29), (.65, .23), (1, .008)), prof((0, .10), (.5, .13), (1, .008)), (.35, 1, 0), ('jade', 'jade', 'frame', 'frame'),
                     stations=9, ridge=.1, light='sun', fuller=(.50, .95)), shift)


# ------------------------------------------------------------ the body

def torso(m, o):
    f = bone((0, 2.05, -.62), (0, -1.95, -.62))
    barrel = ((0, 1.00, .24, -.90, .03), (.5, 1.62, .32, -1.25, .05), (1.6, 1.98, .36, -1.50, .07), (2.7, 1.84, .32, -1.40, .05), (3.5, 1.40, .26, -1.10, .04), (4.0, .90, .18, -.80, .03))
    plated(m, 'Armor', barrel, f, (1.02, 2.30, 3.2), trim=None, core=.93)
    for e in (1, -1):
        # Light in the two windows of the character, hidden until the plates part.
        for y in (.78, .62):
            z = -.62 + .62*o
            m.put('Armor', wire([(e*.34 + .02, y, z), (e*.70 + .02, y, z), (e*1.06 + .02, y, z - .04)], .045, 'sun'))
        # Flank plates like the blanket of a war elephant.
        for i, (top, low, w) in enumerate(((1.45, .30, .50), (.38, -.80, .56), (-.70, -1.75, .46))):
            g = bone((e*(1.78 + .06*(i == 1)), top, -.72), (e*(1.92 - .16*i), low, -.74), (e, 0, .55)) @ move(0, 0, .10*o)
            m.put('Armor', hull(((0, w*.80, .16, -.10, .03), (.25, w, .24, -.10, .05), (dist((0, top), (0, low)) - .12, w*.94, .22, -.10, .05), (dist((0, top), (0, low)) + .04, w*.55, .10, -.08, .02)),
                                'jade' if i == 1 else 'obsidian'), g)
            m.put('Armor', ticks(4, .09, light='sun'), g @ move(.16, -.36, .29))
        # Collar.
        m.put('Armor', hull(((0, .20, .20, -.34, .05), (.50, .34, .28, -.46, .08), (1.10, .10, .08, -.14, .0))), bone((e*.34, 1.98, -.40), (e*1.45, 1.86, -.70)))
        strut(m, 'Armor', (e*1.20, -1.10, -.10), (e*1.05, -1.86, -.24), .07)
    # Hip and three cloths of plate between the pillars, one more over each thigh.
    for e in (1, -1):
        g = bone((e*1.42, -1.34, -.30), (e*2.02, -2.10, -.34), (e*.55, .2, 1)) @ move(0, 0, .10*o)
        m.put('Armor', hull(((0, .34, .16, -.10, .04), (.34, .46, .24, -.10, .07), (.78, .38, .20, -.10, .05), (.98, .16, .10, -.08, .01))), g)
        m.put('Armor', ticks(3, .09, light='sun'), g @ move(0, -.34, .32))
    m.put('Armor', hull(((0, 1.00, .30, -.80, .04), (.45, 1.32, .36, -.95, .06), (.95, .80, .24, -.70, .04)), trim=None, bevel=.03), move(0, -1.40, -.72), texel=.8)
    for x, n, fin in ((-.62, .86, 'obsidian'), (.62, .86, 'obsidian'), (0, 1.06, 'jade')):
        g = bone((x, -2.06, -.18), (x*1.12, -2.06 - n, -.02)) @ spin(-14*o, 'x')
        m.put('Armor', hull(((0, .28, .08, -.10, .03), (n*.6, .33, .12, -.10, .05), (n, .08, .05, -.05, .01)), fin), g @ move(0, 0, .06*(x == 0)))
    # A carapace with louvres in place of the tower on the back.
    b = bone((0, 2.10, -1.50), (0, -1.40, -1.75), (0, .1, -1))
    plated(m, 'Armor', ((0, .70, .24, -.30, .05), (.55, 1.25, .62, -.30, .10), (1.7, 1.42, .74, -.30, .14), (2.8, 1.05, .52, -.30, .10), (3.5, .45, .20, -.20, .04)), b, (.95, 2.2), core=.9)
    m.put('Armor', hull(((.2, .10, .60, .30, .04), (1.6, .20, .98, .40, .08), (3.0, .06, .58, .30, .02)), 'jade', trim='gold'), b @ move(0, -.05*o, .05 + .08*o))
    for e in (1, -1):
        m.put('Armor', vents(6, .50, .16, light='sun'), b @ move(e*.72, -1.10, .70) @ spin(e*14, 'y'), texel=.7)
        g = bone((e*.62, 1.75, -1.95), (e*.86, 2.60 + .22*o, -2.35), (0, 0, -1))
        m.put('Armor', nozzle(.24, .80), g)
        m.put('Armor', stack([(.16, .60), (.16, .64)], 10, 'sun', bevel=0), g @ spin(90, 'x'))


def head(m, o):
    """Twin domes, one slit of light, a guard over the root of the trunk and two short golden tusks."""
    pivot = np.array((.12, 2.36, -.42))
    m.joint('Head', pivot)
    m.put('Armor', hull(((0, .34, .30, -.40, .04), (.62, .26, .22, -.30, .03)), 'frame', 'obsidian'), bone((.08, 1.92, -.55), pivot + (0, .16, 0)))
    f = bone((.12, 3.16, -.62), (.12, 2.50, .24), (0, .75, .65)) @ np.diag((1.24, 1.14, 1.2, 1.))
    skull = ((-.06, .30, .10, -.34, .03), (.20, .52, .26, -.44, .06), (.62, .58, .28, -.42, .06), (.92, .46, .18, -.32, .04), (1.10, .26, .08, -.20, .02))
    m.put('Head', hull(cut(skull, -.06, .66), bevel=.018), f)
    m.put('Head', hull(cut(skull, .74, 1.10), bevel=.018), f)
    m.put('Head', hull(cut(skull, .60, .80, -.05), 'frame', 'frame', trim=None, bevel=.01), f, texel=.6)
    m.put('Head', wire([(x, -.70 - .05*(abs(x) < .3), .235 - .42*max(0., abs(x) - .26)) for x in (-.55, -.40, -.26, 0, .26, .40, .55)], .062, 'sun'), f)
    for e in (1, -1):
        m.put('Head', hull(((0, .08, .10, -.10, .02), (.24, .20, .26, -.10, .06), (.58, .16, .20, -.10, .04), (.66, .08, .10, -.08, .01)), bevel=.018), f @ move(e*.24, .02, .22))
        root = np.array((.12 + e*.50, 2.46, .10))
        m.put('Head', leaf(lambda t: root + (e*(.10*t + .16*t*t), -.26*t + .52*t*t, .92*t), prof((0, .10), (.4, .11), (1, .008)), prof((0, .10), (1, .008)), (1, 0, 0), ('gold', 'gold', 'gold', 'gold'),
                           stations=6, seam=0, bevel=.008), texel=.6)
    m.put('Head', hull(((-.02, .05, .30, .10, .03), (.50, .10, .40, .10, .05), (1.02, .13, .22, .02, .05), (1.30, .05, .06, -.04, .01)), 'jade', bevel=.014), f)


def ears(m, o):
    """An ear is a sail of three plates around one hinge. They swing out when the machine is empowered."""
    rim = ((72, 1.02), (47, 1.52), (22, 1.86), (-6, 1.90), (-34, 1.72), (-62, 1.22))      # degree and reach along the edge
    for e, name in ((1, 'FinR'), (-1, 'FinL')):
        root = np.array((.12 + e*.56, 2.62, -.66))
        m.joint(name, root)
        m.put(name, stack([(.30, -.24), (.40, -.18), (.40, -.09), (.26, .04), (.16, .10)], 10, 'obsidian', edge='gold', bevel=.012), move(*root) @ spin(-e*(18 - 30*o), 'y'))
        for i in range(3):
            pts = [(r*cos(radians(a)), r*sin(radians(a))) for a, r in ((rim[2*i][0] - 1.5, .30), (rim[2*i][0] - 1.5, rim[2*i][1]), (rim[2*i + 1][0] + 1.5, rim[2*i + 1][1]), (rim[2*i + 1][0] + 1.5, .30))]
            if i < 2:                       # the plates touch, a thin gap is left between them
                a, r = rim[2*i + 2]
                pts[2:3] = [pts[2], ((r - .03)*cos(radians(a + 3)), (r - .03)*sin(radians(a + 3)))]
                pts[-1] = (.30*cos(radians(a + 3)), .30*sin(radians(a + 3)))
            pts = [(e*x, y) for x, y in pts][::e]
            f = move(*root) @ spin(-e*(18 - 30*o), 'y') @ spin(e*(4 + (14 - 14*i)*o)) @ move(0, 0, -.05*i)
            m.put(name, plate(pts, -.05, .05, 'jade' if i == 1 else 'obsidian', edge='gold', bevel=.02), f)
            a = radians(sum(rim[2*i + k][0] for k in (0, 1))/2 - (8 if i < 2 else 0))
            reach = min(rim[2*i][1], rim[2*i + 1][1]) - .16
            m.put(name, wire([(e*d*cos(a), d*sin(a), .062) for d in (.42, reach)], .040, 'sun'), f)


# ------------------------------------------------------------ the four pillars

def stamp(m, node, f, r, o):
    """An elephant's foot: five nails around a drum, a ring of light in the sole. -Y runs to the ground."""
    z, out = f @ spin(90, 'x'), .09*o
    m.put(node, stack([(r*.66, -.12), (r*.84, .0), (r*.90, .14), (r*.80, .18)], 14, 'obsidian', edge='gold', bevel=.012), z)
    m.put(node, stack([(r*.78, .16), (r*.78, .30 + out)], 14, 'frame', bevel=0), z, texel=.5)
    m.put(node, stack([(r*.86, .19 + out*.4), (r*.86, .25 + out*.6)], 18, 'sun', bevel=0), z)
    m.put(node, stack([(r*.90, .27), (r, .33), (r, .47), (r*.92, .53)], 16, 'obsidian', edge='gold', bevel=.012), z @ move(0, 0, out))
    m.put(node, revolve((0, 0, 0), [(r*(.64 + .04*o), .52), (r*(.64 + .04*o), .55), (r*(.77 + .08*o), .55), (r*(.77 + .08*o), .52)], 'sun', 22, bevel=0), z @ move(0, 0, out))
    m.put(node, stack([(r*.48, .52), (r*.44, .545), (r*.30, .545)], 14, 'gold', bevel=0), z @ move(0, 0, out))
    m.put(node, stack([(r*.25, .54), (r*.20, .56)], 12, 'arc', bevel=0), z @ move(0, 0, out))
    for a in (-76, -38, 0, 38, 76):
        m.put(node, hull(((0, .07, .05, -.10, .02), (.12, .15, .11, -.10, .04), (.27, .13, .08, -.10, .02)), 'jade' if a == 0 else 'obsidian', bevel=.014), f @ spin(a, 'y') @ move(0, -.26 - out, r*.96), texel=.7)


def pillar(m, node, a, b, k, o, front=(0, 0, 1)):
    """A column in two shells over a frame, with light in the seam. Returns its frame at the lower end."""
    f, n = bone(a, b, front), dist(a, b)
    m.put(node, axle(.34*k, .96*k), f)
    m.put(node, hull(((0, .30*k, .28*k, -.32*k, 0), (n + .06, .34*k, .32*k, -.34*k, 0)), 'frame', 'frame', trim=None, bevel=0), f, texel=.6)
    m.put(node, wire([(0, -.24*k, .47*k), (0, -n*.55, .56*k), (0, -n + .06, .50*k)], .055*k, 'sun'), f)
    form = ((-.16*k, .24*k, .28*k, -.36*k, .03*k), (.18*n, .48*k, .44*k, -.56*k, .08*k), (.66*n, .56*k, .48*k, -.58*k, .09*k), (n - .03, .50*k, .44*k, -.52*k, .06*k))
    for s, e in zip(shells(form, .020, bevel=.028), (1, -1)):
        m.put(node, s, f @ move(e*.15*k*o, 0, .02*o))
    for s, e in zip(shells(cut(form, .58*n, .86*n, .035*k), .020, 'jade', bevel=.016), (1, -1)):
        m.put(node, s, f @ move(e*.15*k*o, 0, .02*o))
    m.put(node, hull(((-.46*k, .08*k, .24*k, .0, .05*k), (-.10*k, .36*k, .50*k, -.04*k, .14*k), (.24*k, .32*k, .62*k, .10*k, .12*k), (.62*k, .06*k, .58*k, .20*k, .02*k))), f @ move(0, .05*o, .04 + .10*o))
    for e in (1, -1):
        m.put(node, vents(3, .24*k, .10*k), f @ move(e*(.50*k + .15*k*o), -n*.30, -.08) @ spin(90*e, 'y'), texel=.6)
        strut(m, node, at(f, e*.20*k, -.06, -.60*k), at(f, e*.18*k, -n, -.52*k), .055*k)
    return f @ move(0, -n, 0)


def legs(m, o):
    for e, side in ((1, 'R'), (-1, 'L')):
        hip, knee, ankle = (e*1.10, -1.62, -.86), (e*1.74, -2.18, -.40), (e*1.98, FLOOR + .57, -.52)
        m.joint('Leg' + side, hip), m.joint('Shin' + side, knee, 'Leg' + side)
        f, n = bone(hip, knee), dist(hip, knee)
        m.put('Leg' + side, axle(.40, .90), move(*hip))
        m.put('Leg' + side, hull(((-.08, .36, .26, -.46, .04), (.35, .56, .38, -.62, .08), (n + .08, .46, .36, -.50, .05))), f)
        m.put('Leg' + side, hull(((.0, .16, .46, .20, .04), (.40, .30, .54, .20, .06), (n + .02, .12, .46, .20, .02)), 'jade'), f @ move(0, .04*o, .06*o))
        g = pillar(m, 'Shin' + side, knee, ankle, 1.10, o, (e*.30, 0, 1))
        stamp(m, 'Shin' + side, move(*ankle) @ spin(e*16, 'y'), .74, o)


def arms(m, o):
    """The left front pillar stands on the board, the right one is lifted and shows its sole.

    Both are long enough to reach the board when they hang straight down from the shoulder.
    """
    plan = (('L', -1, (-2.30, 1.10, -.78), (-3.12, -.42, -1.02), (-3.34, FLOOR + .57, .42), (0, -1, 0)),
            ('R', 1, (2.30, 1.20, -.78), (3.26, .42, -1.24), (3.24, -.74, 1.36), (.02, -.50, .87)))
    for side, e, shoulder, elbow, wrist, sole in plan:
        arm, fore, rail = 'Arm' + side, 'Fore' + side, 'Rail' + side
        s = np.array(shoulder)
        m.joint(arm, s), m.joint(fore, elbow, arm), m.joint(rail, wrist, fore)
        m.put(arm, axle(.42, 1.0), move(*s))
        f, n = bone(s, elbow, (e*.3, .1, 1)), dist(s, elbow)
        plated(m, arm, ((.02, .32, .30, -.34, .04), (n*.5, .42, .38, -.44, .07), (n - .10, .32, .30, -.34, .04)), f, (n*.48,))
        strut(m, arm, at(f, 0, -.14, -.46), at(f, 0, -n + .04, -.44), .06)
        pauldron(m, arm, s + (-.52*e, .30, .06), s + (1.42*e, .52, -.18), 1.24, o, light='sun')
        crest = bone(s + (-.36*e, .86 + .10*o, .02), s + (1.10*e, .92 + .22*o, -.18), (0, 1, .25))
        m.put(arm, hull(((0, .06, .12, -.14, .03), (.45, .15, .30, -.14, .08), (1.05, .10, .20, -.14, .05), (1.46, .02, .04, -.06, .0)), 'jade', bevel=.018), crest)
        pillar(m, fore, elbow, wrist, 1.12, o, (e*.2, .5, 1))
        way = unit(sole)
        g = bone(wrist, np.add(wrist, way), (0, .5, 1) if way[2] < .5 else (0, 1, .4))
        stamp(m, rail, g, .76, o)


def make(o):
    m = Machine()
    character(m, o)
    torso(m, o)
    head(m, o)
    ears(m, o)
    legs(m, o)
    arms(m, o)
    return m


if __name__ == '__main__':
    run('elephant', make, strokes=12, side=1, hover=0)
