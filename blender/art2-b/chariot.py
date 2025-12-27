"""車. No hull: the seven strokes are the machine.
7 丨 is the spine: one blade of armour that runs in front of everything, from the visor at its top end down to the
long ram. 2, 3 are the heavy walls and the roof of 曰, 4 and 5 thin decks far behind their front: the board shows
through. 6 is the axle beam. 1 is the weapon: a beam on a turntable behind the spine, with a cleaver at each end.
Blender ... --python blender/art2-b/chariot.py -- <folder> [block|draft]"""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

SCALE = .45
TOP, BOX3, DECK4, DECK5, AXLE = 6.25, 5.04, 3.98, 2.95, 1.74       # heights of the five horizontals
nose = lambda y: -.30 + (5.66 - y)*.27        # the front of the keel at a height
MAST = -1.75                                  # the turntable's axis, z
zy = lambda pts: [(-z, y) for z, y in pts]


def keel(m):
    m.node('Stroke_7')
    s = SIDE()
    body = zy([(2.75, .80), (2.0, .50), (-3.4, .55), (-5.1, 1.75), (-4.85, 2.75), (-2.85, 5.70), (-.60, 5.70), (nose(2.4) - .12, 2.4), (1.4, 1.9), (2.75, 1.10)])
    m.add(slab(body, s, -.34, .34, 'deep', bevel=.02))
    upper = zy([(nose(2.62) - .46, 2.62), (nose(5.5) - .46, 5.50), (-2.72, 5.50), (-4.55, 2.80), (-4.55, 2.62)])
    lower = zy([(1.0, 1.62), (.95, 1.92), (.62, 2.54), (-4.70, 2.54), (-4.93, 1.82), (-3.30, .72), (1.0, .60)])
    for e in (-1, 1):
        m.add(panels(upper, [((-9, 4.42), (9, 4.42))], s, e*.32, e*.50, ['blue', 'blue'], cham=.10, margin=.02, gap=.07, bevel=.02))
        m.add(panels(lower, [((-.35, 0), (-.05, 3))], s, e*.32, e*.48, 'blue', cham=.10, margin=.02, gap=.07, bevel=.02))
        m.add(mark((e*.515, 3.42, -2.55), (0, 0, -e*1.6), (0, 1.6, 0), (0, 0, 1, 1), 'bone', 0))
    # the front is the stroke: one width, one plane, from the visor down to the ram
    front = lambda y: nose(y) + .32
    for a, b, d in ((6.74, 5.64, .46), (5.60, 4.60, .96), (4.56, 3.40, .96), (3.36, 2.20, .96)):
        m.add(girder([(0, a, front(a) - d/2), (0, b, front(b) - d/2)], 1.12, d, 'bone', c=.20, back=.05, bevel=.03))
    # its top end stands clear above the upper beam; the crew looks out of a slit in it
    a, b = 8.05, 6.78
    m.add(loft([[(-.56, b, front(b) - .80), (.56, b, front(b) - .80), (.56, b, front(b) - .12), (.44, b, front(b)), (-.44, b, front(b)), (-.56, b, front(b) - .12)],
                [(-.56, a - .62, front(a) - .96), (.56, a - .62, front(a) - .96), (.56, a - .62, front(a) - .02), (.44, a - .62, front(a) + .10), (-.44, a - .62, front(a) + .10), (-.56, a - .62, front(a) - .02)],
                [(-.46, a, front(a) - 1.02), (.46, a, front(a) - 1.02), (.46, a - .30, front(a) - .20), (.36, a - .34, front(a) - .10), (-.36, a - .34, front(a) - .10), (-.46, a - .30, front(a) - .20)]], 'bone', bevel=.03))
    y = 7.16
    for w, h, z, paint, fine in ((.84, .19, .015, 'black', False), (.72, .065, .035, 'plasma', True)):
        m.add(box((0, y, front(y) + z - .03), (w, h, .06), paint, bevel=0, fine=fine))
    for e in (-1, 1):
        m.add(bolts([(e*.43, q, front(q) - .085) for q in (5.80, 6.10, 6.40, 5.30, 4.85, 3.12, 2.75)], (e*.67, .2, .74), .04))
    m.add(rod((.28, a - .2, front(a) - .90), (.28, a + .55, front(a) - 1.10), .026, 'dark', 5, bevel=0, fine=True))
    # the ram, longer than it is high: a prow with a ridge, two collars and a beak of steel
    sec = lambda z, g=0.: [(q[0]*(np.interp(z, ZS, WS) + g), np.interp(z, ZS, q[1]) + g*q[2], z) for q in
                           ((-1, Y0, -1), (1, Y0, -1), (1, YM, .3), (.42, Y1, 1), (-.42, Y1, 1), (-1, YM, .3))]
    ZS = (.55, 1.75, 3.10, 4.30, 5.55)
    WS, Y0, YM, Y1 = (.46, .46, .38, .27, .06), (.50, .44, .48, .58, .82), (1.95, 1.84, 1.26, 1.00, .90), (2.42, 2.34, 1.66, 1.28, .98)
    m.add(loft([sec(z) for z in (.55, 1.75, 2.95)], 'bone', bevel=.03))
    m.add(loft([sec(z, -.05) for z in (2.8, 3.4)], 'dark', bevel=0))
    m.add(loft([sec(z) for z in (3.06, 4.16)], 'bone', bevel=.03))
    for z in (1.98, 2.98):
        m.add(loft([sec(z, .07), sec(z + .20, .07)], 'blue', bevel=.025))
    m.add(loft([sec(4.06, .07), sec(4.40, .06), sec(5.55, 0)], 'steel', bevel=.02))
    for z in (2.36, 2.66, 3.36, 3.68):      # teeth on the ridge
        q = np.interp(z, ZS, Y1)
        m.add(loft([[(-.09, q - .1, z - .16), (.09, q - .1, z - .16), (.09, q - .14, z + .14), (-.09, q - .14, z + .14)],
                    [(-.03, q + .16, z - .13), (.03, q + .16, z - .13), (.03, q + .13, z - .05), (-.03, q + .13, z - .05)]], 'steel', bevel=0))
    for e in (-1, 1):
        w = np.interp(3.62, ZS, WS)
        m.add(mark((e*(w + .004), .84, 3.62), (.10*.75, 0, -e*.75), (0, .56, 0), (0, 2, 1.2, 1), 'hazard', .012))
        m.add(mark((e*(np.interp(1.36, ZS, WS) + .004), 1.22, 1.36), (0, 0, -e*.86), (0, .86, 0), (1, 1, 1, 1), 'black', .012))
        m.add(bolts([(e*(np.interp(z, ZS, WS) + .07), y, z) for z in (2.08, 3.08) for y in (.62, .92, 1.18)], (e, 0, 0), .04))
        m.add(bolts([(e*np.interp(z, ZS, WS), .66, z) for z in (2.36, 2.62, 2.86)], (e, 0, 0), .035))
    m.add(ladder((.56, .75, -3.2), (.56, 2.3, -3.2), (0, 0, 1), .26, .22, .02, 'dark'))


