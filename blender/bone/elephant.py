"""字骨變形 象, the war elephant: it looks at the player, and the twelve strokes are its body.

3, 4, 5 and 6 are the skull with an eye on each side of its ridge, 8 is the trunk, 7, 9 and 11 are the tusks,
10 and 12 the forelegs that pound, 1 and 2 the hump: from there the back, the ribs and the hind legs run away
from the player, so that they show from the side and not in the character.

    ./build.sh elephant.py [draft]

The character lies on a plane that leans back by LEAN, half way between the two cameras of the game.
Stroke_10 > ForeL > RailL and Stroke_12 > ForeR > RailR are the forelegs, LegL/R > ShinL/R > FootL/R the hind legs,
Stroke_8 > Trunk_2 > Trunk_3 the trunk, FinL/R the ears. The strokes hang on Armor.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

LEAN = radians(26)
FACE = np.array((0, sin(LEAN), cos(LEAN)))
FRONT = 1.35    # where the plane meets the ground


def q(u, v, lift=0.):
    return np.array((u, v*cos(LEAN), FRONT - v*sin(LEAN))) + FACE*lift


def tile(path, w, d, front=FACE, keys=((0, .74), (.35, 1.05), (1, .80)), thick=None, **more):
    """A plate whose folds across and in depth lie on the same lines, so that it needs few corners."""
    thick = thick or tuple((t, .30 + .70*min(1., k)) for t, k in keys)
    return plate(path, w, d, front, keys, thick, **dict(dict(stations=3, skew=(0, 0)), **more))


def drum(at, wide, rows, phase):
    """The sole: ten flat sides, rows of height, radius and paint from the top down."""
    ring = [(cos(t), sin(t)) for t in np.linspace(0, tau, 10, endpoint=False) + pi/10]
    n, verts, faces, paint, uv, uv2, sharp = len(ring), [], [], [], [], [], []
    for y, r, _ in rows:
        verts += [at + (x*r*wide, y, z*r*wide*1.08) for x, z in ring]
    for i in range(len(rows) - 1):
        for j in range(n):
            k, m = (j + 1) % n, rows[i][2]
            faces.append((i*n + j, (i + 1)*n + j, (i + 1)*n + k, i*n + k))
            paint.append(m), uv.append([(m, .3)]*4), uv2.append([(.5, phase)]*4)
            sharp += [(i*n + j, (i + 1)*n + j), (i*n + j, i*n + k)]
    for face, base in ((range(n - 1, -1, -1), 0), (range(n), (len(rows) - 1)*n)):
        faces.append(tuple(base + j for j in face)), paint.append(STEEL), uv.append([(STEEL, 0)]*n), uv2.append([(.5, phase)]*n)
        sharp += [(base + j, base + (j + 1) % n) for j in range(n)]
    soup = Soup().add(verts, faces, paint, uv, uv2, sharp)
    if volume(soup) < 0:
        soup.f = [tuple(reversed(f)) for f in soup.f]
    return soup


def foot(at, wide, turn_=0., swap=None):
    """A pillar on a wide sole. The instep is a plate, the last of its stroke, and ends in three broad nails."""
    at = np.array(at, float)
    s = drum(at, wide, [(.62, .78, FLANK), (.24, 1.0, CUT), (.20, 1.04, LIGHT), (.15, 1.0, FLANK), (.0, 1.08, FLANK)], .25)
    spin = lambda a: np.array((sin(radians(a + turn_)), 0, cos(radians(a + turn_))))
    way = spin(0)
    s.merge(tile([at + way*wide*.10 + (0, .82, 0), at + way*wide*.80 + (0, .58, 0), at + way*wide*1.12 + (0, .20, 0)], wide*.96, .34, way + (0, 1.3, 0), ((0, .70), (.5, 1.), (1, .92)), phase=.25, swap=swap))
    for a in (-46, 0, 46):
        s.merge(plate([at + spin(a)*wide*1.10 + (0, .27, 0), at + spin(a)*wide*1.30 + (0, .02, 0)], wide*.34, .13, spin(a) + (0, .6, 0), ((0, .75), (.5, 1.), (1, .85)), section=lean_tier(), swap={LACQUER: CUT, LIGHT: STEEL}, stations=2, phase=.25, sink=0, skew=(0, 0), fine=1))
    return s


def tusk(points, w, d, phase=0.):
    """A sheath of lacquer, and a long point of bare metal that grows out of it."""
    at = lambda *t: list(curve(points, np.array(t)))
    s = tile(at(0, .24, .48, .70), w, d, FACE, ((0, .60), (.35, 1.), (1, .80)), skew=(.0, .0), phase=phase, tips=(.1, .6))
    return s.merge(plate(at(.64, .76, .88, 1.), w*.74, d*.70, FACE, ((0, .9), (.33, .78), (.67, .48), (1, .02)), ((0, .9), (.33, .8), (.67, .5), (1, .03)), section=lean_tier(), swap={LACQUER: CUT, LIGHT: STEEL}, stations=6, phase=.25, sink=0, skew=(0, 0), fine=1, crisp=False))


BODY = {LACQUER: SECOND}                    # what runs away from the player is darker than the character
RIBS = {LACQUER: FLANK, SECOND: SHELL}
BACK = {LACQUER: SHELL, SECOND: SHELL, FLANK: SHELL}       # and what looks up behind it darkest


def elephant():
    m = Machine()
    armor = m.node('Armor')
    cart = m.node('Cart', (0, 0, 0), 'Armor')
    m.node('Iris', (0, 2.75, -2.1), 'Armor')
    m.soups['Iris'].merge(ball((0, 2.75, -2.1), .62, CORE, 12, 24))

    # ---- the skull: a frame with the ridge of the nose in its middle.
    wall_ = ((0, .80), (.35, 1.05), (1, .72))
    s = m.node('Stroke_3', q(-1.56, 3.45), 'Armor')
    s.merge(tile([q(-1.56, 3.98, .02), q(-1.60, 3.50, .10), q(-1.52, 2.66, .02)], .29, 1.30, FACE, wall_, skew=(-.4, .5), phase=.25, rake=-.2))
    s = m.node('Stroke_4', q(0, 3.98), 'Armor')
    s.merge(tile([q(-1.22, 3.96, .04), q(.1, 4.0, .12), q(1.42, 4.04, .04)], .25, .85, FACE, ((0, .86), (.5, .92), (1, 1.)), skew=(.3, .9), phase=.5))
    s.merge(tile([q(1.60, 4.06, .02), q(1.62, 3.50, .10), q(1.50, 2.66, .02)], .30, 1.30, FACE, wall_, skew=(.9, -.5), phase=.25, rake=-.2, tips=(0, .3)))
    s = m.node('Stroke_5', q(0, 3.4), 'Armor')
    s.merge(tile([q(0, 3.74, .06), q(0, 3.4, .16), q(0, 3.08, .14)], .15, .50, FACE, ((0, .8), (.5, .9), (1, 1.05)), phase=.25))
    s = m.node('Stroke_6', q(0, 2.86), 'Armor')
    s.merge(tile([q(-1.24, 2.84, .0), q(0, 2.82, .10), q(1.24, 2.84, .0)], .21, .85, FACE, ((0, .9), (.5, .95), (1, .9)), skew=(-.3, .3), phase=.25))
    for e in (-1, 1):
        s.merge(lamp(q(.32*e, 3.24, .06), q(1.08*e, 3.50, -.04), .10, .08, FACE, fine=8))
    armor.merge(bone([q(-1.3, 3.40, -.36), q(0, 3.35, -.32), q(1.3, 3.40, -.36)], .15, .15, FACE, mat=STEEL))

    # ---- the hump. 1 falls to the left, 2 lies across and turns down on the right.
    s = m.node('Stroke_1', q(-1.1, 4.8), 'Armor')
    s.merge(tile([q(-.42, 5.60, -.10), q(-1.02, 4.88, .12), q(-2.30, 4.20, .02)], .36, .95, FACE, ((0, .55), (.35, 1.06), (.7, .95), (1, .10)), skew=(-.5, .3)))
    t = m.node('Stroke_2', q(.3, 4.8), 'Armor')
    t.merge(tile([q(-.62, 4.92, .0), q(.3, 4.94, .10), q(1.16, 4.98, .0)], .26, .85, FACE, ((0, .8), (.6, .95), (1, 1.)), skew=(.4, -.9), phase=.5))
    t.merge(tile([q(1.14, 5.00, .02), q(.88, 4.68, .06), q(.36, 4.32, .0)], .27, .75, FACE, ((0, .9), (.35, 1.02), (1, .30)), skew=(-.5, .2), phase=.25))
    # The back: three plates like tiles from the hump to the tail. The left half of the body belongs to 1, the right one to 2.
    ridge = [np.array(p) for p in ((0, 4.38, -1.10), (0, 4.02, -2.15), (0, 3.28, -3.25), (0, 2.15, -4.02))]
    for i, (a, b) in enumerate(zip(ridge, ridge[1:])):
        way = unit(b - a)
        up = unit(np.array((0, 1, 0)) - way*way[1])
        s.merge(tile([a - way*.12 + up*.10*(2 - i)*.5, (a + b)/2 + up*.12, b + way*.10], (1.06, 1.12, .94)[i], .55, up, ((0, .84), (.3, 1.), (.8, .95), (1, .70)), swap=BACK, phase=(.0, .5, .0)[i], tips=(.0, .30)))
    for e, soup in ((-1, s), (1, t)):
        flip = MIRROR if e < 0 else None
        for z, top, low, w in ((-1.36, 3.90, 1.90, .50), (-2.34, 3.70, 1.62, .52)):
            soup.merge(tile([(.92, top, z), (1.44, (top + low)/2 + .25, z - .10), (1.18, low, z + .10)], w, .50, lambda p, k: (1, .9 - 1.5*k, 0), ((0, .8), (.35, 1.05), (1, .55)), skew=(.3, -.5), swap=RIBS), flip)
    armor.merge(bone([(0, 3.4, -.6), (0, 3.5, -1.4), (0, 3.1, -2.6), (0, 2.3, -3.4)], .34, .34, (0, 1, .3), 8, STEEL))
    armor.merge(bone([q(-1.55, 4.40, -.50), q(-.3, 4.62, -.62), q(1.0, 4.72, -.45)], .15, .18, FACE, mat=STEEL))
    armor.merge(joint((0, 2.30, -.75), (1, 0, 0), .34, 1.9))
    cart.merge(joint((0, 2.30, -3.15), (1, 0, 0), .34, 2.1))

    # ---- the trunk: six rings, the last one curls.
    way = [q(-.10, 2.52, .24), q(.14, 2.12, .55), q(.34, 1.62, .85), q(.42, 1.10, 1.0), q(.34, .62, 1.06), q(.02, .30, 1.10), q(-.52, .42, 1.14)]
    names = ('Stroke_8', 'Trunk_2', 'Trunk_3')
    for i, name in enumerate(names):
        m.node(name, way[2*i], names[i - 1] if i else 'Armor')
    for i, (a, b) in enumerate(zip(way, way[1:])):
        d, wide = unit(b - a), (.36, .345, .325, .30, .27, .235)[i]
        m.soups[names[i//2]].merge(tile([a - d*.06, (a + b)/2, b + d*.06], wide, wide*1.7, FACE, ((0, .82), (.35, 1.04), (1, .20 if i == 5 else .86)), phase=(.0, .25)[i % 2], stations=2, tips=(.1, .35)))
    armor.merge(joint(q(-.06, 2.56, -.30), (1, 0, 0), .26, .9))

    # ---- the tusks: they reach far out to the player.
    m.node('Stroke_7', q(-.36, 2.48), 'Armor').merge(tusk([q(-.36, 2.54, -.05), q(-1.0, 2.44, .16), q(-1.70, 2.40, .42), q(-2.35, 2.50, .75)], .205, .30, .25))
    m.node('Stroke_9', q(-.10, 2.06), 'Armor').merge(tusk([q(-.02, 2.16, .05), q(-.90, 1.88, .30), q(-1.80, 1.70, .66), q(-2.65, 1.74, 1.10)], .25, .36))
    m.node('Stroke_11', q(.60, 1.96), 'Armor').merge(tusk([q(.60, 1.90, .10), q(1.12, 2.08, .32), q(1.66, 2.34, .68), q(2.15, 2.72, 1.10)], .26, .36))

    # ---- the legs. The upper plate is the stroke, the outer one its shoulder. The elbow lies behind the plates and
    # is bent, so that a step has room.
    for name, fore, rail, e, inner, bend, ankle in (('Stroke_10', 'ForeL', 'RailL', -1, (-.10, 1.44, .20), (-1.14, .98, .48), (-1.70, .60, .64)),
                                                    ('Stroke_12', 'ForeR', 'RailR', 1, (.58, 1.72, .12), (1.24, 1.02, .46), (1.84, .58, .64))):
        hip, elbow = np.array((.82*e, 2.32, -.22)), np.array((1.18*e, 1.14, -.22))
        inner, bend, ankle = np.array(inner), np.array(bend), np.array(ankle)
        s = m.node(name, hip, 'Armor')
        s.merge(tile([inner, (inner + bend)/2 + (0, .06, .08), bend + (bend - inner)*.06], .34, .95, FACE, ((0, .55), (.45, 1.0), (1, .95)), skew=(-.5*e, 0), phase=.0))
        s.merge(tile([hip + (.30*e, .42, -.28), (hip + elbow)/2 + (.36*e, .10, -.20), elbow + (.16*e, -.12, .04)], .60, .42, (e, .12, 0), ((0, .62), (.35, 1.05), (1, .66)), swap=BODY, phase=.5))
        s.merge(bone([hip, (hip + elbow)/2 + (0, .0, -.06), elbow], .22, .30, FACE, mat=STEEL))
        s = m.node(fore, elbow, name)
        s.merge(joint(elbow, (1, .3*e, 0), .30, .74, 24))
        s.merge(tile([bend + (.02*e, .04, .06), (bend + ankle)/2 + (.02*e, .04, .08), ankle + (.04*e, -.10, 0)], .40, .95, FACE, ((0, .74), (.4, 1.06), (1, .86)), phase=.0))
        s = m.node(rail, ankle, fore)
        s.merge(foot((ankle[0] + .12*e, 0, ankle[2] + .02), .50, turn_=38*e))
    for side, e in (('L', -1), ('R', 1)):
        hip, knee, ankle = np.array((1.12*e, 2.30, -3.15)), np.array((1.24*e, 1.25, -2.80)), np.array((1.24*e, .60, -3.05))
        s = m.node('Leg' + side, hip, 'Cart')
        s.merge(tile([hip + (.12*e, .66, .10), (hip + knee)/2 + (.22*e, .2, .10), knee + (.14*e, .02, .05)], .70, .62, (e, .15, 0), ((0, .55), (.35, 1.06), (1, .62)), skew=(-.3, .3), swap=BODY, phase=.5))
        s.merge(bone([hip, knee], .24, .30, mat=STEEL))
        s = m.node('Shin' + side, knee, 'Leg' + side)
        s.merge(joint(knee, (1, 0, 0), .30, .74, 24))
        s.merge(tile([knee + (.05*e, .10, .20), (knee + ankle)/2 + (.05*e, 0, .22), ankle + (.05*e, -.10, .20)], .42, .80, (0, .1, 1), ((0, .8), (.4, 1.), (1, .9)), swap=BODY, phase=.25))
        s = m.node('Foot' + side, ankle, 'Shin' + side)
        s.merge(foot((ankle[0] + .05*e, 0, ankle[2]), .52, turn_=12*e, swap=BODY))

    # ---- the ears, folded back along the neck: narrow lines from the front, two sails from the side.
    for side, e in (('L', -1), ('R', 1)):
        flip = MIRROR if e < 0 else None
        root = np.array((1.58, 3.16, -.55))
        s = m.node('Fin' + side, root*(e, 1, 1), 'Armor')
        for i, (a, long) in enumerate(((22, 1.75), (52, 1.95), (82, 1.75))):
            way = np.array((.02 - .02*i, -sin(radians(a)), -cos(radians(a))))
            start = root + (.02 + .05*i, 0, 0)
            s.merge(plate([start + way*.12, start + way*long*.6, start + way*long], .62, .20, (1, .12, .12), ((0, .30), (.62, .98), (1, .86)), ((0, .8), (.62, 1.), (1, .5)), skew=(0, 0), section=lean_tier(), phase=(.5, .0, .5)[i], stations=2, sink=.03, tips=(0, .28)), flip)
        s.merge(joint(root + (.06, 0, 0), (1, 0, 0), .27, .40, 24), flip)
    root = np.array((0, 2.1, -4.05))
    s = m.node('Tail', root, 'Cart')
    s.merge(plate([root, root + (0, -.55, -.35), root + (0, -1.35, -.30)], .15, .2, (0, .2, -1), ((0, .8), (.6, .7), (1, .05)), section=lean_tier(), stations=6, phase=PART, crisp=False, swap=BODY))
    return m


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    machine = elephant()
    build(machine, 0 if 'draft' in args else 64, 1.2)
    whole, loose = share(machine)
    print('GLB of the volume of elephant %.0f%% are strokes' % (100*whole/(whole + loose)))
    save(machine, str(Path(args[0])/'elephant.glb'), 'Chassis', 45000)
