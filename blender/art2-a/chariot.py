"""車: a two-wheeled war chariot whose beams are the seven strokes, and nothing else carries it.

6, the long bar below, is the axle with a wheel at each end. 1, the bar on top, is the shoulder beam that swings
the two blades. 2 and 3 are the flanks and the roof of an open car, 5 its floor, 4 the bench across it: one looks
right through. 7, the upright, is a keel: it rises from the ram in front, runs over the roof and ends far behind
as the tail with the engine. From the front all of it falls into the character.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

AXLE = -1.80                    # height of stroke 6 and of the wheels
WHEEL = T(3.02, AXLE, -.10) @ R('y', -18) @ R('z', 7) @ R('y', 90)     # +Z of the wheel is outwards
SHOULDER = (2.80, 2.02, -.50)
GRIP = (3.20, 2.02, -.10)
SPREAD = Matrix(((1, .09, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))     # the car is wider at the top


def flank(m, node, left):
    """One wall of the car: white in front, a blue haunch behind. The outline is (z, y)."""
    e = S(-1, 1, 1) if left else I4
    at = e @ SPREAD @ T(1.32)
    b = dict(bevel=.022)
    m.put(node, 'white', keel([(-.06, -.30), (.88, -.30), (.88, .84), (.60, 1.16), (-.06, 1.16)], .82, .22, **b), at)
    m.put(node, 'white', keel([(-.06, -1.14), (.42, -1.14), (.80, -.84), (.86, -.38), (-.06, -.38)], .78, .21, **b), at)
    m.put(node, 'dark', keel([(-.5, -.95), (.40, -.95), (.62, -.6), (.62, .9), (-.5, .9)], .48, .06, bevel=0), at)
    haunch = [(-.16, -.96), (-.16, 1.16), (-1.40, 1.30), (-2.75, .92), (-2.45, .26), (-1.60, -.10), (-1.10, -.96)]
    m.put(node, 'blue', keel(haunch, .76, .22, **b), at)
    skin = at @ T(.38) @ SIDE
    m.put(node, 'white', slab([(-.34, .30), (-.34, .98), (-1.36, 1.10), (-2.36, .84), (-2.20, .50), (-1.50, .14)], .07, .012, 1, cham=.04), skin @ T(0, 0, -.02))
    m.put(node, 'yellow', slab([(-1.02, -.62), (-.84, -.62), (-1.20, .02), (-1.38, .02)], .04, .006, 1), skin @ T(.42, .1, -.02))
    m.put(node, 'yellow', slab([(-1.02, -.62), (-.94, -.62), (-1.30, .02), (-1.38, .02)], .04, .006, 1), skin @ T(.68, .1, -.02))
    for x, w in ((0, 1), (.42, 0)):         # 01 on the panel, like a decal
        spot = skin @ T(-1.12 - (x if left else .42 - x), .60, .052) @ S(-1 if not left else 1, 1, 1)
        if w:
            m.put(node, 'navy', slab([(-.05, -.20), (.05, -.20), (.05, .20), (-.05, .20), (-.13, .12), (-.05, .12)], .006, 0), spot)
        else:
            for a, b in (((-.15, -.20), (-.05, .20)), ((.05, -.20), (.15, .20)), ((-.05, .11), (.05, .20)), ((-.05, -.20), (.05, -.11))):
                m.put(node, 'navy', slab([(a[0], a[1]), (b[0], a[1]), (b[0], b[1]), (a[0], b[1])], .006, 0), spot)
    louvre(m, node, at @ T(0, -.76, .81) @ R('x', 8), .34, .44, 3, .06)
    m.put(node, 'pale', slab([(-.20, -.02), (.20, -.02), (.20, .50), (.10, .60), (-.20, .60)], .05, .008, 1, cham=.03), at @ T(0, 0, .865))
    m.put(node, 'yellow', slab([(-.20, -.02), (-.12, -.02), (-.12, .16), (-.20, .16)], .02, 0), at @ T(.04, .02, .905))
    for y in (.76, -.17):
        m.put(node, 'dark', bolt(.055, .04), at @ T(.0, y, .87 if y < 0 else .885))


def make():
    m = Model('chariot')
    m.flank = .80
    m.node('Armor')
    m.node('Cart', (0, AXLE, -.10))
    m.node('Iris', (0, .02, 1.12))
    for i, at in enumerate([(0, 1.80, 0), (-1.32, 0, 0), (1.32, 0, 0), (0, .02, 0), (0, -.88, 0), (0, AXLE, 0), (0, 0, .5)]):
        m.node(f'Stroke_{i + 1}', at)
    m.node('WheelR', tuple(WHEEL.translation), 'Cart')
    m.node('ArmR', SHOULDER, 'Stroke_1')
    m.node('ForeR', (2.96, 2.02, -.30), 'ArmR')
    m.node('RailR', GRIP, 'ForeR')
    m.node('FinR', (.4, 1.62, -2.75))
    m.node('JetR', (.24, 1.58, -3.52))

    # 1 the shoulder beam: swept back, its ends turned up like the eaves of a roof.
    wing = curve([(.46, 1.80, .06), (1.45, 1.80, -.08), (2.52, 2.00, -.50)], 6)
    limb(m, 'Stroke_1', 'white', wing, (.80, .80, .94, 1.30), (1.20, 1.24, 1.34, 1.42), (.36, .80), .06, .22, (0, 30), (.03, .10), plates=(None, 'pale', None), paints=(None, None, 'blue'), both=True)
    m.put('Stroke_1', 'blue', box(1.1, .56, .96, .03), T(0, 1.80, .04))
    m.put('Stroke_1', 'dark', bolt(.055, .05), T(1.62, 1.83, .60), both=True)
    # 2, 3 the flanks, and the roof in between.
    flank(m, 'Stroke_2', True)
    flank(m, 'Stroke_3', False)
    limb(m, 'Stroke_3', 'white', [(-1.02, .92, .22), (1.02, .92, .22)], .58, 1.1, (), cham=.17)
    # 4 the bench, 5 the floor.
    limb(m, 'Stroke_4', 'white', [(-1.0, .02, .12), (1.0, .02, .12)], .46, .84, (), cham=.14)
    limb(m, 'Stroke_5', 'white', [(-.96, -.88, .20), (.96, -.88, .20)], .58, 1.1, (), cham=.17)
    # 6 the axle.
    limb(m, 'Stroke_6', 'white', curve([(.46, AXLE, .04), (1.4, AXLE, .04), (2.36, AXLE, -.06)], 4), (.86, .86, .94, 1.12), (1.40, 1.44, 1.50), (.46,), .07, .24, (0, 0), (.03, .10), plates=(None, 'pale'), both=True)
    m.put('Stroke_6', 'blue', box(1.1, .60, 1.12, .03), T(0, AXLE, .04))
    for y in (-.2, .2):
        m.put('Stroke_6', 'dark', bolt(.055, .05), T(2.16, AXLE + y, .665), both=True)
    # 7 the keel, outlines in (z, y): ram, prow, crest, tail.
    b = dict(bevel=.022)
    m.put('Stroke_7', 'yellow', keel([(.72, -2.15), (1.70, -2.15), (2.66, -2.58), (.72, -2.52)], .72, .17, **b))
    m.put('Stroke_7', 'white', keel([(.44, -.66), (1.30, -.66), (1.62, -1.32), (.52, -1.32)], .86, .29, **b))
    m.put('Stroke_7', 'white', keel([(.52, -1.38), (1.66, -1.38), (2.06, -2.08), (.62, -2.08)], .92, .31, **b))
    m.put('Stroke_7', 'white', keel([(.44, -.56), (.40, 1.20), (1.08, 1.20), (1.30, .44), (1.28, -.56)], .84, .27, **b))
    m.put('Stroke_7', 'white', keel([(.30, 1.66), (.90, 1.66), (1.30, 1.92), (.74, 2.52), (-.16, 2.70), (-1.10, 2.46), (-1.10, 1.66)], .86, .28, **b))   # the crest
    m.put('Stroke_7', 'white', keel([(.30, 1.28), (1.16, 1.28), (1.08, 1.54), (-.6, 1.54), (-.6, 1.28)], .80, .10, **b))            # the chin
    m.put('Stroke_7', 'blue', keel([(-1.19, 1.46), (-1.19, 2.42), (-2.30, 2.14), (-2.30, 1.14), (-1.9, 1.20)], .82, .24, **b))
    m.put('Stroke_7', 'blue', keel([(-2.38, 1.12), (-2.38, 2.12), (-3.36, 2.20), (-3.74, 1.92), (-3.60, 1.22), (-2.74, 1.02)], .86, .24, **b))
    m.put('Stroke_7', 'white', keel([(-1.4, 2.26), (-1.4, 2.46), (-3.30, 2.40), (-3.60, 2.16), (-2.34, 2.06)], .30, .06, bevel=.015))
    m.put('Stroke_7', 'dark', keel([(.70, -2.3), (1.10, -2.3), (1.12, -.6), (.92, 1.4), (.92, 1.75), (.5, 2.1), (-2.6, 1.95), (-2.6, 1.4), (.55, 1.4)], .58, .06, bevel=0))
    m.put('Stroke_7', 'pale', slab([(-.13, .62), (.13, .62), (.17, 1.08), (-.17, 1.08)], .05, .008, 1, cham=.03), T(0, 0, 1.215) @ R('x', -9))
    m.put('Stroke_7', 'blue', slab([(-.16, -1.94), (.16, -1.94), (.20, -1.50), (0, -1.40), (-.20, -1.50)], .07, .01, 1, cham=.03), T(0, 0, 1.90) @ T(0, -1.7, 0) @ R('x', -30) @ T(0, 1.7, 0))
    m.put('Stroke_7', 'blue', keel([(.62, 2.50), (.20, 2.72), (-.90, 2.60), (-.90, 2.40), (.55, 2.34)], .30, .07, bevel=.015))
    # The eyes under the crest.
    m.put('Stroke_7', 'black', box(.66, .20, .5, .03), T(0, 1.65, .80))
    m.put('Stroke_7', 'cyan', slab([(.05, -.045), (.30, .015), (.31, .085), (.05, .015)], .05, .006, 1), T(0, 1.63, 1.03), both=True)

    # The core sits where 4 crosses 7.
    m.put('Armor', 'dark', lathe([(0, 0), (.36, 0), (.36, .10), (.29, .18), (.22, .18), (.20, .08), (0, .08)], 6, .015), T(0, .02, 1.22))
    m.put('Iris', 'cyan', ball(.19, 16, .5), T(0, .02, 1.32))
    for y in (.44, -.40):
        m.put('Stroke_7', 'dark', box(.20, .035, .03, .0), T(0, y, 1.285 if y < 0 else 1.29))

    # Wheels: a low tyre around a deep dish.
    m.put('Cart', 'gun', rod((2.2, AXLE, -.05), tuple(WHEEL.translation), .38), both=True)
    tyre = [(1.46, -.38), (1.58, -.44), (1.68, -.38), (1.74, -.24), (1.74, -.04), (1.70, -.02), (1.70, .02), (1.74, .04), (1.74, .24), (1.68, .38), (1.58, .44), (1.46, .38), (1.56, .25), (1.56, -.25), (1.46, -.38)]
    m.put('WheelR', 'rubber', lathe(tyre, 60), WHEEL, both=True)
    m.put('WheelR', 'white', lathe([(1.20, .08), (1.26, .34), (1.33, .48), (1.48, .48), (1.51, .38), (1.42, .30), (1.36, .05), (1.44, -.36), (1.34, -.36), (1.20, .08)], 60), WHEEL, both=True)
    m.put('WheelR', 'yellow', lathe([(1.34, .47), (1.355, .505), (1.40, .505), (1.415, .47), (1.34, .47)], 60), WHEEL, both=True)
    for i in range(6):       # blades of a turbine
        spoke = slab([(.28, -.26), (.70, -.40), (1.28, -.24), (1.28, .34), (.70, .12), (.28, .18)], .22, .022, cham=.08)
        m.put('WheelR', 'blue', spoke, WHEEL @ R('z', 60*i + 18) @ T(0, 0, .12) @ R('x', 12), both=True)
    m.put('WheelR', 'white', lathe([(0, .0), (.50, .0), (.50, .40), (.38, .56), (0, .56)], 6, .03), WHEEL, both=True)
    m.put('WheelR', 'yellow', lathe([(0, .5), (.22, .5), (.22, .66), (.12, .80), (0, .80)], 6, .02), WHEEL, both=True)
    for i in range(26):
        for s in (-1, 1):
            lug = box(.30, .26, .06, .012, 1)
            m.put('WheelR', 'rubber', lug, WHEEL @ R('z', 360/26*i + 3.5*s) @ T(1.735, 0, .215*s) @ R('x', 24*s) @ R('y', 90), both=True)

    # Shoulders and blades: the flat of the blade is seen from the front.
    turn = T(*SHOULDER) @ R('y', 45)
    m.put('ArmR', 'dark', lathe([(0, -.40), (.36, -.40), (.36, .16), (0, .16)], 20, .03), turn, both=True)
    m.put('ArmR', 'blue', lathe([(0, .08), (.46, .08), (.46, .26), (.36, .38), (0, .38)], 6, .03), turn, both=True)
    m.put('ArmR', 'yellow', lathe([(0, .36), (.18, .36), (.18, .43), (.12, .47), (0, .47)], 6, .015), turn, both=True)
    m.put('ForeR', 'gun', rod((2.86, 2.02, -.42), GRIP, .22), both=True)
    blade = T(*GRIP) @ R('z', -30) @ R('x', 14) @ R('y', -14)
    m.put('RailR', 'dark', rod((0, -.85, 0), (0, .5, 0), .16), blade, both=True)
    for i in range(3):
        m.put('RailR', 'gun', rod((0, -.62 + .2*i, 0), (0, -.52 + .2*i, 0), .19, n=12), blade, both=True)
    m.put('RailR', 'yellow', slab([(-.26, -1.12), (.26, -1.12), (.20, -.80), (-.20, -.80)], .36, .02, cham=.09, back=.09), blade @ T(0, 0, -.18), both=True)
    m.put('RailR', 'blue', slab([(-.66, .30), (-.18, .10), (.52, .06), (1.05, .42), (.80, .74), (-.52, .80)], .56, .022, cham=.17, back=.17), blade @ T(0, 0, -.28), both=True)
    m.put('RailR', 'dark', slab([(-.36, .6), (.6, .6), (.6, 3.4), (-.36, 2.8)], .10, .01, 1), blade @ T(0, 0, -.05), both=True)
    m.put('RailR', 'white', slab([(-.50, .82), (.16, .78), (.16, 1.74), (-.50, 1.66)], .40, .022, cham=.13, back=.13), blade @ T(0, 0, -.20), both=True)
    m.put('RailR', 'white', slab([(-.48, 1.73), (.16, 1.81), (.16, 3.62), (-.48, 2.90)], .36, .022, cham=.12, back=.12), blade @ T(0, 0, -.18), both=True)
    m.put('RailR', 'steel', slab([(.21, .74), (.78, .70), (.82, 4.24), (.21, 3.60)], .22, .012, cham=.09, back=.09), blade @ T(0, 0, -.11), both=True)
    m.put('RailR', 'cyan', slab([(.76, .84), (.86, .84), (.90, 4.30), (.79, 4.16)], .07, .01), blade @ T(0, 0, -.035), both=True)

    # The engine at the end of the keel.
    m.put('FinR', 'white', slab([(-.1, -.40), (1.10, .10), (1.95, -.65), (1.65, .42), (.9, .66), (-.1, .40)], .20, .02, cham=.07, back=.07),
          T(.36, 1.66, -2.95) @ R('z', 14) @ R('x', -78), both=True)
    m.put('Cart', 'gun', lathe([(0, .1), (.24, .1), (.33, 0), (.33, .5), (.2, .5), (0, .5)], 20), T(.0, 1.58, -3.5) @ R('y', 180))
    m.put('JetR', 'cyan', lathe([(0, 0), (.14, 0), (.14, .1), (0, .5)], 10), T(.0, 1.58, -3.62) @ R('y', 180), both=True)
    return m


if __name__ == '__main__':
    run(make, 'chariot', span=10.6, centre=(0, .1, -.4), views=((0, 8), (38, 14), (0, 43), (90, 4)))
