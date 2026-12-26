"""龍, the machine that comes after the victory: a breastplate with the character, a head, and a body of links.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/dragon.py -- [output.glb]

Same hand, paint and notes as lords.py. The front stands on the board like the lords. A link of the body, its
armour, the haunches and the tail lie around the origin and fly along +Z. The fire along the back of the links
goes on where the last stroke of the character ends.
"""
import sys
from math import cos, pi, sin
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lords import *  # noqa: E402,F403

# Seven strokes lie above each other on the right side: they keep the same distance.
GLYPH = [
    ([(-1.50, 5.92), (-1.24, 5.36)], [.34, .42]), ([(-2.62, 4.98), (-.18, 4.98)], [.36, .42]),
    ([(-2.10, 4.62), (-1.86, 4.12)], [.28, .36]), ([(-.62, 4.66), (-.96, 4.12)], [.34, .22]), ([(-2.78, 3.86), (-.06, 3.86)], [.38, .44]),
    ([(-2.12, 3.34), (-2.12, 1.70), (-2.30, .34)], [.40, .42, .16]), ([(-1.94, 3.18), (-.52, 3.18), (-.52, .62), (-1.08, .66)], [.38, .42, .44, .12]),
    ([(-1.86, 2.40), (-.76, 2.40)], [.32, .32]), ([(-1.86, 1.62), (-.76, 1.62)], [.32, .32]),
    ([(.42, 5.96), (.42, 4.06)], [.40, .44]), ([(.66, 5.22), (2.42, 5.22)], [.34, .40]),
    ([(.66, 4.40), (2.10, 4.40), (2.10, 3.50)], [.34, .40, .40]), ([(.68, 3.62), (1.86, 3.62)], [.34, .34]),
    ([(.42, 3.80), (.42, .52), (2.44, .52), (2.70, 1.30)], [.42, .46, .46, .12]),
    ([(.70, 2.86), (2.20, 2.86)], [.32, .36]), ([(.70, 2.12), (2.20, 2.12)], [.32, .36]), ([(.70, 1.38), (2.20, 1.38)], [.32, .36])]
LOOSE = [(4, 0, .08, .44, 1), (13, 0, .10, .40, 1), (10, 0, .40, .92, 1), (6, 1, .16, .52, 1),
         (1, 0, .52, .92, 2), (13, 1, .22, .80, 2), (5, 0, .10, .74, 2), (9, 0, .10, .56, 2)]


def blade(m, points, wide, out=(0, 0, 1), light=None):
    """A flat horn that ends in a point, with a hot edge if it has a light."""
    p = np.array(points, float)
    for i, (a, b) in enumerate(zip(p, p[1:])):
        t = unit(b - a)
        s = unit(np.cross(t, out))
        n = np.cross(s, t)
        ring = lambda c, w: [tuple(c + s*x*w + n*y*w) for x, y in ((1, 0), (0, .24), (-1, 0), (0, -.24))]
        w0, w1 = wide[i], wide[i + 1]
        m.loft([ring(a, w0)[::-1], ring(b, w1)[::-1]], (EDGE, IRON), (i == 0, i == len(p) - 2))
        if light:
            for k in (1, -1):
                q = [a + s*w0*1.02, b + s*w1*1.02, b + s*w1*.70 + n*k*w1*.09, a + s*w0*.70 + n*k*w0*.09]
                m.face([tuple(c) for c in q[::k]], light, 0., 1.)


def front(m):
    written(m, GLYPH, LOOSE, 1.6, .16)
    m.part((0, 3.1, -.5), stage=0, role='trunk')
    m.plate([(-1.30, .16), (1.90, .16), (2.86, .62), (2.92, 3.10), (2.74, 5.30), (2.10, 5.86), (-1.86, 5.86), (-2.86, 5.10), (-3.0, 3.70), (-2.62, 2.90), (-2.62, .62)], -.34, 0., .10)
    m.frame = move(0, 3.2, 0)
    hump(m, 2.35, 2.2, 1.5)
    m.frame = np.eye(4)
    rivets(m, (2.78, 1.0, 0), (2.80, 5.0, 0), 8)
    rivets(m, (-2.50, .9, 0), (-2.50, 2.7, 0), 5)
    rivets(m, (-1.5, 5.72, 0), (-.2, 5.72, 0), 4)
    for e in (-1, 1):       # the mane: overlapping lames, and blades that spread like a sunburst
        m.part((e*3.2, 3.6, -.3), stage=0, role='guard', side=e)
        for i, (y, x, up) in enumerate(((5.35, 2.52, 1.30), (4.45, 2.78, .90), (3.50, 2.80, .42), (2.55, 2.70, -.06))):
            o = [(x - .42, y - .62), (x + .10, y - .58), (x + .46, y - .10), (x + .40, y + .34), (x - .42, y + .42)]
            m.plate(mirror(o, e), -.52 - .05*i, -.10 - .05*i, .05, IRON, (EDGE, IRON))
            for a, b in ((x - .22, y - .42), (x + .22, y - .06)):
                rivet(m, (e*a, b, -.10 - .05*i), .05)
            far = 1.55 - .16*i
            q = [(e*(x + .22), y, -.34), (e*(x + .22 + far*.55), y + up*.45, -.46), (e*(x + .22 + far), y + up, -.74)]
            blade(m, q if e > 0 else q, (.26, .22, .01), (0, 0, 1), EMBER if i % 2 == 0 else None)


