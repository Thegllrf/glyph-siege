"""The heavy machines of the cinnabar army: 弩, 冲 and 砲, with their weapons.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/foes.py -- [output.glb]

Same hand, paint and vertex data as ranks.py. A machine has two meshes: the plate with the character always
faces the camera, the crawler below it turns towards its prey and drives along +Z, its origin on the board.
"""
import sys
from math import cos, pi, sin
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ranks import *  # noqa: E402,F403

# Hotter than the crowd: these are the ones to pick out.
HEAVY = 'CC3E0A', 'FF8636', '5C1604'
BONE = 'B0A89C', '55504C'
FLAT = np.array([(-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)], float)     # drawn from above, y is forward


def heavy(name, ground):
    m = Machine(name, ground)
    m.enamel = HEAVY
    return m


def tube(m, points, radii, paint=(EDGE, IRON), sides=6, out=(0, 0, 1), way=None, caps=(True, True), metal=.7, glow=0.):
    """A round bar with one radius per point. `way` keeps all rings parallel."""
    p, rings = np.array(points, float), []
    for i, r in enumerate(radii):
        t = unit(way if way is not None else p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])
        x = unit(np.cross(t, out))
        n = np.cross(x, t)
        rings.append([tuple(p[i] + (x*cos(a) + n*sin(a))*r) for a in ((k + .5)*2*pi/sides for k in reversed(range(sides)))])
    m.loft(rings, paint, caps, metal, glow)


def horn(m, q, r, out):
    """Pale and heavy, with iron rings where it is thick."""
    tube(m, q, r, BONE, 6, out)
    for i in range(1, len(q) - 1):
        if r[i] > .12:
            c, w = np.array(q[i])*.7 + np.array(q[i + 1])*.3, unit(np.array(q[i + 1]) - q[i])
            tube(m, [c - w*.035, c + w*.035], [r[i] + .02]*2, LACQUER, 6, out, w)


def crossbow_glyph():
    """弩: 女 and 又 over 弓, a quiver of hot bolts behind them."""
    m = heavy('crossbow_glyph', 1.44)
    m.plate([(-.52, -.92), (.52, -.92), (.66, -.40), (.46, -.02), (.90, .12), (.92, .74), (.62, .98), (-.62, .98), (-.92, .74), (-.90, .12), (-.46, -.02), (-.66, -.40)], -.20, 0., .045)
    hump(m, .62, .66, .52, .20)
    m.limb((0, -.62, -.20), (0, -1.05, -.44), (.16, .20, .16), (.12, .14, .12), (IRON, LACQUER))
    for x in (-.46, 0., .46):
        a, b = np.array((x, .80, -.24)), np.array((x*1.45, 1.42 - abs(x)*.25, -.30))
        tube(m, (a, b), (.045, .045), IRON, 4)
        w = unit(b - a)
        tube(m, (b - w*.02, b + w*.09, b + w*.34), (.05, .105, .004), m.light, 4, metal=0., glow=1.)
    pair(m, [((.84, .50, -.10), (1.24, .74, -.20))], .10)
    m.carry([([(-.44, .90), (-.63, .40), (-.10, .08)], [.17]*3, []), ([(-.20, .64), (-.34, .32), (-.78, .06)], [.17, .17, .06], []),
             ([(-.84, .59), (-.02, .59)], [.17]*2, []),
             ([(.10, .78), (.72, .78), (.50, .38), (.02, .06)], [.17, .18, .17, .06], []), ([(.14, .58), (.42, .32), (.86, .06)], [.16, .18, .07], []),
             ([(-.48, -.12), (.44, -.12), (.44, -.39), (-.42, -.39), (-.50, -.66), (.54, -.66), (.44, -.95), (.12, -.88)], [.16, .17, .16, .16, .16, .17, .16, .07], [])], 1.94)
    return m


