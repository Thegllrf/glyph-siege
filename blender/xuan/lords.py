"""The two lords of the cinnabar army: the giant 死 and the general 將.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/lords.py -- [output.glb]

Same hand and paint as ranks.py, but every stroke, plate and limb is a piece of its own, because they fall apart.
What makes them look big are details of the size a man would need: rivets, louvres, chains, pistons.
A piece notes its place `at`, the damage `stage` in which it falls (0: at the end), and for a limb
its `role`, its `side` and the joint `pivot`. Metres, origin on the board under the middle.
"""
import sys
from math import cos, pi, sin
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from foes import *  # noqa: E402,F403

BLOOD = '4E0B06', '92301A', '1E0403'        # darker than the crowd, the light comes from the cracks


def lord(name):
    m = Machine(name, 0.)
    m.enamel, m.shade = BLOOD, 1.1
    return m


def scaled(k):
    return np.diag((k, k, k, 1.))


def beam(m, line, wide, k, base):
    """A stroke of the crowd at k times its thickness, cracked every metre or so."""
    p = np.array(line, float)
    n = max(1, round(np.linalg.norm(np.diff(p, axis=0), axis=1).sum()/.85))
    rng = np.random.default_rng(int(abs(p.sum())*100))
    kept, m.frame = m.frame, m.frame @ scaled(k)
    m.stroke(p/k, np.array(wide)/k, [(i + rng.uniform(-.16, .16))/n for i in range(1, n)], base/k)
    m.frame = kept


def cover(m, line, wide, base):
    """An outer plate bolted over a stroke."""
    a, b = np.array(line, float)
    way = unit(b - a)
    side = np.array((-way[1], way[0]))
    m.bar([a, b], [wide*.54]*2, base - .16, base + .02, .04, IRON, (EDGE, IRON), LACQUER)
    # Two rails with the fire between them: the line of the character runs on over the plate.
    for e in (-1, 1):
        off = side*e*wide*.30
        m.bar([a + way*.05 + off, b - way*.05 + off], [wide*.19]*2, base, base + .11, .04, m.enamel[0], m.enamel[1:], m.enamel[2], .15, .12)
        for q in (a + way*.16, b - way*.16):
            rivet(m, (*(q + off), base + .10), .04)
    m.bar([a, b], [wide*.055]*2, base, base + .05, .01, m.light, m.light, m.light, 0., 1.)


def rivet(m, at, r=.045):
    x, y, z = at
    ring = lambda k, h: [(x + cos(a)*r*k, y + sin(a)*r*k, z + h) for a in (pi/5*2*i for i in range(5))]
    m.loft([ring(1., 0.), ring(.62, .035)], (EDGE, IRON), (False, True))


def rivets(m, a, b, n, r=.045):
    for t in np.linspace(0, 1, n):
        rivet(m, np.array(a, float)*(1 - t) + np.array(b, float)*t, r)


def grille(m, x, y, w, h, n, z, light=None):
    """Fire behind louvres."""
    m.face([(x - w, y - h, z), (x + w, y - h, z), (x + w, y + h, z), (x - w, y + h, z)], light or m.light, 0., 1.)
    m.bar([(x - w, y - h), (x + w, y - h), (x + w, y + h), (x - w, y + h), (x - w, y - h)], [.05]*5, z - .05, z + .12, .03, IRON, (EDGE, IRON), LACQUER)
    for i in range(1, n + 1):
        at = y - h + 2*h*i/(n + 1)
        m.bar([(x - w, at), (x + w, at)], [h/(n + 1)*.62]*2, z - .02, z + .09, .02, IRON, (EDGE, LACQUER), LACQUER)


def chain(m, spots, size=.17):
    """One link per spot, every second one turned by 90 degrees."""
    p = np.array(spots, float)
    for i, c in enumerate(p):
        t = unit(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])
        s = unit(np.cross(t, (0, 0, 1) if abs(t[2]) < .8 else (1, 0, 0)))
        n = np.cross(s, t)
        s, n = (s, n) if i % 2 else (n, s)
        loop = [c + t*a*size + s*b*size for a, b in ((.75, 0), (.42, .42), (-.42, .42), (-.75, 0), (-.42, -.42), (.42, -.42), (.75, 0))]
        tube(m, loop, [size*.15]*7, (EDGE, LACQUER), 4, tuple(n), caps=(False, False))