def skull_plates(m):
    """Snout along +Z, 2.7 long, the neck joint in the origin."""
    ring = lambda w, h, y, z, top=.62: [(x*w, y + v*h, z) for x, v in ((-.72, -1), (.72, -1), (1, -.25), (top, 1), (-top, 1), (-1, -.25))]
    m.loft([ring(.40, .36, .06, -.62), ring(.66, .52, .16, -.30), ring(.70, .50, .20, .16), ring(.46, .34, .12, .52), ring(.40, .25, .08, 1.18),
            ring(.46, .30, .12, 1.52), ring(.34, .20, .08, 1.80)], (EDGE, LACQUER))
    m.face([(-.30, -.20, .30), (-.24, -.18, 1.62), (.24, -.18, 1.62), (.30, -.20, .30)][::-1], EMBER, 0., .8)     # the palate
    for e in (-1, 1):
        # A brow like a blade over the eye, that runs back into a crest.
        blade(m, [(e*.10, .50, .98), (e*.52, .58, .40), (e*.86, .74, -.30), (e*1.02, 1.02, -1.10)], (.10, .20, .20, .01), (0, 1, -.2))
        q = [(e*.565, .30, .50), (e*.665, .30, .20), (e*.705, .47, .22), (e*.60, .47, .50)]
        m.face(q if e < 0 else q[::-1], HOT, 0., 1.)
        m.spike((e*.24, .30, 1.60), (e*.40, .58, 1.44), .12)
        m.face([(e*.13, .22, 1.755), (e*.27, .20, 1.72), (e*.24, .10, 1.80)][::e], EMBER, 0., 1.)       # nostrils
        for i, z in enumerate((.62, .88, 1.14, 1.40, 1.64)):
            m.spike((e*(.36 - .03*(i == 4)), -.12, z), (e*.37, -.44 - .16*(i == 4), z + .05), .075 + .02*(i == 4), BONE)
        # Antlers.
        horn(m, [(e*.34, .56, -.18), (e*.70, 1.10, -.62), (e*.98, 1.72, -.80), (e*1.52, 2.26, -.66)], [.17, .15, .11, .01], (0, 0, 1))
        for a, b, w in (((.62, .98, -.50), (1.26, 1.24, -.36), .11), ((.92, 1.58, -.76), (.74, 2.24, -.70), .10), ((1.16, 1.90, -.74), (1.74, 1.88, -.60), .08)):
            m.spike((e*a[0], *a[1:]), (e*b[0], *b[1:]), w, BONE)
        # The collar: iron and fire by turns.
        for i, (a, up) in enumerate(((-34, .1), (-2, .5), (30, .9))):
            t = np.array((e*cos(a*pi/180), sin(a*pi/180), -.72))
            c = np.array((e*.52, .10 + .16*i, -.26))
            blade(m, [c, c + t*.62, c + t*1.15], (.22, .19, .01), (0, 0, 1), EMBER)
    for i, (z, h) in enumerate(((.44, .34), (.04, .52), (-.36, .60))):
        m.spike((0, .52 + .10*(i > 0), z), (0, .62 + h, z - .42), .12, m.enamel[:2][::-1], .15, .2)


