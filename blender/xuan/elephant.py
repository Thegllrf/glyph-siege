"""玄光 象, the war elephant: the character is the armour on its chest, the body stands behind it in depth.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/elephant.py -- [look|bake|full] [output folder] [draft]

The head looks past the character to the left, with two ears, two tusks and a trunk that hangs clear
of the strokes. In the high view the game leans Armor back: the twelve strokes, the chest, the neck and
the head. Everything below Cart stays level: the body, the tower, the tail and the four legs.
ArmL/R > ForeL/R > RailL/R are the forelegs: shoulder, wrist and foot; LegL/R > ShinL/R > FootL/R the hind legs.
The game bends them at the middle joint (its axis is the cross product of the two bones, so keep them from
being in line) and holds the feet level. FinL/R are the ears, Trunk_1 > Trunk_2 > Trunk_3 the trunk, Tail the tail.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *
from horse import DARK, at, axle, hinge, strut

FLOOR = -3.70
BACK = np.array((sin(radians(46)), 0, -cos(radians(46))))        # from the chest to the rump
SIDE = np.array((cos(radians(46)), 0, sin(radians(46))))         # to the flank that the player sees
HEART = np.array((.15, .10, -1.75))
HINGE = (0, -.95, -.35)          # Cart: here the level body meets the chest that leans back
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
        z = {5: -.02, 11: .02}.get(number, 0.)
        m.put('Stroke_%d' % number, brush(points, width, taper, cuts, z=z, res=2.4).bend(lambda p: (p[0], p[1], p[2] + face(p[0], p[1]))), move(*np.multiply(push, o)))
    c = np.array((*JEWEL, face(*JEWEL) + .28))
    m.joint('Iris', c)
    m.put('Stroke_8', ring(.255, .11, .14, 20, face='pale'), move(*np.multiply(lines[8][-1], o)) @ move(*c))
    m.put('Armor', stack([(.22, -.36), (.22, -.05)], 12, 'frame', bevel=0), move(*c))
    iris(m, 'Iris', c, .205, 6, 1.2, o, 'sun')


# ------------------------------------------------------------ the body

BARREL = ((-.25, .90, .95, -1.05, .05), (.35, 1.58, 1.52, -1.45, .10), (1.25, 1.84, 1.80, -1.62, .14), (2.35, 1.90, 1.84, -1.62, .14), (3.25, 1.70, 1.58, -1.40, .12), (3.95, 1.18, 1.05, -1.0, .08), (4.30, .55, .50, -.45, .04))


def torso(m, o):
    f = bone((0, 2.05, -.62), (0, -1.75, -.62))
    chest = ((0, 1.00, .24, -.60, .03), (.5, 1.60, .32, -.80, .05), (1.6, 1.96, .36, -.95, .07), (2.7, 1.82, .32, -.90, .05), (3.4, 1.40, .26, -.70, .04), (3.8, .90, .18, -.50, .03))
    plated(m, 'Armor', chest, f, (1.02, 2.30), trim=None, core=.93)
    for e in (1, -1):       # light in the two windows of the character, hidden until the plates part
        for y in (.78, .62):
            z = -.62 + .62*o
            m.put('Armor', wire([(e*.34 + .02, y, z), (e*.70 + .02, y, z), (e*1.06 + .02, y, z - .04)], .045, 'sun'))
    m.joint('Cart', HINGE)
    b = bone(HEART, HEART + BACK, (0, 1, 0))
    plated(m, 'Cart', BARREL, b, (.80, 1.75, 2.75, 3.55), gap=.06, core=.92)
    # The blanket: three plates of armour on each flank.
    for e in (1, -1):
        for d, top, low, w, fin in ((.95, 1.05, -.95, .46, 'obsidian'), (1.90, 1.15, -1.15, .50, 'jade'), (2.80, 1.00, -.85, .42, 'obsidian')):
            p = HEART + d*BACK + e*SIDE*1.84
            g, n = bone(p + (0, top, 0) - e*SIDE*.42, p + (0, low, 0), e*SIDE), top - low
            m.put('Cart', hull(((0, w*.8, .12, -.12, .03), (.25*n, w, .22, -.12, .05), (.80*n, w*.95, .18, -.12, .05), (n, w*.45, .08, -.08, .01)), fin), g @ move(0, 0, .04 + .10*o))
            m.put('Cart', ticks(4, .10, light='sun'), g @ move(0, -.34*n, .32 + .10*o))
    # Straps that hold the blanket, and the ridge of the back with a line of light.
    for d in (1.40, 2.36):
        for h in shells(cut(BARREL, d, d + .13, .05), .02, 'jade', bevel=.012):
            m.put('Cart', h, b)
    for d, h, w in ((-.02, 1.06, .20), (.42, 1.62, .26), (2.92, 1.72, .28), (3.40, 1.44, .24), (3.84, 1.10, .18)):
        p = HEART + d*BACK + (0, h, 0)
        g = bone(p, p + BACK + (0, -.45 if d > 2.5 else .55, 0), (0, 1, 0))
        m.put('Cart', hull(((-.24, .03, .06, -.12, .01), (-.02, w, .12, -.14, .07), (.28, w*.8, .13, -.12, .09), (.52, .03, .10, -.06, .01)), 'jade'), g @ move(0, 0, .02 + .06*o))
        m.put('Cart', wire([(0, .10, .19), (0, -.36, .23)], .06, 'ink'), g @ move(0, 0, .02 + .06*o))
    # Two arcs of light over the back, the outline of the body on the dark board from above.
    for d, w, h in ((.62, 1.62, 1.58), (3.70, 1.42, 1.30)):
        p = HEART + d*BACK
        m.put('Cart', wire([p + 1.05*w*cos(radians(a))*SIDE + (0, 1.05*h*sin(radians(a)), 0) for a in (12, 32, 52, 72)], .07, 'ink'))
        m.put('Cart', wire([p + 1.05*w*cos(radians(a))*SIDE + (0, 1.05*h*sin(radians(a)), 0) for a in (108, 128, 148, 168)], .07, 'ink'))
    tower(m, o)
    # The tail, a thin rod with a tuft.
    root = HEART + 4.22*BACK + (0, .42, 0)
    path = lambda t: root + (.55*t, -2.1*t, -.30*t) + np.array((.55, .5, -.3))*sin(pi*t)
    m.joint('Tail', root, 'Cart')
    m.put('Tail', leaf(path, prof((0, .11), (.75, .07), (.82, .16), (.92, .13), (1, .01)), prof((0, .10), (.75, .06), (1, .01)), (1, 0, .3), DARK, stations=9, ridge=0, light='sun', fuller=(.1, .95)))


def tower(m, o):
    """A low fighting tower with battlements on the back, a lamp on its deck."""
    base = HEART + 1.75*BACK + (0, 1.76, 0)
    f = move(*base) @ spin(-46, 'y') @ spin(-90, 'x')
    m.put('Cart', stack([(1.10, -.12), (1.20, .0), (1.20, .12), (1.04, .20)], 4, 'obsidian', turn=pi/4, edge='gold', bevel=.03), f)
    m.put('Cart', stack([(.86, .16), (.96, .54)], 4, 'obsidian', turn=pi/4, bevel=.03), f)
    m.put('Cart', stack([(1.08, .50), (1.16, .56), (1.16, .68), (1.04, .74)], 4, 'jade', turn=pi/4, edge='gold', bevel=.02), f)
    m.put('Cart', stack([(.82, .72), (.78, .76)], 4, 'frame', turn=pi/4, bevel=.02), f)
    m.put('Cart', stack([(.34, .74), (.34, .82), (.26, .86)], 8, 'obsidian', edge='gold', bevel=.015), f)
    m.put('Cart', stack([(.22, .84), (.16, .90 + .16*o)], 8, 'sun', bevel=0), f)
    for i in range(4):
        g = f @ spin(90*i)
        for x in (-.60, 0, .60):
            m.put('Cart', plate([(x - .15, .70), (x + .15, .70), (x + .12, .94 + .08*o), (x - .12, .94 + .08*o)], .64, .77, 'obsidian', bevel=.02), g @ spin(90, 'x'))
        m.put('Cart', wire([(-.44, -.72, .35), (.44, -.72, .35)], .08, 'sun'), g)


def head(m, o):
    """A high broad skull on a thick neck, brow plates, eyes, tusks, a trunk and two ears."""
    crown, chin, look = np.array((-1.76, 3.22, -.40)), np.array((-2.38, 1.62, .28)), (-.62, -.10, .78)
    pivot = np.array((-1.45, 2.25, -.75))
    m.joint('Head', pivot)
    neck = bone((-.45, .75, -1.35), (-1.75, 2.80, -.55), (-.5, .3, .8))
    m.put('Armor', hull(((0, 1.05, .75, -.75, .08), (1.0, 1.02, .78, -.80, .10), (1.9, .80, .62, -.70, .08))), neck)
    f = bone(crown, chin, look)
    skull = ((-.05, .40, .18, -.55, .04), (.22, .78, .48, -.86, .08), (.80, .92, .70, -.95, .12), (1.28, .76, .74, -.78, .10), (1.72, .54, .64, -.44, .06), (1.95, .38, .50, -.22, .03))
    plated(m, 'Head', skull, f, (1.02,), core=.92)
    for e in (1, -1):       # the two domes of the skull
        m.put('Head', hull(((-.12, .14, .16, -.40, .03), (.14, .34, .44, -.52, .08), (.62, .32, .52, -.30, .08), (.96, .12, .44, -.10, .03))), f @ move(e*.34, .06, .26))
        m.put('Head', wire([(e*.34, .22, .34), (e*.34, -.07, .82), (e*.34, -.55, .90)], .06, 'ink'), f)
        # The brow, a line of jade light over the eye, the eye.
        m.put('Head', hull(((0, .05, .10, -.10, .02), (.30, .12, .16, -.12, .05), (.74, .04, .06, -.06, .01)), 'obsidian', bevel=.014), f @ bone((e*.42, -.84, .84), (e*1.00, -.92, .22), (e*.6, .5, 1)))
        m.put('Head', wire([(e*.34, -.78, .99), (e*.66, -.72, .86), (e*.96, -.80, .42)], .080, 'ink'), f)
        m.put('Head', stack([(.135, -.04), (.135, .03), (.08, .07)], 8, 'sun', bevel=0), f @ bone((e*.74, -1.10, .62), (e*.74, -2.10, .52), (e*.75, .05, .8)))
    m.put('Head', hull(((.06, .10, .62, .30, .04), (.60, .26, .92, .30, .08), (1.20, .22, .96, .30, .06), (1.62, .08, .78, .30, .02)), 'jade'), f @ move(0, 0, .02 + .06*o))
    m.put('Head', wire([(0, -.30, .84), (0, -.62, 1.03), (0, -1.18, 1.05), (0, -1.50, .90)], .070, 'ink'), f @ move(0, 0, .02 + .06*o))
    # The mouth below the root of the trunk, a cheek plate at each side.
    m.put('Head', hull(((1.30, .30, -.10, -.46, .02), (1.75, .30, .10, -.40, .04), (2.16, .16, .26, -.10, .04), (2.34, .04, .26, .10, .01))), f)
    for e in (1, -1):
        m.put('Head', hull(((.98, .06, .06, -.10, .01), (1.20, .30, .12, -.12, .05), (1.62, .22, .12, -.10, .05), (1.92, .04, .06, -.06, .01)), 'jade', bevel=.014), f @ move(e*(.74 + .05*o), 0, .16) @ spin(72*e, 'y'))
    tusks(m, o)
    trunk(m, o)
    ears(m, o)


def tusks(m, o):
    for root, bend, tip in (((-2.20, 1.84, .70), (-2.92, .62, 2.05), (-4.20, 1.16, 2.70 + .2*o)), ((-2.92, 1.94, .12), (-3.60, .80, 1.15), (-4.98, 1.54, 1.55 + .2*o))):
        a, b, c = map(np.array, (root, bend, tip))
        path = lambda t: (1 - t)**2*a + 2*t*(1 - t)*b + t*t*c
        m.put('Head', leaf(path, prof((0, .22), (.5, .19), (1, .01)), prof((0, .22), (.5, .18), (1, .01)), (.3, 1, .2), ('gold',)*4, stations=10, ridge=0, bevel=.03, light='sun', fuller=(.12, .97)))
        m.put('Head', stack([(.25, 0), (.32, .06), (.32, .20), (.25, .26)], 10, 'obsidian', edge='gold'), bone(a, b) @ spin(90, 'x'))


WAY = [np.array(p, float) for p in ((-2.46, 2.10, .64), (-2.90, 1.46, 1.18), (-3.18, .70, 1.46), (-3.30, -.20, 1.54), (-3.38, -1.08, 1.58), (-3.58, -1.82, 1.66), (-4.02, -2.20, 1.76), (-4.46, -2.00, 1.84), (-4.60, -1.54, 1.88))]


def trunk(m, o):
    """Rings over a dark core, in three limbs that can swing."""
    way = curve(WAY, 2)
    names, cut_at = ('Trunk_1', 'Trunk_2', 'Trunk_3'), (0, 5, 10)
    for i, name in enumerate(names):
        m.joint(name, way[cut_at[i]], names[i - 1] if i else 'Head')
    k = len(way) - 1
    for i, (a, b) in enumerate(zip(way, way[1:])):
        node = names[sum(i >= c for c in cut_at) - 1]
        r, n = .52 - .30*(i/k)**.8, dist(a, b)
        g = bone(a, b) @ spin(90, 'x')
        m.put(node, stack([(r*.86, -.02), (r, .05), (r*.97, n*.70), (r*.84, n*.84)], 10, 'jade' if i % 4 == 1 else 'obsidian', edge='gold' if i % 2 else 'edge', bevel=0), g, texel=.7)
        m.put(node, stack([(r*.78, n*.7), (r*.76, n*1.12)], 10, 'frame', bevel=0), g, texel=.5)
        m.put(node, wire([(0, -.08*n, r + .004), (0, -.70*n, r*.98 + .004)], .075 - .0015*i, 'sun'), bone(a, b, (.1, .3, 1)))
    g = bone(way[-2], way[-1]) @ spin(90, 'x') @ move(0, 0, dist(way[-2], way[-1]))
    m.put('Trunk_3', stack([(.18, 0), (.25, .05), (.25, .13), (.19, .17)], 10, 'obsidian', edge='gold', bevel=.012), g)
    m.put('Trunk_3', stack([(.15, .15), (.13, .19)], 10, 'sun', bevel=0), g)


def ears(m, o):
    """An ear is a sail of three plates round one hinge, with a rib of light in each and a lit rim."""
    rim = ((52, .92), (28, 1.52), (2, 2.02), (-26, 2.08), (-52, 1.84), (-78, 1.36))      # degree and reach along the edge
    for name, root, out, k in (('FinR', (-1.16, 2.62, -.60), (.90, 0, -.40), 1.08), ('FinL', (-2.62, 2.66, -.66), (-.90, 0, -.40), .94)):
        root, out = np.array(root), unit(out)
        m.joint(name, root)
        e = 1 if out[0] > 0 else -1
        g = np.eye(4)
        g[:3, 0], g[:3, 1], g[:3, 2], g[:3, 3] = out, (0, 1, 0), np.cross(out, (0, 1, 0))*e, root
        at_ = lambda q, t: (q*k*cos(radians(t)), q*k*sin(radians(t)))
        m.put(name, stack([(.30, -.24), (.40, -.18), (.40, -.09), (.26, .04), (.16, .10)], 10, 'obsidian', edge='gold', bevel=.012), g)
        for i in range(3):
            last = i == 2
            a, c = rim[2*i], rim[2*i + 1]
            d = c if last else rim[2*i + 2]
            pts = [at_(.28, a[0] - .8), at_(a[1], a[0] - .8), at_(c[1], c[0])] + ([] if last else [at_(d[1], d[0] + .8)]) + [at_(.28, d[0] + .8)]
            h = g @ spin((9 - 9*i)*o) @ move(0, 0, -.05*i)
            m.put(name, plate(pts[::-1], -.05, .05, 'jade' if i != 1 else 'obsidian', edge='gold', bevel=.02), h)
            edge = [at_(p[1] - .10, t) for p, t in ((a, a[0] - 4), (c, c[0] + (3 if last else 0)))] + ([] if last else [at_(d[1] - .10, d[0] + 4)])
            m.put(name, wire([(x, y, .058) for x, y in edge], .065, 'ink'), h)
            t = (a[0] + d[0])/2
            m.put(name, wire([(*at_(q, t), .062) for q in (.46, min(a[1], c[1], d[1]) - .28)], .055, 'sun'), h)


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
    for e in (1, -1):       # the outline of the column on the dark board
        m.put(node, wire([(e*.44*k, -.16*n, .24*k), (e*.545*k, -.40*n, .20*k), (e*.555*k, -.56*n, .20*k)], .05*k, 'ink'), f @ move(e*.15*k*o, 0, .02*o))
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


def limb(m, top, low, foot, a, b, c, o, k, front):
    """Thigh or shoulder, a straight column and a round foot."""
    f, n = bone(a, b, front), dist(a, b)
    m.put(top, axle(.44*k, 1.0*k), move(*a))
    plated(m, top, ((-.30, .46*k, .40*k, -.46*k, .05), (.25*n, .74*k, .58*k, -.66*k, .10), (.75*n, .64*k, .54*k, -.60*k, .09), (n + .06, .50*k, .44*k, -.48*k, .05)), f, (.52*n,))
    pillar(m, low, b, c, 1.16*k, o, front)
    stamp(m, foot, bone(c, np.add(c, (0, -1, 0)), front), .86*k, o)


def legs(m, o):
    ankle = FLOOR + .52
    for side, shoulder, wrist, foot in (('L', (-1.42, -.30, -1.15), (-1.92, -1.72, -.62), (-2.08, ankle, -.42)), ('R', (1.40, -.30, -1.15), (1.78, -1.72, -.70), (1.90, ankle, -.50))):
        arm, fore, rail = 'Arm' + side, 'Fore' + side, 'Rail' + side
        m.joint(arm, shoulder, 'Cart'), m.joint(fore, wrist, arm), m.joint(rail, foot, fore)
        limb(m, arm, fore, rail, shoulder, wrist, foot, o, 1., (0, 0, 1))
    for side, e, d in (('R', 1, 3.45), ('L', -1, 2.95)):
        hip = HEART + 3.10*BACK + e*.98*SIDE + (0, -.35, 0)
        knee = HEART + (d - .35)*BACK + e*1.10*SIDE
        foot = HEART + d*BACK + e*1.12*SIDE
        knee[1], foot[1] = -1.80, ankle
        top, low = 'Leg' + side, 'Shin' + side
        m.joint(top, hip, 'Cart'), m.joint(low, knee, top)
        m.joint('Foot' + side, foot, low)
        limb(m, top, low, 'Foot' + side, hip, knee, foot, o, 1.02, SIDE)
        # The hip under a round shield.
        g = bone(hip + e*.62*SIDE + (0, .42, 0), hip + e*1.62*SIDE + (0, .42, 0)) @ spin(90, 'x')
        m.put('Cart', stack([(.60, -.10), (.68, .0), (.68, .10), (.56, .17 + .05*o)], 12, 'obsidian', edge='gold', bevel=.02), g)
        m.put('Cart', stack([(.48, .14), (.45, .20 + .05*o)], 12, 'sun', bevel=0), g)
        m.put('Cart', stack([(.38, .14), (.38, .22 + .08*o), (.22, .30 + .08*o)], 12, 'jade', edge='gold', bevel=.015), g)


def make(o):
    m = Machine()
    character(m, o)
    torso(m, o)
    head(m, o)
    legs(m, o)
    return m


if __name__ == '__main__':
    run('elephant', make, strokes=12, side=-1, hover=0)