def hang(a, b, n, sag):
    a, b = np.array(a, float), np.array(b, float)
    return [a*(1 - t) + b*t - np.array((0, 4*sag*t*(1 - t), 0)) for t in np.linspace(0, 1, n)]


def piston(m, a, b, r=.07):
    a, b = np.array(a, float), np.array(b, float)
    c = a*.45 + b*.55
    out = (0, 0, 1) if abs(unit(b - a)[2]) < .9 else (0, 1, 0)
    tube(m, [a, c], [r, r], IRON, 6, out)
    tube(m, [c, b], [r*.55, r*.55], BONE, 6, out)


def mirror(o, e):
    return o if e > 0 else [(-a, b) for a, b in o[::-1]]


def pauldron(m, e, at, size=1., lames=2):
    """Overlapping shoulder plates with fire between them and three spikes."""
    kept, s = m.frame, size
    m.frame = kept @ move(*at) @ turn('y', e*24) @ turn('z', -e*12) @ scaled(s)
    for i in reversed(range(lames)):
        y, k = -.52*(i + 1), 1 - .12*i
        o = [(-.46*k, y - .22), (.36*k, y - .32), (.60*k, y - .02), (.52*k, y + .30), (-.48*k, y + .30)]
        m.plate(mirror(o, e), -.36, .16 - .05*i, .05, IRON, (EDGE, IRON))
        m.bar([(-.42*k, y + .27), (.50*k, y + .27)][::1 if e > 0 else 1], [.03, .03], .0, .165 - .05*i, .01, m.light, m.light, m.light, 0., 1.)
        for x in (-.34, .0, .34):
            rivet(m, (e*x*k, y - .16, .16 - .05*i))
    o = [(-.58, -.34), (.44, -.46), (.76, -.04), (.58, .46), (.02, .64), (-.56, .46)]
    m.plate(mirror(o, e), -.50, .26, .08, IRON, (EDGE, IRON))
    o = [(-.34, -.16), (.30, -.24), (.48, .0), (.36, .26), (.02, .38), (-.34, .26)]
    m.plate(mirror(o, e), .20, .34, .05, LACQUER, (EDGE, IRON))
    for x, y in ((-.46, -.24), (.40, -.36), (.62, -.04), (.50, .36), (.02, .52), (-.46, .36)):
        rivet(m, (e*x, y, .25), .05)
    for a, b in (((-.18, .50, -.12), (-.10, 1.20, -.26)), ((.28, .50, -.12), (.62, 1.22, -.28)), ((.60, .20, -.12), (1.26, .60, -.24))):
        m.spike((e*a[0], *a[1:]), (e*b[0], *b[1:]), .15)
    m.frame = kept


def fist(m, e, shoulder, elbow, wrist, size=1.):
    """Upper arm, a drum for an elbow, a forearm like a battering ram and a fist with spikes."""
    s, shoulder, elbow, wrist = size, *(np.array(v, float)*(e, 1, 1) for v in (shoulder, elbow, wrist))
    m.limb(shoulder, elbow, (.24*s, .30*s, .24*s), (.24*s, .28*s, .22*s), (IRON, LACQUER))
    piston(m, shoulder + (e*.20*s, -.1, .22*s), elbow + (e*.24*s, .1, .20*s), .07*s)
    tube(m, [elbow - (0, 0, .30*s), elbow + (0, 0, .30*s)], [.30*s]*2, (EDGE, IRON), 8, (0, 1, 0))
    tube(m, [elbow + (0, 0, .30*s), elbow + (0, 0, .32*s)], [.17*s]*2, m.light, 8, (0, 1, 0), metal=0., glow=1.)
    way = unit(wrist - elbow)
    a = elbow + way*.12
    m.limb(a, wrist, (.30*s, .50*s, .36*s), (.28*s, .44*s, .34*s), (EDGE, IRON))
    for t in (.52, .68, .84):       # hoops with a crack of fire
        c = a*(1 - t) + wrist*t
        tube(m, [c - way*.05, c + way*.05], [(.60 - .16*t)*s]*2, (EDGE, LACQUER), 8, way=way)
        tube(m, [c + way*.05, c + way*.08], [(.55 - .16*t)*s]*2, m.light, 8, way=way, metal=0., glow=1.)
    end = wrist + way*.50*s
    m.limb(wrist, end, (.34*s, .44*s, .36*s), (.34*s, .42*s, .32*s), (IRON, LACQUER))
    side = unit(np.cross(way, (0, 0, 1)))
    for x in (-.26, 0., .26):
        q = end + side*x*s - way*.1
        m.spike(q + np.array((0, 0, .12))*s, q + (way*.44 + np.array((0, 0, .20)))*s, .11*s)
    return end


