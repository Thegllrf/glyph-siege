"""字骨變形 馬: a war horse in full gallop to the left, seen by the player from its side. The character is the horse.

1 is the long face and under it the breast, in one line, 5 the neck beside it, 2 to 4 three level bars from the face
through the neck to the tips of the mane, 6 the trunk, the croup and the tail with its hook, 7 to 10 the four legs. The
gun hangs outside, behind the croup, where it crosses none of them.

    $S/blender-slots.sh blender/bone/build.sh horse.py [馬] [draft]
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

# The character stands on a plane that runs back to the right, where the horse comes from, and leans back a little for
# the camera above. u and v are the character, lift goes out of the plane to the player.
RUN = np.array((1., -.12, -.32))
RISE = np.array((0, 1., -.24))
OUT = unit(np.cross(RUN, RISE))
UP = unit((.22, .52, 1.))           # what the bars look at: between the two cameras
AHEAD = unit((-1, 0, .32))          # the way of the horse
ACROSS = unit((.32, 0, 1.))         # its left side, turned to the player
FLOOR = -2.85
FACE, NECK, END, TAIL = -1.22, .06, 1.62, 1.86      # u of the two uprights, where the bars end, the tail
BARS, HULL = (2.06, 1.32, .58), -.36                # v of the three bars and of the trunk
HINGE = (.20, -.52, -.40)           # about it the body rocks, with the four hips around


def on(u, v, lift=0.):
    return RUN*u + RISE*v + np.array((0, 0, lift))


def foot(u, near, high=0.):
    """A place on the ground."""
    v = FLOOR + high - RUN[1]*u
    return on(u, v, near + .24*(v + 1.))


def path(*points):
    return [tuple(on(*p)) for p in points]


def folded(rows):
    """A closed section from the ridge once around: (across, out, paint)."""
    return np.array([r[:2] for r in rows]), [r[2] for r in rows], [True]*len(rows), [i for i, r in enumerate(rows) if r[1] > .2]


def shank():
    """A limb that can be seen from all sides: two faces to the player, two saturated flanks, a dark back with a lit slot."""
    half = [(.84, .28, CUT), (1., .12, SECOND), (.88, -.55, CUT), (.76, -.68, FLANK), (.045, -1., LIGHT)]
    return folded([(.10, .62, LACQUER)] + half + [(-.045, -1., FLANK), (-.76, -.68, CUT), (-.88, -.55, SECOND), (-1., .12, CUT), (-.84, .28, LACQUER)])


def armour():
    """Two layers like tier(), but with the flanks and the back of a limb."""
    half = [(.62, .42, CUT), (.67, .34, FLANK), (.68, .14, LIGHT), (.74, .18, SECOND), (.95, .06, CUT), (1., -.04, SECOND), (.88, -.55, CUT), (.76, -.68, FLANK), (.045, -1., LIGHT)]
    mirrored = [(-half[i][0], half[i][1], half[i - 1][2] if i else LACQUER) for i in range(len(half) - 1, -1, -1)]
    return folded([(.08, .66, LACQUER)] + half + mirrored)


def barrel():
    """The trunk: three facets to the player, a back that looks to the sky."""
    return folded([(-.30, .64, LACQUER), (.40, .56, LACQUER), (.86, .20, CUT), (.98, .02, FLANK), (.80, -.50, CUT), (.70, -.60, STEEL), (-.62, -.80, FLANK), (-.86, -.56, SECOND), (-1., .02, CUT), (-.88, .20, LACQUER)])


def skull():
    """A horse's head across: a narrow forehead, long cheeks, a slim jaw."""
    half = [(.30, 1., CUT), (.42, .90, LACQUER), (1., .10, CUT), (.98, -.02, LACQUER), (.60, -.86, FLANK)]
    return folded(half + [(.36, -1., STEEL), (-.36, -1., FLANK), (-.60, -.86, LACQUER), (-.98, -.02, CUT), (-1., .10, LACQUER), (-.42, .90, CUT), (-.30, 1., SECOND)])


def lock_():
    """A lock of the mane: two faces and a thin polished edge below."""
    return folded([(-.20, .62, LACQUER), (.88, .14, CUT), (1., -.06, FLANK), (.60, -.46, FLANK), (-.70, -.46, CUT), (-.92, -.02, CUT), (-.84, .16, LACQUER)])


