"""玄光 炮, a siege gun on tracks: 火 is the furnace, 包 the wall beside it, the gun turns above both.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/cannon.py -- [look|bake|full] [output folder] [draft]

Only the plate with the character (Armor) leans with the view of the game, about HINGE. Everything on Cart stays
level: hull, tracks, turntable, trails. The gun (RailR) tilts on the turntable (Head) and turns all the way round.
Open (o = 1): the barrel runs out, its jacket and the furnace doors part, the plates slide. Two nodes read o in
their own way: TrackL/R moves its links by one, FinL/R drives its spade from the air into the board.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

FLOOR = -3.10
HINGE = np.array((0, -2.35, .05))
TURN = np.array((.10, 1.50, -3.85))      # the foot of the turntable
GUN = TURN + (0, 1.62, 0)                # the trunnion
AIM = unit((.64, 0, .75))                # where the gun rests
UP = (0, 1, 0)


# ------------------------------------------------------------ the character

def depth(x, y):
    """The strokes follow the body: a blunt prow between the two halves of the character."""
    lean = prof((-2.4, .24), (-1.7, .18), (-.6, .03), (.6, .16), (1.4, .20), (2.4, .02))
    return .28 + lean(y) - .19*abs(x + .12)


def front(x, y, z=0.):
    return np.array((x, y, z + depth(x, y)))


def curve(points, steps=2):
    """More corners on a smooth line through the points."""
    p = np.array(points, float)
    q = np.vstack([2*p[0] - p[1], p, 2*p[-1] - p[-2]])
    out = [p[0]]
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i-1:i+3]
        out += [.5*(2*b + (c-a)*t + (2*a-5*b+4*c-d)*t*t + (3*b-a-3*c+d)*t**3) for t in np.linspace(0, 1, steps + 1)[1:]]
    return out


# Per stroke: where it stands when open, and the studs that carry it.
OPEN = {1: (-.28, .12, .12), 2: (.02, .24, .20), 3: (-.10, .08, .32), 4: (.08, -.18, .16), 5: (-.06, .26, .24),
        6: (.26, .13, .18), 7: (.02, .05, .12), 8: (.0, -.05, .12), 9: (.10, -.20, .26)}
STUDS = {1: ((-1.83, .74),), 2: ((-.62, .90),), 3: ((-1.23, 1.45), (-1.27, .10), (-1.62, -1.38)), 4: ((-.76, -.92),),
         5: ((.40, 1.50),), 6: ((1.20, 1.58), (1.92, .95), (1.87, -.25)), 7: ((.62, .80), (1.06, .30)), 8: ((.66, -.12),),
         9: ((.24, .10), (.24, -1.05), (.95, -1.84), (1.75, -1.84))}


def character(m, o):
    """Nine strokes in writing order."""
    leaf_like = lambda w, n: prof((0, w*.62), (n*.42, w), (n, w*.72))
    lines = {
        1: (curve(((-1.70, 1.26), (-1.84, .74), (-2.07, .06))), leaf_like(.235, 1.26), (.30, .62), (), 'ember'),
        2: (curve(((-.36, 1.38), (-.60, .92), (-.94, .34))), leaf_like(.23, 1.20), (.30, .60), (), 'ember'),
        3: (curve(((-1.21, 2.08), (-1.23, .90), (-1.26, -.25), (-1.53, -1.22), (-2.18, -2.10))), prof((0, .20), (.5, .215), (3.4, .235), (4.4, .19)),
            (None, .95), (1.02, 2.32), 'ember'),
        4: (curve(((-1.03, -.38), (-.80, -.86), (-.38, -1.62))), leaf_like(.27, 1.40), (.45, .55), (), 'ember'),
        5: (curve(((.68, 2.14), (.36, 1.48), (-.20, .68))), leaf_like(.225, 1.71), (.32, .75), (), 'ink'),
        6: (((.60, 1.58), (1.95, 1.58), (1.83, -.84), (1.38, -.58)), .212, (None, .50), (2.62,), 'ink'),
        7: (((.25, .80), (1.06, .80), (1.06, -.33)), .168, (None, None), (), 'ink'),
        8: (((.45, -.12), (.88, -.12)), .160, (None, None), (), 'ink'),
        9: (((.24, .60), (.24, -1.84), (2.05, -1.84), (2.15, -1.04)), prof((0, .205), (2.4, .215), (4.3, .22), (5.05, .16)), (None, .62), (1.20, 3.40), 'ink')}
    for number, (points, width, taper, cuts, light) in lines.items():
        node, shift = 'Stroke_%d' % number, move(*np.multiply(OPEN[number], o))
        m.put(node, brush(points, width, taper, cuts, light=light).bend(lambda p: (p[0], p[1], p[2] + depth(p[0], p[1]))), shift)
        # Studs and a dark sledge go with the stroke when it flies.
        for x, y in STUDS[number]:
            m.put(node, stack([(.055, -.50), (.055, -.27), (.12, -.25), (.12, -.16)], 8, ['frame', 'gold']*4, bevel=0), shift @ move(*front(x, y)), texel=.5)


def hub(radius, length, sides=12):
    """A joint along X: dark drum, gold rims, a bolt on both ends."""
    h, r = length/2, radius
    s = stack([(r*.80, -h), (r, -h*.80), (r, -h*.52), (r*.86, -h*.46), (r*.86, h*.46), (r, h*.52), (r, h*.80), (r*.80, h)], sides, 'obsidian', edge='gold', bevel=0)
    s.join(*[stack([(r*.42, e*h*.98), (r*.42, e*h*1.10), (r*.28, e*h*1.14)], 6, 'gold', bevel=0) for e in (1, -1)])
    turn = spin(90, 'y')[:3, :3]
    return s.bend(lambda p: turn @ p)


# ------------------------------------------------------------ armour

def slab(corners, thick, fin='obsidian', edge='gold', inset=.05, bevel=.025):
    """A sloped plate on four corners. It grows away from the machine and gets smaller towards its face."""
    p = np.array(corners, float)
    n = unit(np.cross(p[1] - p[0], p[3] - p[0]))
    mid = p.mean(0)
    if n @ (mid - (0, -1.2, -3.0)) < 0:
        n = -n
    face = p + unit(mid - p)*inset + n*thick
    return loft(Soup(), [p, face], fin, bevel, cap_fin=fin, edge=edge)


def rear(x, y, z):
    """A frame whose sections run to the rear, with the front of a hull looking up."""
    return bone((x, y, z), (x, y, z - 1), UP)


def shield(m, o):
    """The plate that leans: the furnace on the left, a calm wall behind 包 on the right."""
    for poly in ([(-.3, -2.25), (2.15, -2.25), (2.38, -1.75), (2.38, 1.45), (1.95, 1.98), (.30, 1.98), (-.3, 1.3)],
                 [(-2.0, -2.2), (-.3, -2.25), (-.3, 1.3), (-1.9, 1.05), (-2.3, .5), (-2.3, -1.6)]):
        m.put('Armor', plate(poly, -1.02, -.62, 'frame', edge='edge', bevel=.04), texel=.6)
        m.put('Armor', plate(poly, -.60, -.50, 'obsidian', edge='gold', bevel=.035))
    # Five plates behind 包. They part and show light.
    rows = ((1.92, 1.145, .60, 1.92, .18), (1.145, .43, .40, 1.92, .08), (.43, -.28, .40, 1.92, .0), (-.28, -1.075, .40, 1.92, -.09), (-1.075, -2.06, .30, 2.02, -.20))
    for top, low, x0, x1, slide in rows:
        a, b = front((x0+x1)/2, top, -.18), front((x0+x1)/2, low, -.18)
        w = (x1 - x0)/2 + .08
        m.put('Armor', hull(((0, w, .02, -.30, .03), (.10, w + .02, .05, -.34, .04), (dist(a, b) - .10, w + .02, .05, -.34, .04), (dist(a, b), w, .02, -.30, .03)), bevel=.016), move(0, slide*o, 0) @ bone(a, b))
    for y in (1.14, .43, -.28, -1.07):
        m.put('Armor', wire([front(x, y, -.30) for x in (.72, 1.1, 1.50)], .06, 'ink'))
    m.put('Armor', vents(4, .46, .085), move(*front(1.44, -1.16, -.10)))
    # The wall folds back at its edge, in two layers.
    for z, x, fin, out in ((-.56, 2.28, 'jade', .0), (-.84, 2.34, 'obsidian', .10)):
        for top, low in ((1.38, .56), (.48, -.36)):
            s = move(out*o, 0, 0)
            m.put('Armor', slab([(x, top, z), (x, low, z), (x + .50, low + .14, z - .55), (x + .50, top - .14, z - .55)], .12, fin), s)
    m.put('Armor', ticks(5, .13, (.05, .014), 'ember'), move(2.60, 1.16, -.62) @ spin(48, 'y'))
    # A crown on the upper edge, with the heat of the furnace behind it.
    for x0, x1 in ((.42, 1.14), (1.22, 1.94)):
        m.put('Armor', slab([(x0, 1.96, -.52), (x1, 1.96, -.52), (x1 - .06, 2.34, -1.0), (x0 + .06, 2.34, -1.0)], .10, 'obsidian'), move(0, .10*o, 0))
    m.put('Armor', wire([(.48, 2.0, -.62), (1.90, 2.0, -.62)], .07, 'ember'))


def furnace(m, o):
    """A turbine stove behind 火: the gaps of the character are its mouth."""
    c = np.array((-1.26, .02, -.16))
    m.joint('Iris', c)
    m.put('Armor', revolve((0, 0, 0), [(.90, -.62), (.90, .02), (1.00, .10), (1.13, .08), (1.24, -.08), (1.22, -.66)], ['frame', 'frame', 'obsidian', 'obsidian', 'obsidian', 'frame'],
                           28, edge=['frame', 'gold', 'gold', 'edge', 'edge', 'frame'], bevel=.016), move(*c))
    m.put('Armor', stack([(.92, -.30), (.92, -.24), (.40, -.20)], 24, 'ember', bevel=0), move(*c))
    m.put('Armor', stack([(.80, -1.02), (1.16, -.84), (1.18, -.60)], 14, 'obsidian', bevel=.02), move(*c))
    for i in range(12):
        a = i*tau/12
        m.put('Armor', stack([(.052, 0), (.052, .045), (.030, .065)], 6, 'frame', edge='gold', bevel=.006), move(*(c + (1.13*cos(a), 1.13*sin(a), .045))), texel=.5)
    for i in range(11):
        path = lambda t: (.12 + .75*t, .20*t*t, 0)
        blade = leaf(path, prof((0, .05), (.55, .165), (1, .215)), flat(.045), (0, 1, 0), ('obsidian', 'obsidian', 'frame', 'frame'), stations=5, bevel=.010, seam=0, ridge=.1)
        m.put('Iris', blade, move(*c) @ spin(i*360/11) @ move(0, 0, -.03) @ spin(14 + 24*o, 'x'))
    m.put('Iris', stack([(.25, -.14), (.25, .02), (.17, .09)], 11, 'obsidian', edge='gold'), move(*c))
    m.put('Iris', stack([(.11, .08), (.09, .115)], 11, 'sun', bevel=0), move(*c))
    # Two doors at the flank with the fire behind them.
    for top, low in ((1.02, .06), (.0, -.96)):
        f = move(-2.42, 0, -.36) @ spin(38 - 78*o, 'y')
        n = top - low
        m.put('Armor', hull(((0, .24, .10, -.06, .04), (n*.45, .30, .14, -.06, .06), (n, .20, .09, -.06, .03)), 'jade' if low < 0 else 'obsidian'), f @ move(.05, top, -.36))
        for k in range(4):
            y = top - .16 - .20*k
            m.put('Armor', wire([(-2.30, y, -.34), (-2.33, y, -.75), (-2.10, y, -1.0)], .10, 'ember'))


# ------------------------------------------------------------ hull

def cart(m, o):
    m.joint('Cart', HINGE)
    # A wedge below the leaning plate, then up behind it to the deck.
    form = ((.70, 1.95, -.44, -.95, .0), (1.05, 2.14, -.42, -1.0, .02), (2.75, 2.24, 1.92, -1.0, .05), (5.30, 2.10, 1.92, -.95, .05), (6.05, 1.55, 1.10, -.55, .03))
    plated(m, 'Cart', form, rear(0, -1.92, 0), (2.70, 4.10, 5.25), gap=.07)
    m.put('Cart', plate([(-.24, -2.62), (-.30, -2.94), (1.6, -2.94), (1.6, -2.34), (.30, -2.34)], -2.40, 2.40, 'obsidian', bevel=.02), spin(90, 'y'), texel=.6)
    # Small steps instead of one bright surface below the character.
    for i in range(5):
        x = -1.84 + .92*i
        m.put('Cart', facing([(x - .43, -2.30, -.22), (x + .43, -2.30, -.22), (x + .43, -2.47, .60 - .21*abs(x)), (x - .43, -2.47, .60 - .21*abs(x))], .05, (x, 9, 4), 'obsidian', edge='edge'))
    # The bow between the tracks: a plough of four plates around a sharp middle, fire above them.
    m.put('Cart', wire([(-2.30, -2.36, .16), (0, -2.36, .62), (2.30, -2.36, .16)], .07, 'ember'))
    ahead = lambda x: .66 - .21*abs(x)
    for e in (-1, 1):
        for x0, x1, fin, low in ((.05, 1.10, 'jade', -2.86), (1.17, 2.38, 'obsidian', -2.74)):
            s = move(e*.03*o, -.02*o, .10*o)
            rows = [(-2.43, 0, 0), (low + .10*(x0 < 1), .24, .18)]
            if x0 < 1: # Creased, a flat plate shines white as a whole.
                rows = [(-2.43, 0, 0), (-2.61, .20, .16), (-2.64, .20, .16), rows[1]]
            for (y0, a0, b0), (y1, a1, b1) in zip(rows[::2], rows[1::2]):
                drop = low - y1 if y1 > low and y1 < -2.7 else 0
                m.put('Cart', facing([(e*x0, y0, ahead(x0) + a0), (e*x1, y0, ahead(x1) + b0), (e*x1, y1, ahead(x1) + b1), (e*x0, y1 + drop, ahead(x0) + a1)], .12, (0, 0, 9), fin), s)
            q = [(e*x0, low - .03, ahead(x0) + .22), (e*x1, low - .03 + .10*(x0 < 1), ahead(x1) + .16), (e*(x1 - .04), -3.03, ahead(x1) - .10), (e*x0, -3.03, ahead(x0) - .06)]
            m.put('Cart', facing(q, .08, (0, -2, 9), 'frame', edge='edge'), s)
        # Three slits on each side.
        for i in range(3):
            x = 1.42 + .28*i
            m.put('Cart', wire([(e*x, -2.52, ahead(x) + .205), (e*(x + .13), -2.66, ahead(x + .13) + .285)], .055, 'ember'), move(e*.03*o, -.02*o, .10*o))
    for e in (-1, 1):
        # Shoulders of the deck: two layers of sloped plates on each side.
        for z0, z1, fin in ((-2.75, -3.95, 'jade'), (-4.05, -5.25, 'obsidian')):
            m.put('Cart', slab([(e*1.28, .06, z0), (e*1.28, .06, z1), (e*2.34, -1.10, z1), (e*2.34, -1.10, z0)], .16, fin))
        m.put('Cart', slab([(e*1.45, .02, -3.0), (e*1.45, .02, -3.7), (e*2.0, -.60, -3.7), (e*2.0, -.60, -3.0)], .28, 'obsidian', inset=.08))
        m.put('Cart', vents(5, .8, .22, light='ember'), move(e*1.35, .04, -4.70) @ spin(-90, 'x'))
        # Exhausts at the rear corners.
        f = bone((e*1.72, 1.02 + .16*o, -5.70), (e*1.60, -.6, -5.3))
        m.put('Cart', revolve((0, 0, 0), [(.15, .02), (.21, .0), (.27, .12), (.27, .32), (.21, .42), (.21, 1.7), (.15, 1.7)], ['frame', 'gold', 'obsidian', 'obsidian', 'obsidian', 'frame', 'frame'], 10,
                               edge=['frame', 'gold', 'gold', 'edge', 'edge', 'frame', 'frame'], bevel=.01), f @ spin(90, 'x'), texel=.7)
        m.put('Cart', stack([(.17, .10), (.17, .12)], 10, 'ember', bevel=0), f @ spin(90, 'x'))
    # The socket of the turntable.
    m.put('Cart', stack([(2.02, 0), (1.90, .55), (1.74, 1.10), (1.74, 1.40)], 8, 'obsidian', edge='edge', turn=pi/8, bevel=.04), move(TURN[0], .06, TURN[2]) @ spin(-90, 'x'))
    for i in range(8):
        a = i*tau/8
        m.put('Cart', stack([(.13, 0), (.13, .10), (.08, .14)], 6, 'frame', edge='gold', bevel=.012), move(TURN[0] + 1.62*sin(a), .92, TURN[2] + 1.62*cos(a)) @ spin(i*45, 'y'), texel=.5)


# ------------------------------------------------------------ tracks

WHEELS = ((.16, -2.06, .50), (-.62, FLOOR + .64, .52), (-1.70, FLOOR + .64, .52), (-2.78, FLOOR + .64, .52), (-3.86, FLOOR + .64, .52), (-4.94, FLOOR + .64, .52), (-5.72, -2.06, .50))
MID, WIDE = 3.06, .44                    # the middle and half the width of a track
LINKS = 36


def belt():
    """Points and directions along the outline of the wheels, one per link and one more."""
    ends = [WHEELS[i] for i in (0, 1, -2, -1)]
    cloud = np.array([(z + (r + .06)*cos(a), y + (r + .06)*sin(a)) for z, y, r in ends for a in np.linspace(0, tau, 90, endpoint=False)])
    # The convex outline, counter-clockwise in (forward, up).
    p = cloud[np.lexsort((cloud[:, 1], cloud[:, 0]))]
    def half(points):
        out = []
        for q in points:
            while len(out) > 1 and np.cross(out[-1] - out[-2], q - out[-2]) <= 0:
                out.pop()
            out.append(q)
        return out[:-1]
    line = np.array(half(p) + half(p[::-1]))
    line = np.vstack([line, line[:1]])
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    def at(s):
        s = s % way[-1]
        return np.array([np.interp(s, way, line[:, i]) for i in (0, 1)])
    return at, way[-1]/LINKS


def tracks(m, o):
    at, step = belt()
    link = plate([(-WIDE, -step*.44), (WIDE, -step*.44), (WIDE, step*.44), (-WIDE, step*.44)], 0, .10, 'frame', edge='edge', bevel=.018)
    link.join(*[plate([(x - .15, -step*.30), (x + .15, -step*.30), (x + .10, step*.30), (x - .10, step*.30)], .09, .17, 'obsidian', edge='edge', bevel=0) for x in (-.25, .25)])
    for e, side in ((-1, 'L'), (1, 'R')):
        node = 'Track' + side
        m.joint(node, (e*MID, -2.2, -2.8), 'Cart')
        for i in range(LINKS):           # Driving ahead the links run forward above and back below.
            s = (i - o)*step
            here, ahead = at(s), at(s + .02) - at(s - .02)
            way = unit((0, ahead[1], ahead[0]))
            f = np.eye(4)
            f[:3, 0], f[:3, 1], f[:3, 2] = (1, 0, 0), way, np.cross((1, 0, 0), way)
            f[:3, 3] = (e*MID, here[1], here[0])
            m.put(node, link, f)
        # What stands still: the frame inside, the wheels.
        side_view = [(-z, y) for z, y in ((.20, -1.72), (.45, -2.1), (-.50, FLOOR + .22), (-5.05, FLOOR + .22), (-6.0, -2.1), (-5.75, -1.72))]
        m.put('Cart', plate(side_view, e*MID - .34, e*MID + .34, 'frame', bevel=0), spin(90, 'y'), texel=.5)
        for z, y, r in WHEELS:
            m.put('Cart', stack([(r*.98, .32), (r, .36), (r, .44), (r*.80, .47), (r*.36, .47), (r*.30, .56)], 12, 'obsidian', edge='gold', bevel=0), move(e*MID, y, z) @ spin(e*90, 'y'), texel=.6)
        guards(m, e, o)


def guards(m, e, o):
    """Sloped armour over the track. Between the plates the links stay in sight."""
    x0, x1 = MID - WIDE - .06, MID + WIDE + .06
    y0, y1, x2 = -1.24, -2.26, x1 + .52          # the skirt slopes outwards, so that its hubs show from above
    lift = move(e*.06*o, .05*o, 0)
    pts = lambda *q: [(e*x, y, z) for x, y, z in q]
    # The bow: a jade plate over track and skirt, a dark one below it, light in the gap.
    m.put('Cart', slab(pts((x0, -1.20, .04), (x1, -1.20, .04), (x1 + .28, -1.74, .66), (x0 - .02, -1.74, .70)), .16, 'jade'), lift)
    m.put('Cart', slab(pts((x0 + .02, -1.79, .68), (x1 + .28, -1.79, .64), (x2, -2.30, .50), (x0 + .08, -2.30, .84)), .12, 'obsidian'), lift)
    m.put('Cart', wire(pts((x0 + .05, -1.765, .74), (x1 + .22, -1.765, .70)), .06, 'ember'), lift)
    m.put('Cart', ticks(4, .11, (.05, .012), 'ember'), lift @ move(e*(MID + .30), -1.36, .46) @ spin(-39, 'x') @ move(0, 0, .02))
    core = [[(e*x, y, z) for x, y in ((x1 - .12, y0 - .04), (x1, y0 - .04), (x2 - .05, y1), (x1 - .12, y1))] for z in (.30, -5.85)]
    m.put('Cart', loft(Soup(), core, 'frame', 0), texel=.5)
    # A wall on the inner side, so that no link shines beside the character.
    m.put('Cart', plate([(-z, y) for z, y in ((.34, -1.24), (.62, -1.76), (.60, -2.34), (.02, -2.86), (-5.6, -2.86), (-6.0, -2.2), (-5.7, -1.24))], min(e*(x0 - .08), e*x0), max(e*(x0 - .08), e*x0), 'obsidian', bevel=.02), spin(90, 'y'), texel=.5)
    # Three bridges over the upper run.
    for z0, z1, fin in ((.02, -.92, 'obsidian'), (-2.25, -3.25, 'obsidian'), (-4.60, -5.85, 'jade')):
        m.put('Cart', slab(pts((x0, -1.16, z0), (x0, -1.16, z1), (x1, -1.24, z1), (x1, -1.24, z0)), .15, fin), lift)
    m.put('Cart', vents(4, .50, .20, light='ember'), lift @ move(e*(MID + .02), -1.0, -4.85) @ spin(-90, 'x'))
    way = unit((e*(y0 - y1), x2 - x1, 0))
    turn = np.eye(4)
    turn[:3, 0], turn[:3, 1], turn[:3, 2] = np.cross((0, 0, 1), way), (0, 0, 1), way
    for i, (z0, z1) in enumerate(((.0, -1.36), (-1.44, -2.82), (-2.90, -4.28), (-4.36, -5.85))):
        shift = move(e*.10*o, .02*o, 0)
        m.put('Cart', slab(pts((x1, y0, z0), (x1, y0, z1), (x2, y1, z1), (x2, y1, z0 + (.40 if i == 0 else 0))), .10, 'jade' if i == 1 else 'obsidian'), shift)
        f = shift @ move(e*(x1 + x2)/2, (y0 + y1)/2, (z0 + z1)/2) @ turn
        m.put('Cart', stack([(.36, .06), (.36, .20), (.27, .25), (.16, .25), (.13, .32)], 12, 'frame', edge='gold', bevel=.012), f, texel=.7)
        m.put('Cart', stack([(.21, .25), (.21, .262)], 12, 'ember', bevel=0), f)


# ------------------------------------------------------------ the gun

def turret(m, o):
    m.joint('Head', TURN, 'Cart')
    ring_ = move(*TURN) @ spin(-90, 'x')
    m.put('Head', stack([(1.72, -.02), (1.84, .06), (1.84, .22), (1.62, .34)], 24, 'obsidian', edge='gold', bevel=.03), ring_)
    m.put('Head', stack([(1.66, -.10), (1.66, -.02)], 24, 'ember', bevel=0), ring_)
    flat_ = unit((AIM[0], 0, AIM[2]))
    f = move(*TURN) @ spin(np.degrees(np.arctan2(flat_[0], flat_[2])), 'y')      # +Z along the gun, X across it
    m.put('Head', hull(((-1.62, .60, .22, -.05, .02), (-1.05, 1.15, .40, -.05, .03), (.95, 1.25, .46, -.05, .03), (1.75, .85, .36, -.05, .02)), bevel=.03), f @ rear(0, .30, 0))
    for e in (-1, 1):
        # The cheek that carries the trunnion: a dark wall, two jade plates on it.
        wall = lambda poly, x0, x1, fin, edge, bevel: (plate([(-z, y) for z, y in poly], min(e*x0, e*x1), max(e*x0, e*x1), fin, edge=edge, bevel=bevel), f @ spin(90, 'y'))
        m.put('Head', *wall([(1.20, .30), (1.32, .75), (.62, 2.08), (-.48, 2.08), (-1.35, 1.05), (-1.35, .30)], .84, 1.10, 'obsidian', 'gold', .04))
        s = move(*(e*.14*o*(f[:3, 0])))
        for poly, fin in (([(1.12, .50), (1.18, .78), (.72, 1.62), (.46, 1.30), (.46, .50)], 'jade'), ([(-.46, .50), (-.46, 1.30), (-.66, 1.66), (-1.20, 1.0), (-1.20, .50)], 'jade')):
            q, at = wall(poly, 1.10, 1.24, fin, 'gold', .03)
            m.put('Head', q, s @ at)
        m.put('Head', hub(.50, .62), f @ move(e*1.12, 1.62, 0))
        m.put('Head', stack([(.20, .32), (.16, .36)], 8, 'ember', bevel=0), f @ move(e*1.12, 1.62, 0) @ spin(e*90, 'y'))
        # Sloped flanks down to the ring.
        p = lambda *q: [(f @ (e*x, y, z, 1))[:3] for x, y, z in q]
        far = p((4., 3., 0))[0]
        m.put('Head', facing(p((1.12, .74, .95), (1.12, .74, -1.10), (1.74, .22, -1.30), (1.74, .22, .95)), .12, far, 'obsidian'), s)
        m.put('Head', facing(p((1.10, .74, 1.0), (1.72, .22, 1.0), (1.05, .22, 1.70), (.86, .60, 1.42)), .12, p((2., 2., 6.))[0], 'jade'), s)
        m.put('Head', ticks(5, .16, (.012, .05), 'ember'), s @ f @ move(e*1.55, .50, -.35) @ spin(e*50, 'z') @ spin(-90, 'x'))
    # Heat between the cheeks, it shows when the gun looks to the camera.
    m.put('Head', vents(4, 1.0, .15, light='ember'), f @ move(0, .77, 1.02) @ spin(-68, 'x'))
    # A counterweight behind the breech.
    m.put('Head', hull(((0, .55, .30, -.30, .02), (.35, .80, .40, -.36, .04), (.80, .50, .24, -.30, .02)), 'jade', 'obsidian', bevel=.03), f @ rear(0, .72, -1.30))


def facing(corners, thick, to, fin='obsidian', edge='gold', inset=.05):
    """A slab that looks to a point."""
    p = np.array(corners, float)
    n = unit(np.cross(p[1] - p[0], p[3] - p[0]))
    n = n if n @ (np.asarray(to) - p.mean(0)) > 0 else -n
    return loft(Soup(), [p, p + unit(p.mean(0) - p)*inset + n*thick], fin, .025, cap_fin=fin, edge=edge)


def gun(m, o):
    m.joint('RailR', GUN, 'Head')
    f = bone(GUN, GUN + AIM, UP)
    along = lambda d, x=0., z=0.: f @ move(x, -d, z)
    out = lambda d: along(d) @ spin(90, 'x')          # +Z runs to the muzzle
    put = lambda *a, **k: m.put('RailR', *a, **k)
    # Breech: a heavy block with side doors, its ring glows.
    plated(m, 'RailR', ((-1.80, .46, .44, -.46, .02), (-1.55, .72, .66, -.66, .05), (-.60, .78, .72, -.70, .06), (.70, .70, .66, -.64, .05), (1.10, .56, .56, -.54, .02)), f, (-.95, .10), gap=.06)
    put(hull(((-.75, .22, .12, -.05, .03), (.0, .32, .20, -.05, .05), (.95, .10, .08, -.05, .01)), 'jade', 'obsidian'), along(-.10, 0, .74 + .10*o))
    put(stack([(.52, 0), (.52, .10), (.34, .18)], 12, 'frame', edge='gold', bevel=.02), out(-1.78) @ spin(180, 'x'))
    put(stack([(.30, .18), (.26, .21)], 12, 'ember', bevel=0), out(-1.78) @ spin(180, 'x'))
    for e in (-1, 1):
        put(vents(5, .34, .15, light='ember'), along(-1.45, e*.74, .06) @ spin(e*90, 'y'), texel=.7)
        # Recoil cylinders above and below.
        for x, z in ((.40, .74), (.50, -.62)):
            put(stack([(.17, -.35), (.17, 1.95), (.12, 2.02)], 10, 'obsidian', edge='gold', bevel=.012), along(0, e*x, z) @ spin(90, 'x'))
            put(stack([(.085, 1.9), (.085, 2.75)], 8, 'frame', bevel=0), along(0, e*x, z*.94) @ spin(90, 'x'), texel=.5)
        # The shield of a field gun, folded back.
        w = lambda x, d, z: (f @ (e*x, -d, z, 1))[:3]
        far = w(2., 9., 1.)
        s = move(*(f[:3, 0]*e*.16*o))
        put(facing([w(.66, 1.62, .86), w(.66, 1.62, .06), w(1.62, 1.22, .06), w(1.50, 1.22, .74)], .13, far, 'obsidian'), s)
        put(facing([w(.66, 1.62, -.02), w(.66, 1.62, -.70), w(1.34, 1.22, -.62), w(1.62, 1.22, -.02)], .13, far, 'jade'), s)
        put(wire([w(.72, 1.66, .02), w(1.56, 1.30, .02)], .07, 'ember'), s)
    # Collar behind the shield, where the cylinders end.
    put(stack([(.74, 1.45), (.82, 1.55), (.82, 1.75), (.70, 1.88)], 10, 'obsidian', edge='gold', bevel=.03, turn=pi/10), out(0))
    # Jacket: two shells over glowing coils.
    coat = ((1.92, .54, .52, -.52, .03), (2.20, .64, .60, -.60, .05), (3.30, .56, .53, -.53, .04), (3.62, .44, .42, -.42, .02))
    for q, e in zip(shells(coat, .045), (1, -1)):
        put(q, f @ move(e*.20*o, 0, 0))
    for i in range(8):
        put(stack([(.40, 0), (.46, .03), (.46, .11), (.40, .14)], 12, 'ember', bevel=0), out(1.98 + .21*i))
    # The barrel runs out by a fifth of its length.
    go = 1.05*o
    put(stack([(.40, .4), (.40, 4.2), (.36, 6.25)], 10, 'obsidian', edge='edge', bevel=.03, turn=pi/10), out(go))
    # A fixed sleeve covers what comes out of the coils, their light is baked on it.
    put(stack([(.425, 3.40), (.425, 4.64), (.40, 4.68)], 10, 'obsidian', edge='edge', bevel=.02, turn=pi/10), out(0))
    for d in (3.72, 3.92, 4.12):
        put(stack([(.41, 0), (.475, .03), (.475, .11), (.41, .14)], 10, 'gold', bevel=0, turn=pi/10), out(d + go*.5), texel=.6)
    for d in (4.70, 4.95):
        put(stack([(.40, 0), (.435, .02), (.435, .09), (.40, .11)], 10, 'ember', bevel=0, turn=pi/10), out(d + go))
    put(wire([(0, -5.20, .378), (0, -5.95, .365)], .05, 'ink'), along(go))
    # Muzzle brake: two broad baffles, fire in the slot between them.
    end = 6.0 + go
    put(hull(((0, .40, .40, -.40, .02), (.14, .78, .56, -.56, .05), (.44, .80, .58, -.58, .05), (.54, .42, .42, -.42, .02), (.66, .42, .42, -.42, .02), (.76, .76, .56, -.56, .05), (1.08, .68, .52, -.52, .04)), bevel=.025), along(end))
    put(stack([(.45, .545), (.45, .655)], 10, 'ember', bevel=0), out(end))
    put(revolve((0, 0, 0), [(.27, .98), (.27, 1.13), (.42, 1.13), (.42, .98)], 'gold', 14, bevel=.012, edge='gold'), out(end))
    put(stack([(.28, 1.085), (.17, 1.10)], 14, 'ember', bevel=0), out(end))
    # A sight on the left of the breech.
    put(hull(((-.55, .10, .10, -.10, .01), (-.40, .15, .14, -.14, .02), (.30, .13, .12, -.12, .02), (.40, .09, .08, -.08, .01)), bevel=.012), along(.10, -.62, .94))
    put(stack([(.075, 0), (.05, .02)], 8, 'ink', bevel=0), along(.505, -.62, .94) @ spin(90, 'x'))


def magazine(m, o):
    """Glowing shells wait on the deck, on the side of the furnace."""
    m.joint('RailL', (-2.05, .10, -4.2), 'Cart')
    m.put('RailL', hull(((0, .30, .30, -.30, .02), (.20, .38, .40, -.34, .03), (2.0, .38, .40, -.34, .03), (2.2, .28, .28, -.28, .02)), 'jade', 'obsidian', bevel=.03), rear(-2.06, .06, -3.22))
    for i in range(3):
        f = move(-2.10 - .10*i, .24 + (.16 + .10*i)*o, -3.55 - .74*i) @ spin(6, 'z') @ spin(-90, 'x')
        m.put('RailL', stack([(.21, .0), (.24, .06), (.24, .74), (.21, .80)], 10, 'obsidian', edge='gold', bevel=.014), f, texel=.7)
        m.put('RailL', stack([(.25, .30), (.25, .42)], 10, 'gold', bevel=0), f, texel=.6)
        m.put('RailL', stack([(.20, .78), (.155, 1.02), (.04, 1.24)], 10, 'ember', bevel=0), f)


def spades(m, o):
    """Two trails behind and out to the side. Each ends in a blade that bites into the board."""
    for e, side in ((-1, 'L'), (1, 'R')):
        node = 'Fin' + side
        root, tip = np.array((e*1.95, -1.45, -5.45)), np.array((e*4.35, FLOOR + 1.02 - .72*o, -6.75 - .10*(1 - o)))
        m.joint(node, root, 'Cart')
        m.put(node, hub(.40, .70), move(*root), texel=.7)
        f, n = bone(root, tip, UP), dist(root, tip)
        plated(m, node, ((.05, .26, .26, -.26, .03), (n*.45, .34, .34, -.30, .05), (n*.92, .24, .22, -.22, .03)), f, (n*.52,), gap=.05)
        piston(m, node, (f @ (0, -.10, .46, 1))[:3], (f @ (0, -n*.94, .28, 1))[:3], .09)
        turn = move(*tip) @ spin(e*32, 'y') @ spin(-14 + 10*o, 'x')
        m.put(node, hub(.24, .60), turn @ move(0, .26, -.05), texel=.7)
        # The blade: a dark plate, a jade one on it, three teeth.
        m.put(node, plate([(-.80, -.36), (.80, -.36), (.62, .58), (-.62, .58)], -.12, .02, 'obsidian', edge='gold', bevel=.03), turn)
        m.put(node, plate([(-.52, -.18), (.52, -.18), (.42, .42), (-.42, .42)], .02, .10, 'jade', edge='gold', bevel=.025), turn)
        for x in (-.54, 0, .54):
            m.put(node, hull(((0, .19, .08, -.12, .02), (.20, .16, .07, -.10, .02), (.52, .03, .02, -.03, .0)), 'gold', 'obsidian', trim=None, bevel=.014), turn @ move(x, -.30, -.03), texel=.7)


# ------------------------------------------------------------ the machine

def machine(o):
    m = Machine()
    for part in (character, shield, furnace, cart, tracks, turret, gun, magazine, spades):
        part(m, o)
    return m


run('cannon', machine, strokes=9, hover=0)
