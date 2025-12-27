"""死, the hammerhead. 一 is head and shoulders in one beam with the furnace eye in its middle. 歹 hangs from it on the
left: 撇 the arm with the grab, 横撇 the leg that steps forward, 点 the guard of its knee. 匕 on the right: 撇 the arm with
the raised hammer, 竖弯钩 the other leg with its hooked sole. Between the two halves there is nothing."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

SCALE = .66
S = lambda q: tuple(vec(q)*SCALE)
B = dict(bevel=.045)


def limb(m, path, wide, deep, plates, t=.7, body='iron', proud=.16):
    """A girder with armour in lengths, a second, narrower plate on the long ones, a belt of armour round its flanks,
    bolts along the edges, fire in the gaps."""
    wide, deep = vec(wide), vec(deep)
    n = len(path)
    m.add(girder(path, wide*.80, deep, body, c=.16, back=.25, **B))
    for a, b, paint, ridge in plates:
        m.add(girder(path, wide, [t]*n, paint, c=.27, back=.02, span=(a, b), on=deep, proud=proud, **B))
        m.add(girder(path, wide*.97, deep*.34, 'ember' if paint == 'rust' else paint, c=.10, back=.10, span=(a + .012, b - .012), z=-.22, **B))
        if ridge:
            k = (b - a)*.17
            m.add(girder(path, wide*.40, [.30]*n, ridge, c=.22, back=.02, span=(a + k, b - k), on=deep, proud=proud + .14, bevel=.03))
        m.add(studs(path, wide, deep/2 + proud, [(a, b)], .038, .42, 'raw', .30))
    for (a, b, *_), (c, d, *_) in zip(plates, plates[1:]):
        if c - b > .02:
            m.add(girder(path, wide*.86, [t*.6]*n, 'molten', c=.3, back=.02, span=(b - .002, c + .002), on=deep, proud=proud - .14, bevel=0))


def foot(m, x0, x1, z0, z1, h, paint='ember'):
    """A heel and three toes with steel claws: it grips the board."""
    split = z0 + (z1 - z0)*.52
    m.add(loft([[(x0 + .18, 0, z0), (x1 - .18, 0, z0), (x1 - .02, 0, split), (x0 + .02, 0, split)],
                [(x0 + .18, h*.5, z0 + .05), (x1 - .18, h*.5, z0 + .05), (x1 - .02, h*.5, split), (x0 + .02, h*.5, split)],
                [(x0 + .55, h, z0 + .40), (x1 - .55, h, z0 + .40), (x1 - .45, h, split - .25), (x0 + .45, h, split - .25)]], paint, **B))
    w = (x1 - x0)/3
    for k in range(3):
        a, b, y = x0 + k*w + .06, x0 + (k + 1)*w - .06, (k - 1)*.22
        long = z1 - (.0 if k == 1 else .45)
        m.add(loft([[(a, 0, split - .3), (b, 0, split - .3), (b, h*.86, split - .3), (a, h*.86, split - .3)],
                    [(a + y*.5, 0, long - .75), (b + y*.5, 0, long - .75), (b + y*.5 - .08, h*.62, long - .75), (a + y*.5 + .08, h*.62, long - .75)]], 'iron', **B))
        m.add(loft([[(a + y*.5 + .05, 0, long - .8), (b + y*.5 - .05, 0, long - .8), (b + y*.5 - .12, h*.52, long - .8), (a + y*.5 + .12, h*.52, long - .8)],
                    [(a + y + .20, 0, long), (b + y - .20, 0, long), (b + y - .24, .10, long), (a + y + .24, .10, long)]], 'raw', bevel=.03))


if __name__ == '__main__':
    folder = sys.argv[sys.argv.index('--') + 1]
    start()
    m = Machine()
    J = lambda n, at, role=None, side=0, **kw: m.node(n, at, None, at=S(at), stage=0, **({'hinge': S(at), 'role': role, 'side': side} if role else {}), **kw)
    # 1 一
    J('giant_00', (0, 9.1, -.3), **{'is': 'stroke'})
    head = [(-5.05, 8.95, .95), (-2.9, 9.12, .05), (0, 9.2, -.30), (2.9, 9.12, .05), (5.05, 8.95, .95)]
    wide = vec([1.60, 1.95, 2.15, 1.95, 1.60])
    HD = [2.0, 3.0, 3.4, 3.0, 2.0]
    m.add(girder(head, wide*.82, HD, 'iron', c=.16, back=.30, **B))
    for a, b, p in ((0, .135, 'raw'), (.145, .405, 'rust'), (.595, .855, 'rust'), (.865, 1, 'raw')):
        m.add(girder(head, wide, [1.0]*5, p, c=.30, back=.02, span=(a, b), on=HD, proud=.18, **B))
    for a, b in ((.17, .39), (.61, .83)):
        m.add(girder(head, wide*.36, [.36]*5, 'ember', c=.2, back=.02, span=(a, b), on=HD, proud=.34, bevel=.03))
    m.add(studs(head, wide, vec(HD)/2 + .18, [(.0, .135), (.145, .405), (.595, .855), (.865, 1)], .05, .46, 'raw', .29))
    m.add(girder(head, wide*.92, [1.5]*5, 'ember', c=.08, back=.45, span=(.04, .96), z=-1.05, **B))
    for e in (-1, 1):       # cheeks under the beam: louvres with the fire behind them
        for k in range(4):
            x = e*(1.62 + k*.34)
            m.add(box((x, 8.36, 1.60 - abs(x)*.10), (.20, .44, .16), 'molten' if k % 2 == 0 else 'raw', bevel=0, fine=True))
    # a brow over the eye
    m.add(loft([[(-1.25, 9.75, 1.0), (1.25, 9.75, 1.0), (1.25, 10.35, .9), (-1.25, 10.35, .9)],
                [(-1.05, 9.72, 2.05), (1.05, 9.72, 2.05), (.90, 10.12, 1.75), (-.90, 10.12, 1.75)]], 'rust', **B))
    m.add(box((0, 9.05, .8), (2.5, 1.75, 1.0), 'iron', **B))
    m.add(rail([(-4.6, 9.72, -.1), (-2.9, 9.98, -.8), (-1.4, 10.05, -1.05)], (0, .42, 0), .03, 'raw', .7))
    m.add(rail([(4.6, 9.72, -.1), (2.9, 9.98, -.8), (1.4, 10.05, -1.05)], (0, .42, 0), .03, 'raw', .7))
    for e in (-1, 1):
        u = vec((1.15, 0, e*.42))
        m.add(mark((e*4.50, 8.98, 2.13), u*(1, 1, 1), (0, .80, 0), (0, 2, 1.3, 1), 'hazard', .02))
        m.add(light((e*3.55, 10.15, 1.05), (e*.08, -.22, 1), .28, 'white', 'raw'))
    J('giant_01', (0, 9.05, 1.2), **{'is': 'joint'})
    m.add(turned((0, 9.0, 1.1), (0, 9.0, 1.86), [(0, .88), (.75, .88), (1, .74)], 'raw', 24, bevel=.03, seg=2))
    m.add(lens((0, 9.0, 1.78), (0, 0, 1), .70, 'molten', 24, .42))
    m.add(lens((0, 9.0, 1.98), (0, 0, 1), .30, 'white', 16, .5))
    for i in range(3):
        a = tau*i/3 + pi/2
        m.add(rod((.30*cos(a), 9.0 + .30*sin(a), 2.12), (.76*cos(a), 9.0 + .76*sin(a), 1.88), .07, 'raw', 6, bevel=0, fine=True))
    for x, z in ((-1.85, .1), (1.30, -.1)):
        m.add(turned((x, 7.95, z - 1.05), (x, 7.95, z + 1.05), [(0, .52), (.06, .62), (.94, .62), (1, .52)], 'raw', 18, bevel=.03, seg=2))
    # 2 撇: the arm, heavier towards the hand
    J('giant_02', (-1.85, 7.95, .1), 'arm', -1, **{'is': 'stroke'})
    arm = [(-1.80, 8.05, .15), (-2.60, 6.85, .60), (-4.55, 4.85, 1.60)]
    limb(m, arm, [1.02, 1.12, 1.72], [1.5, 1.45, 2.0], [(0, .32, 'rust', None), (.365, 1, 'rust', 'ember')])
    end = vec((-4.72, 4.62, 1.65))
    m.add(turned(end + (.10, .10, -.95), end + (.10, .10, .95), [(0, .46), (.08, .56), (.92, .56), (1, .46)], 'raw', 16, bevel=.03, seg=2))
    for z in (-.66, .0, .66):
        g = frame(end + (0, 0, z), (1, 0, 0), (0, 1, 0))
        m.add(joint(slab([(-.50, .10), (.30, -.10), (.10, -.90), (.52, -1.75), (-.40, -1.25), (-.82, -.45)], g, -.22, .22, 'raw', .07, both=True, bevel=.025)))
    # 3 横撇: the leg in front, a thigh, a boot
    J('giant_03', (-.70, 6.75, .1), 'leg', -1, **{'is': 'stroke'})
    leg = [(-2.45, 6.72, .10), (-.62, 6.80, .10), (-1.42, 3.95, 1.15), (-3.85, .95, .85)]
    limb(m, leg, [.98, 1.22, 1.18, 2.05], [1.4, 1.8, 1.7, 2.3], [(0, .15, 'rust', None), (.18, .49, 'rust', 'ember'), (.55, 1, 'rust', 'ember')])
    foot(m, -5.55, -2.55, -1.1, 3.3, 1.15)
    m.add(turned((-1.42, 3.95, .05), (-1.42, 3.95, 2.25), [(0, .60), (.95, .60), (1, .46)], 'raw', 18, bevel=.03, seg=2))
    # 4 点
    guard = [(-3.25, 5.45, 1.95), (-2.05, 4.05, 2.35)]
    m.add(girder(guard, [.72, 1.22], [.8, 1.2], 'iron', c=.2, back=.2, **B))
    m.add(girder(guard, [.90, 1.52], [.55, .55], 'rust', c=.30, back=.02, z=.45, **B))
    m.add(piston((-2.35, 4.45, 1.8), (-1.05, 5.35, .85), .24, 'raw', 'steel'))
    # 5 撇: the arm with the hammer
    J('giant_04', (1.45, 5.35, .1), 'blade', 1, **{'is': 'stroke'})
    arm = [(1.60, 5.15, .25), (2.75, 5.80, .70), (4.15, 6.75, 1.35)]
    limb(m, arm, [.95, 1.10, 1.42], [1.3, 1.4, 1.7], [(.14, .51, 'rust', None), (.565, 1, 'rust', 'ember')])
    ham = vec((4.80, 7.08, 1.55))
    m.add(turned(ham - (0, .15, 1.75), ham + (0, -.15, 1.75), [(0, .66), (.05, .82), (.28, .82), (.31, .60), (.69, .60), (.72, .82), (.95, .82), (1, .66)], 'raw', 8, bevel=.03, seg=2))
    # 6 竖弯钩: the pillar leg with the hook
    J('giant_05', (1.30, 7.95, -.1), 'leg', 1, **{'is': 'stroke'})
    leg = [(1.30, 8.05, -.05), (1.28, 4.7, .25), (1.45, 1.10, -.05), (4.45, 1.00, .45), (5.0, 3.0, 1.0)]
    limb(m, leg, [1.22, 1.24, 1.95, 1.62, .70], [1.8, 1.8, 2.6, 2.3, 1.1], [(0, .24, 'rust', 'ember'), (.29, .505, 'rust', None), (.535, .845, 'rust', None), (.86, 1, 'raw', None)], t=.74)
    foot(m, .20, 5.05, -1.6, 2.9, .62)
    m.add(turned((1.28, 4.75, -.85), (1.28, 4.75, 1.50), [(0, .58), (.95, .58), (1, .44)], 'raw', 18, bevel=.03, seg=2))
    m.add(piston((1.05, 5.0, -1.0), (1.2, 7.6, -.95), .26, 'raw', 'steel'))
    m.add(ladder((2.42, 1.9, -.2), (2.12, 4.2, .05), (0, 0, 1), .34, .28, .028, 'raw'))
    finish(m, 'death', folder, scale=SCALE, lying=True, edge=.20, reach=1.8)
