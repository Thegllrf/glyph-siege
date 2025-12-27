"""字骨變形 象, the war elephant: it looks at the player, and the twelve strokes are its body.

3, 4, 5 and 6 are the skull with an eye on each side of its ridge, 8 is the trunk, 7, 9 and 11 are the tusks,
10 and 12 the forelegs that pound, 1 and 2 the crest on the brow. Behind the neck the back, the ribs and the hind legs
run away from the player, so that they show from the side and not in the character.

    ./build.sh elephant.py [draft]

The character lies on a plane that leans back by LEAN, half way between the two cameras of the game.
Stroke_10 > ForeL > RailL and Stroke_12 > ForeR > RailR are the forelegs, LegL/R > ShinL/R > FootL/R the hind legs,
Stroke_8 > Trunk_2 > Trunk_3 the trunk, Stroke_1 > BackL and Stroke_2 > BackR the body, FinL/R the ears. The strokes hang on Armor.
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


HEAD = .45      # the head stands this far in front of the plane, so that there is a neck behind it


def h(u, v, lift=0.):
    return q(u, v, lift + HEAD)


def calm(w, d, side=0, rise=.20):
    """A broad face that looks up to the light and one low fold: from the front no slot of light, no steep flank.
    `side` puts the fold near one edge. The relief depends on the width only, however deep the plate is."""
    r = w/d
    half = [(.62, .25, CUT), (.69, .25 - .09*r, FLANK), (.74, -.10, FLANK), (.70, -.72, LIGHT), (.60, -.84, FLANK), (.44, -1., FLANK)]
    pts = [(.34*side + .03, .25 + rise*r, LACQUER)] + half
    pts += [(-half[i][0], half[i][1], half[i - 1][2] if i else LACQUER) for i in range(len(half) - 1, -1, -1)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [0, 1, len(pts) - 1]


def tile(path, w, d, front=FACE, keys=((0, .74), (.35, 1.05), (1, .80)), thick=None, side=0, rise=.20, bare=False, **more):
    """A plate whose folds across and in depth lie on the same lines, so that it needs few corners. `w` is half of
    what is seen. A `bare` one wears no hairlines."""
    thick = thick or tuple((t, .30 + .70*min(1., k)) for t, k in keys)
    s = plate(path, w/.74, d, front, keys, thick, **dict(dict(stations=3, skew=(0, 0), section=calm(w/.74, d, side, rise), phase=.25), **more))
    if bare:
        s.size = [(long, 0., 0.) for long, _, _ in s.size]
    return s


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
    s = drum(at, wide, [(.62, .78, FLANK), (.20, 1.03, CUT), (.15, 1.03, FLANK), (.0, 1.08, FLANK)], .25)
    spin = lambda a: np.array((sin(radians(a + turn_)), 0, cos(radians(a + turn_))))
    way = spin(0)
    s.merge(tile([at + way*wide*.10 + (0, .82, 0), at + way*wide*.80 + (0, .58, 0), at + way*wide*1.12 + (0, .20, 0)], wide*.84, .34, way + (0, 1.3, 0), ((0, .74), (.5, 1.), (1, .94)), swap=swap, bare=True))
    for a in (-46, 0, 46):
        s.merge(plate([at + spin(a)*wide*1.10 + (0, .27, 0), at + spin(a)*wide*1.30 + (0, .02, 0)], wide*.34, .13, spin(a) + (0, .6, 0), ((0, .75), (.5, 1.), (1, .85)), section=lean_tier(), swap={LACQUER: CUT, LIGHT: STEEL}, stations=2, phase=.25, sink=0, skew=(0, 0), fine=1))
    return s


def tusk(points, w, d):
    """A short sheath of lacquer, and out of it the bare tusk that bends up to its point."""
    at = lambda *t: list(curve(points, np.array(t)))
    s = tile(at(0, .20, .42), w*1.12, d, FACE, ((0, .70), (.6, 1.), (1, .94)), tips=(.1, .3), bare=True)
    return s.merge(tile(at(.38, .54, .70, .85, 1.), w, d*.8, FACE, ((0, .92), (.3, .92), (.6, .70), (.85, .36), (1, .02)), ((0, .9), (.3, .9), (.6, .7), (.85, .4), (1, .03)), bare=True, swap=IVORY, stations=9, sink=0, fine=1, crisp=False))


IVORY = {LACQUER: CUT, LIGHT: CUT, FLANK: CUT}
BODY = {LACQUER: SECOND}                    # what runs away from the player is darker than the character
BACK = {LACQUER: FLANK, CUT: FLANK, LIGHT: FLANK}         # and the back is the calm dark ground of the crest


def elephant():
    m = Machine()
    armor = m.node('Armor')
    cart = m.node('Cart', (0, 0, 0), 'Armor')
    heart = np.array((.16, 1.75, -1.0))     # In the chest, behind the trunk.
    m.node('Iris', heart, 'Armor')
    m.soups['Iris'].merge(ball(heart, .36, CORE, 10, 20))

    # ---- the skull: a frame with two dark windows and an eye in each.
    wall_ = ((0, .86), (.35, 1.03), (1, .80))
    s = m.node('Stroke_3', h(-1.60, 3.45), 'Armor')
    s.merge(tile([h(-1.60, 4.36), h(-1.65, 3.62, .06), h(-1.54, 2.62)], .35, 1.05, FACE, wall_, side=1, skew=(-.3, .4), rake=-.2, caps=(FLANK, FLANK)))
    s = m.node('Stroke_4', h(0, 4.2), 'Armor')
    s.merge(tile([h(-1.28, 4.20, .02), h(.06, 4.23, .06), h(1.42, 4.26, .02)], .30, .55, FACE, ((0, .94), (.5, .96), (1, 1.)), side=1, skew=(.2, .5), phase=.5))
    s.merge(tile([h(1.64, 4.40), h(1.68, 3.62, .06), h(1.55, 2.62)], .36, 1.05, FACE, wall_, side=-1, skew=(.5, -.4), rake=-.2, caps=(FLANK, FLANK)))
    s = m.node('Stroke_5', h(0, 3.5), 'Armor')
    s.merge(tile([h(0, 3.96, .02), h(0, 3.5, .08), h(0, 3.06, .06)], .125, .40, FACE, ((0, .9), (.5, .95), (1, 1.05)), bare=True))
    s = m.node('Stroke_6', h(0, 2.82), 'Armor')
    s.merge(tile([h(-1.26, 2.82), h(0, 2.80, .05), h(1.26, 2.82)], .29, .55, FACE, ((0, .96), (.5, .98), (1, .96)), side=1, skew=(-.2, .2)))
    for e in (-1, 1):
        s.merge(lamp(h(.30*e, 3.36, .0), h(1.10*e, 3.68, -.08), .135, .08, FACE, fine=8))
    armor.merge(bone([h(-1.35, 3.50, -.42), h(0, 3.50, -.40), h(1.35, 3.50, -.42)], .52, .14, FACE, mat=SHELL))

    # ---- the crest on the brow. 1 is a blade that rises from its corner, 2 a bar with a hook that ends on the skull.
    s = m.node('Stroke_1', h(-1.1, 4.8), 'Armor')
    s.merge(tile([h(-.20, 6.05, -.02), h(-.78, 5.44, .10), h(-1.42, 4.92, .10), h(-2.30, 4.40, .0)], .37, .50, FACE, ((0, .06), (.30, .92), (.62, 1.04), (1, .30)), side=1, phase=.0, tips=(.4, .3), skew=(0, .4), sink=.03))
    t = m.node('Stroke_2', h(.3, 4.8), 'Armor')
    t.merge(tile([h(-.72, 5.16, .02), h(.3, 5.18, .06), h(1.30, 5.20, .02)], .28, .50, FACE, ((0, .92), (.6, .98), (1, 1.)), side=1, skew=(.4, -.8), phase=.5))
    t.merge(tile([h(1.27, 5.26, .03), h(1.10, 4.90, .05), h(.66, 4.46, .02)], .26, .48, FACE, ((0, .95), (.4, 1.02), (1, .40)), skew=(-.5, .2), bare=True))
    t.merge(bone([h(-1.30, 4.70, -.26), h(0, 4.76, -.26), h(1.0, 4.74, -.26)], .34, .12, FACE, mat=SHELL))

    # ---- the body behind the neck. Its left half belongs to 1, the right one to 2, but it does not nod with them.
    left, right = m.node('BackL', h(-1.1, 4.8), 'Stroke_1'), m.node('BackR', h(.3, 4.8), 'Stroke_2')
    ridge = [np.array(p) for p in ((0, 3.36, -1.62), (0, 3.56, -2.40), (0, 3.04, -3.30), (0, 1.95, -3.90))]
    for i, (a, b) in enumerate(zip(ridge, ridge[1:])):
        way = unit(b - a)
        up = unit(np.array((0, 1, 0)) - way*way[1])
        left.merge(tile([a - way*.10 + up*.05*(2 - i), (a + b)/2 + up*.10, b + way*.20], (.88, .94, .86)[i], .55, up, ((0, .80), (.4, 1.), (1, .80)), swap=BACK, tips=(.0, .20), bare=True, caps=(FLANK, FLANK)))
    for e, soup in ((-1, left), (1, right)):
        flip = MIRROR if e < 0 else None
        for z, top, low, w in ((-1.86, 3.34, 1.66, .44), (-2.62, 3.38, 1.56, .46), (-3.30, 3.06, 1.90, .42)):
            soup.merge(tile([(.74, top, z), (1.36, (top + low)/2 + .35, z), (1.18, low, z + .06)], w, .45, lambda p, k: (1, .9 - 1.5*k, 0), ((0, .84), (.35, 1.04), (1, .70)), side=e, swap=BODY), flip)
    armor.merge(bone([(0, 2.45, -1.3), (0, 2.50, -2.4), (0, 2.20, -3.5)], .84, .76, (0, 1, 0), 8, STEEL))
    armor.merge(joint((0, 2.80, -1.10), (0, .15, 1), .74, .80))
    armor.merge(joint((0, 2.30, -.95), (1, 0, 0), .32, 2.0))
    cart.merge(joint((0, 2.30, -3.25), (1, 0, 0), .34, 2.1))

    # ---- the trunk: six rings, the last one curls.
    way = [h(-.04, 2.56, .16), h(.16, 2.10, .42), h(.34, 1.60, .66), h(.42, 1.10, .74), h(.34, .62, .72), h(.0, .30, .72), h(-.54, .42, .76)]
    names = ('Stroke_8', 'Trunk_2', 'Trunk_3')
    for i, name in enumerate(names):
        m.node(name, way[2*i], names[i - 1] if i else 'Armor')
    for i, (a, b) in enumerate(zip(way, way[1:])):
        d, wide = unit(b - a), (.40, .385, .365, .335, .30, .26)[i]
        m.soups[names[i//2]].merge(tile([a - d*.05, (a + b)/2, b + d*.07], wide, wide*1.5, FACE, ((0, .84), (.35, 1.03), (1, .18 if i == 5 else .90)), phase=(.25, .0, .25, .25, .25, .25)[i], stations=2, tips=(.1, .30), bare=i != 1, rise=.30))
    armor.merge(joint(h(0, 2.56, -.35), (1, 0, 0), .24, .8))

    # ---- the tusks: far out, up at their ends and clear of the legs.
    m.node('Stroke_7', h(-.40, 2.32), 'Armor').merge(tusk([h(-.34, 2.36, .0), h(-1.10, 2.22, .14), h(-2.00, 2.34, .34), h(-2.70, 2.92, .58)], .185, .34))
    m.node('Stroke_9', h(-.16, 1.95), 'Armor').merge(tusk([h(-.10, 2.02, .06), h(-1.05, 1.66, .28), h(-2.15, 1.66, .56), h(-3.02, 2.24, .88)], .215, .40))
    m.node('Stroke_11', h(.62, 1.95), 'Armor').merge(tusk([h(.52, 1.92, .06), h(1.30, 1.86, .28), h(2.08, 2.18, .54), h(2.62, 2.94, .84)], .215, .40))

    # ---- the legs. The upper plate is the stroke, the outer one its shoulder. The elbow lies behind the plates and
    # is bent, so that a step has room.
    for name, fore, rail, e, inner, bend, ankle in (('Stroke_10', 'ForeL', 'RailL', -1, (-.16, 1.42, .30), (-1.14, .98, .48), (-1.72, .60, .58)),
                                                    ('Stroke_12', 'ForeR', 'RailR', 1, (.52, 1.62, .22), (1.24, 1.02, .46), (1.86, .58, .58))):
        hip, elbow = np.array((.86*e, 2.32, -.62)), np.array((1.22*e, 1.14, -.45))
        inner, bend, ankle = np.array(inner), np.array(bend), np.array(ankle)
        s = m.node(name, hip, 'Armor')
        s.merge(tile([inner, (inner + bend)/2 + (0, .05, .07), bend + (bend - inner)*.06], .33, .60, FACE, ((0, .60), (.45, 1.0), (1, .98)), side=-e, skew=(-.5*e, 0)))
        s.merge(tile([hip + (.42*e, .74, -.72), (hip + elbow)/2 + (.44*e, .22, -.42), elbow + (.16*e, -.12, .0)], .52, .45, (e, .12, 0), ((0, .72), (.35, 1.05), (1, .62)), swap=BODY, phase=.0))
        s.merge(bone([hip, (hip + elbow)/2 + (0, .0, -.06), elbow], .22, .30, FACE, mat=STEEL))
        s = m.node(fore, elbow, name)
        s.merge(joint(elbow, (1, .3*e, 0), .30, .74, 24))
        s.merge(tile([bend + (.02*e, .04, .06), (bend + ankle)/2 + (.02*e, .04, .08), ankle + (.04*e, -.10, 0)], .39, .70, FACE, ((0, .80), (.4, 1.04), (1, .90)), side=-e))
        s = m.node(rail, ankle, fore)
        s.merge(foot((ankle[0] + .12*e, 0, ankle[2] + .02), .52, turn_=30*e))
    for side, e in (('L', -1), ('R', 1)):
        hip, knee, ankle = np.array((1.12*e, 2.30, -3.25)), np.array((1.24*e, 1.25, -2.90)), np.array((1.24*e, .60, -3.15))
        s = m.node('Leg' + side, hip, 'Cart')
        s.merge(tile([hip + (.26*e, .62, -.10), (hip + knee)/2 + (.30*e, .2, .0), knee + (.16*e, .02, .05)], .58, .62, (e, .15, 0), ((0, .62), (.35, 1.06), (1, .68)), swap=BODY, phase=.0))
        s.merge(bone([hip, knee], .24, .30, mat=STEEL))
        s = m.node('Shin' + side, knee, 'Leg' + side)
        s.merge(joint(knee, (1, 0, 0), .30, .74, 24))
        s.merge(tile([knee + (.05*e, .10, .20), (knee + ankle)/2 + (.05*e, 0, .22), ankle + (.05*e, -.10, .20)], .36, .80, (0, .1, 1), ((0, .8), (.4, 1.), (1, .9)), swap=BODY, bare=True))
        s = m.node('Foot' + side, ankle, 'Shin' + side)
        s.merge(foot((ankle[0] + .05*e, 0, ankle[2]), .52, turn_=12*e, swap=BODY))

    # ---- the ears hang behind the cheeks: from the front they are hidden, from the side two fans in front of the neck.
    for side, e in (('L', -1), ('R', 1)):
        flip = MIRROR if e < 0 else None
        root = np.array((1.70, 3.42, -.52))
        s = m.node('Fin' + side, root*(e, 1, 1), 'Armor')
        for i, (a, long) in enumerate(((44, 1.25), (70, 1.60), (96, 1.45))):
            way = np.array((.03 - .02*i, -sin(radians(a)), -cos(radians(a))))
            start = root + (.02 + .05*i, 0, 0)
            s.merge(plate([start + way*.12, start + way*long*.6, start + way*long], .52, .20, (1, .12, .12), ((0, .34), (.62, .98), (1, .80)), ((0, .8), (.62, 1.), (1, .5)), skew=(0, 0), section=lean_tier(), phase=(.25, .5, .25)[i], stations=2, sink=.03, tips=(0, .28)), flip)
        s.merge(joint(root + (.06, 0, 0), (1, 0, 0), .25, .40, 24), flip)
    root = np.array((0, 1.95, -3.98))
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
