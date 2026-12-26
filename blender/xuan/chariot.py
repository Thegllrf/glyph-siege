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
HUB, RADIUS = (2.98, -1.62, -.95), 1.86
TOE, CAMBER = 27, 15            # the wheels show their spokes to the front and to the camera above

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
    """What carries the character: a slim cradle, so that the hull behind it stays visible."""
    m.put('Armor', hull(((0, .70, .02, -.34, .0), (.5, 1.18, .06, -.46, .05), (2.6, 1.22, .06, -.50, .05), (3.5, .80, .02, -.36, .0)), 'frame', 'obsidian', trim='gold'), move(0, 1.78, -.22))
    m.put('Armor', ring(.64, .16, .14, 28), move(0, 0, .17))
    iris(m, 'Iris', (0, 0, .13), .56, 8, 1.1, o)
    m.put('Armor', stack([(.20, -2.25), (.20, 2.25)], 10, 'frame', bevel=0), move(0, 1.60, -.50) @ spin(90, 'y'))
    for x in (-1.5, 1.5):
        m.put('Armor', drum(.30, .50), move(x, 1.60, -.50))
    m.put('Armor', drum(.34, 1.5), move(*AXLE))


def wheel(m, e, o):
    side = 'R' if e > 0 else 'L'
    at = np.array(HUB)*(e, 1, 1)
    m.joint('Wheel' + side, at, 'Cart')
    g = move(*HUB) @ spin(-TOE, 'y') @ spin(CAMBER, 'z') @ spin(90, 'y')
    put = lambda soup, k=None, **q: m.put('Wheel' + side, soup, g if k is None else g @ k, e < 0, **q)
    r = RADIUS
    # The tyre, a jade inner rim, and eight teeth that make the turning visible.
    put(revolve((0, 0, 0), [(r - .30, -.26), (r - .30, .26), (r - .10, .30), (r, .16), (r, -.16), (r - .10, -.30)], ['frame', 'obsidian', 'obsidian', 'frame', 'obsidian', 'obsidian'], 32, edge=['edge', 'gold', 'edge', 'edge', 'edge', 'edge']))
    put(ring(r - .40, .12, .20, 32, 'jade'), move(0, 0, .10))
    for i in range(8):
        k = spin(i*45)
        put(hull(((0, .15, .13, -.13, .03), (.5, .11, .10, -.10, .03), (r - .74, .17, .14, -.14, .03)), 'obsidian'), k @ move(0, -.32, .02))
        put(hull(((0, .20, .10, -.40, .02), (.17, .13, .06, -.36, .0)), 'gold', 'gold', trim=None), k @ spin(22.5) @ move(0, -r + .06, .18))
    put(stack([(.50, -.30), (.50, .10), (.42, .30), (.24, .46), (.16, .70)], 12, 'obsidian', edge='gold'))
    put(stack([(.30, .30), (.30, .315)], 12, 'ink', bevel=0), move(0, 0, .02))
    # The scythes: three curved blades that run out along the axle.
    for i in range(3):
        def path(t):
            return np.array((.22 + .62*t*t, 0, .40 + 1.45*t))
        put(leaf(path, prof((0, .10), (.35, .22), (1, .01)), prof((0, .06), (1, .008)), (.35, 1, 0), ('obsidian', 'obsidian', 'frame', 'frame'), stations=9, ridge=.2), spin(i*120))


