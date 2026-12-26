"""車, the war chariot: the character is a shield that tilts on the axle, the hull below it stays level.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/chariot.py -- [look|bake|full] [output folder] [draft]

Stroke 6 lies in the line of the axle, stroke 7 runs on into the shaft and the prow. Cart is everything
that stays level when the view tilts the machine; its pivot is the axle. WheelL/R turn about the X axis
of their own node. ArmL/R > ForeL/R > RailL/R are booms with a sword each, FinL/R the banners on the stern.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

AXLE = (0, -1.62, -.55)
HUB, RADIUS = (3.26, -1.62, -1.40), 1.86
TOE, CAMBER = 27, 15            # the wheels show their spokes to the front and to the camera above
SEAT = move(*HUB) @ spin(-TOE, 'y') @ spin(CAMBER, 'z') @ spin(90, 'y')     # +Z is the axle, outwards
UP = (0, 1, 0)

DEEP = prof((-2.5, .30), (-1.66, .12), (-.83, .08), (.3, .24), (1.2, .22), (1.7, .14), (2.5, .0))


def drape(p):
    """Bends the flat character over the prow of the chest and the hips."""
    x, y, z = p
    return np.array((x, y, z + .20 + DEEP(y) - .27*abs(x)))


def character(m, o):
    rise = lambda y, tip, x: [(-x, y + tip), (-x*.80, y + tip*.30), (-x*.56, y), (x*.56, y), (x*.80, y + tip*.30), (x, y + tip)]
    top, base, tall = 4.26, 4.42, 4.77
    strokes = {
        1: brush(rise(1.64, .15, 2.12), prof((0, .16), (.45, .235), (1.2, .19), (top/2, .20), (top - 1.2, .19), (top - .45, .235), (top, .16)), (.62, .62), (.78, top - .78)),
        2: brush([(-1.25, 1.06), (-1.21, -1.10)], prof((0, .25), (1., .215), (2.16, .235)), cuts=(1.55,), z=.05),
        3: brush([(-1.26, .833), (1.24, .833), (1.20, -1.10)], prof((0, .175), (2.2, .185), (2.5, .23), (4.4, .235)), cuts=(3.90,)),
        4: brush([(-1.24, 0), (1.24, 0)], .165, z=-.03),
        5: brush([(-1.23, -.833), (1.23, -.833)], .185, z=-.03),
        6: brush(rise(-1.64, .13, 2.20), prof((0, .12), (.5, .26), (1.3, .20), (base/2, .22), (base - 1.3, .20), (base - .5, .26), (base, .12)), (.70, .70), (.86, base - .86)),
        7: brush([(0, 2.41), (0, -2.36)], prof((0, .20), (.6, .235), (2., .225), (tall - 1.2, .235), (tall, .2)), (.75, 1.0), (1.12, 3.52), z=.16),
    }
    push = {1: (0, .20, .16), 2: (-.24, 0, .10), 3: (.24, .06, .10), 4: (0, 0, .05), 5: (0, -.16, .10), 6: (0, -.24, .10), 7: (0, 0, .28)}
    for i, s in strokes.items():
        m.put('Stroke_%d' % i, s.bend(drape), move(*np.array(push[i])*o))
    # Short gold clamps grip the frame of 日 from outside, at its corners only.
    for i, x, y in ((2, -1.49, .92), (2, -1.45, -.78), (3, 1.46, .80), (3, 1.45, -.78)):
        grip = hull(((0, .055, .30, -.02, .015), (.30, .055, .30, -.02, .015)), 'gold', 'gold', 'frame', trim=None, bevel=.02)
        m.put('Stroke_%d' % i, grip.bend(lambda p: drape(p + (x, y, -.04))), move(*np.array(push[i])*o))


def shield(m, o):
    """What carries the character: a dark, calm wall, slim enough to leave the hull behind it visible."""
    f = move(0, 1.80, -.22)
    plated(m, 'Armor', ((0, .66, .02, -.30, .0), (.45, 1.16, .06, -.42, .05), (2.6, 1.20, .06, -.44, .05), (3.45, .84, .02, -.34, .0)), f, (.92, 2.62))
    m.put('Armor', ring(.64, .16, .14, 28), move(0, 0, .17))
    iris(m, 'Iris', (0, 0, .13), .56, 8, 1.1, o)
    # The yoke behind stroke 1 carries the two sword arms.
    m.put('Armor', stack([(.19, -2.30), (.19, 2.30)], 10, 'frame', bevel=0), move(0, 1.60, -.52) @ spin(90, 'y'), texel=.6)
    for e in (False, True):
        m.put('Armor', hull(((0, .20, .22, -.24, .03), (.42, .34, .30, -.34, .06), (1.05, .28, .26, -.28, .05), (1.30, .20, .20, -.22, .0)), 'jade'), bone((.72, 1.60, -.52), (2.2, 1.60, -.52), (0, .55, 1)), e)
        m.put('Armor', ticks(4, .10), bone((1.32, 1.25, -.10), (1.34, .2, -.10)), e)
        piston(m, 'Armor', (.92, 1.36, -.70), (1.02, -1.10, -.78), .055, e)
        # The ears of the hinge on the axle.
        m.put('Armor', hull(((0, .20, .16, -.16, .02), (.75, .30, .20, -.20, .03), (1.05, .24, .16, -.16, .0))), bone((.92, -.95, -.52), (.98, -2.0, -.56)), e)


def wheel(m, e, o):
    side = 'R' if e > 0 else 'L'
    m.joint('Wheel' + side, np.array(HUB)*(e, 1, 1), 'Cart')
    put = lambda soup, k=np.eye(4), **q: m.put('Wheel' + side, soup, SEAT @ k, e < 0, **q)
    r = RADIUS
    put(revolve((0, 0, 0), [(r - .30, -.30), (r - .30, .24), (r - .22, .32), (r - .07, .32), (r, .20), (r, -.24), (r - .10, -.34)], ['frame', 'obsidian', 'obsidian', 'obsidian', 'frame', 'obsidian', 'obsidian'], 32,
                edge=['edge', 'gold', 'edge', 'edge', 'edge', 'edge', 'edge']))
    put(revolve((0, 0, 0), [(r - .47, .10), (r - .47, .20), (r - .31, .27), (r - .31, .10)], ['frame', 'jade', 'jade', 'frame'], 32, edge=['edge', 'gold', 'edge', 'edge']))
    put(revolve((0, 0, 0), [(r - .175, .30), (r - .175, .332), (r - .135, .332), (r - .135, .30)], 'ink', 32, bevel=0))
    for i in range(8):
        k = spin(i*45)
        # Every second spoke is broad and jade: that is what one sees turning.
        w, fin = (.21, 'jade') if i % 2 else (.13, 'obsidian')
        put(hull(((0, w*.9, .15, -.13, .03), (.45, w*.75, .11, -.10, .03), (r - .80, w*1.35, .15, -.12, .03)), fin), k @ move(0, -.36, .04))
        for a, fin in ((0, 'obsidian'), (22.5, 'gold')):
            put(hull(((-.02, .17, .10, -.46, .02), (.12 + .05*o, .11, .05, -.40, .0)), fin, fin), k @ spin(a) @ move(0, -r + .02, .19))
    put(stack([(.54, -.34), (.54, .08), (.46, .26), (.30, .40)], 16, 'obsidian', edge='gold'))
    put(stack([(.40, .26), (.40, .335), (.34, .335)], 16, 'ink', bevel=0))
    put(stack([(.24, .30), (.27, .60), (.17, .84), (.03, 1.42 + .30*o)], 8, 'obsidian', edge='gold'))
    # The scythes run out along the axle and bend away from it.
    for i in range(3):
        path = lambda t: np.array((.20 + (.95 + .25*o)*max(t, 0)**1.8, .30*t*t, .42 + (1.28 + .35*o)*t))
        put(leaf(path, prof((0, .13), (.35, .27), (.7, .21), (1, .01)), prof((0, .07), (.5, .06), (1, .008)), (.25, 1, 0), ('obsidian', 'obsidian', 'frame', 'frame'), stations=10, ridge=.2, bevel=.02), spin(i*120 + 30))


def body(m, o):
    m.joint('Cart', AXLE)
    # A boat of a hull: a low prow, wide between the wheels, a stern that rises.
    f = bone((0, -2.42, 3.30), (0, -2.42, -5.0), UP)
    keel = ((0, .06, .05, -.10, .0), (1.0, .54, .22, -.42, .10), (2.3, 1.20, .34, -.72, .12), (3.6, 1.62, .42, -.80, .08), (6.2, 1.66, .50, -.80, .06), (7.6, 1.24, .62, -.56, .06), (8.2, .80, .50, -.30, .0))
    plated(m, 'Cart', keel, f, (1.75, 3.05, 4.7, 6.4))
    # The ram: stroke 7 goes on as the shaft of the chariot, with a line of light on its ridge.
    m.put('Cart', hull(((0, .30, .24, -.24, .07), (.9, .27, .25, -.22, .07), (1.0, .20, .20, -.20, .06), (1.9, .17, .18, -.20, .06), (2.75, .02, .03, -.04, .0)), 'gold', 'obsidian'), bone((0, -2.08, 1.40), (0, -2.40, 4.15), UP))
    m.put('Cart', wire([(0, -1.80, 1.55), (0, -1.86, 2.35), (0, -2.10, 3.25)], .045, 'ink'))
    for e in (False, True):
        # The prow opens like the bow of a ship.
        out = move(.10*o, .05*o, -.05*o)
        m.put('Cart', leaf(lambda t: np.array((.26 + 1.32*t, -2.12 - .06*t, 3.12 - 2.4*max(t, 0)**1.25)), prof((0, .02), (.4, .30), (1, .16)), prof((0, .03), (1, .08)), (.6, -.1, .8), ('jade', 'jade', 'frame', 'frame'), stations=9, bevel=.02), out, e)
        m.put('Cart', leaf(lambda t: np.array((.34 + 1.42*t, -2.50 - .04*t, 2.86 - 2.2*max(t, 0)**1.25)), prof((0, .02), (.4, .24), (1, .12)), prof((0, .03), (1, .07)), (.6, -.1, .8), ('obsidian', 'obsidian', 'frame', 'frame'), stations=9, seam=0, bevel=.02), out, e)
        g = move(.62, -2.03, 1.62) @ spin(24, 'y') @ spin(-26, 'x')
        m.put('Cart', stack([(.15, -.10), (.19, .0), (.19, .08), (.15, .11)], 10, 'obsidian', edge='gold', bevel=.012), g, e)
        m.put('Cart', stack([(.135, .10), (.10, .13)], 10, 'arc', bevel=0), g, e)
        # Side walls of jade, higher towards the stern, over a skirt with lights.
        wall = bone((1.56, -1.86, -.95), (1.30, -1.08, -4.55), (1, .25, 0)) @ move(0, 0, .12*o)
        plated(m, 'Cart', ((0, .30, .12, -.10, .03), (1.4, .48, .17, -.12, .04), (2.9, .66, .17, -.12, .04), (3.6, .36, .10, -.08, .0)), wall, (1.25, 2.45), mirror=e, front='jade', side='jade', core=.80)
        m.put('Cart', ticks(7, .30, (.07, .014)), bone((1.70, -2.42, -.55), (1.68, -2.42, -2.6), (1, 0, 0)), e)
        m.put('Cart', wire([(1.40, -1.66, -1.0), (1.36, -1.10, -2.6), (1.20, -.62, -4.4)], .06, 'gold'), None, e)
        # Suspension: a beam to the hub and a spring.
        m.put('Cart', hull(((0, .24, .20, -.20, .0), (1.65, .15, .14, -.14, .0)), 'frame', 'frame'), bone((1.45, -1.62, -1.40), (3.10, -1.62, -1.40), UP), e)
        piston(m, 'Cart', (1.42, -.95, -2.70), (2.85, -1.50, -1.60), .075, e)
        # The guard above the wheel, in three plates.
        for i, (a, fin) in enumerate(((58, 'obsidian'), (92, 'jade'), (126, 'obsidian'))):
            m.put('Cart', ring(RADIUS + .27 + .02*(i == 1), .16, .60, 6, fin, start=radians(a), arc=radians(32)), SEAT @ move(0, 0, .14 + .16*o), e)
        m.put('Cart', hull(((0, .16, .10, -.10, .02), (1.62, .11, .08, -.08, .0)), 'frame', trim=None), bone((1.42, -.75, -2.55), (2.75, .02, -1.85), UP), e)
        # Two engines in the stern.
        way = bone((.72, -1.62, -4.50), (.74, -1.52, -6.0), UP)
        m.put('Cart', stack([(.40, 0), (.52, .10), (.52, .42), (.44, .50)], 12, 'obsidian', edge='gold'), way @ spin(90, 'x'), e)
        m.put('Cart', nozzle(.44, .42 + .12*o), way @ move(0, -.46, 0), e)
        m.joint('Jet' + ('L' if e else 'R'), ((-.74 if e else .74), -1.56, -5.30), 'Cart')
    m.both('Jet', jet(.27, 1.15), bone((.74, -1.56, -5.30), (.75, -1.50, -6.4), UP))
    m.put('Cart', drum(.40, 3.9), move(*AXLE))
    m.put('Cart', stack([(.20, -2.6), (.20, 2.6)], 10, 'frame', bevel=0), move(0, -1.62, -1.40) @ spin(90, 'y'), texel=.6)
    # The deck starts where the shield ends when that leans back.
    m.put('Cart', vents(4, 1.30, .26, light='ink'), move(0, -1.88, -1.75) @ spin(-90, 'x') @ spin(180), texel=.8)
    b = bone((0, .20, -4.02), (0, -1.95, -3.45), (0, .22, 1))
    plated(m, 'Cart', ((0, .74, .36, -.60, .05), (.40, 1.12, .62, -.80, .08), (1.4, 1.32, .76, -.95, .10), (2.2, 1.28, .70, -.90, .05)), b, (.95,))
    for e in (1, -1):
        m.put('Cart', vents(4, .52, .17, light='ink'), b @ move(e*.60, -.62, .72) @ spin(e*13, 'y') @ spin(-8, 'x'), texel=.7)


def canopy(m, o):
    """The round roof of a chariot as an armoured dome with eight ribs. It rises and shows its light."""
    f = move(0, .34 + .16*o, -4.12) @ spin(-90, 'x') @ spin(-7, 'x')
    m.put('Cart', stack([(.26, -.70), (.26, .10)], 10, 'frame', edge='gold'), f)
    m.put('Cart', stack([(1.02, .02), (1.02, .07)], 24, 'ink', bevel=0), f)
    m.put('Cart', stack([(1.30, .06), (1.46, .10), (1.40, .20), (.96, .42), (.40, .54), (.34, .54)], 16, 'obsidian', edge='gold', turn=pi/16, bevel=.02), f)
    for i in range(8):
        k = f @ spin(i*45)
        # A jade leaf on each side of the dome, a gold rib between two of them.
        m.put('Cart', loft(Soup(), [[(r, -w, h), (r, w, h), (r*.98, w*.9, h + .05), (r*.98, -w*.9, h + .05)] for r, w, h in ((.52, .13, .505), (.98, .28, .405), (1.32, .38, .235))], 'jade', .010, edge='gold'), k @ move(.05*o, 0, .04*o))
        m.put('Cart', wire([(.40, 0, .555), (.97, 0, .45), (1.42, 0, .23), (1.60, 0, .06)], .055, 'gold'), k @ spin(22.5))
    m.put('Cart', stack([(.36, .52), (.36, .62), (.20, .70)], 12, 'obsidian', edge='gold'), f)
    m.put('Cart', stack([(.18, .68), (.18, .72), (.02, .98)], 8, 'arc', bevel=0), f)


def banners(m, o):
    """Two short standards on the stern, the flags of a war chariot in armour plate."""
    for e, side in ((False, 'R'), (True, 'L')):
        a, b = np.array((1.22, -.95, -4.55)), np.array((1.62, 2.05, -5.15))
        m.joint('Fin' + side, a*((-1, 1, 1) if e else (1, 1, 1)), 'Cart')
        m.put('Fin' + side, stack([(.17, -.10), (.20, .0), (.20, .22), (.12, .30)], 8, 'obsidian', edge='gold'), bone(b, a, (0, .2, 1)) @ move(0, -dist(a, b), 0) @ spin(-90, 'x'), e)
        m.put('Fin' + side, wire([a, b], .10, 'gold'), None, e)
        f = bone(b, a, (0, .2, 1))
        for y, low, w, fin in ((-.14, -.88, 1.06 + .40*o, 'jade'), (-.94, -1.78, .94 + .30*o, 'obsidian')):
            # The plates slope down to the fly and are bound to the pole with two rings.
            m.put('Fin' + side, plate([(.05, y), (.05, low), (w - .10, low - .16), (w, y - .20)], -.05, .05, fin, edge='gold', bevel=.022), f, e)
            m.put('Fin' + side, wire([(.16, y - .19, .062), (w - .12, y - .34, .062)], .04, 'ink'), f, e)
            for h in (y - .10, low + .10):
                m.put('Fin' + side, stack([(.10, -.05), (.10, .05)], 8, 'frame', edge='gold'), f @ move(0, h, 0) @ spin(-90, 'x'), e)
        m.put('Fin' + side, stack([(.11, .0), (.14, .10), (.01, .46)], 6, 'gold', bevel=.01), f @ spin(-90, 'x'), e)


def boom(m, e, o):
    """A machine arm on the end of the yoke: turntable, two beams with pistons, a clamp for the sword."""
    side, flip = ('R', False) if e > 0 else ('L', True)
    root, elbow, wrist = (2.46, 1.60, -.52), (3.05, 2.46, -1.05), (3.80, 1.66, -.25)
    s = lambda p: np.array(p)*(e, 1, 1)
    m.joint('Arm' + side, s(root)), m.joint('Fore' + side, s(elbow), 'Arm' + side), m.joint('Rail' + side, s(wrist), 'Fore' + side)
    f, n = bone(root, elbow), dist(root, elbow)
    m.put('Arm' + side, drum(.46, .62), move(*root), flip)
    plated(m, 'Arm' + side, ((.10, .28, .26, -.26, .03), (.45, .36, .32, -.32, .06), (n - .16, .26, .24, -.24, .03)), f, (.62,), mirror=flip)
    piston(m, 'Arm' + side, (f @ (0, -.10, -.42, 1))[:3], (f @ (0, -n + .05, -.36, 1))[:3], .06, flip)
    f, n = bone(elbow, wrist), dist(elbow, wrist)
    m.put('Fore' + side, drum(.36, .66), move(*elbow), flip)
    for q, x in zip(shells(((.10, .24, .24, -.24, .03), (.42, .36, .34, -.34, .07), (n - .20, .24, .22, -.22, .03)), .02, 'jade', 'jade'), (1, -1)):
        m.put('Fore' + side, q, f @ move(x*.08*o, 0, 0), flip)
    m.put('Fore' + side, hull(((.05, .20, .20, -.20, 0), (n, .20, .18, -.18, 0)), 'frame', 'frame', trim=None), f, flip, texel=.6)
    m.put('Fore' + side, ticks(3, .10), f @ move(0, -.40, .43), flip)
    # The clamp: a wrist drum and two jaws around the hilt.
    way = unit((.40, .88, -.18))
    m.put('Rail' + side, drum(.27, .58, sides=12), move(*wrist), flip)
    for x in (1, -1):
        m.put('Rail' + side, hull(((-.30, .13, .10, -.10, .02), (0, .19, .13, -.13, .03), (.30, .10, .06, -.08, 0)), 'gold', 'obsidian'), bone(wrist, np.add(wrist, way)) @ move(x*.20, 0, 0), flip)
    blade = Machine()
    sword(blade, 'x', wrist, way, (.91, -.41, 0), 3.8, .34, o=o)
    for p in blade.nodes['x']:
        m.put('Rail' + side, p.soup, None, flip)


def make(o):
    m = Machine()
    m.joint('Iris', (0, 0, .13))
    character(m, o)
    shield(m, o)
    body(m, o)
    canopy(m, o)
    banners(m, o)
    for e in (-1, 1):
        wheel(m, e, o)
        boom(m, e, o)
    return m


if __name__ == '__main__':
    run('chariot', make, strokes=7, hover=0)