def pillar(m, e, hip, knee, foot, size=1.):
    """A leg like a crane: thigh, knee drum, shin with a greave, a foot with three claws."""
    s, hip, knee, foot = size, *(np.array(v, float)*(e, 1, 1) for v in (hip, knee, foot))
    m.limb(hip, knee, (.30*s, .36*s, .30*s), (.28*s, .32*s, .28*s), (IRON, LACQUER))
    m.limb(knee + (0, .16*s, 0), foot + (0, .16, 0), (.30*s, .46*s, .34*s), (.28*s, .38*s, .30*s), (EDGE, IRON))
    piston(m, hip + (e*.1, -.1, .24*s), foot + (-e*.26*s, .3, .24*s), .07*s)
    kept = m.frame
    m.frame = kept @ move(*(knee + (0, .02, .32*s)))
    m.plate([(-.20*s, -.24*s), (.20*s, -.24*s), (.30*s, .10*s), (0, .42*s), (-.30*s, .10*s)], -.10, .10, .05, IRON, (EDGE, IRON))
    m.frame = kept
    c = knee*.45 + foot*.55
    m.bar([(c[0] - .14*s, c[1]), (c[0] + .14*s, c[1])], [.035*s]*2, c[2] + .2*s, c[2] + .42*s, .01, m.light, m.light, m.light, 0., 1.)
    m.limb(foot + (0, .13*s, -.36*s), foot + (0, .13*s, .34*s), (.30*s, .44*s, .36*s), (.13*s, .16*s, .11*s), (EDGE, IRON), (0, 1, 0))
    for a in (-26, 0, 26):
        d = turn('y', a)[:3, :3] @ (0, 0, 1)
        m.spike(foot + d*.28*s + (0, .13*s, 0), foot + d*.66*s + (0, .02, 0), .13*s)


# ------------------------------------------------------------ 死

GIANT = [
    ([(-2.12, 4.18), (-.02, 4.18)], [.56, .66]), ([(.02, 4.18), (2.12, 4.18)], [.66, .60]),
    ([(-.72, 3.80), (-1.12, 2.98), (-2.00, 2.20)], [.46, .50, .20]), ([(-.95, 2.98), (.10, 2.98)], [.46, .50]),
    ([(.10, 3.10), (-.38, 1.62)], [.50, .54]), ([(-.38, 1.72), (-1.86, .28)], [.56, .18]), ([(-1.22, 2.14), (-.70, 1.62)], [.44, .30]),
    ([(2.06, 3.10), (1.02, 2.18)], [.54, .34]), ([(.86, 3.66), (.86, 1.76)], [.54, .60]),
    ([(.86, 1.82), (.86, .34), (2.06, .34)], [.58, .60, .56]), ([(2.02, .16), (2.14, 1.16)], [.52, .16])]
# Stroke, segment, from, to, and the damage stage.
GIANT_LOOSE = [(0, 0, .16, .62, 1), (8, 0, .10, .52, 1), (5, 0, .30, .74, 1), (1, 0, .36, .84, 2), (4, 0, .16, .80, 2), (9, 0, .10, .74, 2), (2, 1, .14, .70, 2)]


