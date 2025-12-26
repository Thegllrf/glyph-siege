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


STEEL = '7C7F88', '34373F'       # horns, teeth and claws: bare metal, not bone


def lamp(m, at, r=.035, out=(0, 0, 1), paint=HOT):
    """A small running light in a dark ring."""
    at, z = np.array(at, float), unit(out)
    x = unit(np.cross(z, (0, 1, 0) if abs(z[1]) < .9 else (1, 0, 0)))
    y = np.cross(z, x)
    ring = lambda k, h: [tuple(at + (x*cos(a) + y*sin(a))*r*k + z*h) for a in (pi/4 + i*pi/2 for i in range(4))]
    m.loft([ring(1.7, -.02), ring(1.4, .02)], LACQUER, (False, True))
    m.face(ring(1., .025), paint, 0., 1.)


def slit(m, a, b, wide, depth=.02):
    """A vent: a dark frame around a glowing gap, in the XY plane of the frame, from a to b at the height a[2]."""
    z = a[2]
    m.bar([a[:2], b[:2]], [wide*1.0]*2, z - .03, z + depth, .012, LACQUER, (EDGE, LACQUER), LACQUER)
    m.bar([np.array(a[:2])*.88 + np.array(b[:2])*.12, np.array(a[:2])*.12 + np.array(b[:2])*.88], [wide*.42]*2, z, z + depth + .004, .002, EMBER, EMBER, EMBER, 0., .9)


def blade(m, points, wide, out=(0, 0, 1), light=None, paint=(EDGE, IRON), glow=0.):
    """A flat horn that ends in a point, with a hot edge if it has a light."""
    p = np.array(points, float)
    for i, (a, b) in enumerate(zip(p, p[1:])):
        t = unit(b - a)
        s = unit(np.cross(t, out))
        n = np.cross(s, t)
        ring = lambda c, w: [tuple(c + s*x*w + n*y*w) for x, y in ((1, 0), (0, .24), (-1, 0), (0, -.24))]
        w0, w1 = wide[i], wide[i + 1]
        m.loft([ring(a, w0)[::-1], ring(b, w1)[::-1]], paint, (i == 0, i == len(p) - 2), .15 if glow else .7, glow)
        if light:
            for k in (1, -1):
                q = [a + s*w0*1.02, b + s*w1*1.02, b + s*w1*.70 + n*k*w1*.09, a + s*w0*.70 + n*k*w0*.09]
                m.face([tuple(c) for c in q[::k]], light, 0., 1.)


def rib(m, e, y, k):
    """From the spine round the side of the breastplate. Its claw holds the rim."""
    q = [np.array(v, float) for v in ((e*.70, y + .34, -1.30), (e*1.90, y + .24, -1.16), (e*2.66, y + .08, -.56), (e*2.62, y - .02, .10), (e*2.04, y - .08, .30))]
    tube(m, q, [.13*k]*5, LACQUER, 6, (0, 1, 0))
    for a, b, w, t in ((q[1], q[2], .30, .22), (q[2], q[3], .36, .24), (q[3], q[4], .32, .17)):
        m.limb(a*.94 + b*.06, a*.10 + b*.90, (w*.8*k, w*k, w*.62*k), (t*.8*k, t*k, t*.7*k), (IRON, LACQUER), (0, 1, 0))
    for c, r in ((q[2], .20), (q[3], .22)):
        tube(m, [c - (0, r*k, 0), c + (0, r*k, 0)], [r*.86*k]*2, (EDGE, IRON), 8)
    lamp(m, q[3] + (e*.02, 0, .19*k), .05)
    m.spike(q[4] + (e*.10, 0, -.02), q[4] + (-e*.20, -.02, -.10), .15*k, STEEL)