def tower(m):
    """What stands on the turntable: stroke 1. It turns behind the spine."""
    m.node('Stroke_1', (0, TOP, MAST))
    way = [(-2.70, TOP, MAST + .85), (-1.55, TOP, MAST + .20), (0, TOP, MAST), (1.55, TOP, MAST + .20), (2.70, TOP, MAST + .85)]
    high = vec([.76, .88, .94, .88, .76])
    m.add(girder(way, high*.84, [1.2, 1.5, 1.7, 1.5, 1.2], 'deep', c=.16, back=.2, bevel=.03))
    for a, b in ((0, .305), (.315, .685), (.695, 1)):
        m.add(girder(way, high, [.62]*5, 'bone', c=.34, back=.02, span=(a, b), on=[1.2, 1.5, 1.7, 1.5, 1.2], bevel=.03))
    m.add(studs(way, high, [.70, .85, .95, .85, .70], [(0, .305), (.695, 1)], .035, .40, 'dark', .10))
    for a, b in ((.03, .345), (.36, .64), (.655, .97)):
        m.add(girder(way, high*.95, [.72]*5, 'blue', c=.06, back=.38, span=(a, b), z=-.56, bevel=.02))
    for e in (-1, 1):
        t = TOP + .42
        m.add(rail([(e*.80, t, MAST - .72), (e*1.5, t - .04, MAST - .56), (e*2.5, t - .08, MAST - .02)], (0, .30, 0)))