def written(m, strokes, loose, k, base):
    for line, wide in strokes:
        m.part((*np.mean(line, 0), 0), stage=0)
        beam(m, line, wide, k, base)
    front = base + .15*k
    for i, seg, a, b, stage in loose:
        line, wide = strokes[i]
        p, q = np.array(line[seg]), np.array(line[seg + 1])
        ends = p + (q - p)*a, p + (q - p)*b
        m.part((*np.mean(ends, 0), front), stage=stage)
        cover(m, ends, wide[seg]*(1 - a) + wide[seg + 1]*a, front + .02)


def giant():
    m = lord('giant')
    written(m, GIANT, GIANT_LOOSE, 2.3, .08)
    m.part((0, 3.15, -.5), stage=0, role='trunk')     # the chest, with two chimneys
    m.plate([(-1.78, 2.22), (1.78, 2.22), (2.20, 2.90), (2.14, 3.75), (1.56, 4.20), (-1.56, 4.20), (-2.14, 3.75), (-2.20, 2.90)], -.30, 0., .10)
    m.frame = move(0, 3.15, 0)
    hump(m, 1.8, .95, 1.05)
    m.frame = np.eye(4)
    for e in (-1, 1):
        q = [(e*1.15, 3.8, -.72), (e*1.25, 4.75, -.78), (e*1.42, 5.35, -.84)]
        tube(m, q, [.24, .22, .22], (IRON, LACQUER), 8)
        for t in (.2, .7):
            c = np.array(q[1])*(1 - t) + np.array(q[2])*t
            w = unit(np.array(q[2]) - q[1])
            tube(m, [c - w*.05, c + w*.05], [.28]*2, (EDGE, IRON), 8, way=w)
        tube(m, [q[2], np.array(q[2]) + w*.02], [.17]*2, m.light, 8, metal=0., glow=1.)
        rivets(m, (e*1.96, 2.90, 0), (e*1.96, 3.62, 0), 4)
        rivets(m, (e*.40, 2.34, 0), (e*.40, 3.70, 0), 6)
    m.part((0, 1.35, -.45), stage=0, role='trunk')    # the belly, a furnace
    m.plate([(-1.12, .46), (1.12, .46), (1.58, .92), (1.80, 2.18), (-1.80, 2.18), (-1.58, .92)], -.30, 0., .10)
    m.frame = move(0, 1.32, 0)
    hump(m, 1.42, .82, 1.0)
    m.frame = np.eye(4)
    grille(m, .02, .86, .40, .30, 3, .02)
    rivets(m, (-1.44, 1.10, 0), (-1.62, 2.06, 0), 4)
    rivets(m, (1.40, 1.10, 0), (1.62, 2.06, 0), 4)
    m.part((0, 4.95, 0), stage=0, role='head')
    m.frame = move(0, 5.02, .02) @ turn('x', -8) @ np.diag((1, 1, .8, 1.))
    skull(m, 2.25, False)
    pair(m, [((.18, .44, -.10), (.26, 1.14, -.34)), ((.44, .28, -.16), (.98, .94, -.42))], .15)
    m.frame = np.eye(4)
    for e in (-1, 1):
        m.part((e*2.42, 3.95, -.1), stage=0, role='guard', side=e)
        pauldron(m, e, (e*2.46, 3.98, -.10))
        m.part((e*2.62, 2.40, 0), stage=0, role='arm', side=e, pivot=[e*2.42, 3.60, -.15])
        end = fist(m, e, (2.42, 3.55, -.20), (2.86, 2.50, -.12), (2.78, 1.45, .16))
        chain(m, hang((e*3.10, 1.62, .22), (e*3.16, .52, .26), 6, 0), .20)
        m.part((e*1.65, .85, 0), stage=0, role='leg', side=e, pivot=[e*1.30, 1.40, -.2])
        pillar(m, e, (1.20, 1.40, -.22), (1.78, 1.12, -.08), (1.72, 0, .0))
    return m