def crossbow():
    """A six-legged crawler that is one great bow."""
    m = heavy('crossbow', 0.)
    m.limb((0, .36, -1.05), (0, .38, .74), (.12, .40, .20), (.12, .24, .16), (IRON, LACQUER), (0, 1, 0))
    for e in (-1, 1):       # rails for the bolt
        m.limb((e*.12, .55, -.55), (e*.10, .53, .86), (.035,)*3, (.05,)*3, (EDGE, IRON), (0, 1, 0))
    m.frame = FLAT.copy()
    m.frame[1, 3] = .40
    half = [(0, .76), (.50, .82), (1.06, .60), (1.44, .10)]
    line = [(-x, y) for x, y in half[:0:-1]] + half
    m.bar(line, [.05, .14, .15, .13, .15, .14, .05], 0., .16, .04, IRON, (EDGE, IRON), LACQUER, .7)
    for e in (-1, 1):
        q = [(e*.20, .785), (e*.50, .82), (e*1.02, .61)][::e]
        m.bar(q, [.075, .08, .075], .14, .20, .025, m.enamel[0], m.enamel[1:], m.enamel[2], .15, .12)
        m.bar([(e*1.40, .16), (0, -.34)][::e], [.020, .020], .12, .15, .004, CORE, CORE, CORE, 0., 1.)
    m.frame = np.eye(4)
    pair(m, [((1.40, .48, .14), (1.62, .60, .56))], .085)
    m.frame = move(0, .27, .80)
    m.loft([[(x*k, y*k, z) for x, y in ((-.13, -.17), (.13, -.17), (.24, .02), (.16, .15), (-.16, .15), (-.24, .02))] for k, z in ((.8, -.2), (1, .06), (.72, .18))], (EDGE, LACQUER))
    eye(m, (0, -.02, .19), .10)
    m.frame = np.eye(4)
    for i, (z, foot) in enumerate(((.16, .24), (-.36, -.46), (-.84, -1.16))):
        for e in (-1, 1):
            leg(m, (e*.26, .36, z), (e*.84, .72, (z + foot)/2), (e*1.06, 0, foot), pi*((e > 0) ^ (i == 1)), .86)
    return m


def bolt():
    """Points along +Z, its middle in the origin."""
    m = heavy('bolt', 9.)
    m.frame = FLAT
    m.bar([(0, -.62), (0, .42)], [.075, .10], -.05, .05, .02, EMBER, EMBER, EMBER, 0., 1.)
    m.bar([(0, .24), (0, .42), (0, .92)], [.10, .25, .004], -.06, .05, .03, IRON, (EDGE, EDGE), LACQUER)
    m.bar([(0, .32), (0, .44), (0, .80)], [.05, .15, .003], .02, .075, .01, CORE, EMBER, EMBER, 0., 1.)
    for e in (-1, 1):
        m.bar([(e*.05, -.28), (e*.21, -.70)][::e], [.05, .02], -.02, .03, .01, EMBER, EMBER, EMBER, 0., 1.)
    return m


def ram_glyph():
    """冲: 冫 beside 中."""
    m = heavy('ram_glyph', 1.62)
    m.plate([(-1.02, -.80), (.02, -.62), (.12, -.92), (.60, -.92), (.70, -.60), (1.14, -.52), (1.28, .0), (1.20, .66), (.72, .76), (.60, 1.02), (.12, 1.02), (.0, .78), (-.92, .88), (-1.22, .56), (-1.20, -.50)], -.22, 0., .05)
    hump(m, 1.0, .70, .62, .04)
    m.limb((0, -.55, -.20), (0, -.98, -.44), (.30, .36, .30), (.16, .18, .16), (IRON, LACQUER))
    pair(m, [((1.16, .34, -.12), (1.66, .50, -.24))], .13)
    for e in (-1, 1):
        horn(m, [(e*.70, .82, -.14), (e*1.16, .98, -.16), (e*1.52, 1.26, -.10), (e*1.56, 1.62, .04), (e*1.40, 1.92, .20)], [.15, .17, .13, .08, .004], (0, 0, 1))
    m.carry([([(-1.02, .66), (-.70, .28)], [.30, .22], []), ([(-1.10, -.66), (-.86, -.42), (-.58, .02)], [.08, .24, .26], []),
             ([(-.30, .50), (-.30, -.34)], [.27, .26], []), ([(-.42, .46), (1.02, .46), (1.02, -.34)], [.27, .29, .26], [.30]),
             ([(-.30, -.24), (1.02, -.24)], [.25, .26], []), ([(.36, .95), (.36, -.95)], [.29, .33], [.64])], 1.92)
    return m


