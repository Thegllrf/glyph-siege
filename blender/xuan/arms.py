"""The second weapons that hover over the mech: 雷 a lightning rod like the finial of a pagoda, 月 a wheel of
crescents, 箭 an arrow box. Each in three levels that differ from afar, and the blade that circles the mech.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/arms.py -- [output.glb]

The tools of ranks.py with the paint of STYLE.md. Metres, origin in the middle of the module, face to +Z.
"""
import sys
from math import cos, pi, sin
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ranks  # noqa: E402
from foes import *  # noqa: E402,F403

OBSIDIAN, SLATE, JADE, SHINE = '0C1114', '26343A', '0A574D', '1E9C86'
GOLD, INK, MINT, PALE = 'D0A244', '1CEBC4', 'C8FFF0', 'D3DFD2'
SHELL, PLATE, TRIM = (SLATE, OBSIDIAN), (SHINE, JADE), (GOLD, '7A5A20')
FAR = 9.        # Nothing below them throws a shadow.


def ring(r, y, n=8, off=.5):
    """Counter-clockwise when seen from above."""
    return [(r*sin(a), y, r*cos(a)) for a in ((k + off)*2*pi/n for k in range(n))]


def hover(m, y, r=.20):
    """The foot of every module: a dish that sits on the bracket."""
    m.loft([ring(r*.55, y - .10), ring(r, y - .02), ring(r, y + .03), ring(r*.7, y + .07)], SHELL)
    m.loft([ring(r*1.10, y - .012), ring(r*1.10, y + .022)], TRIM)


def bracket():
    """From the shoulder up to the dish of a module, for the right side: a clamp, a forearm, a joint, a post.
    One metre from the clamp to the dish, the game stretches it to what the mech needs."""
    m = Machine('bracket', FAR, INK)
    top, elbow, root = (0, .02, 0), (.05, -.34, 0), (-.30, -1.0, -.02)
    m.limb(elbow, top, (.075, .10, .085), (.075, .10, .085), PLATE, (0, 0, 1))
    m.limb(root, elbow, (.15, .17, .09), (.13, .15, .09), SHELL, (0, 0, 1))
    m.limb((-.25, -.86, .10), (.02, -.40, .09), (.045, .06, .035), (.05, .06, .04), PLATE, (0, 0, 1))
    m.bar([(-.20, -.78), (0, -.44)], [.016, .012], .12, .165, .004, INK, INK, INK, 0., 1.)
    tube(m, [(.05, -.34, -.13), (.05, -.34, .13)], [.105, .105], TRIM, 8, (0, 1, 0))
    tube(m, [(.05, -.34, -.16), (.05, -.34, .16)], [.055, .055], SHELL, 8, (0, 1, 0))
    # The clamp on the shoulder.
    m.limb((-.56, -1.02, 0), (-.04, -1.02, 0), (.20, .23, .18), (.09, .11, .09), SHELL, (0, 1, 0))
    m.limb((-.50, -.95, .0), (-.10, -.95, .0), (.12, .15, .10), (.05, .06, .05), TRIM, (0, 1, 0))
    return m


def disc(m, y, r, high=.05, light=True):
    """One ring of a pagoda finial: gold rim, obsidian face, a line of light around it."""
    m.loft([ring(r*.35, y - high*1.2), ring(r, y - high*.5), ring(r, y + high*.5), ring(r*.35, y + high*1.2)], SHELL)
    m.loft([ring(r*1.07, y - high*.35), ring(r*1.07, y + high*.35)], TRIM)
    if light:
        for k in range(8):
            a, b = (k + .62)*pi/4, (k + 1.38)*pi/4
            p = [(r*1.075*sin(t)*1.0, y + s*high*.16, r*1.075*cos(t)*1.0) for t, s in ((a, -1), (b, -1), (b, 1), (a, 1))]
            m.face(p, INK, 0., 1.)


