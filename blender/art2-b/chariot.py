"""車. No hull: the seven strokes are the machine.
7 丨 is the keel, a blade of armour four storeys high with the ram bow. 2, 3 are the side walls and the upper deck,
4 and 5 the decks: an open tunnel, the board shows through it. 6 is the axle beam. 1 is the weapon: a beam on a
turntable on top of the keel, with a cleaver at each end; it slews when it strikes.
Blender ... --python blender/art2-b/chariot.py -- <folder> [block|draft]"""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

SCALE = .45
TOP, BOX3, DECK4, DECK5, AXLE = 6.12, 4.95, 3.98, 3.00, 1.74       # heights of the five horizontals
nose = lambda y: -.30 + (5.66 - y)*.27        # the front of the keel at a height
MAST = -1.35                                  # the turntable's axis, z
zy = lambda pts: [(-z, y) for z, y in pts]


def keel(m):
    m.node('Stroke_7')
    s = SIDE()
    body = zy([(2.75, .80), (2.0, .36), (-3.4, .55), (-5.1, 1.75), (-4.85, 2.75), (-2.5, 5.66), (-.45, 5.66), (nose(2.4) - .12, 2.4), (1.4, 1.9), (2.75, 1.45)])
    m.add(slab(body, s, -.36, .36, 'deep', bevel=.02))
    upper = zy([(nose(2.62) - .46, 2.62), (nose(5.5) - .46, 5.50), (-2.38, 5.50), (-4.55, 2.80), (-4.55, 2.62)])
    lower = zy([(1.9, 1.62), (1.15, 1.92), (.62, 2.54), (-4.70, 2.54), (-4.93, 1.82), (-3.30, .72), (1.9, .54)])
    for e in (-1, 1):
        m.add(panels(upper, [((-9, 4.42), (9, 4.42))], s, e*.34, e*.54, ['blue', 'blue'], cham=.10, margin=.02, gap=.07, bevel=.02))
        m.add(panels(lower, [((-.35, 0), (-.05, 3))], s, e*.34, e*.52, 'blue', cham=.10, margin=.02, gap=.07, bevel=.02))
        m.add(mark((e*.555, 3.42, -2.35), (0, 0, -e*1.6), (0, 1.6, 0), (0, 0, 1, 1), 'bone', 0))
    # the front edge is the stroke: full width, two lengths and the brow of the ram
    for a, b in ((5.62, 4.56), (3.38, 2.30)):
        m.add(girder([(0, a, nose(a) - .40), (0, b, nose(b) - .38)], 1.06, .92, 'bone', c=.22, back=.05, bevel=.03))
    m.add(box((0, DECK4, nose(DECK4) - .52), (.92, 1.20, .5), 'dark', bevel=.02))
    m.add(loft([[(-.60, .38, .75), (.60, .38, .75), (.60, 2.34, .75), (-.60, 2.34, .75)],
                [(-.60, .30, 1.75), (.60, .30, 1.75), (.60, 2.02, 1.75), (-.60, 2.02, 1.75)],
                [(-.44, .40, 2.62), (.44, .40, 2.62), (.44, 1.60, 2.62), (-.44, 1.60, 2.62)]], 'bone', bevel=.04))
    m.add(loft([[(-.50, .36, 2.56), (.50, .36, 2.56), (.50, 1.66, 2.56), (-.50, 1.66, 2.56)],
                [(-.44, .42, 3.05), (.44, .42, 3.05), (.44, 1.48, 3.05), (-.44, 1.48, 3.05)],
                [(-.10, .74, 3.85), (.10, .74, 3.85), (.10, 1.10, 3.85), (-.10, 1.10, 3.85)]], 'steel', bevel=.03))
    for e in (-1, 1):       # the cheeks of the ram: a word, a hazard band, bolts
        m.add(mark((e*.615, 1.30, 1.12), (0, 0, -e*.92), (0, .92, 0), (1, 1, 1, 1), 'black', .012))
        m.add(mark((e*.602, 1.18, 2.02), (0, -.14*0, -e*.44), (0, 1.20, 0), (0, 2, .7, 1), 'hazard', .012))
        m.add(bolts([(e*.60, y, z) for z in (.84, 1.68) for y in (.52, .86, 1.72, 2.02) if y < 2.0 or z < 1], (e, 0, 0), .045))
    m.add(ladder((.60, .75, -3.2), (.60, 2.3, -3.2), (0, 0, 1), .26, .22, .02, 'dark'))


