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


OCTAGON = np.array([(cos(t), sin(t)) for t in np.linspace(0, tau, 10, endpoint=False) + pi/10])


def foot(at, wide, tall=.56, turn_=0., phase=.25):
    """A pillar on a flared sole with three nails of polished steel. `at` is its middle on the ground."""
    at = np.array(at, float)
    s = Soup()
    rows = [(tall, .80, STEEL), (tall - .05, .92, CUT), (tall - .10, .94, LACQUER), (.20, 1.10, CUT), (.16, 1.14, LIGHT), (.11, 1.08, FLANK), (.0, 1.16, FLANK)]
    n, verts, faces, paint, uv, uv2, sharp = len(OCTAGON), [], [], [], [], [], []
    for y, r, _ in rows:
        verts += [at + (x*r*wide, y, z*r*wide*1.08) for x, z in OCTAGON]
    for i in range(len(rows) - 1):
        for j in range(n):
            k, m = (j + 1) % n, rows[i][2]
            faces.append((i*n + j, i*n + k, (i + 1)*n + k, (i + 1)*n + j))
            paint.append(m), uv.append([(m, .3)]*4), uv2.append([(.5, phase)]*4)
            sharp += [(i*n + j, (i + 1)*n + j), (i*n + j, i*n + k)]
    for ring in (range(n), range((len(rows) - 1)*n, len(rows)*n)):
        faces.append(tuple(ring)), paint.append(STEEL), uv.append([(STEEL, 0)]*n), uv2.append([(.5, phase)]*n)
        sharp += [(ring[j], ring[(j + 1) % n]) for j in range(n)]
    s.add(verts, faces, paint, uv, uv2, sharp)
    s.f = [f if np.dot(np.cross(np.subtract(s.v[f[1]], s.v[f[0]]), np.subtract(s.v[f[2]], s.v[f[0]])), np.mean([s.v[i] for i in f], 0) - at - (0, tall/2, 0)) > 0 else tuple(reversed(f)) for f in s.f]
    for a in (-42, 0, 42):
        a = radians(a + turn_)
        way = np.array((sin(a), 0, cos(a)))
        s.merge(plate([at + way*wide*.90 + (0, .40, 0), at + way*wide*1.24 + (0, .16, 0), at + way*wide*1.42 + (0, .03, 0)], .19, .20, (way + (0, 1.2, 0)), ((0, .6), (.4, 1), (1, .35)), section=lean_tier(), swap={LACQUER: CUT, LIGHT: STEEL}, stations=4, phase=phase, sink=0, skew=(0, 0), fine=1))
    return s


BODY = {LACQUER: SECOND}       # what runs away from the player is darker than the character