def cradle(m):
    """What makes the character part of the machine: a rim, ribs from the spine, and collar bones up to the neck."""
    for e in (-1, 1):
        # The rim of the breastplate in four pieces, with gaps for the ribs.
        for line in ([(1.52, 5.05), (.70, 5.05)], [(2.10, 4.66), (1.60, 5.02)], [(2.20, 3.02), (2.11, 4.55)], [(2.10, 1.05), (2.20, 2.88)], [(1.42, .62), (2.06, .92)]):
            line = mirror(line, e) if e > 0 else [(-x, y) for x, y in line][::-1]
            m.bar(line, [.085]*2, -.10, .24, .035, IRON, (EDGE, IRON), LACQUER)
        for y, k in ((3.92, 1.06), (2.98, 1.), (2.04, .92), (1.20, .80)):
            rib(m, e, y, k)
        # The collar bone: a joint on the corner, a strut with armour, and a ram below it.
        root, top = np.array((e*2.02, 4.78, -.30)), np.array((e*.62, 5.62, -.62))
        tube(m, [root - (0, 0, .34), root + (0, 0, .36)], [.36]*2, (EDGE, IRON), 10, (0, 1, 0))
        tube(m, [root + (0, 0, .36), root + (0, 0, .40)], [.22]*2, m.light, 8, (0, 1, 0), metal=0., glow=.7)
        m.limb(root, top, (.34, .46, .34), (.30, .40, .30), (IRON, LACQUER))
        o = [(e*2.02, 5.12), (e*1.86, 4.98), (e*.86, 5.50), (e*.70, 5.86), (e*1.20, 5.80)]
        m.plate(o if e < 0 else o[::-1], -.30, -.02, .06, IRON, (EDGE, IRON))
        o = [(e*1.78, 5.12), (e*1.02, 5.50), (e*1.00, 5.66), (e*1.24, 5.62)]
        m.plate(o if e < 0 else o[::-1], -.04, .03, .03, m.enamel[0], m.enamel[1:], m.enamel[2], .3)
        slit(m, (e*1.62, 5.30, .0), (e*1.12, 5.56, .0), .05)
        piston(m, root + (-e*.40, -.02, .10), np.array((e*.46, 5.34, -.20)), .085)
        # Struts back to the first link.
        m.limb((e*1.72, 4.70, -.70), (e*.44, 5.66, -1.24), (.20, .28, .20), (.18, .24, .18), (IRON, LACQUER))
        # Hooks under the lower rim and the plates of a skirt.
        m.limb((e*1.02, .16, -.46), (e*1.02, .40, .18), (.24, .28, .18), (.18, .22, .14), (IRON, LACQUER))
        m.spike((e*1.02, .36, .18), (e*1.02, .80, .30), .13, STEEL)
        o = [(e*.12, .56), (e*.80, .56), (e*.70, .22), (e*.34, .04)]
        m.plate(o if e < 0 else o[::-1], -.22, .08, .05, IRON, (EDGE, IRON))
        slit(m, (e*.36, .44, .08), (e*.66, .44, .08), .05)
    tube(m, [(0, 5.44, -.70), (0, 5.62, -1.02), (0, 5.74, -1.42)], [.66, .74, .62], (EDGE, IRON), 10, (1, 0, 0))
    m.plate([(0, .60), (.16, .44), (.10, -.02), (0, -.16), (-.10, -.02), (-.16, .44)][::-1], -.10, .16, .05, m.enamel[0], m.enamel[1:], m.enamel[2], .3)