def jaw_plates(m):
    ring = lambda w, h, y, z: [(x*w, y + v*h, z) for x, v in ((-.6, -1), (.6, -1), (1, .3), (.8, 1), (-.8, 1), (-1, .3))]
    m.loft([ring(.46, .16, -.34, .0), ring(.44, .17, -.36, .46), ring(.33, .12, -.38, 1.10), ring(.34, .14, -.36, 1.44), ring(.20, .08, -.32, 1.66)], (EDGE, LACQUER))
    m.face([(-.27, -.205, .30), (.27, -.205, .30), (.20, -.215, 1.40), (-.20, -.215, 1.40)][::-1], EMBER, 0., .9)
    for e in (-1, 1):
        for i, z in enumerate((.70, .98, 1.26, 1.52)):
            m.spike((e*(.29 - .05*(i == 3)), -.24, z), (e*.31, .02 + .12*(i == 3), z + .03), .065, BONE)
        blade(m, [(e*.40, -.34, .20), (e*.74, -.46, -.16), (e*.98, -.40, -.62)], (.17, .15, .01), (0, 1, 0), EMBER)
    for x, z, far in ((-.16, 1.0, .50), (.16, 1.0, .50), (0, 1.36, .72)):     # the beard
        m.spike((x, -.46, z), (x*1.4, -.50 - far, z - .10), .09, EMBER, 0., .8)


def whisker(m, e):
    q = [(e*(.40 + .30*t + .75*t*t), .06 + .62*sin(2.6*t) - .15*t, 1.50 - .3*t - 1.5*t*t) for t in np.linspace(0, 1.25, 8)]
    tube(m, q, [.060, .055, .050, .044, .038, .030, .020, .004], EMBER, 5, (0, 1, 0), metal=0., glow=.85)


def foreleg(m, e):
    """Reaches out beside the character, five claws spread."""
    shoulder, elbow, wrist = (np.array(v, float)*(e, 1, 1) for v in ((2.70, 2.10, -.40), (3.62, 1.52, -.42), (3.62, .92, .50)))
    m.limb(shoulder, elbow, (.26, .34, .26), (.26, .32, .24), (IRON, LACQUER))
    piston(m, shoulder + (e*.1, -.30, .20), elbow + (-e*.1, -.24, .24), .07)
    tube(m, [elbow - (0, 0, .28), elbow + (0, 0, .28)], [.30]*2, (EDGE, IRON), 8, (0, 1, 0))
    tube(m, [elbow + (0, 0, .28), elbow + (0, 0, .30)], [.17]*2, m.light, 8, (0, 1, 0), metal=0., glow=.7)
    m.spike(elbow + (e*.12, .12, -.1), elbow + (e*.72, .62, -.42), .16)
    way = unit(wrist - elbow)
    m.limb(elbow + way*.1, wrist, (.28, .40, .27), (.26, .36, .25), (EDGE, IRON))
    c = elbow*.4 + wrist*.6
    tube(m, [c - way*.06, c + way*.06], [.41]*2, (EDGE, LACQUER), 8, way=way)
    tube(m, [c + way*.06, c + way*.09], [.37]*2, m.light, 8, way=way, metal=0., glow=.7)
    m.limb(wrist, wrist + way*.34, (.28, .36, .28), (.20, .24, .16), (IRON, LACQUER))
    palm = wrist + way*.28
    for a in (-58, -26, 4, 34, 150):
        t = turn('z', a)[:3, :3] @ (0, .52, 0) + np.array((0, -.10, .42))
        k = palm + t*.62
        m.limb(palm + t*.1, k, (.10, .13, .10), (.10, .12, .09), (EDGE, IRON))
        m.spike(k, k + t*.35 + (0, -.44, .30), .105, BONE)


def dragon():
    m = lord('dragon')
    front(m)
    neck = np.array((.0, 6.05, -.15))
    for note, make in (('head', skull_plates), ('jaw', jaw_plates)):
        m.part(neck + (0, .1 if note == 'head' else -.36, .5), stage=0, role=note, pivot=[float(v) for v in neck])
        m.frame = move(*neck) @ scaled(1.12)
        make(m)
        m.frame = np.eye(4)
    for e in (-1, 1):
        m.part(neck + (e*1.0, .4, 1.0), stage=0, role='whisker', side=e, pivot=[float(v) for v in neck])
        m.frame = move(*neck) @ scaled(1.12)
        whisker(m, e)
        m.frame = np.eye(4)
        m.part((e*3.4, 1.4, 0), stage=0, role='arm', side=e, pivot=[e*2.70, 2.10, -.40])
        foreleg(m, e)
    return m


# ------------------------------------------------------------ the body, y is up, it flies along +Z

def section(r, z, flat=.92):
    return [(cos(a)*r, sin(a)*r*flat, z) for a in (pi/8 + k*pi/4 for k in range(8))]


