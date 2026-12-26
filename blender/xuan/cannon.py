"""玄光 炮, the siege gunner: 火 is a furnace, 包 a chest behind a shield, a long gun lies over the shoulder.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/cannon.py -- [look|bake|full] [output folder] [draft]

Asymmetric on purpose. The left side burns: turbine, shells, heat panels, a free fist. The right side aims.
Open (o = 1): shoulder plates and shells rise, the heat panels spread, furnace doors swing out, limbs show
their fire, the barrel runs out and two trail legs bite into the board. Every part only moves, see kit.py.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

FLOOR = -3.44
THIGH, SHIN, FORE = 1.92, 1.0, 1.12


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


# ------------------------------------------------------------ body

def torso(m, o):
    m.put('Armor', hull(((0, .50, .0, -.95, .02), (.45, 1.40, .0, -1.12, .04), (1.5, 1.55, .0, -1.10, .04), (2.5, 1.10, -.04, -.90, .03), (3.2, 1.0, -.08, -.80, .03)),
                        'frame', 'obsidian', trim=None, bevel=.03), move(0, 1.70, -.50), texel=.7)
    # The shield behind 包: five plates that part and show light.
    rows = ((1.92, 1.145, .60, 1.92, .18), (1.145, .43, .40, 1.92, .08), (.43, -.28, .40, 1.92, .0), (-.28, -1.075, .40, 1.92, -.09), (-1.075, -2.06, .30, 2.02, -.20))
    for top, low, x0, x1, slide in rows:
        a, b = front((x0+x1)/2, top, -.18), front((x0+x1)/2, low, -.18)
        w = (x1 - x0)/2 + .08
        f = move(0, slide*o, 0) @ bone(a, b)
        m.put('Armor', hull(((0, w, .02, -.30, .03), (.10, w + .02, .05, -.34, .04), (dist(a, b) - .10, w + .02, .05, -.34, .04), (dist(a, b), w, .02, -.30, .03)), bevel=.016), f)
    # A dark tray behind the shield, so that nothing shows through the open gaps.
    for x, z in ((.46, -.45), (1.80, -.17)):
        m.put('Armor', plate([(x, -1.90), (1.94, -1.90), (1.94, 1.86), (x, 1.86)], -.51, z, 'frame', bevel=0))
    for y in (1.14, .43, -.28, -1.07):
        m.put('Armor', wire([front(x, y, -.30) for x in (.72, 1.1, 1.50)], .06, 'ink'))
    # Louvres low on the shield, the counter of 包 stays dark and calm.
    m.put('Armor', vents(4, .46, .085), move(*front(1.44, -1.16, -.10)))
    # Collar around the neck and a broad hip with three skirt plates.
    for e in (-1, 1):
        m.put('Armor', hull(((0, .16, .16, -.30, .05), (.35, .26, .22, -.40, .07), (.85, .10, .08, -.16, .0))), bone((e*.28 - .20, 1.60, -.40), (e*1.05 - .20, 1.88, -.72)))
    m.put('Armor', hull(((0, .90, .06, -.62, .04), (.45, 1.18, .08, -.74, .06), (.90, .55, .0, -.50, .05)), trim=None, bevel=.03), move(.04, -1.36, -.62), texel=.8)
    for x, fin, n in ((-.80, 'jade', 1.10), (.02, 'obsidian', .98), (.86, 'jade', 1.10)):
        lean = .28*(x - .02)
        a, b = np.array((x, -1.80, -.16)), np.array((x + lean, -1.80 - n, .04))
        f = bone(a, b) @ spin(-16*o, 'x')
        m.put('Armor', hull(((0, .30, .09, -.14, .04), (n*.45, .37, .13, -.17, .06), (n, .06, .05, -.05, .01)), fin, 'obsidian', bevel=.022), f)
        m.put('Armor', ticks(2, .07, (.05, .010), 'ember'), f @ move(0, -.30, .19))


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
    # Exhausts behind the neck.
    for x, z in ((-.60, -1.28), (-1.00, -1.40)):
        f = bone((x, 2.22 + .34*o, z - .16), (x*.95, .8, z + .1))
        m.put('Armor', revolve((0, 0, 0), [(.11, .02), (.15, .0), (.19, .10), (.19, .24), (.15, .32), (.15, 1.3), (.11, 1.3)], ['frame', 'gold', 'obsidian', 'obsidian', 'obsidian', 'frame', 'frame'], 10,
                               edge=['frame', 'gold', 'gold', 'edge', 'edge', 'frame', 'frame'], bevel=.008), f @ spin(90, 'x'), texel=.7)
        m.put('Armor', stack([(.125, .10), (.125, .12)], 10, 'ember', bevel=0), f @ spin(90, 'x'))


def back(m, o):
    m.put('Armor', hull(((0, .55, .2, -.46, .0), (.45, .92, .2, -.62, .05), (1.70, .84, .2, -.62, .05), (2.25, .50, .2, -.36, .0)), 'frame', 'obsidian', trim=None, bevel=.03), move(.12, 1.40, -1.20), texel=.7)
    f = move(.12, 0, -1.86) @ spin(180, 'y')
    m.put('Armor', hull(((0, .14, .06, -.06, .04), (.6, .22, .12, -.06, .06), (1.7, .07, .05, -.06, .02)), 'jade', 'obsidian'), f @ move(0, 1.05, 0))
    for e in (-1, 1):
        m.put('Armor', vents(8, .40, .15, light='ember'), f @ move(e*.46, .74, -.02), texel=.7)
        m.put('Armor', nozzle(.24, .42), bone((.12 + e*.50, -.78, -1.52), (.12 + e*.62, -1.6, -1.95)))
        m.put('Armor', stack([(.17, .10), (.17, .13)], 12, 'ember', bevel=0), bone((.12 + e*.50, -.78, -1.52), (.12 + e*.62, -1.6, -1.95)) @ spin(90, 'x'))


def head(m, o):
    at = np.array((-.24, 1.96, -.32))
    m.joint('Head', at)
    m.put('Armor', stack([(.20, -.34), (.20, .02), (.17, .06)], 10, 'frame', edge='gold'), move(*at) @ spin(-90, 'x') @ move(0, 0, .06), texel=.6)
    f = move(*at) @ spin(8, 'y')
    # Low and broad like the turret of a gun, one slit to see through.
    m.put('Head', hull(((-.44, .13, .10, -.32, .02), (-.35, .29, .27, -.44, .05), (-.10, .36, .35, -.42, .07), (.11, .27, .33, -.30, .07), (.22, .14, .25, -.20, .04)), trim=None, bevel=.014), f)
    m.put('Head', loft(Soup(), [[(x, y, .46 - abs(x)*.42) for y in (.125, .180)] + [(x, y, .30 - abs(x)*.42) for y in (.180, .125)] for x in (-.25, 0, .25)], 'ember', 0), f)
    m.put('Head', hull(((-.32, .22, .10, -.30, .03), (-.12, .34, .17, -.36, .05), (.03, .30, .11, -.20, .02)), 'jade', 'obsidian', bevel=.012), f @ move(0, .19, .31))
    m.put('Head', hull(((0, .16, .06, -.10, .03), (.12, .20, .09, -.10, .04), (.24, .07, .05, -.08, .01)), bevel=.010), f @ move(0, .06, .33))
    m.put('Head', stack([(.030, 0), (.030, .30), (.014, .42)], 6, 'gold', bevel=.004), f @ move(.33, .18, -.12) @ spin(-78, 'x'))
    m.put('Head', stack([(.085, -.05), (.085, .05), (.060, .07)], 8, 'frame', edge='gold', bevel=.008), f @ move(.33, .16, -.10) @ spin(90, 'y'))


# ------------------------------------------------------------ weapons

def magazine(m, o):
    """Shells as tall as a house stand behind the furnace shoulder."""
    m.joint('RailL', (-1.80, 1.20, -1.36))
    m.put('RailL', hull(((0, .66, .20, -.26, .03), (.35, .80, .28, -.34, .05), (1.25, .62, .22, -.30, .03)), 'jade', 'obsidian', bevel=.03), bone((-1.96, 1.66, -1.36), (-1.78, .2, -1.30)))
    for i in range(4):
        x, rise = -1.40 - .345*i, (.16 + .26*(i % 2))*o
        f = bone((x - .07*i, 2.50 - .15*i + rise, -1.42), (x*.97, 1.2 - .15*i + rise, -1.34)) @ spin(90, 'x')
        m.put('RailL', stack([(.018, -.22), (.085, -.04), (.130, .20)], 10, 'ember', bevel=0), f)
        m.put('RailL', stack([(.150, .19), (.158, .22), (.158, .30), (.150, .33)], 10, 'gold', bevel=.006), f, texel=.7)
        m.put('RailL', stack([(.146, .33), (.150, .80), (.150, 1.30)], 10, 'obsidian', bevel=.006), f, texel=.7)
        m.put('RailL', stack([(.154, .52), (.160, .54), (.160, .58), (.154, .60)], 10, 'gold', bevel=0), f, texel=.7)


def gun(m, o):
    """From the back over the shield shoulder, forward and up. Returns the place of the hand on the barrel."""
    root, aim_at = np.array((.98, 1.60, -1.62)), unit((.66, .34, .67))
    m.joint('RailR', (1.05, 1.50, -1.30))
    f = bone(root, root + aim_at, (-.3, .9, .3))
    at = lambda d, x=0., z=0.: f @ move(x, -d, z)
    z_way = lambda d: at(d) @ spin(90, 'x')           # local +Z runs to the muzzle
    # Breech, its cover and the cradle.
    plated(m, 'RailR', ((-1.05, .27, .25, -.27, .02), (-.85, .44, .42, -.44, .05), (.25, .50, .48, -.46, .07), (.95, .37, .37, -.37, .04)), f, (-.42, .32), front='obsidian')
    m.put('RailR', hull(((-.62, .16, .09, -.04, .03), (.02, .24, .15, -.04, .05), (.72, .07, .06, -.04, .01)), 'jade', 'obsidian'), at(-.10*o, 0, .47 + .10*o))
    m.put('RailR', vents(5, .26, .10, light='ember'), at(-.80, .47, .02) @ spin(90, 'y'))
    m.put('RailR', stack([(.30, 0), (.30, .06), (.20, .10)], 12, 'frame', edge='gold'), at(-1.02) @ spin(-90, 'x'))
    for x in (-.47, .47):
        piston(m, 'RailR', at(-.35, x, -.24)[:3, 3], at(1.55, x*.80, -.20)[:3, 3], .055)
    # Jacket: two shells over glowing coils.
    coat = ((.86, .32, .31, -.31, .03), (1.12, .40, .38, -.38, .05), (2.06, .345, .33, -.33, .04), (2.28, .26, .25, -.25, .02))
    for s, e in zip(shells(coat, .030), (1, -1)):
        m.put('RailR', s, f @ move(e*.17*o, 0, 0))
    for i in range(7):
        m.put('RailR', stack([(.215, 0), (.245, .02), (.245, .08), (.215, .10)], 12, 'ember', bevel=0), z_way(.98 + .18*i))
    # The barrel runs out by a third of its length.
    run_out = 1.05*o
    m.put('RailR', stack([(.200, .20), (.200, 2.45), (.186, 3.72)], 8, 'obsidian', bevel=.022, edge='edge', turn=pi/8), z_way(run_out))
    for d in (2.44, 2.56, 2.68):
        m.put('RailR', stack([(.20, 0), (.238, .02), (.238, .06), (.20, .08)], 8, 'gold', bevel=0, turn=pi/8), z_way(d + run_out*.35), texel=.6)
    m.put('RailR', wire([(0, -2.86, .192), (0, -3.25, .188), (0, -3.60, .184)], .034, 'ink'), at(run_out))
    for i in range(3):
        m.put('RailR', stack([(.19, 0), (.216, .02), (.216, .07), (.19, .09)], 8, 'ember', bevel=0, turn=pi/8), z_way(1.70 + .28*i + run_out))
    # Muzzle brake with side slots.
    end = 3.58 + run_out
    brake = ((0, .21, .20, -.20, .02), (.12, .33, .31, -.31, .04), (.42, .33, .31, -.31, .04), (.48, .22, .21, -.21, .02), (.56, .22, .21, -.21, .02), (.62, .34, .32, -.32, .04), (1.0, .30, .28, -.28, .03))
    m.put('RailR', hull(brake, bevel=.018), at(end))
    m.put('RailR', stack([(.235, .47), (.235, .57)], 8, 'ember', bevel=0), z_way(end))
    m.put('RailR', revolve((0, 0, 0), [(.15, .92), (.15, 1.025), (.215, 1.025), (.215, .92)], 'gold', 14, bevel=.006, edge='gold'), z_way(end))
    m.put('RailR', stack([(.16, 1.005), (.10, 1.015)], 14, 'ember', bevel=0), z_way(end))
    # Trunnion on the shoulder.
    m.put('RailR', hub(.36, .82), at(.12, 0, -.42))
    m.put('Armor', hull(((0, .30, .26, -.30, .03), (.8, .42, .34, -.40, .05)), trim=None), bone((1.05, 1.42, -1.26), (.75, .5, -1.0)), texel=.7)
    return at(3.02)[:3, 3]


def panels(m, o):
    """Heat panels: stowed on the back, open like a hand of cards over the furnace shoulder."""
    m.joint('FinL', (-1.0, .60, -1.80))
    for i, wide in enumerate((84, 104, 125, 147)):
        shut = 92 + 2*i
        a = radians(shut + (wide - shut)*o)
        root = np.array((-.72 - .16*i, -1.30 + (2.45 - .12*i)*o, -1.92 - .07*i))
        n = 2.75
        f = bone(root, root + n*unit((cos(a), sin(a), -.06)))
        m.put('FinL', hull(((0, .10, .05, -.06, .01), (.30, .19, .07, -.07, .02), (n*.74, .28, .06, -.06, .02), (n, .08, .03, -.03, .0)), 'jade' if i % 2 else 'obsidian', bevel=.014), f)
        m.put('FinL', wire([(0, -.95, .098), (0, -n*.60, .094), (0, -n*.84, .076)], .040, 'ember'), f)
        m.put('FinL', vents(5, .22, .10), f @ move(0, -.42, .07), texel=.6)


def trails(m, o):
    """The two trail legs of a field gun: folded on the back, driven into the board when open."""
    m.joint('FinR', (.12, -.40, -1.60))
    for e in (-1, 1):
        a = np.array((.12 + e*.98, -.35, -1.42))
        first = unit(np.array((e*.02, -1, -.06))*(1 - o) + np.array((e*.42, -.42, -.80))*o)
        knee = a + 1.25*first
        second = unit(np.array((0, 1, -.16))*(1 - o) + np.array((e*.20, -1., -.32))*o)
        m.put('FinR', hub(.20, .46), move(*a), texel=.7)
        m.put('FinR', hull(((0, .17, .15, -.15, .02), (.6, .21, .17, -.17, .03), (1.25, .15, .14, -.14, .02)), bevel=.016), bone(a, knee, (0, .4, -1)))
        m.put('FinR', hub(.16, .40), move(*knee), texel=.7)
        n = 2.85
        m.put('FinR', hull(((0, .14, .13, -.13, .02), (n*.45, .16, .13, -.13, .03), (n*.62, .30, .09, -.09, .03), (n, .04, .03, -.03, 0)), 'jade', 'obsidian', bevel=.014), bone(knee, knee + n*second, (0, .4, -1)))


# ------------------------------------------------------------ limbs

def shoulder(m, e, o):
    """Three plates that slide out of one another. The furnace side is the bigger one."""
    node, k = ('ArmR', .84) if e > 0 else ('ArmL', 1.10)
    root = np.array((e*2.02, .98 if e > 0 else 1.06, -.70))
    tips = ((1.05, .66), (1.24, .24), (1.06, -.18)) if e > 0 else ((1.05, .98), (1.26, .48), (1.08, -.06))
    form = lambda w: ((0, w*.62, .36, -.42, .05), (.60, w, .52, -.60, .09), (1.06, w*.86, .45, -.52, .08), (1.46, w*.10, .13, -.18, .01))
    for i, (w, (reach, up)) in enumerate(zip((.58, .52, .42), tips)):
        a = root + np.array((-.40*e, .16 - .26*i, -.06*i))*k + np.array((.14*e*i, .36*(1 - .7*i), .05*i))*o
        way = np.array((reach*e, up, .04 - .05*i))
        f = bone(a, a + unit(way + np.array((0, (.35 - .25*i)*o, 0))), (0, .45, 1)) @ np.diag((k, k, k, 1))
        m.put(node, hull(form(w), 'jade' if i == 1 else 'obsidian', 'obsidian', bevel=.028), f)
        if i < 2:
            m.put(node, hull(cut(form(w), .30, .86, .035), 'obsidian', 'obsidian', bevel=.016), f)
        if i < 2:
            m.put(node, wire([(0, -.30, .22), (0, -.75, .30), (0, -1.10, .20)], .10, 'ember'), f @ move(0, 0, -.12))
        else:
            m.put(node, ticks(4, .09, (.05, .011), 'ember'), f @ move(0, -.55, .60))


def arm(m, e, at, elbow, wrist, facing, o, k):
    side = 'R' if e > 0 else 'L'
    node, low = 'Arm' + side, 'Fore' + side
    s, l, w = (np.array(p, float) for p in (at, elbow, wrist))
    m.joint(node, s)
    m.joint(low, l, node)
    m.put(node, hub(.33, .78), move(*s))
    f = bone(s, l, facing)
    n = dist(s, l)
    plated(m, node, ((.05, .25, .24, -.25, .03), (n*.5, .30, .28, -.30, .05), (n - .08, .22, .21, -.22, .02)), f, (n*.45,))
    piston(m, node, (f @ (0, -.10, .34, 1))[:3], (f @ (0, -n + .02, .32, 1))[:3], .055)
    # Forearm: two shells over a ladder of fire. One size for both arms, scaled.
    f = bone(l, w, facing) @ np.diag((k, k, k, 1))
    n = FORE
    m.put(low, hub(.29, .74), f)
    m.put(low, hull(((0, .22, .21, -.21, 0), (n, .20, .19, -.19, 0)), 'frame', 'frame', trim=None, bevel=0), f, texel=.6)
    for i in range(5):
        m.put(low, plate([(-.15, -.020), (.15, -.020), (.15, .020), (-.15, .020)], .20, .25, 'ember', bevel=0), f @ move(0, -.20 - .15*i, 0))
    form = ((-.24, .20, .26, -.34, .03), (.12, .45, .43, -.50, .08), (n*.62, .53, .47, -.50, .10), (n - .04, .40, .36, -.37, .06), (n + .08, .30, .26, -.26, .03))
    for half, q in zip(shells(form, .045, bevel=.028), (1, -1)):
        m.put(low, half, f @ move(q*.20*o, 0, .03*o) @ spin(q*7*o, 'y'))
    for half, q in zip(shells(cut(form, .62, n - .06, .035), .045, bevel=.016), (1, -1)):
        m.put(low, half, f @ move(q*.20*o, 0, .03*o) @ spin(q*7*o, 'y'))
    m.put(low, hull(((0, .18, .10, -.05, .03), (.32, .25, .15, -.05, .05), (.88, .05, .06, -.05, .01)), 'jade', 'obsidian'), f @ move(e*(.29 + .22*o), -.08, .41))
    m.put(low, vents(4, .22, .10), f @ move(e*.50, -.42, -.05) @ spin(e*90, 'y'), texel=.6)
    m.put(low, ticks(5, .075, (.045, .010), 'ember'), f @ move(-e*.30, -.34, .47))
    for q in (-1, 1):
        piston(m, low, (f @ (q*.17, .02, -.44, 1))[:3], (f @ (q*.15, -n + .04, -.34, 1))[:3], .045*k)
    # Fist.
    g = f @ move(0, -n - .05, 0)
    m.put(low, stack([(.24, 0), (.27, .04), (.27, .12), (.22, .16)], 12, 'obsidian', edge='gold'), g @ spin(90, 'x'), texel=.7)
    m.put(low, hull(((.12, .24, .20, -.20, .02), (.28, .30, .24, -.24, .03), (.50, .25, .20, -.20, .02)), trim=None), g)
    for i in range(4):
        m.put(low, hull(((.15, .056, .05, -.06, .012), (.30, .066, .09, -.06, .014), (.42, .060, .05, -.06, .012), (.56, .050, -.02, -.10, .0)), 'frame', 'frame', trim=None, bevel=.009), g @ move(-.21 + .14*i, 0, .26), texel=.5)
    m.put(low, hull(((0, .075, .07, -.07, .01), (.26, .060, .07, -.06, .01)), 'frame', 'frame', trim=None, bevel=.01), g @ move(-e*.31, -.16, .10) @ spin(-e*24), texel=.5)


def leg(m, e, hip, knee_way, ankle_way, yaw, o):
    """Splayed like a gun carriage: thigh out, a huge shin down, claws into the board."""
    side = 'R' if e > 0 else 'L'
    node, low = 'Leg' + side, 'Shin' + side
    h = np.array(hip, float)
    k = h + THIGH*unit(knee_way)
    a = k + SHIN*unit(ankle_way)
    ahead = np.array((np.sin(radians(yaw)), 0, np.cos(radians(yaw))))
    m.joint(node, h)
    m.joint(low, k, node)
    m.put(node, hub(.36, .62), move(*h))
    f, n = bone(h, k, ahead), THIGH
    plated(m, node, ((.04, .36, .20, -.44, .03), (n*.45, .50, .24, -.56, .05), (n*.93, .36, .22, -.42, .03)), f, (n*.36, n*.66))
    for z in (-.10, -.36):
        piston(m, node, (f @ (-e*.44, -.12, z, 1))[:3], (f @ (-e*.34, -n + .06, z, 1))[:3], .065)
    f, n = bone(k, a, ahead), SHIN
    m.put(low, hub(.34, .96), f)
    m.put(low, hull(((0, .26, .25, -.30, .02), (n + .08, .24, .23, -.28, .02)), 'frame', 'frame', trim=None, bevel=0), f, texel=.6)
    for i in range(4):
        m.put(low, plate([(-.16, -.021), (.16, -.021), (.16, .021), (-.16, .021)], .22, .29, 'ember', bevel=0), f @ move(0, -.40 - .15*i, 0))
    form = ((.04, .28, .30, -.42, .04), (.30, .46, .42, -.62, .10), (n*.86, .68, .54, -.78, .12), (n + .05, .66, .52, -.72, .08), (n + .14, .46, .36, -.46, .03))
    for half, q in zip(shells(form, .045, bevel=.032), (1, -1)):
        m.put(low, half, f @ move(q*.18*o, 0, .03*o) @ spin(q*6*o, 'y'))
    for half, q in zip(shells(cut(form, .66, n + .02, .045), .045, bevel=.018), (1, -1)):
        m.put(low, half, f @ move(q*.18*o, 0, .03*o) @ spin(q*6*o, 'y'))
    m.put(low, hull(((-.46, .06, .16, -.02, .03), (-.12, .33, .38, -.06, .12), (.20, .29, .46, .0, .12), (.62, .05, .43, .1, .02)), 'jade', 'obsidian', bevel=.024), f @ move(0, .05*o, .15 + .12*o))
    for q in (-1, 1):
        piston(m, low, (f @ (q*.20, -.06, -.60, 1))[:3], (f @ (q*.20, -n, -.70, 1))[:3], .070)
        m.put(low, plate([(-.10, -.26), (.10, -.30), (.12, .20), (-.06, .26)], 0, .05, 'jade' if q == e else 'obsidian', edge='gold', bevel=.010), f @ move(q*(.565 + .18*o), -.66, -.12) @ spin(q*82, 'y'))
    m.put(low, ticks(5, .075, (.045, .011), 'ember'), f @ move(e*.36, -.46, .455))
    # Foot: a stepped block, three toes and a heel, each with a golden claw. The size of a truck.
    across, up = np.cross((0, 1, 0), ahead), np.array((0, 1., 0))
    base = np.array((a[0], FLOOR, a[2]))
    f = bone(base + up*.50, base, ahead)
    m.put(low, hub(.27, .84), move(*(base + up*.52)) @ _turn(yaw))
    m.put(low, hull(((.02, .30, .32, -.36, .02), (.20, .46, .48, -.52, .03), (.40, .56, .58, -.62, .03), (.48, .56, .58, -.62, .0)), trim=None, bevel=.026), f)
    m.put(low, ticks(3, .07, (.05, .010), 'ember'), f @ move(e*.30, -.23, .47))
    for q, long in ((-1, 1.0), (0, 1.0), (1, 1.0), (0, -1.0)):
        way = unit(ahead*long + across*q*.46)
        near = base + way*.30 + up*.02
        toe = bone(near + up*.32, near + way*.92 + up*.08, up)
        m.put(low, hull(((0, .21, .13, -.28, .04), (.42, .20, .14, -.18, .05), (.95, .09, .05, -.09, .01)), 'jade' if q == 0 and long > 0 else 'obsidian', bevel=.020), toe)
        m.put(low, leaf(lambda t: (0, -.50 - .58*t, .13 + .07*t - .30*t*t), prof((0, .06), (.35, .085), (1, .012)), flat(.055), (1, 0, 0), ('gold', 'gold', 'frame', 'frame'),
                        stations=6, bevel=.006, seam=0), toe, texel=.6)


def _turn(yaw):
    return spin(yaw, 'y')


# ------------------------------------------------------------ the machine

def gunner(o):
    m = Machine()
    character(m, o)
    torso(m, o)
    furnace(m, o)
    back(m, o)
    head(m, o)
    magazine(m, o)
    grip = gun(m, o)
    panels(m, o)
    trails(m, o)
    # The left fist hangs ready, the right hand carries the barrel.
    k = 1.08
    start, elbow = np.array((-2.42, .94, -.72)), np.array((-3.02, -.04, -.80))
    arm(m, -1, start, elbow, elbow + k*FORE*unit((-.02, -.80, .62)), (-.35, .3, 1), o, k)
    k = .92
    start, hand_at = np.array((2.30, .88, -.72)), grip + (.12, -.62, .06)
    elbow = hand_at - k*FORE*unit((-.02, .88, .40))
    arm(m, 1, start, elbow, hand_at, (.25, -.1, 1), o, k)
    for e in (-1, 1):
        shoulder(m, e, o)
    leg(m, 1, (.84, -1.60, -.90), (1.78, -.44, .62), (.16, -.96, .24), 18, o)
    leg(m, -1, (-.80, -1.60, -.92), (-1.76, -.46, .30), (-.24, -.94, -.16), -32, o)
    return m


run('cannon', gunner, strokes=9, hover=False)