def bar():
    """A level stroke: one broad bright face, an edge above for the light, a dark one below."""
    return folded([(-.62, .58, LACQUER), (.62, .58, CUT), (.80, .40, FLANK), (1., -.10, FLANK), (.80, -.70, STEEL), (-.80, -.70, FLANK), (-1., -.10, SECOND), (-.80, .40, CUT)])


def gatling(m, pivot, way, k=.66):
    """Four barrels in a jacket of lacquer, a blade below them."""
    side = unit(np.cross((0, 1, 0), way))
    up = np.cross(way, side)
    frame = place(pivot, x=side, y=up, z=way, scale=k)
    r = m.node('RailL', pivot, 'ForeL')
    r.merge(turn([(.02, -.62), (.16, -.62), (.24, -.50), (.27, -.10), (.27, .40), (.22, .46), (.22, .52), (.25, .56), (.25, .66), (.16, .70), (.02, .70)],
                 [STEEL, CUT, STEEL, STEEL, CUT, LIGHT, CUT, STEEL, CUT, STEEL, STEEL], [True]*11, 16, PART), frame)
    for e in (-1, 1):
        for f in (-1, 1):
            r.merge(turn([(.02, .60), (.066, .60), (.066, 1.50), (.050, 1.54), (.050, 1.76), (.085, 1.80), (.085, 2.0), (.040, 2.0), (.035, 1.86), (.02, 1.86)],
                         [STEEL, STEEL, CUT, STEEL, CUT, STEEL, CUT, LIGHT, LIGHT, LIGHT], [True]*10, 10, PART), frame @ place((.115*e, .115*f, 0)))
    r.merge(turn([(.10, 1.44), (.24, 1.44), (.24, 1.58), (.10, 1.58)], [CUT, STEEL, CUT, STEEL], [True]*4, 16, PART), frame)
    q = lambda x, y, z: pivot + (side*x + up*y + way*z)*k
    r.merge(plate([q(0, .24, -.66), q(0, .30, -.10), q(0, .22, 1.30)], .21*k, .20*k, up, ((0, .5), (.35, 1.1), (1, .30)), ((0, .7), (.35, 1), (1, .4)), section=shank(), phase=20.25, skew=(0, 0)))
    r.merge(edge_blade(q(0, -.22, .10), q(0, -.30, 1.50), side, .40*k, .07*k, phase=20.25, sweep_=-.04, count=12))


