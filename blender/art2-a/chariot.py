"""車: a two-wheeled war chariot whose beams are the seven strokes, and nothing else carries it.

6, the long bar below, is the axle with a wheel at each end. 1, the bar on top, is the shoulder beam that swings
the two blades. 2 and 3 are the flanks and the roof of an open car, 5 its floor, 4 the bench across it: one looks
right through. 7, the upright, is a keel: it rises from the ram in front, runs over the roof and ends far behind
as the tail with the engine; the slit at its top end is all the face there is. From the front all of it falls into the character.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

AXLE = -1.94                    # height of stroke 6 and of the wheels
TOP = 1.92                      # of stroke 1
WHEEL = T(3.14, AXLE, -.10) @ R('y', -18) @ R('z', 11) @ R('y', 90) @ S(1.12, 1.12, 1.)     # +Z of the wheel is outwards
SHOULDER = (2.80, 2.14, -.50)
GRIP = (3.20, 2.14, -.10)
SPREAD = Matrix(((1, .09, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))     # the car is wider at the top


def flank(m, node, left):
    """One wall of the car: white in front, a blue haunch behind. The outline is (z, y)."""
    e = S(-1, 1, 1) if left else I4
    at = e @ SPREAD @ T(1.42)
    b = dict(bevel=.022)
    m.put(node, 'white', keel([(-.06, -1.26), (.62, -1.26), (1.04, -.88), (1.04, 1.02), (.74, 1.32), (-.06, 1.32)], 1.0, .25, **b), at)
    m.put(node, 'dark', keel([(-.5, -.95), (.30, -.95), (.30, 1.0), (-.5, 1.0)], .60, .06, bevel=0), at)
    haunch = [(-.16, -.96), (-.16, 1.26), (-1.40, 1.40), (-3.05, 1.00), (-2.70, .26), (-1.70, -.10), (-1.10, -.96)]
    m.put(node, 'teal', keel(haunch, .86, .24, **b), at)
    skin = at @ T(.43) @ SIDE
    m.put(node, 'white', slab([(-.34, .30), (-.34, .98), (-1.36, 1.10), (-2.36, .84), (-2.20, .50), (-1.50, .14)], .07, .012, 1, cham=.04), skin @ T(0, 0, -.02))
    m.put(node, 'copper', slab([(-1.02, -.62), (-.84, -.62), (-1.20, .02), (-1.38, .02)], .04, .006, 1), skin @ T(.42, .1, -.02))
    m.put(node, 'copper', slab([(-1.02, -.62), (-.94, -.62), (-1.30, .02), (-1.38, .02)], .04, .006, 1), skin @ T(.68, .1, -.02))
    for x, w in ((0, 1), (.42, 0)):         # 01 on the panel, like a decal
        spot = skin @ T(-1.12 - (x if left else .42 - x), .60, .052) @ S(-1 if not left else 1, 1, 1)
        if w:
            m.put(node, 'ink', slab([(-.05, -.20), (.05, -.20), (.05, .20), (-.05, .20), (-.13, .12), (-.05, .12)], .006, 0), spot)
        else:
            for a, b in (((-.15, -.20), (-.05, .20)), ((.05, -.20), (.15, .20)), ((-.05, .11), (.05, .20)), ((-.05, -.20), (.05, -.11))):
                m.put(node, 'ink', slab([(a[0], a[1]), (b[0], a[1]), (b[0], b[1]), (a[0], b[1])], .006, 0), spot)
    louvre(m, node, at @ T(0, -.62, 1.03), .40, .34, 3, .06)
    m.put(node, 'pale', slab([(-.25, -.22), (.25, -.22), (.25, .80), (.12, .94), (-.25, .94)], .05, .008, 1, cham=.03), at @ T(0, 0, 1.025))
    m.put(node, 'copper', slab([(-.25, -.22), (-.15, -.22), (-.15, .10), (-.25, .10)], .02, 0), at @ T(.05, .04, 1.065))
    m.put(node, 'dark', bolt(.055, .04), at @ T(.12, .70, 1.07))


def make():
    m = Model('chariot')
    m.flank = .80
    m.node('Armor')
    m.node('Cart', (0, AXLE, -.10))
    m.node('Iris', (0, .02, 1.23))
    for i, at in enumerate([(0, TOP, 0), (-1.32, 0, 0), (1.32, 0, 0), (0, .02, 0), (0, -.88, 0), (0, AXLE, 0), (0, 0, .5)]):
        m.node(f'Stroke_{i + 1}', at)
    m.node('WheelR', tuple(WHEEL.translation), 'Cart')
    m.node('ArmR', SHOULDER, 'Stroke_1')
    m.node('ForeR', (2.96, 2.14, -.30), 'ArmR')
    m.node('RailR', GRIP, 'ForeR')
    m.node('FinR', (.4, 1.62, -3.6))
    m.node('JetR', (.24, 1.58, -4.42))

    # 1 the shoulder beam: swept back, its ends turned up like the eaves of a roof.
    wing = curve([(.46, TOP, .06), (1.45, TOP, -.08), (2.52, TOP + .20, -.50)], 6)
    limb(m, 'Stroke_1', 'white', wing, (.80, .80, .94, 1.30), (1.20, 1.24, 1.34, 1.42), (.36, .80), .06, .22, (0, 30), (.03, .10), plates=(None, 'pale', None), paints=(None, None, 'teal'), both=True)
    m.put('Stroke_1', 'teal', box(1.1, .56, .96, .03), T(0, TOP, .04))
    m.put('Stroke_1', 'dark', bolt(.055, .05), T(1.62, TOP + .03, .60), both=True)
    # 2, 3 the flanks, and the roof in between.
    flank(m, 'Stroke_2', True)
    flank(m, 'Stroke_3', False)
    limb(m, 'Stroke_3', 'white', [(-1.05, .99, .34), (1.05, .99, .34)], .64, 1.2, (), cham=.18)
    # 4 the bench, 5 the floor.
    limb(m, 'Stroke_4', 'white', [(-1.0, .03, -.35), (1.0, .03, -.35)], .32, .60, (), cham=.10)
    limb(m, 'Stroke_5', 'white', [(-1.0, -.93, .30), (1.0, -.93, .30)], .64, 1.2, (), cham=.18)
    # 6 the axle.
    limb(m, 'Stroke_6', 'white', curve([(.46, AXLE, .04), (1.4, AXLE, .04), (2.48, AXLE, -.06)], 4), (.86, .86, .94, 1.12), (1.40, 1.44, 1.50), (.46,), .07, .24, (0, 0), (.03, .10), plates=(None, 'pale'), both=True)
    m.put('Stroke_6', 'teal', box(1.1, .60, 1.12, .03), T(0, AXLE, .04))
    for y in (-.2, .2):
        m.put('Stroke_6', 'dark', bolt(.055, .05), T(2.28, AXLE + y, .70), both=True)
    # 7 the keel, outlines in (z, y): ram, prow, crest, tail.
    b = dict(bevel=.022)
    m.put('Stroke_7', 'copper', keel([(.72, -2.30), (1.95, -2.30), (3.95, -2.56), (3.50, -2.78), (.72, -2.74)], .60, .16, **b))   # the pole of the chariot, a ram
    m.put('Stroke_7', 'dark', keel([(2.05, -2.27), (2.30, -2.29), (2.30, -2.80), (2.05, -2.80)], .68, .17, bevel=.015))
    m.put('Stroke_7', 'white', keel([(.44, -.66), (1.32, -.66), (1.66, -1.38), (.52, -1.38)], .86, .29, **b))
    m.put('Stroke_7', 'white', keel([(.52, -1.44), (1.70, -1.44), (2.18, -2.23), (.62, -2.23)], .92, .31, **b))
    m.put('Stroke_7', 'white', keel([(.44, -.60), (.40, 1.22), (1.22, 1.22), (1.40, .44), (1.38, -.60)], .84, .27, **b))
    # Its top end: no head, only the end of the stroke, with a slit to see through.
    m.put('Stroke_7', 'white', keel([(.30, 1.28), (1.22, 1.28), (1.26, 1.60), (1.24, 1.98), (-1.10, 1.98), (-1.10, 1.28)], .84, .27, **b))
    m.put('Stroke_7', 'white', keel([(-1.10, 2.16), (1.22, 2.16), (1.02, 2.52), (.62, 2.76), (-.30, 2.76), (-1.10, 2.56)], .84, .25, **b))
    m.put('Stroke_7', 'black', keel([(-.9, 1.9), (1.10, 1.9), (1.10, 2.24), (-.9, 2.24)], .68, .16, bevel=0))
    m.put('Stroke_7', 'mint', box(.40, .06, .06, .01, 1), T(0, 2.07, 1.11))
    m.put('Stroke_7', 'teal', keel([(.52, 2.72), (.40, 2.82), (-.90, 2.70), (-.90, 2.5), (.45, 2.5)], .30, .07, bevel=.015))
    m.put('Stroke_7', 'teal', keel([(-1.19, 1.40), (-1.19, 2.50), (-2.75, 2.16), (-2.75, 1.08), (-2.2, 1.14)], .82, .24, **b))
    m.put('Stroke_7', 'teal', keel([(-2.84, 1.06), (-2.84, 2.14), (-4.20, 2.22), (-4.64, 1.92), (-4.48, 1.22), (-3.3, .98)], .86, .24, **b))
    m.put('Stroke_7', 'white', keel([(-1.4, 2.32), (-1.4, 2.54), (-4.10, 2.42), (-4.50, 2.16), (-2.8, 2.06)], .30, .06, bevel=.015))
    m.put('Stroke_7', 'dark', keel([(.70, -2.4), (1.20, -2.4), (1.20, -.6), (1.0, 1.4), (1.0, 1.75), (.5, 2.1), (-3.2, 1.95), (-3.2, 1.4), (.55, 1.4)], .58, .06, bevel=0))
    m.put('Stroke_7', 'pale', slab([(-.13, .62), (.13, .62), (.17, 1.08), (-.17, 1.08)], .05, .008, 1, cham=.03), T(0, 0, 1.335) @ R('x', -10))
    m.put('Stroke_7', 'teal', slab([(-.16, -2.08), (.16, -2.08), (.20, -1.62), (0, -1.52), (-.20, -1.62)], .07, .01, 1, cham=.03), T(0, 0, 1.99) @ T(0, -1.84, 0) @ R('x', -31) @ T(0, 1.84, 0))

    # The core sits where 4 crosses 7.
    m.put('Armor', 'dark', lathe([(0, 0), (.36, 0), (.36, .10), (.29, .18), (.22, .18), (.20, .08), (0, .08)], 6, .015), T(0, .02, 1.33))
    m.put('Iris', 'mint', ball(.19, 16, .5), T(0, .02, 1.43))
    for y in (.44, -.40):
        m.put('Stroke_7', 'dark', box(.20, .035, .03, .0), T(0, y, 1.385 if y < 0 else 1.395))

    # Wheels: a low tyre around a deep dish.
    m.put('Cart', 'gun', rod((2.2, AXLE, -.05), tuple(WHEEL.translation), .38), both=True)
    tyre = [(1.46, -.38), (1.58, -.44), (1.68, -.38), (1.74, -.24), (1.74, -.04), (1.70, -.02), (1.70, .02), (1.74, .04), (1.74, .24), (1.68, .38), (1.58, .44), (1.46, .38), (1.56, .25), (1.56, -.25), (1.46, -.38)]
    m.put('WheelR', 'rubber', lathe(tyre, 60), WHEEL, both=True)
    m.put('WheelR', 'white', lathe([(1.20, .08), (1.26, .34), (1.33, .48), (1.48, .48), (1.51, .38), (1.42, .30), (1.36, .05), (1.44, -.36), (1.34, -.36), (1.20, .08)], 60), WHEEL, both=True)
    m.put('WheelR', 'copper', lathe([(1.34, .47), (1.355, .505), (1.40, .505), (1.415, .47), (1.34, .47)], 60), WHEEL, both=True)
    for i in range(6):       # blades of a turbine
        spoke = slab([(.28, -.26), (.70, -.40), (1.28, -.24), (1.28, .34), (.70, .12), (.28, .18)], .22, .022, cham=.08)
        m.put('WheelR', 'teal', spoke, WHEEL @ R('z', 60*i + 18) @ T(0, 0, .12) @ R('x', 12), both=True)
    m.put('WheelR', 'white', lathe([(0, .0), (.50, .0), (.50, .40), (.38, .56), (0, .56)], 6, .03), WHEEL, both=True)
    m.put('WheelR', 'copper', lathe([(0, .5), (.22, .5), (.22, .66), (.12, .80), (0, .80)], 6, .02), WHEEL, both=True)
    for i in range(26):
        for s in (-1, 1):
            lug = box(.30, .26, .06, .012, 1)
            m.put('WheelR', 'rubber', lug, WHEEL @ R('z', 360/26*i + 3.5*s) @ T(1.735, 0, .215*s) @ R('x', 24*s) @ R('y', 90), both=True)

    # Shoulders and blades: the flat of the blade is seen from the front.
    turn = T(*SHOULDER) @ R('y', 45)
    m.put('ArmR', 'dark', lathe([(0, -.40), (.36, -.40), (.36, .16), (0, .16)], 20, .03), turn, both=True)
    m.put('ArmR', 'teal', lathe([(0, .08), (.46, .08), (.46, .26), (.36, .38), (0, .38)], 6, .03), turn, both=True)
    m.put('ArmR', 'copper', lathe([(0, .36), (.18, .36), (.18, .43), (.12, .47), (0, .47)], 6, .015), turn, both=True)
    m.put('ForeR', 'gun', rod((2.86, 2.14, -.42), GRIP, .22), both=True)
    blade = T(*GRIP) @ R('z', -30) @ R('x', 14) @ R('y', -14)
    m.put('RailR', 'dark', rod((0, -.85, 0), (0, .5, 0), .16), blade, both=True)
    for i in range(3):
        m.put('RailR', 'gun', rod((0, -.62 + .2*i, 0), (0, -.52 + .2*i, 0), .19, n=12), blade, both=True)
    m.put('RailR', 'copper', slab([(-.26, -1.12), (.26, -1.12), (.20, -.80), (-.20, -.80)], .36, .02, cham=.09, back=.09), blade @ T(0, 0, -.18), both=True)
    m.put('RailR', 'teal', slab([(-.66, .30), (-.18, .10), (.52, .06), (1.05, .42), (.80, .74), (-.52, .80)], .56, .022, cham=.17, back=.17), blade @ T(0, 0, -.28), both=True)
    m.put('RailR', 'dark', slab([(-.36, .6), (.6, .6), (.6, 3.4), (-.36, 2.8)], .10, .01, 1), blade @ T(0, 0, -.05), both=True)
    m.put('RailR', 'white', slab([(-.50, .82), (.16, .78), (.16, 1.74), (-.50, 1.66)], .40, .022, cham=.13, back=.13), blade @ T(0, 0, -.20), both=True)
    m.put('RailR', 'white', slab([(-.48, 1.73), (.16, 1.81), (.16, 3.62), (-.48, 2.90)], .36, .022, cham=.12, back=.12), blade @ T(0, 0, -.18), both=True)
    m.put('RailR', 'steel', slab([(.21, .74), (.78, .70), (.82, 4.24), (.21, 3.60)], .22, .012, cham=.09, back=.09), blade @ T(0, 0, -.11), both=True)
    m.put('RailR', 'mint', slab([(.76, .84), (.86, .84), (.90, 4.30), (.79, 4.16)], .07, .01), blade @ T(0, 0, -.035), both=True)

    # The engine at the end of the keel.
    m.put('FinR', 'white', slab([(-.1, -.40), (1.10, .10), (1.95, -.65), (1.65, .42), (.9, .66), (-.1, .40)], .20, .02, cham=.07, back=.07),
          T(.36, 1.66, -3.80) @ R('z', 14) @ R('x', -78), both=True)
    m.put('Cart', 'gun', lathe([(0, .1), (.24, .1), (.33, 0), (.33, .5), (.2, .5), (0, .5)], 20), T(.0, 1.58, -4.40) @ R('y', 180))
    m.put('JetR', 'mint', lathe([(0, 0), (.14, 0), (.14, .1), (0, .5)], 10), T(.0, 1.58, -4.52) @ R('y', 180), both=True)
    return m


if __name__ == '__main__':
    run(make, 'chariot', span=11.4, centre=(0, .1, -.4), views=((0, 8), (38, 14), (0, 43), (90, 4)))
