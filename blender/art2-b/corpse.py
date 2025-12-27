"""尸, a walking jaw. 横折 is the skull and its cheek, 横 the lower jaw, 撇 the one leg it still has; the fire
burns in the open mouth and one looks through it. Weapon and joint only: the pile it leans on, where its arm was."""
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
    # 1 横折: brow, carapace, cheek. The brow hangs over, the back falls away behind it.
    m.add(part([loft([[(-1.75, 3.50, 1.05), (1.65, 3.50, 1.05), (1.65, 4.20, .95), (1.40, 4.62, .50), (-1.55, 4.62, .50), (-1.75, 4.20, .95)],
                      [(-1.72, 3.46, -.3), (1.62, 3.46, -.3), (1.62, 4.3, -.3), (1.10, 5.05, -.45), (-1.20, 5.05, -.45), (-1.72, 4.3, -.3)],
                      [(-1.05, 3.05, -2.05), (1.05, 3.05, -2.05), (1.05, 3.25, -2.05), (.70, 3.55, -2.05), (-.70, 3.55, -2.05), (-1.05, 3.25, -2.05)]], 'iron', bevel=.05, seg=1),
                girder([(-1.98, 4.18, .95), (.165, 3.98, 1.38)], .92, .56, 'rust', c=.36, back=.02, ends=(.22, .12), **B),
                girder([(.18, 3.98, 1.38), (1.96, 4.14, 1.14)], .92, .56, 'rust', c=.36, back=.02, ends=(.12, -.10), **B),
                girder([(1.52, 3.90, 1.02), (1.46, 2.50, 1.02)], .86, .84, 'rust', c=.30, back=.2, **B)], 0))
    # 2 横: the jaw
    m.add(part([girder([(-1.05, 2.36, .30), (1.70, 2.36, .30)], .58, 1.8, 'iron', c=.15, back=.3, **B),
                girder([(-1.08, 2.36, 1.25), (1.90, 2.36, 1.12)], .78, .62, 'rust', c=.34, back=.02, ends=(0, -.45), **B)], 3))
    # 3 撇: the leg
    leg = [(-1.46, 3.98, .45), (-1.50, 2.6, .72), (-1.86, 1.45, 1.05), (-2.45, .34, .50)]
    deep = [1.0, 1.2, 1.2, 1.5]
    m.add(part([girder(leg, [.62, .72, .84, 1.10], deep, 'iron', c=.15, back=.25, **B),
                girder(leg, [.80, .86, .98, 1.28], [.46]*4, 'rust', c=.32, back=.02, span=(0, .47), on=deep, proud=.14, **B),
                girder(leg, [.80, .86, .98, 1.28], [.46]*4, 'rust', c=.32, back=.02, span=(.51, 1), on=deep, proud=.14, **B),
                loft([[(-3.05, 0, -.8), (-1.75, 0, -.8), (-1.70, 0, .9), (-3.15, 0, .9)], [(-2.85, .55, -.6), (-1.95, .55, -.6), (-1.90, .55, .7), (-2.95, .55, .7)]], 'ember', bevel=.05, seg=1),
                [loft([[(x - .30, 0, .7), (x + .30, 0, .7), (x + .26, .46, .7), (x - .26, .46, .7)], [(x + y - .10, 0, 2.3), (x + y + .10, 0, 2.3), (x + y + .08, .08, 2.3), (x + y - .08, .08, 2.3)]], 'raw', bevel=.03, seg=1)
                 for x, y in ((-2.78, -.25), (-2.06, .20))]], 1))
    # the fire in the mouth, teeth
    m.add(part([turned((.22, 3.16, -.25), (.22, 3.16, .55), [(0, .50), (1, .46)], 'raw', 12, bevel=.03),
                lens((.22, 3.16, .52), (0, 0, 1), .42, 'molten', 12, .42),
                lens((.22, 3.16, .64), (0, 0, 1), .17, 'white', 8, .5),
                box((.12, 3.42, -.35), (.5, .5, .4), 'raw', bevel=0)], 0, 'joint'))
    m.add(part([loft([[(x - .16, 2.66, 1.0), (x + .16, 2.66, 1.0), (x + .16, 2.66, 1.36), (x - .16, 2.66, 1.36)],
                      [(x - .03, 3.14, 1.24), (x + .03, 3.14, 1.24), (x + .03, 3.14, 1.30), (x - .03, 3.14, 1.30)]], 'raw', bevel=0) for x in (-.55, .12, .79)], 3, 'joint'))
    m.add(part([loft([[(x - .13, 3.52, 1.05), (x + .13, 3.52, 1.05), (x + .13, 3.52, 1.36), (x - .13, 3.52, 1.36)],
                      [(x - .02, 3.02 + t, 1.26), (x + .02, 3.02 + t, 1.26), (x + .02, 3.02 + t, 1.30), (x - .02, 3.02 + t, 1.30)]], 'raw', bevel=0) for x, t in ((-.86, .0), (1.02, .06))], 0, 'joint'))
    # two chimneys on the back, for the view from above
    m.add(part([[turned((x, 4.20, -1.15), (x - .05, 4.86, -1.55), [(0, .19), (1, .16)], 'raw', 8, bevel=0), turned((x - .05, 4.84, -1.54), (x - .05, 4.88, -1.56), [(0, .11), (1, .11)], 'molten', 6, bevel=0, fine=True)] for x in (-.45, .75)], 0, 'joint'))
    # the pile
    m.add(part([turned((2.02, 2.35, -.75), (2.02, 2.35, .55), [(0, .36), (1, .36)], 'raw', 10, bevel=.04),
                rod((1.98, 2.2, .0), (2.12, 1.2, -.25), .17, 'raw', 8, bevel=0),
                loft([[(1.80, 1.50, -.60), (2.46, 1.50, -.60), (2.46, 1.50, .15), (1.80, 1.50, .15)],
                      [(1.84, .85, -.58), (2.48, .85, -.58), (2.48, .85, .12), (1.84, .85, .12)],
                      [(2.12, .0, -.28), (2.24, .0, -.28), (2.24, .0, -.18), (2.12, .0, -.18)]], 'soot', bevel=.05, seg=1)], 2, 'joint'))
    finish(m, 'corpse', folder, size=512, scale=SCALE, edge=.12)
