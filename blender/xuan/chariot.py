"""車, the duellist: the character is the pale front armour of a hovering swordsman."""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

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


def torso(m, o):
    m.put('Armor', hull(((0, .50, .0, -.95, .02), (.35, 1.28, .10, -1.10, .10), (.95, 1.36, .14, -1.08, .14), (1.75, .98, .08, -.92, .12), (2.45, .46, -.05, -.70, .05)), trim=None), move(0, 1.62, -.30))
    m.both('Armor', hull(((0, .14, .20, -.55, .06), (.35, .30, .30, -.64, .10), (1.25, .25, .26, -.55, .08), (1.8, .06, .12, -.30, .02)), 'jade'), bone((1.44, 1.18, -.46), (1.04, -.74, -.42)))
    m.both('Armor', hull(((0, .16, .14, -.30, .06), (.62, .25, .22, -.38, .08), (1.0, .05, .06, -.10, .0))), bone((.28, 1.66, -.36), (1.10, 2.10, -.64)))
    m.both('Armor', ticks(4, .10), bone((1.17, .95, -.06), (1.20, .2, -.06)))
    for y, w in ((-.88, .40), (-1.08, .36), (-1.28, .39)):
        m.put('Armor', hull(((0, w, .18, -.36, .05), (.15, w, .18, -.36, .05)), 'frame', 'frame', trim='gold', bevel=.012), move(0, y + .09, -.50))
    m.put('Armor', hull(((0, .50, .22, -.46, .08), (.35, .70, .28, -.52, .12), (.95, .18, .22, -.28, .08))), move(0, -1.36, -.52))
    for e in (False, True):
        piston(m, 'Armor', (.46, -.58, -.66), (.58, -1.50, -.62), .05, e)
    # The reactor sits behind the crossing of the strokes and shows in the openings of 日.
    m.put('Armor', ring(.64, .16, .14, 28), move(0, 0, .17))
    iris(m, 'Iris', (0, 0, .13), .56, 8, 1.1, o)
    m.put('Armor', hull(((0, .50, .2, -.42, .0), (.5, .78, .2, -.62, .06), (1.35, .52, .2, -.50, .04), (1.7, .2, .1, -.2, 0))), move(0, 1.55, -1.32))
    m.put('Armor', vents(5, .44, .13, light='ink'), move(0, 1.10, -2.00) @ spin(180, 'y'))
    a, b = (.44, .50, -1.62), (.66, -.50, -2.20)
    m.both('Armor', hull(((0, .17, .17, -.17, 0), (.45, .25, .25, -.25, 0), (.80, .29, .29, -.29, 0))), bone(a, b))
    m.both('Armor', nozzle(.27, .26), bone(a, b) @ move(0, -.74, 0))
    m.joint('JetR', (.72, -.42, -2.10)), m.joint('JetL', (-.72, -.42, -2.10))
    m.both('Jet', jet(.19, .95), bone(a, b) @ move(0, -.86, 0))


def head(m):
    """A general's pointed helm with neck guards, high enough to stand above the tip of stroke 7."""
    turn = move(0, 2.50, .02) @ spin(8, 'y') @ np.diag((1.30, 1.30, 1.30, 1))
    m.put('Armor', hull(((-.14, .15, .12, -.18, .04), (.50, .20, .14, -.24, .04)), 'frame', 'frame', trim='gold'), turn)
    m.put('Head', hull(((-.44, .12, .16, -.30, .05), (-.36, .24, .28, -.38, .08), (-.22, .30, .35, -.38, .10), (-.10, .25, .33, -.28, .11), (.07, .11, .27, -.10, .10)), trim='gold', bevel=.018), turn)
    m.put('Head', stack([(.33, .0), (.36, .03), (.35, .09), (.24, .13)], 8, 'obsidian', edge='gold', stretch=(1, 1.1), bevel=.016), turn @ move(0, .27, -.03) @ spin(-90, 'x'))
    m.put('Head', stack([(.20, .0), (.13, .16), (.045, .30), (.012, .62)], 8, 'obsidian', edge='gold', bevel=.010), turn @ move(0, .38, -.05) @ spin(-96, 'x'))
    band = [[(x, y, .43 - abs(x)*.62) for y in (.13, .22)] + [(x, y, .30 - abs(x)*.55) for y in (.22, .13)] for x in (-.29, 0, .29)]
    m.put('Head', loft(Soup(), band, 'ink', 0), turn)
    for e in (False, True):
        m.put('Head', hull(((0, .22, .05, -.04, .01), (.24, .27, .05, -.04, .02), (.44, .12, .03, -.03, 0)), 'jade', trim='gold', bevel=.016), turn @ move(.36, .22, -.14) @ spin(16) @ spin(62, 'y'), e)