def blades(m):
    hub = vec((2.90, TOP, MAST + .92))
    m.node('RailR', hub, 'Stroke_1')
    # Raised like horns. The flat looks forward and up, so that both cameras see a blade and no edge.
    way = unit((1.0, .24, .42))
    edge = unit(np.cross(way, unit((-.25, .62, .78))))
    edge = edge if edge[1] < 0 else -edge
    s = 1 if np.cross(way, edge)[2] > 0 else -1
    at = frame(hub, way, edge*s)
    q = lambda pts: [(a, b*s) for a, b in pts]
    m.add(turned(hub - (0, .58, 0), hub + (0, .58, 0), [(0, .40), (.10, .52), (.90, .52), (1, .40)], 'deep', 18, bevel=.03, seg=2))
    for h in (-.36, .36):       # the bearing rings
        m.add(turned(hub + (0, h - .07, 0), hub + (0, h + .07, 0), [(0, .57), (1, .57)], 'dark', 18, bevel=.02))
    m.add(slab(q([(.30, -.40), (1.25, -.50), (1.25, .46), (.30, .36)]), at, -.27, .27, 'deep', .08, both=True, bevel=.02))
    m.add(slab(q([(1.10, -.52), (3.1, -.86), (4.75, -.95), (4.35, -.10), (3.55, .72), (1.9, .98), (1.10, .62)]), at, -.15, .15, 'steel', .13, both=True, bevel=.012, run=.12))
    m.add(slab(q([(1.22, -.62), (3.05, -.95), (3.35, -.62), (3.0, -.30), (1.22, -.02)]), at, -.25, .25, 'blue', .08, both=True, bevel=.02))
    m.add(slab(q([(1.50, .76), (1.92, .92), (3.50, .66), (4.29, -.12), (4.68, -.90), (4.80, -.99), (4.40, -.08), (3.57, .755), (1.90, 1.03), (1.44, .87)]), at, -.03, .03, 'plasma', bevel=0, fine=True))
    m.mirror('RailL', 'RailR')


def cage(m):
    """曰: two heavy walls and the roof make the box; the decks inside are thin and lie deep."""
    x = 1.74
    low, high = 2.62, 5.38
    wall = zy([(nose(low) - .20, low), (nose(high) - .20, high), (-1.85, high), (-4.05, 3.25), (-4.05, low)])
    for n, e in ((2, -1), (3, 1)):
        m.node(f'Stroke_{n}')
        at = SIDE(e*x)
        m.add(slab(wall, at, -.20, .20, 'deep', bevel=.02))
        skin = zy([(nose(low) - .92, low + .03), (nose(high) - .92, high - .03), (-1.86, high - .03), (-4.02, 3.25), (-4.02, low + .03)])
        m.add(panels(skin, [((1.75, 0), (2.05, 6))], at, e*.18, e*.42, 'blue', cham=.13, margin=.02, gap=.07, bevel=.02))
        m.add(girder([(e*x, high, nose(high) - .44), (e*x, low, nose(low) - .44)], .98, .96, 'bone', c=.22, back=.05, bevel=.03))
        for k in range(3, 8):       # portholes: men stand behind them
            if k != 5:
                m.add(box((e*(x + .425), 4.22, -.25 - k*.34), (.05, .10, .13), 'lamp', bevel=0, fine=True))
        for k in (0, 1):            # exhausts in the slope at the back
            c = vec((e*x, 4.60 - k*.66, -2.62 - k*.76))
            m.add(turned(c - (0, .1, -.1), c + (0, .26, -.26), [(0, .20), (1, .22)], 'dark', 12, bevel=.025))
            m.add(turned(c + (0, .25, -.25), c + (0, .27, -.27), [(0, .16), (1, .16)], 'plasma', 12, bevel=0, fine=True))
        m.add(mark((e*(x + .435), 3.72, -2.65), (0, 0, -e*1.15), (0, 1.15, 0), (0, 0, 1, 1), 'bone', 0))
    m.node('Stroke_3')
    deck(m, BOX3, .72, .10, .80)
    for e in (-1, 1):
        m.add(rail([(e*1.4, high, -1.95), (e*.62, high, -1.95)], (0, .28, 0)))
        m.add(light((e*1.02, BOX3 + .52, nose(BOX3 + .5) - .30), (e*.10, -.12, 1), .17))
    m.node('Stroke_4')
    deck(m, DECK4, .38, .44, .60)
    m.node('Stroke_5')
    deck(m, DECK5, .48, .34, .70)