def front(m):
    k = .72
    at = lambda q: (q[0]*k + .03, (q[1] - 3.13)*k + 2.85)
    written(m, [([at(q) for q in line], np.array(wide)*k) for line, wide in GLYPH], LOOSE, 1.35, .12)
    m.part((0, 2.85, -.4), stage=0, role='trunk')
    m.plate([(-1.35, .57), (1.45, .57), (2.12, .95), (2.24, 2.85), (2.12, 4.65), (1.50, 5.07), (-1.50, 5.07), (-2.12, 4.65), (-2.24, 2.85), (-2.12, .95)], -.30, 0., .09)
    cradle(m)
    m.frame = move(0, 2.85, 0)
    hump(m, 1.7, 1.7, 1.1)
    m.frame = np.eye(4)
    for i in range(4):      # the neck: hoops around a bellows
        y = 5.02 + .24*i
        tube(m, [(0, y, -.55), (0, y + .13, -.53)], [.54 - .03*i]*2, (EDGE, IRON), 8, (0, 0, 1))
        tube(m, [(0, y + .13, -.53), (0, y + .24, -.52)], [.38]*2, EMBER if i == 1 else LACQUER, 8, (0, 0, 1), caps=(False, False), metal=.4, glow=.6 if i == 1 else 0.)