def blades(m, o):
    """Six brush strokes behind the shoulders. Folded they trail, unfolded they stand open."""
    plan = (((.42, 1.35, -1.50), 58, 24, -.80, 20, 3.3, .32), ((.62, 1.00, -1.56), 20, 34, -1.10, 18, 3.5, .34), ((.58, .45, -1.56), -42, -26, -1.10, 32, 3.2, .30))
    for i, (root, angle, bend, back, more, length, w) in enumerate(plan):
        def path(t):
            q = radians(angle - bend/2 + bend*t)
            return np.array((cos(q), sin(q), back*.30))*length*t
        n = np.array((-sin(radians(angle)), cos(radians(angle)), 0))
        s = leaf(path, prof((0, .07), (.16, w), (.55, w*.82), (1, .006)), prof((0, .06), (.2, .09), (1, .008)), n, ('obsidian', 'obsidian', 'obsidian', 'obsidian'), stations=12, ridge=.25, bevel=.026)
        m.both('Fin', s, move(*root) @ spin(more*o))
        m.both('Fin', stack([(.13, -.12), (.18, -.08), (.18, .08), (.10, .12)], 10, 'frame', edge='gold'), move(*root))


def arm(m, e, shoulder, elbow, wrist, along, o):
    side = 'R' if e > 0 else 'L'
    m.joint('Arm' + side, shoulder), m.joint('Fore' + side, elbow, 'Arm' + side)
    m.joint('Pad' + side, shoulder)         # follows the arm only a part of the way
    sh = np.array(shoulder)
    pauldron(m, 'Pad' + side, sh + (-.42*e, .14, 0), sh + (.98*e, .62, -.30), 1., o)
    upper_arm(m, 'Arm' + side, shoulder, elbow)
    forearm(m, 'Fore' + side, elbow, wrist, 1.08, o, front='obsidian')
    grip = hand(m, 'Fore' + side, wrist, along, 1.28)
    m.joint('Rail' + side, grip, 'Fore' + side)
    return grip


def leg(m, e, hip, knee, ankle, toe, o):
    side = 'R' if e > 0 else 'L'
    m.joint('Leg' + side, hip), m.joint('Shin' + side, knee, 'Leg' + side)
    thigh(m, 'Leg' + side, hip, knee, 1.22)
    shin(m, 'Shin' + side, knee, ankle, 1.10, o)
    f, n = bone(knee, ankle), dist(knee, ankle)
    for x in (.24, -.24):
        m.put('Shin' + side, wire([(x*1.05, -.10, .30), (x*1.18, -n*.40, .43), (x*.75, -n + .02, .28)], .055, 'gold'), f @ move(np.sign(x)*.17*o, 0, .02*o))
    foot(m, 'Shin' + side, ankle, toe, 1.42)
    m.put('Shin' + side, stack([(.33, -.09), (.40, -.05), (.40, .05), (.33, .09)], 9, 'gold', edge='gold', stretch=(1, 1.05), bevel=.014), f @ move(0, -n + .10, -.02) @ spin(90, 'x'))
    m.joint('JetShin' + side, (f @ (0, -.80, -.56, 1))[:3], 'Shin' + side)
    m.put('JetShin' + side, jet(.13, .55), f @ move(0, -.80, -.56) @ spin(22, 'x'))


def make(o):
    m = Machine()
    m.joint('Iris', (0, 0, .13)), m.joint('Head', (0, 2.42, -.1))
    m.joint('FinR', (.55, .95, -1.5)), m.joint('FinL', (-.55, .95, -1.5))
    character(m, o)
    torso(m, o)
    head(m)
    blades(m, o)
    # The hip plates hang from the base stroke and move with it.
    for e in (False, True):
        for a, b, w, fin in (((.62, -1.62, -.16), (.80, -2.40, .04), .24, 'obsidian'), ((1.66, -1.56, -.44), (2.42, -2.50, -.74), .32, 'jade')):
            n = dist(a, b)
            m.put('Stroke_6', hull(((0, w*.9, .12, -.12, .03), (n*.45, w, .14, -.14, .04), (n, .04, .04, -.05, 0)), fin), move(0, -.24*o, .10*o) @ bone(a, b), e)
    # On guard: one sword low in front, the other raised behind the shoulder. Both beside the character.
    grip = arm(m, -1, (-2.02, 1.18, -.62), (-2.80, .24, -.46), (-3.12, -.74, .30), (-.08, -.32, .24), o)
    sword(m, 'RailL', grip, (-.36, -.72, .59), (.89, -.45, 0), 3.7, .30, o=o)
    grip = arm(m, 1, (2.02, 1.22, -.66), (3.02, .56, -.42), (3.52, 1.60, -.16), (.05, .36, .14), o)
    sword(m, 'RailR', grip, (.36, .82, -.44), (.92, -.40, 0), 3.7, .30, o=o)
    leg(m, -1, (-.74, -1.45, -.50), (-1.42, -2.86, .22), (-1.72, -4.36, -.30), (-1.98, -4.94, .62), o)
    leg(m, 1, (.74, -1.45, -.60), (1.46, -2.90, -.40), (2.02, -4.24, -1.16), (2.36, -4.92, -.86), o)
    return m


run('chariot', make, strokes=7)
