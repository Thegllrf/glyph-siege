"""What 弩 and 砲 shoot, and round bars for all who model. The machines themselves are made in blender/bone, arms.py still uses the bars.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/foes.py -- [output.glb]

Same hand, paint and vertex data as ranks.py.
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
    forge([bolt, shell, plume], 'game/foes/foes.glb')
