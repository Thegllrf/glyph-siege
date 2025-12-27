"""字骨變形 馬: a war horse in full gallop to the left, seen by the player from its side. The character is the horse,
written in a running hand that leans forward.

1 is the breast, and on it the head that stands out to the left, 5 the neck beside it, 2 to 4 three level bars from the
breast through the neck, the mane in the wind, 6 the trunk, the croup and the tail with its hook, 7 to 10 the four legs in
mid-stride. The gun hangs outside, behind the croup, where it crosses none of them.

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
RISE = np.array((0, 1., -.24)) - .23*RUN   # what stands upright in the character leans forward
OUT = unit(np.cross(RUN, RISE))
UP = unit((.22, .52, 1.))           # what the bars look at: between the two cameras
AHEAD = unit((-1, 0, .32))          # the way of the horse
ACROSS = unit((.32, 0, 1.))         # its left side, turned to the player
FLOOR = -2.85
FACE, NECK, TAIL = -1.20, .10, 1.98               # u of the two uprights and of the tail
BARS, HULL = (2.08, 1.36, .64), -.46                # v of the three bars and of the trunk
ENDS = 1.52, 1.68, 1.84                             # u where the bars end
HINGE = (.20, -.52, -.40)           # about it the body rocks, with the four hips around


def on(u, v, lift=0.):
    return RUN*u + RISE*v + np.array((0, 0, lift))


def at_(x, v, lift=0.):
    """As on(), but upright: for the legs."""
    return on(x + .23*v, v, lift)


def foot(x, near, high=0.):
    """A place on the ground."""
    v = FLOOR + high + .12*x
    return at_(x, v, near + .24*(v + 1.))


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

    # 1, the deep breast, and on it the head, the muzzle down and forward.
    s = m.node('Stroke_1', on(FACE, .1), 'Armor')
    s.merge(plate(path((FACE, 1.78, .14), (FACE - .02, .50, .28), (FACE + .02, HULL - .06, .24)), .33, .62, OUT, ((0, .50), (.30, .80), (.62, 1.12), (1, 1.34)), ((0, .5), (.5, 1), (1, 1)), skew=(.6, 0), section=armour(), swap={LIGHT: SECOND}))
    poll, nose = on(-.92, 2.52, .12), on(-1.62, 1.16, .44)
    way = unit(nose - poll)
    brow = unit(AHEAD - way*np.dot(AHEAD, way))
    at = lambda t, f=0., e=0.: poll + (nose - poll)*t + brow*f + ACROSS*e
    h = m.node('Head', on(-.90, 2.30), 'Stroke_1')
    h.merge(plate([at(-.04, -.02), at(.30, .02), at(.72, .03), at(1.0, .02)], .30, .37, brow, ((0, .62), (.26, 1.12), (.62, .66), (.88, .74), (1, .55)), ((0, .72), (.26, 1.18), (.62, .74), (.88, .72), (1, .42)), (0, 0), section=skull(), phase=.25, tips=(0, .1), stations=14))
    h.merge(plate([at(-.02, .32), at(.34, .43), at(.84, .29)], .16, .13, brow, ((0, .5), (.35, 1.1), (1, .10)), ((0, .6), (.4, 1), (1, .3)), section=lean_tier(), swap={LACQUER: SECOND}, phase=.25, skew=(0, 0)))
    for e in (-1, 1):
        cheek = unit(ACROSS*e + brow*.75)
        h.merge(lamp(at(.10, .28, .22*e), at(.42, .14, .32*e), .08, .055, cheek))
        h.merge(plate([at(.06, .36, .19*e), at(.24, .29, .275*e), at(.47, .16, .31*e)], .06, .075, cheek, ((0, .4), (.5, 1.1), (1, .1)), section=lean_tier(), phase=.25, skew=(0, 0), sink=0))     # the brow over the eye
        ear = m.node('Fin' + ('R' if e < 0 else 'L'), at(.05, .06, .165*e), 'Head')      # the ears turn
        ear.merge(plate([at(.05, .06, .165*e), at(-.14, .0, .22*e), at(-.44, -.18, .21*e)], .14, .25, unit(ACROSS*e + brow*.8), ((0, .6), (.4, 1.1), (1, .02)), ((0, .9), (1, .05)), sink=0, section=lean_tier(), phase=.25))
        dark = (np.array([(-1, 0), (0, 1), (1, 0), (0, -1)]), [SHELL]*4, [True]*4)
        h.merge(sweep([(*at(.72, -.13, .205*e), .012, .02), (*at(.86, -.10, .215*e), .026, .02), (*at(1.02, -.03, .165*e), .026, .02)], dark, ACROSS*e, 6))
        h.merge(sweep([(*at(.86, .14, .18*e), .01, .02), (*at(.91, .10, .20*e), .038, .02), (*at(.96, .045, .19*e), .01, .02)], dark, ACROSS*e, 6))

    # 5, the neck, parallel to the breast: one plate above every bar, broad at the withers. The crest bends to the poll.
    s = m.node('Stroke_5', on(NECK, .5), 'Armor')
    for top, low, w, end in ((BARS[0] - .16, BARS[1] - .28, .34, 1.06), (BARS[1] - .20, BARS[2] - .28, .39, 1.08), (BARS[2] - .20, HULL + .06, .45, 1.16)):
        s.merge(plate(path((NECK, top, .14), (NECK, low, .14)), w, .60, OUT, ((0, .92), (.4, 1.), (1, end)), ((0, .85), (.4, 1), (1, 1)), skew=(0, 0), section=armour()))
    s.merge(plate(path((NECK + .22, BARS[0] - .36, .10), (NECK + .02, BARS[0] + .08, .14), (-.36, BARS[0] + .24, .18), (-.88, BARS[0] + .30, .14)), .31, .52, UP, ((0, .70), (.35, 1.05), (.7, .95), (1, .72)), ((0, .8), (.4, 1), (1, .8)), skew=(0, 0), tips=(0, 0), section=armour(), phase=.25, crisp=False, stations=14))

    # Its joints, at the bars.
    for name, up, v, r, wide in (('ArmR', 'Armor', BARS[2] - .26, .20, .60), ('ForeR', 'ArmR', BARS[1] - .26, .18, .58), ('RailR', 'ForeR', BARS[0] - .26, .17, .56)):
        m.node(name, on(NECK, v, -.02), up).merge(joint(on(NECK, v, -.02), ACROSS, r, wide, 20))

    # The core, where neck and trunk meet: on the strokes, not in the clear air between them.
    heart = on(NECK - .04, HULL, .44)
    m.node('Iris', heart, 'Armor')
    m.soups['Iris'].merge(ball(heart, .23, CORE, 12, 28))
    side = unit(np.cross((0, 1, 0), UP))
    m.soups['Iris'].merge(turn([(.23, .07), (.31, .02), (.33, -.10), (.22, -.10), (.21, .05)], [CUT, FLANK, STEEL, STEEL, CUT], [True]*5, 32, PART), place(heart, x=side, y=np.cross(UP, side), z=UP))

    # 2 to 4, three level bars, each a little longer than the one above. Behind the neck they are blades in the wind.
    for name, v, end in zip(('Stroke_2', 'Stroke_3', 'Stroke_4'), BARS, ENDS):
        s = m.node(name, on(NECK, v), 'Armor')
        s.merge(plate(path((FACE + .06, v, .26), (NECK + .34, v, .26)), .19, .42, UP, ((0, 1), (1, 1)), ((0, 1), (1, 1)), section=bar(), skew=(0, 0), phase=.25, tips=(0, 0), sink=0))
        x = lambda t: NECK + .30 + (end - NECK - .30)*t
        s.merge(plate(path((x(0), v, .26), (x(.36), v, .26), (x(.72), v + .03, .18), (x(1.06), v + .19, -.04)), .21, .42, UP, ((0, .90), (.34, 1.08), (.70, .72), (1, .02)), ((0, 1), (.6, .85), (1, .10)), section=bar(), skew=(0, 0), phase=.25, tips=(0, 0), sink=0, crisp=False, stations=16))

    # 6, trunk and croup, the corner, the tail in full swing and its hook.
    s = m.node('Stroke_6', on(.2, HULL), 'Armor')
    s.merge(plate(path((FACE - .72, HULL + .22, .22), (FACE + .02, HULL - .03, .30), (-.38, HULL - .04, .18)), .53, .98, UP, ((0, .02), (.24, .66), (.50, 1.05), (1, .74)), ((0, .04), (.26, .7), (.5, 1), (1, .85)), skew=(0, .4), section=armour(), swap={LIGHT: SECOND}, phase=.5, sink=.03))
    s.merge(plate(path((-.50, HULL - .03, .10), (.15, HULL, .10), (.80, HULL + .02, .10)), .42, .78, UP, ((0, 1.), (.5, .86), (1, .96)), skew=(.3, .3), phase=.25, section=barrel()))
    s.merge(plate(path((.60, HULL + .02, .16), (1.36, HULL + .09, .32), (TAIL + .30, HULL + .05, .12)), .54, .98, UP, ((0, .62), (.5, 1.06), (1, .74)), ((0, .8), (.5, 1), (1, .7)), skew=(.4, -.1), section=armour(), swap={LIGHT: SECOND}, phase=.5))
    tail = dict(section=lock_(), crisp=False, skew=(0, 0), tips=(0, 0), phase=.25, sink=0)
    s.merge(plate(path((TAIL - .10, HULL + .06, .04), (TAIL + .20, HULL - .36, .08), (TAIL + .22, -1.36, .12), (TAIL + .08, -2.14, .16), (TAIL - .24, -2.42, .14), (TAIL - .72, -1.96, .06)), .36, .42, UP, ((0, .62), (.22, 1.0), (.55, .96), (.78, .72), (1, .02)), ((0, .8), (.3, 1), (1, .15)), stations=26, **tail))
    s.merge(plate(path((TAIL + .16, HULL - .02, -.16), (TAIL + .52, HULL - .60, -.14), (TAIL + .60, -1.50, -.06), (TAIL + .50, -2.26, .04)), .20, .30, UP, ((0, .5), (.3, 1.0), (.7, .8), (1, .02)), ((0, .7), (.3, 1), (1, .1)), stations=16, **tail))

    # 7 to 10, the legs in mid-stride, a fan of four dots: hip, knee, fetlock, toe. The forelegs reach out, the hind legs push.
    legs = ((at_(-1.18, -1.04, .34), at_(-1.70, -1.60, .36), foot(-1.96, .36, .58), foot(-2.20, .36, .16)),
            (at_(-.44, -1.08, .06), at_(-.72, -1.80, .06), foot(-.84, .06, .38), foot(-1.04, .06)),
            (at_(.31, -1.06, .10), at_(.28, -1.80, .10), foot(.58, .10, .40), foot(.50, .10)),
            (at_(1.06, -1.00, .40), at_(1.12, -1.74, .42), foot(1.50, .42, .42), foot(1.42, .42)))
    for i, (hip, knee, ankle, toe) in enumerate(legs):
        s = m.node('Stroke_%d' % (7 + i), hip, 'Armor')
        belly = hip*.62 + knee*.38 + (AHEAD*.07 if i > 1 else -AHEAD*.03)
        s.merge(plate([hip, belly, knee], .39 if i in (0, 3) else .36, .54, OUT, ((0, .62), (.36, 1.08), (1, .46)), ((0, .7), (.36, 1), (1, .55)), skew=(-.4, .3), section=armour()))
        s.merge(joint(hip + (0, .10, 0), ACROSS, .17, .54, 20))
        s.merge(joint(knee, ACROSS, .145, .44, 20))
        g = m.node('Shin_%d' % (7 + i), knee, 'Stroke_%d' % (7 + i))
        g.merge(plate([knee*.94 + ankle*.06, ankle], .20, .32, OUT, ((0, .95), (.2, 1.08), (.75, .70), (1, .88)), skew=(-.3, .3), phase=.25, section=shank()))
        g.merge(joint(ankle, ACROSS, .10, .30, 16))
        g.merge(plate([ankle + (toe - ankle)*.12, toe], .235, .34, OUT, ((0, .50), (.55, .92), (1, 1.0)), ((0, .6), (1, 1.)), skew=(0, 0), section=shank(), phase=.25, sink=.04))

    # The gun, on an arm behind the corner.
    root, pivot = on(TAIL + .24, HULL + .02, .20), on(TAIL + .62, HULL + .10, .66)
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