def skull_plates(m):
    """An armoured snout along +Z, 2.7 long, the neck joint in the origin. Plates lie over a dark frame, light in the gaps."""
    ring = lambda w, h, y, z, top=.62: [(x*w, y + v*h, z) for x, v in ((-.72, -1), (.72, -1), (1, -.25), (top, 1), (-top, 1), (-1, -.25))]
    # The frame.
    m.loft([ring(.36, .32, .06, -.62), ring(.56, .42, .14, -.30), ring(.58, .40, .16, .20), ring(.38, .26, .10, .56), ring(.34, .20, .06, 1.20),
            ring(.36, .22, .08, 1.56), ring(.28, .16, .06, 1.74)], (IRON, LACQUER))
    m.face([(-.26, -.17, .30), (-.22, -.15, 1.62), (.22, -.15, 1.62), (.26, -.17, .30)][::-1], EMBER, 0., .8)     # the palate
    for i in range(5):      # with ribs, and the nozzle of the fire in the middle
        z, w = .48 + .24*i, .27 - .012*i
        m.limb((-w, -.17, z), (w, -.17, z), (.05, .05, .05), (.035, .035, .035), (EDGE, LACQUER), (0, -1, 0))
    tube(m, [(0, -.16, .30), (0, -.17, 1.50)], [.05, .04], LACQUER, 6, (0, 1, 0))
    tube(m, [(0, -.12, .16), (0, -.14, .44)], [.13, .10], (EDGE, IRON), 8, (0, 1, 0))
    kept = m.frame
    # The bridge of the nose in three plates, one over the other, and a crest like the fin of a helmet.
    for i, (z0, z1, w0, w1, y) in enumerate(((1.12, 1.80, .30, .22, .30), (.58, 1.20, .34, .32, .37), (.02, .68, .46, .36, .52))):
        m.frame = kept @ move(0, y, 0) @ turn('x', 9 if i < 2 else 16) @ FLAT
        m.plate([(-w0, z0), (w0, z0), (w1, z1 - .10), (w1*.6, z1), (-w1*.6, z1), (-w1, z1 - .10)], -.06, .07, .045, IRON, (EDGE, IRON))
        m.plate([(-.09, z0 + .10), (.09, z0 + .10), (.06, z1 - .16), (-.06, z1 - .16)], .05, .10, .02, m.enamel[0], m.enamel[1:], m.enamel[2], .3)
        for e in (-1, 1):
            rivet(m, (e*w0*.78, z0 + .10, .07), .032)
    m.frame = kept
    m.plate([(-.05, .74), (.05, .74), (.05, 1.20), (0, 1.62), (-.05, 1.20)], .16, .30, .02, IRON, (EDGE, EDGE))
    lamp(m, (0, .92, .31), .05)
    for e in (-1, 1):
        # The V of the brow. The optic is a slit below it, deep in its socket.
        blade(m, [(e*.10, .56, .96), (e*.50, .66, .52), (e*.92, .92, -.20), (e*1.16, 1.32, -1.05)], (.13, .17, .20, .01), (0, 1, -.3), EMBER)
        blade(m, [(e*.20, .74, .74), (e*.48, .84, .40), (e*.74, 1.08, -.10)], (.05, .07, .01), (0, 1, -.3), None, m.enamel[1::-1], .1)
        m.frame = kept @ move(e*.60, .36, .46) @ turn('y', e*50) @ turn('z', e*14) @ turn('x', -6) @ scaled(1.32)
        o = [(-.30, -.10), (.24, -.13), (.32, .03), (.22, .11), (-.26, .07)]
        m.plate(mirror(o, e), -.12, .03, .03, LACQUER, (EDGE, LACQUER))
        o = [(-.24, -.045), (.18, -.065), (.24, .015), (.16, .055), (-.21, .035)]
        m.face([(x, y, .038) for x, y in mirror(o, e)], EMBER, 0., 1.)
        o = [(-.05, -.036), (.09, -.042), (.12, .012), (.08, .034), (-.04, .028)]
        m.face([(x, y, .044) for x, y in mirror(o, e)], CORE, 0., 1.)
        for i in range(3):      # a row of sensors behind it
            lamp(m, (e*(.40 + .10*i), -.02 + .02*i, -.02 - .02*i), .024)
        # The cheek: two plates, with vents and the ram that drives the jaw.
        m.frame = kept @ move(e*.62, .02, -.06) @ turn('y', e*78)
        o = [(-.52, -.28), (.30, -.34), (.50, -.06), (.36, .26), (-.44, .20)]
        m.plate(mirror(o, -e), -.06, .07, .05, IRON, (EDGE, IRON))
        o = [(-.40, -.16), (.06, -.20), (.10, .10), (-.34, .10)]
        m.plate(mirror(o, -e), .05, .12, .03, LACQUER, (EDGE, LACQUER))
        for i in range(3):
            slit(m, (-e*(.17 + .11*i), -.20, .07), (-e*(.20 + .11*i), .15, .07), .055)
        m.frame = kept
        piston(m, (e*.74, .16, -.42), (e*.50, -.30, .52), .062)
        # The side of the snout: a plate with three vents.
        m.frame = kept @ move(e*.37, .06, 1.02) @ turn('y', e*86)
        o = [(-.60, -.16), (.42, -.14), (.50, .06), (-.50, .14)]
        m.plate(mirror(o, -e), -.05, .045, .03, IRON, (EDGE, IRON))
        for i in range(3):
            slit(m, (e*(.02 - .15*i), -.02, .045), (e*(.05 - .15*i), .09, .045), .040)
        m.frame = kept
        tube(m, [(e*.40, -.085, .50), (e*.40, -.085, 1.10), (e*.40, -.075, 1.60)], [.026]*3, HOT, 4, (0, 1, 0), metal=0., glow=1.)      # the fire on the lip
        m.spike((e*.22, .26, 1.62), (e*.40, .56, 1.38), .12, (EDGE, IRON))
        m.face([(e*.12, .18, 1.80), (e*.26, .16, 1.76), (e*.22, .06, 1.82)][::e], EMBER, 0., 1.)       # nostrils
        for i, z in enumerate((.62, .88, 1.14, 1.40, 1.64)):        # shears, not teeth
            m.spike((e*(.35 - .03*(i == 4)), -.10, z), (e*.37, -.42 - .22*(i == 4), z + .07), .085 + .025*(i == 4), STEEL)
        # Antlers of steel like the crest of a helmet: wide and swept back, with a joint at every fork and a hot wire in front.
        q = [np.array((e*x, y, z)) for x, y, z in ((.32, .60, -.10), (.86, .98, -.52), (1.42, 1.18, -.84), (2.10, 1.62, -1.00))]
        w = (.22, .19, .15, .02)
        for i, (a, b) in enumerate(zip(q, q[1:])):
            m.limb(a, b, (w[i], (w[i] + w[i + 1])*.60, w[i + 1]), (w[i]*.8, (w[i] + w[i + 1])*.45, w[i + 1]*.8), STEEL)
            up = np.array((0, .02, 1.))
            tube(m, [a*.88 + b*.12 + up*w[i]*.80, a*.5 + b*.5 + up*(w[i] + w[i + 1])*.47, a*.08 + b*.92 + up*w[i + 1]*.8], [.030, .034, .012], EMBER, 4, (0, 1, 0), metal=0., glow=1.)
            if i:
                tube(m, [a - (0, 0, w[i]*1.1), a + (0, 0, w[i]*1.1)], [w[i]*1.15]*2, (EDGE, LACQUER), 8, (0, 1, 0))
                lamp(m, a + (0, 0, w[i]*1.12), w[i]*.5)
        for a, b, t in (((.86, .98, -.52), (.98, 1.62, -.74), .13), ((1.42, 1.18, -.84), (2.02, 1.08, -.70), .12), ((1.76, 1.40, -.92), (1.72, 1.92, -1.06), .09)):
            blade(m, [(e*a[0], *a[1:]), (e*(a[0] + b[0])/2, (a[1] + b[1])/2, (a[2] + b[2])/2), (e*b[0], *b[1:])], (t, t*.8, .01), (0, 0, 1), None, STEEL)
        for i, (a, far) in enumerate(((-40, .9), (-14, 1.15), (14, 1.25))):      # the mane: exhaust blades
            t = np.array((e*cos(a*pi/180), sin(a*pi/180), -.62))
            c = np.array((e*.50, .02 + .14*i, -.30))
            blade(m, [c, c + t*.55*far, c + t*far], (.20, .17, .01), (0, 0, 1), EMBER)


