"""尸, a beast that crouches. 横折 is the brow and the cheek, with the hunched back behind it, 横 the jaw it pushes
forward, 撇 the one leg it still has, its knee before the mouth; the fire burns in the open mouth and one looks past it.
Weapon and joint only: the thin arm it leans on."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

SCALE = .40


def part(pieces, k, role='stroke'):
    for p in pieces:
        if isinstance(p, (list, tuple)):
            part(p, k, role)
        else:
            p.part, p.role = k, role
    return pieces


if __name__ == '__main__':
    folder = sys.argv[sys.argv.index('--') + 1]
    start()
    m = Machine()
    m.node('Corpse', (0, 2.3, 0))
    B = dict(bevel=.035, seg=1)
    # 1 横折: the brow frowns over the mouth; the back rises behind it and falls away in three scales
    hump = lambda z, w, y0, y1, y2, y3: [(-w, y0, z), (w, y0, z), (w, y1, z), (w*.54, y2, z), (0, y3, z), (-w*.54, y2, z), (-w, y1, z)]
    m.add(part([loft([hump(1.00, 1.36, 3.55, 3.98, 4.28, 4.34), hump(-.12, 1.46, 3.42, 4.10, 4.76, 5.04)], 'scale', bevel=.05, seg=1),
                loft([hump(-.05, 1.32, 3.42, 3.96, 4.58, 4.86), hump(-1.25, 1.20, 3.38, 3.90, 4.62, 4.98)], 'scale', bevel=.05, seg=1),
                loft([hump(-1.15, 1.10, 3.32, 3.84, 4.50, 4.82), hump(-2.20, .66, 3.40, 3.56, 3.94, 4.12), hump(-3.05, .16, 3.20, 3.28, 3.40, 3.46)], 'scale', bevel=.04, seg=1),
                girder([(-1.98, 4.26, .88), (.165, 3.94, 1.55)], .90, .56, 'gore', c=.36, back=.02, ends=(.22, .12), **B),
                girder([(.18, 3.94, 1.55), (1.96, 4.24, 1.04)], .90, .56, 'gore', c=.36, back=.02, ends=(.12, -.10), **B),
                girder([(1.54, 3.94, .92), (1.44, 2.50, 1.12)], .84, .84, 'gore', c=.30, back=.2, **B)], 0))
    m.add(part([loft([[(-.07, y - .3, z + .22), (.07, y - .3, z + .22), (.07, y - .3, z - .26), (-.07, y - .3, z - .26)],
                      [(-.02, y + h, z - .34), (.02, y + h, z - .34), (.02, y + h, z - .42), (-.02, y + h, z - .42)]], 'raw', bevel=0)
                for y, z, h in ((4.94, .05, .42), (4.90, -.98, .40), (4.22, -1.95, .34))], 0, 'joint'))
    # 2 横: the jaw, thrust forward
    m.add(part([girder([(-1.05, 2.36, .55), (1.62, 2.36, .55)], .52, 1.5, 'iron', c=.15, back=.3, **B),
                girder([(-1.10, 2.44, 1.18), (.30, 2.28, 1.72)], .76, .60, 'gore', c=.34, back=.02, ends=(0, .1), **B),
                girder([(.31, 2.28, 1.72), (1.92, 2.44, 1.10)], .76, .60, 'gore', c=.34, back=.02, ends=(.1, -.45), **B)], 3))
    # 3 撇: the leg, bent for the leap: hip back, knee forward, heel back
    leg = [(-1.46, 3.98, .10), (-1.54, 2.66, 1.22), (-1.92, 1.40, .62), (-2.45, .34, .12)]
    deep = [1.0, 1.25, 1.0, 1.1]
    m.add(part([girder(leg, [.62, .74, .72, .90], deep, 'iron', c=.15, back=.25, **B),
                girder(leg, [.82, .92, .88, 1.06], [.46]*4, 'gore', c=.32, back=.02, span=(0, .36), on=deep, proud=.14, **B),
                girder(leg, [.82, .92, .88, 1.06], [.46]*4, 'gore', c=.32, back=.02, span=(.40, 1), on=deep, proud=.14, **B),
                loft([[(-3.00, 0, -.7), (-1.80, 0, -.7), (-1.72, 0, .9), (-3.12, 0, .9)], [(-2.80, .55, -.5), (-2.0, .55, -.5), (-1.95, .50, .6), (-2.90, .50, .6)]], 'ember', bevel=.05, seg=1),
                [loft([[(x - .24, 0, .6), (x + .24, 0, .6), (x + .20, .50, .6), (x - .20, .50, .6)], [(x + y*.5 - .16, .10, 1.5), (x + y*.5 + .16, .10, 1.5), (x + y*.5 + .10, .52, 1.4), (x + y*.5 - .10, .52, 1.4)],
                       [(x + y - .04, 0, 2.35), (x + y + .04, 0, 2.35), (x + y + .03, .06, 2.35), (x + y - .03, .06, 2.35)]], 'raw', bevel=.03, seg=1)
                 for x, y in ((-2.86, -.34), (-2.42, .0), (-1.98, .30))]], 1))
    # the fire in the mouth, teeth
    m.add(part([turned((.22, 3.14, .05), (.22, 3.14, .80), [(0, .46), (1, .48)], 'raw', 12, bevel=.03),
                lathe((.22, 3.14, .80), (0, 0, 1), [(-.05, .49), (.12, .47), (.12, .40), (-.05, .34)], 'raw', 12),
                lens((.22, 3.14, .76), (0, 0, 1), .37, 'molten', 12, .42),
                lens((.22, 3.14, .86), (0, 0, 1), .15, 'white', 8, .5),
                box((.12, 3.42, -.05), (.5, .5, .4), 'raw', bevel=0)], 0, 'joint'))
    m.add(part([loft([[(x - .17, 2.60, z - .18), (x + .17, 2.60, z - .18), (x + .17, 2.60, z + .18), (x - .17, 2.60, z + .18)],
                      [(x - .03, 2.62 + h, z + .10), (x + .03, 2.62 + h, z + .10), (x + .03, 2.62 + h, z + .16), (x - .03, 2.62 + h, z + .16)]], 'raw', bevel=0)
                for x, z, h in ((-.82, 1.22, .86), (-.26, 1.44, .46), (.30, 1.62, .40), (.86, 1.42, .46), (1.38, 1.24, .80))], 3, 'joint'))
    # two chimneys on the back, for the view from above
    m.add(part([[turned((x, 4.20, -.60), (x*1.08, 4.98, -1.05), [(0, .19), (1, .16)], 'raw', 8, bevel=0), turned((x*1.08, 4.96, -1.04), (x*1.08, 5.00, -1.06), [(0, .11), (1, .11)], 'molten', 6, bevel=0, fine=True)] for x in (-.78, .78)], 0, 'joint'))
    # the arm it leans on: elbow back, claws forward
    m.add(part([turned((2.00, 2.42, -.55), (2.00, 2.42, .55), [(0, .32), (1, .32)], 'raw', 10, bevel=.04),
                rod((2.00, 2.42, -.1), (2.50, 1.62, -.95), .17, 'raw', 8, bevel=0),
                turned((2.28, 1.62, -.95), (2.72, 1.62, -.95), [(0, .24), (1, .24)], 'raw', 8, bevel=0),
                girder([(2.50, 1.72, -.95), (2.26, .22, .42)], .40, .46, 'soot', c=.2, back=.2, bevel=.04, seg=1),
                [loft([[(x - .13, .0, .30), (x + .13, .0, .30), (x + .11, .36, .30), (x - .11, .36, .30)], [(x + y - .02, 0, 1.25), (x + y + .02, 0, 1.25), (x + y + .02, .05, 1.25), (x + y - .02, .05, 1.25)]], 'raw', bevel=0)
                 for x, y in ((2.10, -.10), (2.44, .12))]], 2, 'joint'))
    finish(m, 'corpse', folder, size=512, scale=SCALE, edge=.12)