def tower(m):
    """What stands on the turntable: stroke 1, and the top of stroke 7 as the bridge."""
    m.node('Stroke_1', (0, TOP, MAST))
    way = [(-2.70, TOP, MAST + .85), (-1.55, TOP, MAST + .20), (0, TOP, MAST), (1.55, TOP, MAST + .20), (2.70, TOP, MAST + .85)]
    high = vec([.74, .86, .92, .86, .74])
    m.add(girder(way, high*.84, [1.2, 1.5, 1.7, 1.5, 1.2], 'deep', c=.16, back=.2, bevel=.03))
    for a, b in ((0, .305), (.315, .685), (.695, 1)):
        m.add(girder(way, high, [.62]*5, 'bone', c=.34, back=.02, span=(a, b), on=[1.2, 1.5, 1.7, 1.5, 1.2], bevel=.03))
    m.add(studs(way, high, [.70, .85, .95, .85, .70], [(0, .305), (.315, .685), (.695, 1)], .035, .40, 'dark', .10))
    for a, b in ((.03, .345), (.655, .97)):
        m.add(girder(way, high*.95, [.72]*5, 'blue', c=.06, back=.38, span=(a, b), z=-.56, bevel=.02))
    # the bridge: a conning tower, swept back
    b0, b1 = TOP + .40, MAST
    m.add(loft([[(-.53, b0, b1 - 2.1), (.53, b0, b1 - 2.1), (.53, b0, b1 + 1.02), (-.53, b0, b1 + 1.02)],
                [(-.53, b0 + .52, b1 - 2.2), (.53, b0 + .52, b1 - 2.2), (.53, b0 + .52, b1 + .78), (-.53, b0 + .52, b1 + .78)],
                [(-.36, b0 + 1.02, b1 - 2.0), (.36, b0 + 1.02, b1 - 2.0), (.36, b0 + 1.02, b1 + .22), (-.36, b0 + 1.02, b1 + .22)]], 'bone', bevel=.03))
    m.add(box((0, b0 + .44, b1 + .82), (.80, .13, .14), 'dark', bevel=.02))
    m.add(box((0, b0 + .44, b1 + .88), (.66, .055, .06), 'plasma', bevel=0, fine=True))
    for e in (-1, 1):
        for k in range(5):
            m.add(box((e*.515, b0 + .36, b1 + .35 - k*.30), (.05, .11, .16), 'lamp', bevel=0, fine=True))
        t = TOP + .42
        m.add(rail([(e*.62, t, MAST - .72), (e*1.5, t - .04, MAST - .56), (e*2.5, t - .08, MAST - .02)], (0, .30, 0)))
    m.add(rod((.16, b0 + 1.0, b1 - 1.1), (.16, b0 + 2.0, b1 - 1.35), .028, 'dark', 5, bevel=0, fine=True))
    m.add(box((.16, b0 + 2.0, b1 - 1.35), (.08, .08, .08), 'lamp', bevel=0, fine=True))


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
    """曰: two walls and three decks."""
    x = 1.62
    low, high = 2.70, 5.25
    wall = zy([(nose(low) - .20, low), (nose(high) - .20, high), (-1.65, high), (-4.05, 3.25), (-4.05, low)])
    for n, e in ((2, -1), (3, 1)):
        m.node(f'Stroke_{n}')
        at = SIDE(e*x)
        m.add(slab(wall, at, -.20, .20, 'deep', bevel=.02))
        skin = zy([(nose(low) - .86, low + .03), (nose(high) - .86, high - .03), (-1.66, high - .03), (-4.02, 3.25), (-4.02, low + .03)])
        m.add(panels(skin, [((1.75, 0), (2.05, 6))], at, e*.18, e*.42, 'blue', cham=.13, margin=.02, gap=.07, bevel=.02))
        m.add(girder([(e*x, high, nose(high) - .52), (e*x, low, nose(low) - .52)], .70, .66, 'bone', c=.28, back=.05, bevel=.03))
        for k in range(3, 8):       # portholes: men stand behind them
            if k != 5:
                m.add(box((e*(x + .425), 4.22, -.10 - k*.34), (.05, .10, .13), 'lamp', bevel=0, fine=True))
        for k in (0, 1):            # exhausts in the slope at the back
            c = vec((e*x, 4.55 - k*.66, -2.50 - k*.79))
            m.add(turned(c - (0, .1, -.1), c + (0, .26, -.26), [(0, .20), (1, .22)], 'dark', 12, bevel=.025))
            m.add(turned(c + (0, .25, -.25), c + (0, .27, -.27), [(0, .16), (1, .16)], 'plasma', 12, bevel=0, fine=True))
        m.add(mark((e*(x + .435), 3.72, -2.55), (0, 0, -e*1.15), (0, 1.15, 0), (0, 0, 1, 1), 'bone', 0))
    m.node('Stroke_3')
    deck(m, BOX3, .60, .95)
    for e in (-1, 1):
        m.add(rail([(e*1.3, high, -1.75), (e*.62, high, -1.75)], (0, .28, 0)))
        m.add(light((e*.98, BOX3 + .50, nose(BOX3 + .5) - .35), (e*.10, -.12, 1), .17))
    m.node('Stroke_4')
    deck(m, DECK4, .50, .80)
    m.node('Stroke_5')
    deck(m, DECK5, .60, 1.2)