def rod(level):
    m = Machine('rod_%d' % level, FAR, INK)
    hover(m, -.42, .21)
    high = (.52, .66, .80)[level - 1]
    tube(m, [(0, -.38, 0), (0, high - .16, 0)], [.050, .034], PLATE, 6)
    for k in range(level):
        disc(m, -.22 + .20*k, (.30, .24, .18)[k] + .03*(level - 1))
    # The needle.
    top = high - .16
    m.loft([ring(.075, top - .05, 6), ring(.085, top, 6), ring(.03, top + .05, 6)], TRIM)
    m.loft([ring(.030, top + .04, 4), ring(.055, top + .12, 4), ring(.004, top + .46, 4)], MINT, metal=0., glow=1.)
    # Prongs like a halberd, two at the second level and four at the third.
    for k in range((0, 2, 4)[level - 1]):
        a = pi/2 + k*2*pi/((0, 2, 4)[level - 1] or 1)
        x, z = sin(a), cos(a)
        low = top - .26
        m.limb((x*.03, low - .04, z*.03), (x*.24, low + .06, z*.24), (.030, .034, .026), (.026, .030, .022), TRIM, (0, 1, 0))
        m.limb((x*.235, low + .04, z*.235), (x*.255, low + .22, z*.255), (.034, .040, .026), (.026, .030, .020), PLATE, (x, 0, z))
        m.spike((x*.255, low + .20, z*.255), (x*.21, low + .46, z*.21), .034, MINT, 0., 1.)
    if level == 3:
        tube(m, [(0, top - .13, 0), (0, top - .09, 0)], [.16, .16], TRIM, 8)
    return m


def crescent(m, r, wide, thick, lay, sweep=2.5, back=GOLD, n=9):
    """A sickle moon around the origin of `lay`, in its XY plane: heavy gold back, bright edge outside."""
    kept = m.frame
    m.frame = kept @ lay
    outer, inner, rim = [], [], []
    for k in range(n):
        t = -1 + 2*k/(n - 1)
        a = t*sweep/2
        w = wide*(1 - t*t)**.75 + .004
        outer.append((r*sin(a), r*cos(a)))
        inner.append(((r - w)*sin(a*1.0), (r - w)*cos(a)))
        rim.append(((r - w*.34)*sin(a), (r - w*.34)*cos(a)))
    for k in range(n - 1):
        o, p, i, j, s, q = outer[k], outer[k+1], inner[k], inner[k+1], rim[k], rim[k+1]
        for f, sgn in ((1, 1), (-1, -1)):
            z = thick*f
            m.face([(*o, 0), (*s, z), (*q, z), (*p, 0)][::sgn], '6FD9BF', 0., 1.)
            m.face([(*s, z), (*i, z*.7), (*j, z*.7), (*q, z)][::sgn], (SHINE, JADE), .7, 0.)
        m.face([(*i, thick*.7), (*i, -thick*.7), (*j, -thick*.7), (*j, thick*.7)], TRIM, .8, 0.)
    m.frame = kept


def moon(level):
    m = Machine('moon_%d' % level, FAR, INK)
    hover(m, -.42, .20)
    tube(m, [(0, -.38, 0), (0, -.16, 0)], [.045, .06], PLATE, 6)
    # A round hub that faces the camera, crescents around it.
    r = (.16, .15, .15)[level - 1]
    kept = m.frame
    m.frame = move(0, .06, 0) @ turn('x', 90)
    m.loft([ring(r*.7, -.09), ring(r, -.05), ring(r, .05), ring(r*.7, .09)], SHELL)
    m.loft([ring(r*1.12, -.03), ring(r*1.12, .03)], TRIM)
    m.loft([ring(r*.5, .085), ring(r*.42, .115)], INK, (False, True), 0., 1.)
    m.frame = kept
    many = (1, 2, 4)[level - 1]
    for k in range(many):
        lay = move(0, .06, 0) @ turn('z', (0, 90, 45)[level - 1] + 360*k/many)
        crescent(m, (.44, .46, .50)[level - 1], (.15, .15, .13)[level - 1], .035, lay, (3.4, 2.5, 1.35)[level - 1])
        m.limb(tuple((lay @ (0, r*.9, 0, 1))[:3]), tuple((lay @ (0, .34, 0, 1))[:3]), (.035, .04, .03), (.03, .03, .03), TRIM)
    return m