def deck(m, y, h, back, d, x=1.42):
    """One bar of 曰, back behind the front of the walls."""
    z = nose(y) - back - d/2
    for e in (-1, 1):
        m.add(girder([(e*.40, y, z), (e*x, y, z)], h, d, 'bone', c=.26, back=.15, bevel=.02))


def axle(m):
    m.node('Stroke_6')
    y = AXLE
    way = [(-3.50, y, -.72), (-1.9, y, .16), (0, y, .42), (1.9, y, .16), (3.50, y, -.72)]
    high = vec([.92, 1.06, 1.10, 1.06, .92])
    m.add(girder(way, high*.86, [1.5, 2.0, 2.3, 2.0, 1.5], 'deep', c=.14, back=.2, bevel=.03))
    for a, b in ((0, .205), (.215, .495), (.505, .785), (.795, 1)):
        m.add(girder(way, high, [.70]*5, 'hazard' if a in (0, .795) else 'bone', c=.32, back=.02, span=(a, b), on=[1.5, 2.0, 2.3, 2.0, 1.5], bevel=.03))
    m.add(studs(way, high, [.85, 1.10, 1.25, 1.10, .85], [(.215, .43), (.57, .785)], .04, .42, 'dark', .10))
    for a, b in ((.02, .43), (.57, .98)):
        m.add(girder(way, high*.94, [.90]*5, 'blue', c=.05, back=.36, span=(a, b), z=-.55, bevel=.03))
    for e in (-1, 1):
        a, b = vec((e*3.47, y, -.70 + 1.075)), vec((e*2.14, y, .02 + 1.075))
        m.add(mark((a+b)/2, (a - b)*e*.92, (0, .42, 0), (0, 2, 1.7, 1), 'black', .015))
        m.add(rail([(e*.8, 2.28, -.55), (e*1.9, 2.26, -.80), (e*3.2, 2.2, -1.45)], (0, .30, 0)))
        m.add(light((e*2.75, 2.48, .30), (e*.05, -.10, 1), .25))
    m.node('Struts')
    for e in (-1, 1):
        for z in (-.35, -1.35):
            m.add(piston((e*1.62, 2.1, z), (e*1.62, 2.80, z - .12), .17))


