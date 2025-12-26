"""卒, the foot soldier of the player's side: its character is the breastplate, the long stroke of 十 its shoulder pole.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/pawn.py -- [output.glb]

The tools of ranks.py with the paint of STYLE.md. Metres, origin on the board between the feet. "lance" is the gun
on its shoulder: it turns around its own origin and points to +Z. "flash" is the light at its mouth.
"""
import sys
from math import cos, pi, sin
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ranks  # noqa: E402
from foes import *  # noqa: E402,F403

OBSIDIAN, SLATE, JADE, SHINE = '0C1114', '26343A', '0A574D', '1E9C86'
GOLD, INK, MINT = 'D0A244', '1CEBC4', 'C8FFF0'
SHELL, PLATE, TRIM = (SLATE, OBSIDIAN), (SHINE, JADE), (GOLD, '7A5A20')
ranks.LACQUER, ranks.IRON, ranks.EDGE = OBSIDIAN, SLATE, GOLD      # the bed of a stroke gets a golden edge

# Around the middle of the character: points and widths. The feet of the 人 are drawn to a point.
STROKES = [
    ([(-.09, .76), (.07, .53)], [.13, .25], ()),
    ([(-.56, .41), (.56, .41)], [.17, .19], ()),
    ([(-.25, .33), (-.35, .10), (-.60, -.09)], [.18, .16, .06], ()),
    ([(-.31, .11), (-.09, -.09)], [.11, .20], ()),
    ([(.29, .33), (.20, .10), (.03, -.09)], [.18, .16, .06], ()),
    ([(.27, .11), (.55, -.09)], [.11, .20], ()),
    ([(-.70, -.25), (.70, -.25)], [.19, .21], ()),
    ([(0, -.12), (0, -.50), (0, -.76)], [.21, .19, .03], ()),
]


def ring(r, y, z=0., n=8):
    """Counter-clockwise when seen from above."""
    return [(r*sin(a), y, z + r*cos(a)) for a in ((k + .5)*2*pi/n for k in range(n))]