def ram():
    """A horned beast behind a plough. Its back is an open furnace, the side to shoot at."""
    m = heavy('ram', 0.)
    m.limb((0, .42, -1.10), (0, .42, .95), (.40, .66, .52), (.26, .34, .28), (IRON, LACQUER), (0, 1, 0))
    # The furnace.
    m.loft([[(x*k, .44 + y*k, z) for x, y in ((-.34, .24), (.34, .24), (.46, .0), (.34, -.24), (-.34, -.24), (-.46, .0))] for k, z in ((1, -.96), (1.12, -1.16), (.84, -1.16), (.72, -1.04))], (EDGE, IRON), (False, False))
    m.face([(x*.74, .44 + y*.74, -1.05) for x, y in ((-.34, .24), (.34, .24), (.46, .0), (.34, -.24), (-.34, -.24), (-.46, .0))], m.light, 0., 1.)
    m.face([(-.16, .36, -1.06), (-.16, .52, -1.06), (.16, .52, -1.06), (.16, .36, -1.06)], CORE, 0., 1.)
    m.frame = FLAT.copy()
    m.frame[1, 3] = .56
    for y in (-.92, -.66, -.40):
        m.bar([(-.34, y), (.34, y)], [.07, .07], .0, .165, .01, m.light, IRON, IRON, 0., 1.)
        m.bar([(-.38, y + .13), (.38, y + .13)], [.045, .045], .0, .20, .02, IRON, (EDGE, IRON), LACQUER)
    # The plough: five leaning slabs with chevrons, an arc of 120 degrees.
    for i in range(5):
        m.frame = turn('y', (i - 2)*24) @ move(0, 0, 1.20) @ turn('x', -12)
        m.plate([(-.25, .06), (.25, .06), (.27, .66), (.12, .84), (-.12, .84), (-.27, .66)], -.10, .08, .045, IRON, (EDGE, EDGE))
        for y in (.18, .40):
            m.bar([(-.19, y), (0, y + .17), (.19, y)], [.05]*3, .06, .115, .012, m.enamel[0], m.enamel[1:], m.enamel[2], .15, .30)
    m.frame = np.eye(4)
    # The horns: from the brow outwards, then forward past the plough.
    for e in (-1, 1):
        q = [(e*.20, .80, .98), (e*.72, .92, .92), (e*1.22, .88, 1.10), (e*1.46, .80, 1.50), (e*1.34, .76, 1.92), (e*1.04, .78, 2.18)]
        horn(m, q, [.15, .20, .185, .15, .10, .055], (0, 1, 0))
        tube(m, [q[-1], np.array(q[-1]) + (-e*.24, .04, .12)], [.056, .003], m.light, 6, (0, 1, 0), metal=0., glow=1.)
    m.frame = move(0, .62, 1.30) @ turn('x', -14)
    skull(m, 1.35)
    m.frame = np.eye(4)
    for e in (-1, 1):
        leg(m, (e*.52, .40, .30), (e*1.02, .56, .34), (e*1.00, 0, .50), 0. if e > 0 else pi, 1.45)
        leg(m, (e*.52, .40, -.62), (e*1.04, .58, -.74), (e*1.04, 0, -.96), pi if e > 0 else 0., 1.45)
    return m