def cart(m, o):
    m.joint('Cart', AXLE)
    up = (0, 1, 0)
    # A boat of a hull: a low prow, wide between the wheels, a stern that rises.
    f = bone((0, -2.42, 3.35), (0, -2.42, -5.0), up)
    m.put('Cart', hull(((0, .06, .05, -.10, .0), (1.0, .52, .22, -.42, .10), (2.3, 1.18, .34, -.72, .12), (3.6, 1.62, .42, -.80, .08), (6.2, 1.66, .50, -.80, .06), (7.8, 1.20, .62, -.56, .06), (8.35, .80, .50, -.30, .0))), f)
    # The ram: stroke 7 goes on as the shaft of the chariot.
    m.put('Cart', hull(((0, .24, .22, -.20, .06), (1.6, .20, .20, -.20, .06), (2.6, .03, .04, -.04, .0)), 'gold', 'obsidian'), bone((0, -2.10, 1.35), (0, -2.38, 4.1), up))
    for e in (False, True):
        m.put('Cart', leaf(lambda t: np.array((.30 + 1.25*t, -2.16 - .10*t, 3.05 - 2.3*max(t, 0)**1.25)), prof((0, .02), (.4, .26), (1, .12)), prof((0, .03), (1, .07)), (.6, .1, .8), ('jade', 'jade', 'frame', 'frame'), stations=8), None, e)
        # Side walls of jade, higher towards the stern.
        m.put('Cart', hull(((0, .30, .12, -.10, .03), (1.5, .46, .16, -.12, .04), (3.0, .62, .16, -.12, .04), (3.6, .34, .10, -.08, .0)), 'jade'), bone((1.52, -1.82, -.9), (1.30, -1.10, -4.5), (1, .25, 0)), e)
        # Fenders over the wheels.
        g = move(HUB[0] - .05, HUB[1], HUB[2]) @ spin(-TOE, 'y') @ spin(CAMBER, 'z') @ spin(90, 'y')
        m.put('Cart', ring(RADIUS + .30, .62, .16, 14, 'obsidian', start=radians(62), arc=radians(100)) , g @ move(0, 0, -.10), e)
        m.put('Cart', hull(((0, .20, .16, -.16, .0), (1.6, .13, .12, -.12, .0)), 'frame'), bone((1.5, -1.62, -.95), (2.9, -1.62, -.95), up), e)
        # Two engines in the stern.
        m.put('Cart', nozzle(.46, .55), bone((.72, -1.62, -4.55), (.74, -1.55, -6.0), up), e)
        m.joint('Jet' + ('L' if e else 'R'), ((-.74 if e else .74), -1.6, -5.05), 'Cart')
    m.both('Jet', jet(.26, 1.2), bone((.74, -1.6, -5.05), (.75, -1.55, -6.2), up))
    # The box behind the shield. It starts where the shield ends when that leans back.
    b = bone((0, .55, -3.95), (0, -1.9, -3.35), (0, .2, 1))
    m.put('Cart', hull(((0, .62, .30, -.55, .05), (.45, 1.10, .62, -.80, .10), (1.6, 1.34, .78, -.95, .12), (2.5, 1.30, .70, -.90, .05))), b)
    m.put('Cart', vents(5, .60, .17, light='ink'), b @ move(0, -.55, .80) @ spin(-10, 'x'))
    m.put('Cart', drum(.46, 4.3), move(*AXLE))


def banners(m, o):
    """Two standards on the stern, the flags of a war chariot in armour plate."""
    for e, side in ((False, 'R'), (True, 'L')):
        m.joint('Fin' + side, ((-1.05 if e else 1.05), -.2, -4.1), 'Cart')
        a, b = np.array((1.05, -.2, -4.1)), np.array((2.15, 4.15, -5.1))
        m.put('Fin' + side, wire([a, b], .10, 'gold'), None, e)
        f = bone(b, a, (0, .2, 1)) @ spin(9*o)
        for i, (w, n) in enumerate(((.62, .98), (.56, .92), (.46, 1.05))):
            y = -.10 - i*1.02
            m.put('Fin' + side, hull(((0, w, .05, -.05, .03), (n*.80, w*.92, .05, -.05, .03), (n, w*(.5 if i == 2 else .80), .03, -.03, .0)), 'jade' if i != 1 else 'obsidian', trim='gold'), f @ move(w + .08, y, 0), e)
        m.put('Fin' + side, stack([(.12, .0), (.15, .12), (.01, .55)], 6, 'gold', bevel=.01), f @ spin(-90, 'x'), e)


def boom(m, e, o):
    """A machine arm on the end of the upper stroke: turntable, two beams, a clamp for the sword."""
    side = 'R' if e > 0 else 'L'
    flip = e < 0
    root, elbow, wrist = (2.42, 1.60, -.50), (3.02, 2.42, -1.05), (3.78, 1.62, -.25)
    s = lambda p: np.array(p)*(e, 1, 1)
    m.joint('Arm' + side, s(root)), m.joint('Fore' + side, s(elbow), 'Arm' + side), m.joint('Rail' + side, s(wrist), 'Fore' + side)
    m.put('Arm' + side, drum(.42, .56), move(*root), flip)
    m.put('Arm' + side, hull(((0, .24, .22, -.22, .03), (.5, .30, .26, -.26, .05), (dist(root, elbow), .22, .20, -.20, .03))), bone(root, elbow), flip)
    m.put('Fore' + side, drum(.32, .60), move(*elbow), flip)
    m.put('Fore' + side, hull(((0, .20, .20, -.20, .03), (.45, .30, .28, -.28, .06), (dist(elbow, wrist), .20, .18, -.18, .03)), 'jade'), bone(elbow, wrist), flip)
    m.put('Rail' + side, drum(.26, .54, sides=10), move(*wrist), flip)
    way = (.40, .88, -.18)
    if e > 0:
        sword(m, 'Rail' + side, wrist, way, (.91, -.41, 0), 3.7, .32, o=o)
    else:
        n = Machine()
        sword(n, 'x', wrist, way, (.91, -.41, 0), 3.7, .32, o=o)
        for p in n.nodes['x']:
            m.put('Rail' + side, p.soup, None, True)


def make(o):
    m = Machine()
    m.joint('Iris', (0, 0, .13))
    character(m, o)
    shield(m, o)
    cart(m, o)
    banners(m, o)
    for e in (-1, 1):
        wheel(m, e, o)
        boom(m, e, o)
    return m


if __name__ == '__main__':
    run('chariot', make, strokes=7, hover=0)
