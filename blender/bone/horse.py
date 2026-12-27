"""字骨變形 馬: a war horse in full gallop to the left, seen by the player from its side. The character is the horse.

1 is the long face and under it the breast, 5 the neck, 2 to 4 the bridle that crosses the neck and blows back as the
mane, 6 the trunk, the croup and the tail with its hook, 7 to 10 the four legs. The gun stands on the croup.

    $S/blender-slots.sh blender/bone/build.sh horse.py [馬] [draft]
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

# The character stands on a plane that runs back to the right, where the horse comes from, and leans back a little for
# the camera above. u and v are the character, lift goes out of the plane to the player.
RUN = np.array((1., -.13, -.41))
RISE = np.array((0, 1., -.17))
OUT = unit(np.cross(RUN, RISE))
UP = unit((.22, .52, 1.))           # what the bars look at: between the two cameras
AHEAD = unit((-1, 0, .41))          # the way of the horse
ACROSS = unit((.41, 0, 1.))         # its left side, turned to the player
FLOOR = -2.85
HINGE = (.20, -.52, -.40)           # about it the body rocks, with the four hips around


def on(u, v, lift=0.):
    return RUN*u + RISE*v + np.array((0, 0, lift))


def foot(u, near, high=0.):
    """A place on the ground."""
    v = FLOOR + high - RUN[1]*u
    return on(u, v, near + .17*(v + 1.))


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


def gatling(m, pivot, way):
    """Four barrels in a jacket of lacquer, a blade below them."""
    side = unit(np.cross((0, 1, 0), way))
    up = np.cross(way, side)
    frame = place(pivot, x=side, y=up, z=way)
    r = m.node('RailL', pivot, 'ForeL')
    r.merge(turn([(.02, -.62), (.16, -.62), (.24, -.50), (.27, -.10), (.27, .40), (.22, .46), (.22, .52), (.25, .56), (.25, .66), (.16, .70), (.02, .70)],
                 [STEEL, CUT, STEEL, STEEL, CUT, LIGHT, CUT, STEEL, CUT, STEEL, STEEL], [True]*11, 16, PART), frame)
    for e in (-1, 1):
        for f in (-1, 1):
            r.merge(turn([(.02, .60), (.066, .60), (.066, 1.50), (.050, 1.54), (.050, 2.00), (.085, 2.04), (.085, 2.26), (.040, 2.26), (.035, 2.10), (.02, 2.10)],
                         [STEEL, STEEL, CUT, STEEL, CUT, STEEL, CUT, LIGHT, LIGHT, LIGHT], [True]*10, 10, PART), frame @ place((.115*e, .115*f, 0)))
    r.merge(turn([(.10, 1.44), (.24, 1.44), (.24, 1.58), (.10, 1.58)], [CUT, STEEL, CUT, STEEL], [True]*4, 16, PART), frame)
    q = lambda x, y, z: pivot + side*x + up*y + way*z
    r.merge(plate([q(0, .24, -.66), q(0, .30, -.10), q(0, .22, 1.30)], .21, .20, up, ((0, .5), (.35, 1.1), (1, .30)), ((0, .7), (.35, 1), (1, .4)), section=shank(), phase=20.25, skew=(0, 0)))
    r.merge(edge_blade(q(0, -.22, .10), q(0, -.30, 1.86), side, .40, .07, phase=20.25, sweep_=-.04, count=12))


def horse():
    m = Machine()
    m.node('Armor').merge(bone([on(-1.2, -.60, -.10), on(.2, -.56, -.20), on(1.6, -.50, -.20)], .17, .40, UP, 8))
    heart = on(-.52, -.04, -.22)
    m.node('Iris', heart, 'Armor')
    m.soups['Iris'].merge(ball(heart, .33, CORE, 12, 28))
    m.soups['Iris'].merge(turn([(.33, .07), (.39, .0), (.33, -.07), (.30, -.05), (.30, .05)], [FLANK, CUT, STEEL, LIGHT, CUT], [True]*5, 32, PART), place(heart, x=np.cross(UP, (0, 0, 1))/np.linalg.norm(np.cross(UP, (0, 0, 1))), y=np.cross(UP, unit(np.cross(UP, (0, 0, 1)))), z=UP))
    m.node('Cart', HINGE, 'Armor')

    # 1, the breast, and on it the head with the chin drawn in.
    s = m.node('Stroke_1', on(-1.2, .1), 'Armor')
    s.merge(plate(path((-1.33, .66, .12), (-1.27, .12, .28), (-1.20, -.40, .24)), .27, .60, unit((-.15, .4, 1)), ((0, .30), (.45, 1.05), (1, .85)), ((0, .4), (.5, 1), (1, .9)), skew=(.9, -.3), section=shank()))
    poll, nose = on(-.92, 2.22, .02), on(-1.47, .86, .32)
    way = unit(nose - poll)
    brow = unit(AHEAD - way*np.dot(AHEAD, way))
    at = lambda t, f=0., e=0.: poll + (nose - poll)*t + brow*f + ACROSS*e
    h = m.node('Head', on(-.8, 1.95), 'Stroke_1')
    h.merge(plate([at(-.04, -.02), at(.30, .02), at(.72, .03), at(1.0, .02)], .27, .34, brow, ((0, .62), (.26, 1.10), (.62, .66), (.88, .74), (1, .55)), ((0, .72), (.26, 1.16), (.62, .74), (.88, .72), (1, .42)), (0, 0), section=skull(), phase=.25, tips=(0, .1), stations=14))
    h.merge(plate([at(-.02, .30), at(.34, .40), at(.84, .27)], .15, .12, brow, ((0, .5), (.35, 1.1), (1, .10)), ((0, .6), (.4, 1), (1, .3)), section=lean_tier(), swap={LACQUER: SECOND}, phase=.25, skew=(0, 0)))
    for e in (-1, 1):
        cheek = unit(ACROSS*e + brow*.75)
        h.merge(lamp(at(.10, .26, .20*e), at(.42, .13, .29*e), .075, .05, cheek))
        h.merge(plate([at(.06, .33, .17*e), at(.24, .27, .25*e), at(.47, .15, .28*e)], .055, .07, cheek, ((0, .4), (.5, 1.1), (1, .1)), section=lean_tier(), phase=.25, skew=(0, 0), sink=0))     # the brow over the eye
        ear = m.node('Fin' + ('R' if e < 0 else 'L'), at(.05, .06, .15*e), 'Head')      # the ears turn
        ear.merge(plate([at(.05, .06, .15*e), at(-.14, .0, .21*e), at(-.46, -.20, .20*e)], .13, .24, unit(ACROSS*e + brow*.8), ((0, .6), (.4, 1.1), (1, .02)), ((0, .9), (1, .05)), sink=0, section=lean_tier(), phase=.25))
        dark = (np.array([(-1, 0), (0, 1), (1, 0), (0, -1)]), [SHELL]*4, [True]*4)
        h.merge(sweep([(*at(.72, -.12, .185*e), .012, .02), (*at(.86, -.09, .195*e), .024, .02), (*at(1.02, -.03, .15*e), .024, .02)], dark, ACROSS*e, 6))
        h.merge(sweep([(*at(.86, .13, .165*e), .01, .02), (*at(.91, .09, .18*e), .035, .02), (*at(.96, .04, .17*e), .01, .02)], dark, ACROSS*e, 6))

    # 5, the neck: three plates, broad at the withers, bent to the head.
    s = m.node('Stroke_5', on(.1, .5), 'Armor')
    for p, q, w, d, ends in (((.36, -.36, .16), (.20, .56, .30), .46, .84, .74), ((.20, .50, .38), (.02, 1.36, .32), .38, .74, .74), ((.03, 1.30, .38), (-.50, 2.30, .06), .33, .62, .12)):
        s.merge(plate(path(p, q), w, d, UP, ((0, .86), (.3, 1.05), (1, ends)), ((0, .8), (.3, 1), (1, min(1, ends + .2))), skew=(-.4, .4), section=armour()))

    # Its joints: at the withers, between the plates and behind the poll.
    for name, up, where, r, wide in (('ArmR', 'Armor', on(.30, -.26, -.06), .26, .96), ('ForeR', 'ArmR', on(.20, .53, .0), .22, .84), ('RailR', 'ForeR', on(.03, 1.33, .02), .19, .74)):
        m.node(name, where, up).merge(joint(where, unit(ACROSS + (0, .2, 0)), r, wide, 20))

    # 2 to 4, bridle and mane.
    for name, v, start, end, w in (('Stroke_2', 1.96, -.96, 2.15, .22), ('Stroke_3', 1.14, -1.24, 1.78, .20), ('Stroke_4', .36, -1.16, 1.42, .18)):
        s = m.node(name, on(.1, v), 'Armor')
        s.merge(plate(path((start, v - .02, .0), (.0, v, .06)), w*1.05, .32, UP, ((0, .9), (.5, .85), (1, 1)), section=low_tier(-1), skew=(0, 0), phase=.25, tips=(-.5, 0)))
        x = lambda t: .12 + (end - .12)*t
        s.merge(plate(path((x(0), v - .02, .10), (x(.30), v + .03, .10), (x(.68), v + .02, -.02), (x(1), v + .22, -.30)), w*1.15, .26, UP, ((0, .72), (.28, 1.08), (.66, .90), (1, .02)), ((0, 1), (.6, .8), (1, .1)), section=lock_(), skew=(0, 0), phase=.0, crisp=False, stations=14, tips=(0, 0)))

    # 6, trunk, croup, tail and hook.
    s = m.node('Stroke_6', on(.2, -.5), 'Armor')
    s.merge(plate(path((-2.06, -.30, .20), (-1.22, -.56, .28), (-.42, -.60, .18)), .50, 1.0, UP, ((0, .01), (.22, .66), (.48, 1.05), (1, .74)), ((0, .02), (.22, .62), (.46, 1), (1, .9)), skew=(0, .4), section=armour(), phase=.5, sink=.03))
    s.merge(plate(path((-.52, -.58, .04), (.1, -.56, .04), (.80, -.52, .04)), .34, .90, UP, ((0, 1.), (.55, .82), (1, .94)), skew=(.4, .4), phase=.25, section=barrel()))
    s.merge(plate(path((.62, -.52, .14), (1.36, -.46, .30), (2.16, -.54, .0)), .50, 1.0, UP, ((0, .62), (.5, 1.08), (1, .46)), ((0, .8), (.5, 1), (1, .5)), skew=(.4, -.5), section=armour(), phase=.5))
    tail = dict(section=lock_(), crisp=False, skew=(0, 0), tips=(0, 0), phase=.25)
    s.merge(plate(path((1.98, -.42, -.12), (2.42, -.90, -.10), (2.46, -1.60, .0), (2.20, -2.24, .10), (1.80, -2.42, .14), (1.34, -2.02, .12)), .34, .34, UP, ((0, .50), (.25, 1.0), (.62, .92), (.80, .72), (1, .02)), ((0, .7), (.3, 1), (1, .1)), stations=26, **tail))
    s.merge(plate(path((2.10, -.34, -.30), (2.68, -.86, -.34), (2.80, -1.60, -.24), (2.66, -2.44, -.10)), .22, .28, UP, ((0, .5), (.3, 1.0), (.7, .8), (1, .02)), ((0, .7), (.3, 1), (1, .1)), stations=16, **tail))

    # 7 to 10, the legs: hip, knee, ankle, toe. The left ones are near to the player, and the first one strikes out.
    legs = ((on(-1.34, -1.02, .26), on(-1.98, -1.52, .28), foot(-2.22, .28, .80), foot(-2.40, .28, .42)),
            (on(-.62, -1.04, -.28), on(-.60, -1.82, -.28), foot(-.46, -.28, .38), foot(-.60, -.28)),
            (on(.36, -1.04, -.28), on(.62, -1.80, -.28), foot(.60, -.28, .40), foot(.46, -.28)),
            (on(1.06, -1.00, .36), on(1.46, -1.74, .36), foot(1.44, .36, .40), foot(1.30, .36)))
    for i, (hip, knee, ankle, toe) in enumerate(legs):
        s = m.node('Stroke_%d' % (7 + i), hip, 'Armor')
        hind = i > 1
        belly = hip*.62 + knee*.38 + (AHEAD*.08 if hind else -AHEAD*.03)
        s.merge(plate([hip, belly, knee], .37 if hind else .34, .52, OUT, ((0, .62), (.36, 1.08), (1, .46)), ((0, .7), (.36, 1), (1, .55)), skew=(-.4, .3), section=armour()))
        s.merge(joint(hip + (0, .12, 0), ACROSS, .19, .60, 20))
        s.merge(joint(knee, ACROSS, .15, .46, 20))
        g = m.node('Shin_%d' % (7 + i), knee, 'Stroke_%d' % (7 + i))
        g.merge(plate([knee*.94 + ankle*.06, ankle], .17, .30, OUT, ((0, .95), (.2, 1.05), (.75, .74), (1, .95)), skew=(-.3, .3), phase=.25, section=shank()))
        g.merge(joint(ankle, ACROSS, .10, .30, 16))
        g.merge(plate([ankle + (toe - ankle)*.12, toe], .215, .32, OUT, ((0, .50), (.55, .92), (1, 1.0)), ((0, .6), (1, 1.)), skew=(0, 0), section=shank(), phase=.25, sink=.04))

    # The gun on the croup.
    base, pivot = on(1.72, -.12, -.42), on(1.80, .42, -.50)
    way = unit((.70, .05, .72))
    m.soups['Cart'].merge(joint(base - (0, .22, 0), (0, 1, 0), .38, .30, 24))
    m.node('ArmL', base, 'Cart').merge(joint(base, (0, 1, 0), .32, .34, 24))
    m.node('ForeL', pivot, 'ArmL').merge(joint(pivot, np.cross((0, 1, 0), way), .20, .74, 24))
    m.soups['ForeL'].merge(turn([(.10, -.44), (.22, -.44), (.22, -.30), (.16, -.12), (.10, -.12)], [STEEL, CUT, STEEL, STEEL, STEEL], [True]*5, 16, PART), place(pivot, x=(1, 0, 0), y=(0, 0, -1), z=(0, 1, 0)))
    gatling(m, pivot, way)
    return m


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    machine = horse()
    build(machine, 0 if 'draft' in args else 64, 1.2)
    whole, loose = share(machine)
    print('GLB of the volume of horse %.0f%% are strokes' % (100*whole/(whole + loose)))
    save(machine, str(Path(args[0])/'horse.glb'), 'Chassis', 60000)