# ------------------------------------------------------------ 將, the first four strokes are its left half

GENERAL = [
    ([(-1.90, 5.25), (-1.90, 3.70), (-1.10, 3.70)], [.36, .42, .38]), ([(-2.35, 2.55), (-1.18, 2.55)], [.38, .42]),
    ([(-1.80, 2.36), (-1.88, 1.35), (-2.34, .16)], [.42, .44, .14]), ([(-.98, 5.50), (-.98, .18)], [.44, .48]),
    ([(.68, 5.55), (.18, 4.80), (-.56, 4.24)], [.38, .42, .14]), ([(.62, 4.92), (2.02, 4.92), (1.18, 3.74), (-.56, 2.94)], [.38, .44, .42, .14]),
    ([(.52, 4.44), (1.06, 4.06)], [.36, .26]), ([(-.12, 3.98), (.42, 3.56)], [.36, .26]), ([(-.50, 2.34), (2.36, 2.34)], [.40, .48]),
    ([(1.60, 3.18), (1.60, .24), (.72, .30)], [.44, .50, .16]), ([(-.02, 1.84), (.62, .94)], [.44, .30])]
GENERAL_LOOSE = [
    (3, 0, .05, .28, 1), (8, 0, .05, .36, 1), (5, 0, .16, .84, 1), (2, 1, .10, .60, 1), (9, 0, .52, .86, 1), (10, 0, .12, .80, 1),
    (3, 0, .64, .95, 2), (8, 0, .80, .98, 2), (5, 2, .10, .60, 2), (0, 0, .08, .80, 2), (4, 1, .06, .60, 2), (1, 0, .08, .80, 2)]
RING = 3.05


def annulus(m, r0, r1, back, front, n, bevel, face=IRON, rim=(EDGE, IRON), side=LACQUER, metal=.7, glow=0.):
    at = lambda r, k, z: (r*cos(2*pi*k/n), r*sin(2*pi*k/n), z)
    for k in range(n):
        for (ra, za), (rb, zb), paint in (((r0, back), (r0, front - bevel), side), ((r0, front - bevel), (r0 + bevel, front), rim),
                                          ((r0 + bevel, front), (r1 - bevel, front), face), ((r1 - bevel, front), (r1, front - bevel), rim),
                                          ((r1, front - bevel), (r1, back), side)):
            m.face([at(ra, k, za), at(rb, k, zb), at(rb, k + 1, zb), at(ra, k + 1, za)], paint, metal, glow)