def elephant():
    m = Machine()
    armor = m.node('Armor')
    cart = m.node('Cart', (0, 0, 0), 'Armor')
    m.node('Iris', (0, 2.75, -2.1), 'Armor')
    m.soups['Iris'].merge(ball((0, 2.75, -2.1), .62, CORE, 12, 24))
    lean = lambda **k: dict(dict(section=lean_tier(), stations=8, sink=.04), **k)

    # ---- the skull: a frame with the ridge of the nose in its middle.
    s = m.node('Stroke_3', q(-1.56, 3.45), 'Armor')
    s.merge(plate([q(-1.56, 4.10, .02), q(-1.60, 3.45, .10), q(-1.52, 2.72, .02)], .29, 1.25, FACE, ((0, .70), (.3, 1.05), (1, .70)), ((0, .7), (.3, 1.), (1, .6)), (-.7, .5), phase=.25, rake=-.2))
    s = m.node('Stroke_4', q(0, 3.98), 'Armor')
    s.merge(plate([q(-1.24, 3.96, .02), q(.1, 4.0, .12), q(1.36, 4.04, .02)], .27, .85, FACE, ((0, .86), (.5, .92), (1, 1.)), skew=(.3, .4), phase=.5))
    s.merge(plate([q(1.56, 4.16, .02), q(1.62, 3.45, .10), q(1.50, 2.72, .02)], .30, 1.25, FACE, ((0, .74), (.3, 1.05), (1, .70)), ((0, .7), (.3, 1.), (1, .6)), (.7, -.5), phase=.25, rake=-.2))
    s = m.node('Stroke_5', q(0, 3.4), 'Armor')
    s.merge(plate([q(0, 3.72, .06), q(0, 3.4, .16), q(0, 3.12, .14)], .17, .55, FACE, ((0, .8), (.5, .9), (1, 1.05)), skew=(0, 0), phase=.25))
    s = m.node('Stroke_6', q(0, 2.86), 'Armor')
    s.merge(plate([q(-1.22, 2.86, .0), q(0, 2.84, .10), q(1.22, 2.86, .0)], .25, .85, FACE, ((0, .9), (.5, .95), (1, .9)), skew=(-.3, .3), phase=.25))
    for e in (-1, 1):
        s.merge(lamp(q(.30*e, 3.28, .10), q(1.12*e, 3.52, .0), .115, .10, FACE, phase=PART))
    armor.merge(bone([q(-1.3, 3.40, -.30), q(0, 3.35, -.25), q(1.3, 3.40, -.30)], .16, .16, FACE, mat=STEEL))

    # ---- the hump. 1 falls to the left, 2 lies across and turns down on the right.
    s = m.node('Stroke_1', q(-1.1, 4.8), 'Armor')
    s.merge(plate([q(-.42, 5.55, -.10), q(-1.02, 4.86, .12), q(-2.25, 4.16, .02)], .36, .95, FACE, ((0, .55), (.35, 1.06), (.7, .95), (1, .10)), ((0, .6), (.4, 1), (1, .2)), (-.5, .3)))
    t = m.node('Stroke_2', q(.3, 4.8), 'Armor')
    t.merge(plate([q(-.62, 4.90, .0), q(.3, 4.92, .10), q(1.12, 4.96, .0)], .29, .85, FACE, ((0, .8), (.6, .95), (1, 1.)), skew=(.4, -.9), phase=.5))
    t.merge(plate([q(1.10, 4.98, .02), q(.86, 4.66, .06), q(.36, 4.30, .0)], .27, .75, FACE, ((0, .9), (.35, 1.02), (1, .30)), skew=(-.5, .2), phase=.25))
    # The back: three plates like tiles from the hump to the tail. The left half of the body belongs to 1, the right one to 2.
    ridge = [np.array(p) for p in ((0, 4.42, -1.05), (0, 3.95, -2.15), (0, 3.10, -3.20), (0, 1.95, -3.95))]
    for i, (a, b) in enumerate(zip(ridge, ridge[1:])):
        way = unit(b - a)
        up = unit(np.array((0, 1, 0)) - way*way[1])
        s.merge(plate([a - way*.12 + up*.10*(2 - i)*.5, (a + b)/2 + up*.12, b + way*.10], (1.10, 1.08, .88)[i], .55, up, ((0, .84), (.3, 1.), (.8, .95), (1, .70)), skew=(0, 0), swap=BODY, phase=(.0, .5, .0)[i], tips=(.0, .30), stations=8))
    for e, soup in ((-1, s), (1, t)):
        flip = MIRROR if e < 0 else None
        out_ = np.array((1, .12, 0))
        for z, top, low, w in ((-1.30, 3.92, 1.95, .50), (-2.28, 3.55, 1.65, .52)):
            soup.merge(plate([(.92, top, z), (1.42, (top + low)/2 + .25, z - .10), (1.18, low, z + .10)], w, .50, lambda p, k: (1, .9 - 1.5*k, 0), ((0, .8), (.35, 1.05), (1, .55)), skew=(.3, -.5), swap=BODY, phase=.0, stations=8), flip)
    armor.merge(bone([(0, 3.4, -.6), (0, 3.5, -1.4), (0, 3.0, -2.6), (0, 2.2, -3.4)], .34, .34, (0, 1, .3), 8, STEEL))
    armor.merge(joint((0, 2.35, -.75), (1, 0, 0), .34, 1.9))
    cart.merge(joint((0, 2.25, -3.15), (1, 0, 0), .34, 2.1))

    # ---- the trunk.
    way = [q(-.10, 2.50, .22), q(.14, 2.12, .50), q(.34, 1.62, .78), q(.42, 1.10, .92), q(.34, .62, .98), q(.02, .30, 1.0), q(-.50, .38, 1.02)]
    names = ('Stroke_8', 'Trunk_2', 'Trunk_3')
    for i, name in enumerate(names):
        m.node(name, way[2*i], names[i - 1] if i else 'Armor')
    wide = (.37, .36, .34, .31, .28, .25)
    for i, (a, b) in enumerate(zip(way, way[1:])):
        d, soup = unit(b - a), m.soups[names[i//2]]
        side = np.cross(d, FACE)
        last = i == 5
        soup.merge(plate([a - d*.06, (a + b)/2, b + d*.06], wide[i], wide[i]*1.5, FACE, ((0, .82), (.35, 1.04), (1, .20 if last else .86)), ((0, .8), (.4, 1.), (1, .3 if last else .85)), skew=(0, 0), phase=(.0, .25)[i % 2], stations=5, tips=(.1, .35)))
    armor.merge(joint(q(-.06, 2.56, -.30), (1, 0, 0), .26, .9))

    # ---- the tusks.
    s = m.node('Stroke_7', q(-.36, 2.42), 'Armor')
    s.merge(edge_blade(q(-.38, 2.40, -.05), q(-2.35, 2.02, .75), FACE, .40, .20, phase=.0, sweep_=-.06))
    s = m.node('Stroke_9', q(-.10, 1.98), 'Armor')
    s.merge(edge_blade(q(-.02, 1.98, .05), q(-2.55, 1.02, .95), FACE, .46, .22, phase=.0, sweep_=-.05))
    s = m.node('Stroke_11', q(.60, 1.90), 'Armor')
    s.merge(edge_blade(q(.62, 1.88, .10), q(2.05, 2.62, .75), FACE, -.44, .22, phase=.0, sweep_=.08))

    # ---- the legs.
    for name, fore, rail, e, inner, elbow, ankle in (('Stroke_10', 'ForeL', 'RailL', -1, (.02, 1.52, .10), (-1.16, .98, .42), (-1.72, .52, .62)),
                                                     ('Stroke_12', 'ForeR', 'RailR', 1, (.62, 1.70, .10), (1.26, .98, .42), (1.92, .50, .62))):
        hip, inner, elbow, ankle = np.array((.72*e, 2.15, -.55)), np.array(inner), np.array(elbow), np.array(ankle)
        s = m.node(name, hip, 'Armor')
        s.merge(plate([inner, (inner + elbow)/2 + (0, .06, .08), elbow + (elbow - inner)*.06], .40, .95, FACE, ((0, .55), (.45, 1.0), (1, .95)), ((0, .6), (.4, 1), (1, .9)), skew=(-.5*e, 0), phase=.0))
        s.merge(bone([hip, (hip + elbow)/2 + (0, .0, -.10), elbow - (0, 0, .15)], .22, .30, FACE, mat=STEEL))
        s.merge(joint(hip, (1, 0, 0), .32, .70))
        s = m.node(fore, elbow, name)
        s.merge(joint(elbow - (0, 0, .10), (1, .3*e, 0), .30, .74))
        s.merge(plate([elbow + (.02*e, .02, .06), (elbow + ankle)/2 + (.02*e, .04, .08), ankle + (.02*e, -.06, 0)], .47, .95, FACE, ((0, .74), (.4, 1.06), (1, .86)), skew=(0, 0), phase=.5, stations=8))
        s = m.node(rail, ankle, fore)
        s.merge(foot((ankle[0] + .10*e, 0, ankle[2] + .02), .56, turn_=14*e))
    for side, e in (('L', -1), ('R', 1)):
        hip, knee, ankle = np.array((1.12*e, 2.25, -3.15)), np.array((1.26*e, 1.22, -2.80)), np.array((1.26*e, .52, -3.05))
        s = m.node('Leg' + side, hip, 'Cart')
        s.merge(plate([hip + (.12*e, .62, .10), (hip + knee)/2 + (.20*e, .2, .10), knee + (.14*e, .02, .05)], .66, .60, (e, .15, 0), ((0, .55), (.35, 1.06), (1, .62)), skew=(-.3, .3), swap=BODY, phase=.5, stations=8))
        s.merge(bone([hip, knee], .24, .30, mat=STEEL))
        s = m.node('Shin' + side, knee, 'Leg' + side)
        s.merge(joint(knee, (1, 0, 0), .30, .74))
        s.merge(plate([knee + (.05*e, .10, .20), (knee + ankle)/2 + (.05*e, 0, .22), ankle + (.05*e, -.06, .20)], .42, .80, (0, .1, 1), ((0, .8), (.4, 1.), (1, .9)), skew=(0, 0), swap=BODY, phase=.25, stations=6))
        s = m.node('Foot' + side, ankle, 'Shin' + side)
        s.merge(foot((ankle[0] + .05*e, 0, ankle[2]), .52, turn_=8*e))

    # ---- the ears, folded back along the neck: narrow lines from the front, two sails from the side.
    for side, e in (('L', -1), ('R', 1)):
        flip = MIRROR if e < 0 else None
        root = np.array((1.58, 3.25, -.55))
        s = m.node('Fin' + side, root*(e, 1, 1), 'Armor')
        for tip, w, z in (((1.92, 3.05, -2.05), .42, .0), ((1.98, 2.30, -2.10), .46, .05), ((1.92, 1.55, -1.60), .44, .10)):
            tip = np.array(tip)
            s.merge(plate([root + (z, 0, 0), (root*.45 + tip*.55) + (z + .05, 0, 0), tip], w, .22, (1, .1, .15), ((0, .35), (.55, 1.05), (1, .30)), skew=(0, 0), section=lean_tier(), phase=.25, stations=6, sink=.03), flip)
        s.merge(joint(root - (.05, 0, 0), (1, 0, 0), .26, .36), flip)
    root = np.array((0, 2.0, -3.95))
    s = m.node('Tail', root, 'Cart')
    s.merge(plate([root, root + (0, -.5, -.35), root + (0, -1.25, -.30)], .13, .2, (0, .2, -1), ((0, .8), (.6, .7), (1, .05)), section=lean_tier(), stations=8, phase=PART, crisp=False))
    return m


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    machine = elephant()
    build(machine, 0 if 'draft' in args else 64, 1.2)
    whole, loose = share(machine)
    print('GLB of the volume of elephant %.0f%% are strokes' % (100*whole/(whole + loose)))
    save(machine, str(Path(args[0])/'elephant.glb'), 'Chassis', 45000)