def deck(m, y, h, d, x=1.36):
    z = nose(y) - .28
    m.add(girder([(-x, y, z - d/2), (x, y, z - d/2)], h*.80, d, 'black', c=.1, back=.1))
    for e in (-1, 1):
        m.add(girder([(e*.50, y, z - .24), (e*x, y, z - .24)], h, .56, 'bone', c=.32, back=.02, bevel=.02))


def axle(m):
    m.node('Stroke_6')
    y = AXLE
    way = [(-3.50, y, -.72), (-1.9, y, .16), (0, y, .42), (1.9, y, .16), (3.50, y, -.72)]
    high = vec([.92, 1.06, 1.10, 1.06, .92])
    m.add(girder(way, high*.86, [1.5, 2.0, 2.3, 2.0, 1.5], 'deep', c=.14, back=.2, bevel=.03))
    for a, b in ((0, .205), (.215, .43), (.57, .785), (.795, 1)):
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
    r, hub = 2.08, vec((4.28, 2.08, -.90))
    m.node('WheelR', hub)
    x = lambda d: hub + (d, 0, 0)
    ring = lambda n: (lambda q, d: [vec((hub[0] + d, hub[1] + q*cos(tau*i/n), hub[2] + q*sin(tau*i/n))) for i in range(n)])
    hoop(m, ring(36), [(1.62, -.66), (1.86, -.66), (1.93, -.58), (1.93, .58), (1.86, .66), (1.62, .66)], 'rubber')
    hoop(m, ring(36), [(1.50, -.52), (1.66, -.56), (1.66, .56), (1.50, .52)], 'dark')
    n = 30                              # the tread: flat shoes with narrow gaps, as on a crawler
    for i in range(n):
        t = Matrix.Rotation(tau*(i + .5)/n, 4, 'X')
        put = lambda q: hub + np.array(t.to_3x3() @ Vector(q))
        m.add(box(put((0, 1.965, 0)), (1.30, .11, .33), 'dark' if i % 5 == 0 else 'rubber', (.97, .84), t, bevel=.02, seg=1))
        for e in (-1, 1):               # a horn on each shoulder
            m.add(box(put((e*.63, 1.90, 0)), (.13, .22, .20), 'dark', (.6, .7), t, bevel=0))
    # the armour of the wheel: a shallow cone, ribs, a row of bolts, a ring of worn white
    m.add(turned(x(.12), x(.34), [(0, 1.51), (.70, 1.51), (1, 1.36)], 'deep', 32, bevel=.02))
    m.add(turned(x(-.62), x(.10), [(0, .30), (.8, .34), (1, .56)], 'dark', 16, bevel=.03))
    m.add(turned(x(.32), x(.58), [(0, 1.30), (.15, 1.30), (1, .66)], 'blue', 32, bevel=.02))
    hoop(m, ring(32), [(1.26, .30), (1.42, .30), (1.42, .41), (1.26, .41)], 'bone')
    for i in range(6):
        t = Matrix.Rotation(tau*i/6, 4, 'X')
        m.add(box(hub + np.array(t.to_3x3() @ Vector((.47, .92, 0))), (.16, .78, .24), 'deep', (.6, .6), t, bevel=.025))
    m.add(bolts([hub + (.40, 1.34*cos(tau*i/24), 1.34*sin(tau*i/24)) for i in range(24)], (1, 0, 0), .035))
    m.add(turned(x(.50), x(.78), [(0, .60), (.5, .60), (1, .44)], 'dark', 20, bevel=.03, seg=2))
    m.add(turned(x(.76), x(.90), [(0, .30), (.6, .30), (1, .20)], 'bone', 12, bevel=.02))
    m.add(bolts([hub + (.72, .46*cos(tau*i/10), .46*sin(tau*i/10)) for i in range(10)], (1, 0, 0), .05))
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
    at = vec((0, DECK4, nose(DECK4) - .16))
    w = unit((0, .26, 1))
    m.node('Core')
    m.add(turned(at - w*.10, at + w*.24, [(0, .62), (.7, .62), (1, .52)], 'steel', 24, bevel=.02, seg=2))
    m.add(lens(at + w*.20, w, .46, 'plasma', 24, .40))
    m.add(lens(at + w*.34, w, .20, 'lamp', 16, .40))
    m.node('Iris', at + w*.36)
    for i in range(6):
        a = tau*i/6
        d = vec((cos(a), sin(a)*.97, -sin(a)*.25))
        m.add(rod(at + w*.41 + d*.25, at + w*.26 + d*.50, .036, 'dark', 6, bevel=0, fine=True))
    m.node('Armor')
    m.add(turned((0, 5.58, MAST), (0, 5.74, MAST), [(0, .82), (.5, .82), (1, .76)], 'steel', 28, bevel=.03))


if __name__ == '__main__':
    folder = sys.argv[sys.argv.index('--') + 1]
    start()
    m = Machine()
    m.node('Cart')
    keel(m), tower(m), blades(m), cage(m), axle(m), wheels(m), core(m)
    finish(m, 'chariot', folder, scale=SCALE, edge=.12)