def general():
    m = lord('general')
    written(m, GENERAL, GENERAL_LOOSE, 1.85, .16)
    m.part((0, 6.05, -.1), stage=0, role='head')     # the helmet: antlers, neck guards, a spear on top
    m.frame = move(0, 6.12, .0) @ turn('x', -8)
    skull(m, 2.3, False)
    m.frame = np.eye(4)
    for e in (-1, 1):
        for i in range(3):
            o = [(.40 + .12*i, 5.72 - .10*i), (1.02 + .16*i, 5.52 - .16*i), (1.16 + .14*i, 5.74 - .16*i), (.62 + .12*i, 6.18 - .10*i)]
            m.plate(mirror(o, e), -.40 - .08*i, -.02 - .10*i, .04, IRON, (EDGE, IRON))
        horn(m, [(e*.42, 6.44, -.10), (e*.86, 6.72, -.16), (e*1.22, 7.16, -.14), (e*1.26, 7.70, -.04)], [.15, .15, .125, .01], (0, 0, 1))
        for a, b in (((.84, 6.72), (1.42, 6.74)), ((1.16, 7.06), (1.70, 7.24)), ((1.0, 6.9), (.82, 7.44))):
            m.spike((e*a[0], a[1], -.15), (e*b[0], b[1], -.06), .09, BONE)
    tube(m, [(0, 6.52, -.16), (0, 7.05, -.20)], [.13, .07], (EDGE, IRON), 6)
    m.spike((0, 7.0, -.20), (0, 7.75, -.22), .13, m.light, 0., 1.)
    for e in (-1, 1):
        m.part((e*2.95, 4.95, -.1), stage=0, role='guard', side=e)
        pauldron(m, e, (e*2.98, 5.0, -.02), 1.22, 3)
        m.part((e*3.4, 3.3, 0), stage=0, role='arm' if e < 0 else 'blade', side=e, pivot=[e*2.95, 4.60, -.15])
        if e < 0:
            fist(m, e, (2.95, 4.55, -.20), (3.52, 3.40, -.10), (3.50, 2.30, .20), 1.1)
            chain(m, hang((-3.86, 2.5, .30), (-3.94, 1.0, .34), 7, 0), .22)
        else:       # the halberd
            fist(m, e, (2.95, 4.55, -.20), (3.50, 3.40, -.10), (3.62, 2.60, .20), 1.05)
            tube(m, [(3.86, .30, .56), (3.86, 5.30, .46)], [.085, .085], (EDGE, IRON), 6)
            for y in (.45, 1.9, 3.4, 4.9):
                tube(m, [(3.86, y, .55), (3.86, y + .14, .55)], [.13]*2, (EDGE, LACQUER), 6)
            m.plate([(3.66, 5.10), (4.10, 5.10), (4.52, 5.62), (4.66, 6.24), (4.40, 7.10), (4.22, 6.40), (3.92, 5.92), (3.42, 5.70)], .38, .58, .07, IRON, (EDGE, EDGE))
            m.bar([(4.14, 5.16), (4.50, 5.66), (4.62, 6.22), (4.41, 6.98)], [.035, .05, .05, .01], .44, .60, .01, m.light, m.light, m.light, 0., 1.)
        m.part((e*2.3, .95, 0), stage=0, role='leg', side=e, pivot=[e*1.90, 1.70, -.2])
        pillar(m, e, (1.90, 1.70, -.26), (2.52, 1.36, -.08), (2.46, 0, .0), 1.12)
        for i in range(2):      # the skirt
            o = [(2.05 + .1*i, 1.42 - .4*i), (2.86 + .1*i, 1.36 - .4*i), (2.92 + .1*i, 1.92 - .4*i), (2.02 + .1*i, 1.96 - .4*i)]
            m.plate(mirror(o, e), -.30, .46 - .06*i, .05, IRON, (EDGE, IRON))
            for x in (2.2, 2.5, 2.8):
                rivet(m, (e*(x + .1*i), 1.54 - .4*i, .46 - .06*i))
    # The rim of a chess piece as a great cog. It turns, so it stands alone.
    m.part((0, 0, 0), stage=0, role='ring')
    annulus(m, RING - .26, RING + .16, -.24, .06, 40, .05)
    annulus(m, RING - .02, RING + .05, -.02, .075, 40, .005, m.light, m.light, m.light, 0., 1.)
    for i in range(8):
        m.frame = turn('z', 45*i) @ move(0, RING, 0)
        m.plate([(-.34, -.32), (.34, -.32), (.42, .10), (.24, .34), (-.24, .34), (-.42, .10)], -.30, .24, .07, IRON, (EDGE, IRON))
        m.plate([(-.16, -.16), (.16, -.16), (.20, .06), (.0, .18), (-.20, .06)], .18, .30, .03, m.enamel[0], m.enamel[1:], m.enamel[2], .15, .12)
        m.spike((0, .24, -.04), (0, .74, -.04), .19)
        for x in (-.28, .28):
            rivet(m, (x, -.20, .23), .05)
        m.frame = turn('z', 45*i + 22.5) @ move(0, RING, 0)
        for x in (-.56, -.28, 0., .28, .56):
            m.plate([(x - .07, .10), (x + .07, .10), (x + .05, .32), (x - .05, .32)], -.18, .0, .02, IRON, (EDGE, LACQUER))
        grille(m, 0, -.42, .34, .10, 2, -.06)
    m.frame = np.eye(4)
    return m


if __name__ == '__main__':
    forge([giant, general], 'game/giant/lords.glb')