def wheels(m):
    r, hub = 1.90, vec((4.02, 1.90, -.90))
    m.node('WheelR', hub)
    x = lambda d: hub + (d, 0, 0)
    ring = lambda n: (lambda q, d: [vec((hub[0] + d, hub[1] + q*cos(tau*i/n), hub[2] + q*sin(tau*i/n))) for i in range(n)])
    hoop(m, ring(36), [(1.46, -.45), (1.69, -.45), (1.75, -.39), (1.75, .39), (1.69, .45), (1.46, .45)], 'rubber')
    hoop(m, ring(36), [(1.34, -.36), (1.50, -.40), (1.50, .40), (1.34, .36)], 'dark')
    n = 28                              # the tread: flat shoes with narrow gaps, as on a crawler
    for i in range(n):
        t = Matrix.Rotation(tau*(i + .5)/n, 4, 'X')
        put = lambda q: hub + np.array(t.to_3x3() @ Vector(q))
        m.add(box(put((0, 1.785, 0)), (.88, .10, .32), 'dark' if i % 4 == 0 else 'tread', (.97, .84), t, bevel=.02, seg=1))
        for e in (-1, 1):               # a horn on each shoulder
            m.add(box(put((e*.425, 1.72, 0)), (.11, .19, .18), 'dark', (.6, .7), t, bevel=0))
    # the armour of the wheel: a shallow cone, ribs, a broad ring of worn white
    m.add(turned(x(.08), x(.28), [(0, 1.36), (.70, 1.36), (1, 1.30)], 'deep', 32, bevel=.02))
    m.add(turned(x(-.48), x(.08), [(0, .28), (.8, .32), (1, .52)], 'dark', 16, bevel=.03))
    m.add(turned(x(.26), x(.48), [(0, 1.10), (.15, 1.10), (1, .60)], 'blue', 32, bevel=.02))
    hoop(m, ring(32), [(1.06, .24), (1.40, .24), (1.38, .38), (1.08, .40)], 'bone')
    for i in range(6):
        t = Matrix.Rotation(tau*i/6, 4, 'X')
        m.add(box(hub + np.array(t.to_3x3() @ Vector((.38, .82, 0))), (.15, .62, .22), 'bone', (.6, .6), t, bevel=.025))
    m.add(bolts([hub + (.37, 1.23*cos(tau*i/18), 1.23*sin(tau*i/18)) for i in range(18)], (1, 0, 0), .035, 'dark'))
    m.add(turned(x(.40), x(.66), [(0, .54), (.5, .54), (1, .40)], 'dark', 20, bevel=.03, seg=2))
    m.add(turned(x(.64), x(.78), [(0, .28), (.6, .28), (1, .18)], 'bone', 12, bevel=.02))
    m.add(bolts([hub + (.60, .42*cos(tau*i/10), .42*sin(tau*i/10)) for i in range(10)], (1, 0, 0), .045))
    m.mirror('WheelL', 'WheelR')
    hub = vec((0, 1.0, -5.15))          # the roller that carries the tail
    m.node('WheelB', hub)
    ring = lambda q, d: [vec((d, hub[1] + q*cos(tau*i/24), hub[2] + q*sin(tau*i/24))) for i in range(24)]
    hoop(m, ring, [(.62, -.52), (.92, -.52), (1.0, -.42), (1.0, .42), (.92, .52), (.62, .52)], 'dark')
    m.add(turned((-.36, *hub[1:]), (.36, *hub[1:]), [(0, .56), (.1, .64), (.9, .64), (1, .56)], 'blue', 20, bevel=.03))
    m.add(turned((-.66, *hub[1:]), (.66, *hub[1:]), [(0, .20), (1, .20)], 'dark', 12, bevel=.03))
    m.node('Fork')
    for e in (-1, 1):
        m.add(slab(zy([(-4.0, 2.1), (-4.9, 2.2), (-5.5, 1.1), (-5.2, .72), (-4.85, .84)]), SIDE(), e*.54, e*.70, 'dark', .04, bevel=.02))


def hoop(m, ring, prof, paint):
    """A closed tube around the axle: verts by profile, no caps."""
    n = len(ring(1, 0))
    k = len(prof)
    verts = [v for p in prof for v in ring(*p)]
    faces = [(a*n + i, a*n + (i+1) % n, ((a+1) % k)*n + (i+1) % n, ((a+1) % k)*n + i) for a in range(k) for i in range(n)]
    m.add(Piece(verts, faces, paint, .04, 1))


def core(m):
    """The furnace sits where the keel crosses the middle deck."""
    at = vec((0, DECK4, nose(DECK4) + .32))
    w = unit((0, .26, 1))
    m.node('Core')
    m.add(turned(at - w*.10, at + w*.03, [(0, .52), (.7, .52), (1, .50)], 'dark', 24, bevel=.01, seg=1))
    m.add(lathe(at, w, [(-.02, .50), (.16, .50), (.20, .46), (.20, .40), (-.02, .33)], 'steel', 24))
    m.add(lens(at + w*.02, w, .36, 'plasma', 24, .36))
    m.add(lens(at + w*.13, w, .15, 'lamp', 16, .50))
    m.node('Iris', at + w*.16)
    for i in range(6):
        a = tau*i/6
        d = vec((cos(a), sin(a)*.97, -sin(a)*.25))
        m.add(rod(at + w*.19 + d*.19, at + w*.12 + d*.40, .030, 'dark', 6, bevel=0, fine=True))
    m.node('Armor')
    m.add(turned((0, 5.58, MAST), (0, 5.74, MAST), [(0, .82), (.5, .82), (1, .76)], 'steel', 28, bevel=.03))


if __name__ == '__main__':
    folder = sys.argv[sys.argv.index('--') + 1]
    start()
    m = Machine()
    m.node('Cart')
    keel(m), tower(m), blades(m), cage(m), axle(m), wheels(m), core(m)
    finish(m, 'chariot', folder, scale=SCALE, edge=.12)