def blade():
    """The one that circles: flat on its way, the edge outside, 1.3 m from horn to horn."""
    m = Machine('blade', FAR, INK)
    lay = move(0, 0, -.52) @ turn('x', 90)
    crescent(m, .78, .30, .055, lay, 2.0, n=13)
    # The gold hub that holds it, like the ring of a flying blade.
    m.loft([ring(.10, -.05), ring(.10, .05)], TRIM)
    m.loft([ring(.055, .051), ring(.045, .075)], INK, (False, True), 0., 1.)
    m.loft([ring(.045, -.075), ring(.055, -.051)], INK, (True, False), 0., 1.)
    return m


def arrow():
    """One metre long, the head towards +Z."""
    m = Machine('arrow', FAR, INK)
    tube(m, [(0, 0, -.45), (0, 0, .28)], [.022, .022], TRIM, 4)
    m.loft([[(x, y, z) for x, y in q] for z, q in ((.20, [(.03, -.03), (.03, .03), (-.03, .03), (-.03, -.03)]),
                                                   (.26, [(.115, -.022), (.115, .022), (-.115, .022), (-.115, -.022)]),
                                                   (.58, [(.004, -.004), (.004, .004), (-.004, .004), (-.004, -.004)]))], MINT, metal=0., glow=1.)
    for k in range(3):
        a = pi/2 + k*2*pi/3
        x, y = cos(a), sin(a)
        for flip in (1, -1):
            m.face([(0, 0, -.18), (x*.10, y*.10, -.30), (x*.10, y*.10, -.52), (0, 0, -.44)][::flip], INK, 0., 1.)
    return m


def box(level):
    """An arrow box that opens to +Z and looks up a little. Its mouths are the arrows of one volley."""
    m = Machine('box_%d' % level, FAR, INK)
    hover(m, -.42, .20)
    tube(m, [(0, -.38, -.02), (0, -.20, -.02)], [.045, .06], PLATE, 6)
    across, down = ((3, 1), (3, 2), (4, 3))[level - 1]
    step = (.19, .19, .165)[level - 1]
    w, h, deep = across*step/2 + .05, down*step/2 + .05, .34
    m.frame = move(0, .06, 0) @ turn('x', -16)
    out = lambda w, h, z: [(-w + .04, -h, z), (w - .04, -h, z), (w, -h + .04, z), (w, h - .04, z), (w - .04, h, z), (-w + .04, h, z), (-w, h - .04, z), (-w, -h + .04, z)]
    m.loft([out(w*.72, h*.72, -deep), out(w, h, -deep*.55), out(w, h, deep)], SHELL)
    for z in (-.12, .22):
        m.loft([out(w + .022, h + .022, z - .03), out(w + .022, h + .022, z + .03)], TRIM)
    for e in (-1, 1):       # jade cheeks with a line of light
        m.limb((e*(w + .010), 0, -.20), (e*(w + .010), 0, .30), (h*.45, h*.55, h*.40), (.03, .035, .03), PLATE, (e, 0, 0))
        m.limb((e*(w + .030), 0, -.08), (e*(w + .030), 0, .20), (.014, .014, .010), (.010, .010, .010), INK, (e, 0, 0), 0.)
    for i in range(across):
        for j in range(down):
            x, y = (i - (across - 1)/2)*step, (j - (down - 1)/2)*step
            hole = lambda r, z, x=x, y=y: [(x + r*cos(a), y + r*sin(a), z) for a in ((k + .5)*pi/3 for k in range(6))]
            m.loft([hole(.075, deep - .01), hole(.075, deep + .035), hole(.055, deep + .035)], TRIM, (False, False))
            m.face(hole(.055, deep + .012), OBSIDIAN)
            m.loft([hole(.040, deep + .01), hole(.030, deep + .06), hole(.004, deep + .17)], MINT, (False, False), 0., 1.)
    m.frame = np.eye(4)
    return m


if __name__ == '__main__':
    forge([lambda k=k, f=f: f(k) for f in (rod, moon, box) for k in (1, 2, 3)] + [blade, arrow, bracket], 'game/arms/arms.glb')