def pawn():
    m = Machine('pawn', 0., INK)
    m.enamel = '8FDCC4', 'D2FFF0', '2F6E60'
    m.frame = move(0, 1.10, .16)
    m.carry(STROKES, 1.34)
    m.frame = np.eye(4)
    # Trunk and pack, darker than everything it carries.
    m.frame = move(0, 1.02, .06)
    ranks.hump(m, .42, .44, .46)
    m.frame = np.eye(4)
    for e in (-1, 1):
        tube(m, [(e*.17, 1.34, -.36), (e*.19, .84, -.40)], [.10, .12], SHELL, 6)
        tube(m, [(e*.19, .84, -.40), (e*.192, .80, -.402)], [.075, .06], INK, 6, metal=0., glow=1.)
        tube(m, [(e*.176, 1.20, -.37), (e*.180, 1.14, -.374)], [.125, .125], TRIM, 6)
        # Shoulder plates and arms that hold the pole.
        o = [(-.15, -.16), (.13, -.20), (.20, .02), (.06, .17), (-.15, .15)]
        m.frame = move(e*.66, 1.50, .0) @ turn('y', e*28) @ turn('z', -e*14)
        m.plate(o if e > 0 else [(-a, b) for a, b in o[::-1]], -.13, .07, .035, JADE, TRIM, OBSIDIAN)
        m.frame = np.eye(4)
        m.limb((e*.62, 1.42, -.06), (e*.80, 1.12, .0), (.07, .08, .06), (.07, .08, .06), SHELL)
        m.limb((e*.80, 1.14, .0), (e*.70, .88, .14), (.06, .09, .07), (.06, .08, .06), PLATE)
        # The pole ends in a golden ferrule, a jade lamp hangs from it.
        tube(m, [(e*.70, .815, .20), (e*.86, .815, .20)], [.075, .055], TRIM, 6, (0, 0, 1))
        tube(m, [(e*.82, .80, .20), (e*.82, .66, .20)], [.012, .012], GOLD, 4)
        m.frame = move(e*.82, 0, .20)
        m.loft([ring(.085, .605, n=6), ring(.085, .625, n=6), ring(.03, .665, n=6)], TRIM)
        m.loft([ring(.045, .47, n=6), ring(.068, .52, n=6), ring(.068, .605, n=6)], INK, metal=0., glow=.8)
        m.loft([ring(.02, .43, n=6), ring(.055, .475, n=6)], TRIM)
        m.frame = np.eye(4)
        # A skirt of plates over the hips.
        for i, (x, w) in enumerate(((.13, .15), (.33, .14))):
            m.frame = move(e*x, .72, .10 - .09*i) @ turn('y', e*(8 + 30*i)) @ turn('x', -14)
            m.plate([(-w*.8, -.20), (0, -.27), (w*.8, -.20), (w, .10), (-w, .10)], -.05, .04 - .02*i, .03, JADE if i else SLATE, TRIM, OBSIDIAN)
            m.frame = np.eye(4)
        # Two short legs that run.
        hip, knee, foot = np.array((e*.20, .66, -.06)), np.array((e*.36, .42, .04)), np.array((e*.34, 0, .0))
        m.phase, m.reach = (0 if e < 0 else pi), lambda q, a=hip, b=foot: float(np.clip((a[1] - q[1])/a[1], 0, 1))
        m.limb(hip, knee, (.12, .14, .10), (.12, .14, .10), PLATE)
        m.limb(knee + (0, .05, 0), foot + (0, .08, 0), (.11, .16, .10), (.11, .14, .09), PLATE)
        m.limb(knee + (0, -.03, .10), knee + (0, .13, .08), (.07, .08, .02), (.03, .04, .02), TRIM)
        m.bar([(knee[0], .32), (foot[0], .15)], [.022, .014], .10, .20, .004, INK, INK, INK, 0., 1.)
        m.limb(foot + (0, .05, -.13), foot + (0, .045, .20), (.10, .13, .08), (.05, .055, .03), SHELL, (0, 1, 0))
        m.limb(foot + (0, .05, .12), foot + (0, .03, .27), (.10, .08, .02), (.045, .04, .015), TRIM, (0, 1, 0))
        m.phase, m.reach = 0., None
    # Head: a dark visor with one slit, under the straw hat of a foot soldier, here of plates.
    m.loft([ring(.17, 1.740, -.10), ring(.22, 1.860, -.10), ring(.22, 1.980, -.10)], SHELL)
    m.bar([(-.18, 1.885), (.18, 1.885)], [.030, .030], .02, .125, .004, INK, INK, INK, 0., 1.)
    m.loft([ring(.30, 1.920, -.10), ring(.52, 1.905, -.10), ring(.53, 1.940, -.10)], TRIM, (True, False))
    kept = SHELL[0], JADE
    for k in range(8):
        a, b = ring(.53, 1.940, -.10), ring(.09, 2.220, -.10)
        i, j = k, (k + 1) % 8
        m.face([a[i], a[j], b[j], b[i]], PLATE if k % 2 else kept)
        rib = np.array(a[i]), np.array(b[i])
        m.limb(rib[0], rib[1], (.018, .016, .012), (.018, .016, .012), TRIM, unit(rib[0]*(1, 0, 1) + (0, .6, .10)))
    m.loft([ring(.09, 2.220, -.10), ring(.11, 2.250, -.10), ring(.05, 2.290, -.10)], TRIM, (False, True))
    m.spike((0, 2.280, -.10), (0, 2.480, -.12), .045, INK, 0., 1.)
    return m


def lance():
    m = Machine('lance', 5., INK)
    tube(m, [(-.10, 0, 0), (.10, 0, 0)], [.12, .12], PLATE, 8, (0, 1, 0))
    tube(m, [(-.12, 0, 0), (.12, 0, 0)], [.07, .07], TRIM, 8, (0, 1, 0))
    m.limb((0, .03, -.42), (0, .03, .16), (.06, .10, .085), (.07, .10, .085), SHELL, (0, 1, 0))
    tube(m, [(0, .03, .14), (0, .03, .66)], [.062, .046], SHELL, 6, (0, 1, 0))
    for z in (.20, .40):
        tube(m, [(0, .03, z), (0, .03, z + .045)], [.078, .074], TRIM, 6, (0, 1, 0))
    tube(m, [(0, .03, .62), (0, .03, .74)], [.080, .070], TRIM, 6, (0, 1, 0))
    tube(m, [(0, .03, .74), (0, .03, .745)], [.045, .040], MINT, 6, (0, 1, 0), metal=0., glow=1.)
    for e in (-1, 1):      # a line of light along both sides, seen from above
        m.face([(e*.030, .131, -.30), (e*.052, .120, -.30), (e*.052, .120, .08), (e*.030, .131, .08)][::-e], INK, 0., 1.)
    m.limb((0, -.03, .34), (0, -.04, 1.02), (.018, .016, .003), (.05, .075, .008), (MINT, SHINE), (1, 0, 0))     # bayonet
    m.spike((0, .06, -.40), (0, .10, -.62), .055, PLATE)
    return m


def flash():
    m = Machine('flash', 5., INK)
    for k in range(6):
        a = k*pi/3
        m.spike((0, 0, 0), (cos(a)*.26, sin(a)*.26, .06), .05, INK, 0., 1.)
    m.spike((0, 0, -.05), (0, 0, .62), .085, MINT, 0., 1.)
    return m


if __name__ == '__main__':
    forge([pawn, lance, flash], 'game/ally/pawn.glb')