def jaw_plates(m):
    ring = lambda w, h, y, z: [(x*w, y + v*h, z) for x, v in ((-.6, -1), (.6, -1), (1, .3), (.8, 1), (-.8, 1), (-1, .3))]
    m.loft([ring(.42, .14, -.34, .0), ring(.40, .15, -.36, .46), ring(.29, .10, -.38, 1.10), ring(.30, .12, -.36, 1.44), ring(.18, .07, -.32, 1.64)], (IRON, LACQUER))
    m.face([(-.24, -.215, .30), (.24, -.215, .30), (.18, -.225, 1.40), (-.18, -.225, 1.40)][::-1], EMBER, 0., .9)
    kept = m.frame
    for e in (-1, 1):
        m.frame = kept @ move(e*.38, -.36, .74) @ turn('y', e*80)
        o = [(-.86, -.10), (.60, -.18), (.72, .02), (.52, .12), (-.76, .10)]
        m.plate(mirror(o, -e), -.05, .06, .035, IRON, (EDGE, IRON))
        for x in (-.60, -.10, .40):
            rivet(m, (-e*x, -.02, .06), .032)
        slit(m, (e*.62, -.05, .06), (-e*.44, -.10, .06), .055)
        m.frame = kept
        for i, z in enumerate((.70, .98, 1.26, 1.52)):
            m.spike((e*(.28 - .05*(i == 3)), -.24, z), (e*.30, .02 + .14*(i == 3), z + .04), .07, STEEL)
        blade(m, [(e*.44, -.36, .20), (e*.76, -.50, -.16), (e*1.0, -.44, -.62)], (.15, .13, .01), (0, 1, 0))
    m.plate([(-.16, -.42), (.16, -.42), (.12, -.52), (0, -.58), (-.12, -.52)], .70, 1.30, .04, IRON, (EDGE, IRON))