def horse():
    m = Machine()
    m.node('Armor').merge(bone([on(-1.3, HULL, .06), on(.2, HULL, .06), on(1.7, HULL, .06)], .13, .16, UP, 8))
    m.node('Cart', HINGE, 'Armor')

    # 1, the breast, and above it in the same line the head with the chin drawn in.
    s = m.node('Stroke_1', on(FACE, .1), 'Armor')
    s.merge(plate(path((FACE, .84, .20), (FACE, .20, .26), (FACE, HULL - .10, .20)), .29, .52, OUT, ((0, .62), (.25, 1.), (1, 1.)), ((0, .6), (.4, 1), (1, .9)), skew=(.5, 0), section=armour()))
    poll, nose = on(FACE + .09, 2.38, .14), on(FACE - .09, .92, .26)
    way = unit(nose - poll)
    brow = unit(AHEAD - way*np.dot(AHEAD, way))
    at = lambda t, f=0., e=0.: poll + (nose - poll)*t + brow*f + ACROSS*e
    h = m.node('Head', on(FACE + .10, 2.10), 'Stroke_1')
    h.merge(plate([at(-.04, -.02), at(.30, .0), at(.72, .0), at(1.0, .0)], .29, .33, brow, ((0, .66), (.26, 1.18), (.60, .72), (.86, .80), (1, .60)), ((0, .80), (.26, 1.10), (.62, .82), (.88, .80), (1, .50)), (0, 0), section=skull(), phase=.25, tips=(0, .1), stations=14))
    h.merge(plate([at(-.02, .30), at(.34, .36), at(.84, .26)], .15, .12, brow, ((0, .5), (.35, 1.1), (1, .10)), ((0, .6), (.4, 1), (1, .3)), section=lean_tier(), swap={LACQUER: SECOND}, phase=.25, skew=(0, 0)))
    for e in (-1, 1):
        cheek = unit(ACROSS*e + brow*.75)
        h.merge(lamp(at(.10, .22, .22*e), at(.42, .10, .31*e), .075, .05, cheek))
        h.merge(plate([at(.06, .30, .19*e), at(.24, .24, .27*e), at(.47, .12, .30*e)], .055, .07, cheek, ((0, .4), (.5, 1.1), (1, .1)), section=lean_tier(), phase=.25, skew=(0, 0), sink=0))     # the brow over the eye
        ear = m.node('Fin' + ('R' if e < 0 else 'L'), at(.03, .04, .15*e), 'Head')      # the ears turn
        ear.merge(plate([at(.03, .04, .15*e), at(-.12, .02, .20*e), at(-.36, -.10, .19*e)], .12, .22, unit(ACROSS*e + brow*.8), ((0, .6), (.4, 1.1), (1, .02)), ((0, .9), (1, .05)), sink=0, section=lean_tier(), phase=.25))
        dark = (np.array([(-1, 0), (0, 1), (1, 0), (0, -1)]), [SHELL]*4, [True]*4)
        h.merge(sweep([(*at(.72, -.12, .20*e), .012, .02), (*at(.86, -.09, .21*e), .024, .02), (*at(1.02, -.03, .165*e), .024, .02)], dark, ACROSS*e, 6))
        h.merge(sweep([(*at(.86, .13, .18*e), .01, .02), (*at(.91, .09, .195*e), .035, .02), (*at(.96, .04, .185*e), .01, .02)], dark, ACROSS*e, 6))

    # 5, the neck, parallel to the face: one plate above every bar.
    s = m.node('Stroke_5', on(NECK, .5), 'Armor')
    for top, low, w, end in ((BARS[0] - .16, BARS[1] - .28, .32, 1.05), (BARS[1] - .20, BARS[2] - .28, .35, 1.08), (BARS[2] - .20, HULL + .06, .39, 1.14)):
        s.merge(plate(path((NECK, top, .14), (NECK, low, .14)), w, .56, OUT, ((0, .92), (.4, 1.), (1, end)), ((0, .85), (.4, 1), (1, 1)), skew=(0, 0), section=armour()))
    s.merge(plate(path((NECK + .20, BARS[0] - .34, .10), (NECK - .06, BARS[0] + .07, .12), (FACE + .62, BARS[0] + .19, .14), (FACE + .16, BARS[0] + .17, .14)), .25, .46, UP, ((0, .75), (.35, 1.05), (.7, .9), (1, .7)), ((0, .8), (.4, 1), (1, .8)), skew=(0, 0), tips=(0, 0), section=armour(), phase=.25, crisp=False, stations=14))     # the crest bends to the poll

    # Its joints, at the bars.
    for name, up, v, r, wide in (('ArmR', 'Armor', BARS[2] - .26, .20, .60), ('ForeR', 'ArmR', BARS[1] - .26, .18, .58), ('RailR', 'ForeR', BARS[0] - .26, .17, .56)):
        m.node(name, on(NECK, v, -.02), up).merge(joint(on(NECK, v, -.02), ACROSS, r, wide, 20))

    # The core, where neck and trunk meet: on the strokes, not in the clear air between them.
    heart = on(NECK, HULL, .36)
    m.node('Iris', heart, 'Armor')
    m.soups['Iris'].merge(ball(heart, .23, CORE, 12, 28))
    side = unit(np.cross((0, 1, 0), UP))
    m.soups['Iris'].merge(turn([(.23, .07), (.31, .02), (.33, -.10), (.22, -.10), (.21, .05)], [CUT, FLANK, STEEL, STEEL, CUT], [True]*5, 32, PART), place(heart, x=side, y=np.cross(UP, side), z=UP))

    # 2 to 4, three level bars, as long as one another. Only the tips sweep back.
    for name, v in zip(('Stroke_2', 'Stroke_3', 'Stroke_4'), BARS):
        s = m.node(name, on(NECK, v), 'Armor')
        s.merge(plate(path((FACE + .10, v, .24), (END - .52, v, .24)), .19, .42, UP, ((0, 1), (1, 1)), ((0, 1), (1, 1)), section=bar(), skew=(0, 0), phase=.25, tips=(0, 0), sink=0))
        s.merge(plate(path((END - .54, v, .24), (END - .22, v, .21), (END + .20, v + .13, .02)), .19, .42, UP, ((0, 1), (.5, .96), (1, .04)), ((0, 1), (.5, .85), (1, .10)), section=bar(), skew=(0, 0), phase=.25, tips=(0, 0), sink=0, crisp=False))

    # 6, trunk and croup in one heavy line, the corner, the tail and its hook.
    s = m.node('Stroke_6', on(.2, HULL), 'Armor')
    full = ((0, 1), (1, 1))
    s.merge(plate(path((FACE - .66, HULL + .10, .22), (FACE - .10, HULL - .02, .26), (-.42, HULL, .16)), .41, .72, UP, ((0, .08), (.26, .74), (.52, 1.), (1, .78)), ((0, .1), (.3, .8), (.5, 1), (1, .8)), skew=(0, .2), section=armour(), swap={LIGHT: SECOND}, phase=.5, sink=.03))
    s.merge(plate(path((-.52, HULL, .12), (.74, HULL, .12)), .31, .58, UP, ((0, 1), (.5, .92), (1, 1)), full, skew=(0, 0), phase=.25, section=barrel()))
    s.merge(plate(path((.60, HULL, .16), (1.30, HULL, .22), (TAIL + .34, HULL + .02, .14)), .41, .72, UP, ((0, .78), (.5, 1.), (1, .92)), ((0, .8), (.5, 1), (1, .85)), skew=(.2, 0), section=armour(), swap={LIGHT: SECOND}, phase=.5))
    s.merge(plate(path((TAIL + .02, HULL - .28, .10), (TAIL + .03, -1.30, .10), (TAIL - .04, -2.44, .10)), .32, .44, UP, ((0, .92), (.4, 1.06), (1, .84)), ((0, 1), (1, .9)), skew=(0, 0), section=lock_(), phase=.25, sink=0))
    s.merge(plate(path((TAIL + .20, -2.40, .12), (TAIL - .20, -2.34, .14), (TAIL - .72, -1.88, .16)), .22, .34, UP, ((0, 1), (.45, 1), (1, .04)), ((0, 1), (.5, .9), (1, .2)), skew=(0, 0), tips=(0, 0), section=lock_(), phase=.25, sink=0))

    # 7 to 10, the legs: four equal dots, clear of the trunk. Hip, knee, ankle, toe.
    for i, u in enumerate((-1.22, -.46, .30, 1.06)):
        near = .34 if i in (0, 3) else .06
        hip, knee = on(u, -.98, near), on(u - .30, -1.72, near)
        ankle, toe = foot(u - .40, near, .38), foot(u - .62, near)
        s = m.node('Stroke_%d' % (7 + i), hip, 'Armor')
        s.merge(joint(hip + (0, .06, 0), ACROSS, .15, .40, 20))
        s.merge(plate([hip - RISE*.06, hip*.60 + knee*.40, knee], .29, .44, OUT, ((0, .66), (.34, 1.06), (1, .54)), ((0, .7), (.36, 1), (1, .65)), skew=(-.4, .3), section=armour()))
        s.merge(joint(knee, ACROSS, .13, .38, 20))
        g = m.node('Shin_%d' % (7 + i), knee, 'Stroke_%d' % (7 + i))
        g.merge(plate([knee*.94 + ankle*.06, ankle], .165, .27, OUT, ((0, .95), (.2, 1.05), (.75, .80), (1, .95)), skew=(-.3, .3), phase=.25, section=shank()))
        g.merge(joint(ankle, ACROSS, .09, .26, 16))
        g.merge(plate([ankle + (toe - ankle)*.12, toe], .21, .30, OUT, ((0, .56), (.55, .94), (1, 1.0)), ((0, .6), (1, 1.)), skew=(0, 0), section=shank(), phase=.25, sink=.04))

    # The gun, on an arm behind the corner.
    root, pivot = on(TAIL + .22, HULL - .02, .20), on(TAIL + .56, HULL + .06, .66)
    way = unit((.80, .03, .60))
    m.soups['Cart'].merge(joint((root + pivot - (0, .24, 0))/2, pivot - (0, .24, 0) - root, .12, float(np.linalg.norm(pivot - (0, .24, 0) - root)), 16))
    m.node('ArmL', pivot - (0, .24, 0), 'Cart').merge(joint(pivot - (0, .24, 0), (0, 1, 0), .20, .22, 24))
    m.node('ForeL', pivot, 'ArmL').merge(joint(pivot, np.cross((0, 1, 0), way), .14, .48, 24))
    gatling(m, pivot, way)
    return m


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    machine = horse()
    build(machine, 0 if 'draft' in args else 64, 1.2)
    whole, loose = share(machine)
    print('GLB of the volume of horse %.0f%% are strokes' % (100*whole/(whole + loose)))
    save(machine, str(Path(args[0])/'horse.glb'), 'Chassis', 60000)