def link():
    """A drum with ribs. A burning channel between two enamel rails runs along its back."""
    m = lord('link')
    m.ground = 9.
    m.part((0, 0, 0), stage=0, role='link')
    m.loft([section(.34, -.72), section(.40, -.56)], LACQUER, (True, False))
    m.loft([section(.52, -.56), section(.62, -.30), section(.64, .22), section(.50, .50)], (IRON, LACQUER), (True, True))
    tube(m, [(0, 0, .50), (0, 0, .60)], [.40, .40], m.light, 8, (0, 1, 0), metal=0., glow=.9)
    tube(m, [(0, 0, .58), (0, 0, .72)], [.30, .30], (EDGE, IRON), 8, (0, 1, 0))
    for z in (-.34, .20):       # ribs
        m.loft([section(.66, z - .07), section(.72, z - .03), section(.72, z + .05), section(.66, z + .09)], (EDGE, IRON), (False, False))
    m.frame = FLAT.copy()
    m.frame[1, 3] = .58
    fire(m, [(0, -.70), (0, .60)], np.array([.125, .125]), .0, .07)
    for e in (-1, 1):
        m.bar([(e*.20, -.70), (e*.20, .60)], [.065]*2, -.06, .17, .03, m.enamel[0], m.enamel[1:], m.enamel[2], .15, .12)
    for e in (-1, 1):
        m.frame = move(e*.60, -.02, -.06) @ turn('y', e*90)
        grille(m, 0, 0, .15, .17, 2, .0)
        m.frame = np.eye(4)
        blade(m, [(e*.36, .52, .10), (e*.60, .92, -.20), (e*.74, 1.22, -.74)], (.20, .15, .01), (e*.8, -.5, 0))
        blade(m, [(e*.60, -.26, .14), (e*.92, -.42, -.20), (e*1.08, -.40, -.66)], (.16, .13, .01), (0, 1, 0))
    return m


def scale():
    """The armour over the back of a link. It comes off first."""
    m = lord('scale')
    m.ground = 9.
    m.part((0, .7, 0), stage=1, role='scale')
    for z, w, y in ((-.34, .52, .70), (.22, .58, .76)):
        for e in (-1, 1):
            m.frame = move(0, y, z) @ turn('z', -e*24) @ turn('x', 9) @ FLAT
            o = [(.05, -.40), (w*.62, -.30), (w, .06), (w*.86, .32), (.05, .36)]
            m.plate(mirror(o, e), -.03, .06, .035, IRON, (EDGE, IRON))
            for x, v in ((w*.55, -.16), (w*.78, .16)):
                rivet(m, (e*x, v, .06), .04)
    m.frame = np.eye(4)
    m.spike((0, .74, .10), (0, 1.36, -.52), .15, (EDGE, IRON))
    return m


def haunch():
    """Both hind legs, stretched out backwards. The joint is in the origin."""
    m = lord('haunch')
    m.ground = 9.
    m.part((0, 0, 0), stage=0, role='haunch')
    for e in (-1, 1):
        hip, knee, heel = (np.array(v, float)*(e, 1, 1) for v in ((.50, -.10, .10), (1.16, -.42, -.12), (1.22, -.86, -.86)))
        m.limb(hip, knee, (.24, .30, .20), (.22, .28, .18), (IRON, LACQUER))
        tube(m, [knee - (.2, 0, 0), knee + (.2, 0, 0)], [.21]*2, (EDGE, IRON), 8, (0, 1, 0))
        m.limb(knee, heel, (.20, .28, .15), (.18, .24, .14), (EDGE, IRON))
        m.spike(knee, knee + (e*.18, .46, -.30), .12)
        for a in (-40, -10, 20, 160):
            t = turn('x', 60)[:3, :3] @ turn('y', a)[:3, :3] @ np.array((0, 0, .50))
            m.spike(heel, heel + t*(.6 if a == 160 else 1.) + (0, -.06, 0), .09, BONE)
    return m


def tail():
    """The last link: it narrows into a fan of blades around a flame."""
    m = lord('tail')
    m.ground = 9.
    m.part((0, 0, -.6), stage=0, role='tail')
    m.loft([section(.10, -1.20), section(.34, -.40), section(.46, .10), section(.36, .46)], (IRON, LACQUER))
    tube(m, [(0, 0, .46), (0, 0, .58)], [.28]*2, m.light, 8, (0, 1, 0), metal=0., glow=.9)
    for a, far in ((0, 1.7), (52, 1.35), (-52, 1.35), (104, .95), (-104, .95)):
        m.frame = turn('z', a)
        blade(m, [(0, .22, -.30), (0, .62, -.80), (0, .30 + far*.5, -.80 - far)], (.24, .26, .01), (1, 0, 0), EMBER)
    m.frame = np.eye(4)
    m.spike((0, 0, -1.10), (0, 0, -2.30), .13, HOT, 0., 1.)
    return m


if __name__ == '__main__':
    forge([dragon, link, scale, haunch, tail], 'game/dragon/dragon.glb')