def whisker(m, e):
    """An antenna: a cable with rings, hot at its end."""
    q = [np.array((e*(.40 + .30*t + .75*t*t), .06 + .62*sin(2.6*t) - .15*t, 1.50 - .3*t - 1.5*t*t)) for t in np.linspace(0, 1.25, 9)]
    tube(m, q[:7], [.050, .046, .042, .038, .034, .030, .026], (EDGE, LACQUER), 5, (0, 1, 0), caps=(False, False))
    for i in (1, 3, 5):
        w = unit(q[i + 1] - q[i])
        tube(m, [q[i] - w*.05, q[i] + w*.05], [.075 - .006*i]*2, IRON, 6, (0, 1, 0))
    tube(m, q[6:], [.030, .022, .004], EMBER, 5, (0, 1, 0), metal=0., glow=1.)


def foreleg(m, e):
    """Reaches out beside the character, five claws spread."""
    shoulder, elbow, wrist = (np.array(v, float)*(e, 1, 1) for v in ((1.90, 1.60, -.10), (2.86, 1.16, .05), (2.92, .72, .85)))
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
        m.spike(k, k + t*.35 + (0, -.44, .30), .105, STEEL)


BIG = np.diag((1.52, 1.52, 1.36, 1.))      # the head beside the character


def dragon():
    m = lord('dragon')
    front(m)
    neck = np.array((.0, 6.08, -.20))
    for note, make in (('head', skull_plates), ('jaw', jaw_plates)):
        m.part(neck + (0, .1 if note == 'head' else -.36, .5), stage=0, role=note, pivot=[float(v) for v in neck])
        m.frame = move(*neck) @ BIG
        make(m)
        m.frame = np.eye(4)
    for e in (-1, 1):
        m.part(neck + (e*1.0, .4, 1.0), stage=0, role='whisker', side=e, pivot=[float(v) for v in neck])
        m.frame = move(*neck) @ BIG
        whisker(m, e)
        m.frame = np.eye(4)
        m.part((e*2.6, 1.1, .5), stage=0, role='arm', side=e, pivot=[e*1.90, 1.60, -.10])
        foreleg(m, e)
    return m


# ------------------------------------------------------------ the body, y is up, it flies along +Z

def section(r, z, flat=.92):
    return [(cos(a)*r, sin(a)*r*flat, z) for a in (pi/8 + k*pi/4 for k in range(8))]


def panel(m, a, r, outline, back, front, bevel=.03, **paint):
    """A plate on the hull at the angle a, 0 on its back. y of the outline points forward."""
    m.frame = turn('z', a) @ move(0, r, 0) @ FLAT
    m.plate(outline, back, front, bevel, **paint)