def mortar():
    """砲: 石 and 包 on four legs. The first stroke of 包 is the barrel. Origin on the board."""
    m = heavy('mortar', 0.)
    m.plate([(-1.28, .12), (1.30, .12), (1.44, .50), (1.42, 1.50), (1.20, 1.84), (.10, 1.84), (-.06, 1.98), (-1.24, 1.98), (-1.40, 1.70), (-1.44, .50)], -.24, 0., .06)
    m.frame = move(0, 1.0, 0)
    hump(m, 1.10, .78, .72)
    m.frame = np.eye(4)
    # Trunnion of the barrel and the spade under it.
    tube(m, [(.08, 1.40, -.04), (.08, 1.40, .08)], [.30, .26], (EDGE, IRON), 8, (0, 1, 0))
    m.plate([(-1.10, -.02), (1.10, -.02), (1.24, .14), (-1.24, .14)], -.40, .26, .05, IRON, (EDGE, IRON))
    for x in (-.72, 0., .72):
        m.spike((x, .06, .20), (x*1.1, -.04, .62), .12)
    m.frame = move(-.72, 1.24, 0)
    crown(m, .94, EMBER, .13)
    m.frame = np.eye(4)
    pair(m, [((1.30, 1.56, -.12), (1.74, 1.96, -.30)), ((1.38, 1.10, -.12), (1.86, 1.28, -.26))], .13)
    for e in (-1, 1):
        leg(m, (e*1.04, .62, -.02), (e*1.62, .74, .20), (e*1.60, 0, .56), 0. if e > 0 else pi, 1.5)
        leg(m, (e*1.00, .66, -.50), (e*1.60, .86, -.62), (e*1.68, 0, -.86), pi if e > 0 else 0., 1.5)
    for i, (p, w, breaks) in enumerate((
            ([(-1.20, 1.78), (-.20, 1.78)], [.28, .30], [.5]), ([(-.70, 1.72), (-.86, 1.10), (-1.30, .58)], [.26, .27, .08], []),
            ([(-.84, 1.10), (-.84, .18)], [.24, .24], []), ([(-.94, 1.00), (-.28, 1.00), (-.28, .18)], [.24, .26, .24], []), ([(-.84, .26), (-.28, .26)], [.24, .24], []),
            ([(.16, 1.62), (1.24, 1.62), (1.20, .66), (.96, .56)], [.27, .30, .28, .08], [.55]),
            ([(.18, 1.20), (.80, 1.20), (.80, .70)], [.23, .25, .23], []), ([(.18, .74), (.80, .74)], [.22, .23], []),
            ([(.18, 1.30), (.18, .18), (1.26, .18), (1.32, .52)], [.26, .28, .28, .08], [.55]))):
        m.stroke(p, w, breaks, .012 - .004*i)
    return m


def barrel():
    """Stands on its breech, which is the origin."""
    m = heavy('barrel', 9.)
    at = lambda *ys: [(0, y, 0) for y in ys]
    up, hot = (0, 1, 0), dict(metal=0., glow=1.)
    tube(m, at(-.16, .0, .30), (.16, .27, .25), (EDGE, IRON), 10, way=up)
    tube(m, at(.30, .72), (.205, .205), m.enamel[:2][::-1], 10, way=up, caps=(False, False), metal=.15, glow=.12)
    for y in (.32, .54):
        tube(m, at(y, y + .05), (.225, .225), m.light, 10, way=up, **hot)
        tube(m, at(y + .05, y + .11), (.25, .25), (EDGE, IRON), 10, way=up)
    # Flared muzzle, an open bore, embers at its bottom.
    tube(m, at(.70, .86, 1.0, 1.08, 1.08, .84), (.21, .24, .36, .36, .25, .19), (EDGE, IRON), 10, way=up, caps=(False, False))
    m.face([(.19*cos(a), .86, -.19*sin(a)) for a in (k*pi/5 for k in range(10))], m.light, 0., 1.)
    m.face([(.09*cos(a), .87, -.09*sin(a)) for a in (k*pi/5 for k in range(10))], CORE, 0., 1.)
    return m


def shell():
    """Flies along +Y."""
    m = heavy('shell', 9.)
    up, at = (0, 1, 0), lambda *ys: [(0, y, 0) for y in ys]
    tube(m, at(-.18, .04), (.15, .25), (EDGE, IRON), 8, way=up)
    tube(m, at(.04, .12), (.265, .265), m.light, 8, way=up, metal=0., glow=1.)
    tube(m, at(.12, .44), (.25, .02), m.enamel[:2][::-1], 8, way=up, metal=.15, glow=.2)
    tube(m, at(-1.9, -.16), (.01, .15), m.light, 6, way=up, metal=0., glow=1.)
    return m


def plume():
    """Splinters thrown up by the impact."""
    m = heavy('plume', 9.)
    for i in range(12):
        ring = i % 3
        m.frame = turn('y', 30*i) @ move(0, 0, .12 + .26*ring) @ turn('x', 7 + 21*ring)
        if ring == 1:
            m.spike((0, 0, 0), (0, 1.25, 0), .16, (EDGE, IRON))
        else:
            m.spike((0, 0, 0), (0, 1.7 - .45*ring, 0), .14, m.light, 0., 1.)
    return m


if __name__ == '__main__':
    forge([crossbow_glyph, crossbow, bolt, ram_glyph, ram, mortar, barrel, shell, plume], 'game/foes/foes.glb')