def link():
    """A frame of hoops and spars around a burning core, with armour on it. The bellows and four rams at its front end
    reach into the link before it. A channel of fire runs along its back."""
    m = lord('link')
    m.ground = 9.
    m.part((0, 0, 0), stage=0, role='link')
    m.loft([section(.40, -.60), section(.46, -.44), section(.46, .40), section(.38, .52)], LACQUER)
    for z in (-.21, .24):       # the core shines through the gaps
        tube(m, [(0, 0, z - .07), (0, 0, z + .07)], [.50]*2, m.light, 8, (0, 1, 0), caps=(False, False), metal=0., glow=.75)
    for z, w in ((-.50, .10), (.02, .08), (.42, .10)):      # hoops
        m.loft([section(.52, z - w*.6), section(.62, z - w*.3), section(.62, z + w*.3), section(.52, z + w*.6)], (EDGE, IRON), (False, False))
    for i, z in enumerate((.52, .62, .72, .82)):            # bellows
        tube(m, [(0, 0, z), (0, 0, z + .06)], [.36 - .02*i]*2, (EDGE, LACQUER) if i % 2 else LACQUER, 8, (0, 1, 0))
    for a in (48, 132, 228, 312):
        d = np.array((sin(a*pi/180), cos(a*pi/180), 0))
        piston(m, d*.50 + (0, 0, .22), d*.40 + (0, 0, .96), .060)
        tube(m, [d*.50 + (0, 0, .20), d*.50 + (0, 0, .30)], [.095]*2, (EDGE, IRON), 6)
    m.frame = FLAT.copy()
    m.frame[1, 3] = .56
    fire(m, [(0, -.62), (0, .54)], np.array([.12, .12]), .0, .08)
    for e in (-1, 1):
        m.bar([(e*.20, -.62), (e*.20, .54)], [.055]*2, -.06, .15, .025, m.enamel[0], m.enamel[1:], m.enamel[2], .3, .10)
    for z in (-.30, .20):       # clamps over the channel
        m.bar([(-.28, z), (.28, z)], [.045]*2, .0, .19, .02, IRON, (EDGE, IRON), LACQUER)
    side = [(-.17, -.42), (.17, -.42), (.20, .22), (.12, .36), (-.12, .36), (-.20, .22)]
    for e in (-1, 1):
        panel(m, -e*90, .57, side, -.04, .07, face=IRON)
        for y in (-.26, -.12, .02):
            slit(m, (-.11, y, .07), (.11, y, .07), .040)
        lamp(m, (0, .24, .075), .034)
        panel(m, -e*138, .57, side, -.04, .06, face=LACQUER)
        for y in (-.32, .16):
            rivet(m, (0, y, .06), .038)
        m.frame = np.eye(4)
        # Fins on hinges.
        tube(m, [(e*.40, .50, -.30), (e*.40, .50, .20)], [.075]*2, (EDGE, IRON), 6, (0, 1, 0))
        blade(m, [(e*.42, .54, .06), (e*.62, .92, -.22), (e*.74, 1.20, -.74)], (.17, .14, .01), (e*.8, -.5, 0))
        blade(m, [(e*.58, -.26, .10), (e*.90, -.42, -.22), (e*1.04, -.40, -.64)], (.14, .12, .01), (0, 1, 0))
    panel(m, 180, .56, [(-.22, -.44), (.22, -.44), (.22, .34), (-.22, .34)], -.04, .05, face=IRON)      # the belly
    for y in (-.28, -.08, .12):
        m.bar([(-.18, y), (.18, y)], [.045]*2, .02, .10, .02, IRON, (EDGE, LACQUER), LACQUER)
    m.frame = np.eye(4)
    return m


def scale():
    """The armour over the back of a link: steel in two layers, a painted panel, a vent. It comes off first."""
    m = lord('scale')
    m.ground = 9.
    m.part((0, .7, 0), stage=1, role='scale')
    for z, w, y in ((-.32, .52, .72), (.22, .60, .80)):
        for e in (-1, 1):
            m.frame = move(0, y, z) @ turn('z', -e*27) @ turn('x', 9) @ FLAT
            o = [(.13, -.40), (w*.62, -.32), (w, .04), (w*.88, .30), (.13, .34)]
            m.plate(mirror(o, e), -.05, .05, .04, IRON, (EDGE, IRON))
            o = [(.17, -.26), (w*.56, -.20), (w*.80, .04), (w*.72, .22), (.17, .25)]
            m.plate(mirror(o, e), .03, .10, .03, LACQUER, (EDGE, LACQUER))
            o = [(.20, -.03), (w*.70, .0), (w*.66, .17), (.20, .20)]
            m.plate(mirror(o, e), .09, .125, .02, m.enamel[0], m.enamel[1:], m.enamel[2], .3, .06)
            slit(m, (e*.22, -.13, .10), (e*w*.56, -.10, .10), .030)
            for x, v in ((w*.60, -.26), (w*.90, .06)):
                rivet(m, (e*x, v, .05), .032)
    m.frame = np.eye(4)
    m.plate([(-.05, .70), (.05, .70), (.05, 1.05), (-.05, 1.05)], -.42, .22, .02, IRON, (EDGE, IRON))
    blade(m, [(0, .86, .20), (0, 1.14, -.12), (0, 1.40, -.62)], (.15, .14, .01), (1, 0, 0))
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
            m.spike(heel, heel + t*(.6 if a == 160 else 1.) + (0, -.06, 0), .09, STEEL)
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
