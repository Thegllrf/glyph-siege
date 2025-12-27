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
    m.add(part([loft([[(-1.30, 3.50, 1.10), (1.70, 3.50, 1.10), (1.70, 4.15, .98), (1.45, 4.50, .55), (-1.2, 4.50, .55), (-1.30, 4.15, .98)],
                      [(-1.20, 3.46, -.3), (1.62, 3.46, -.3), (1.62, 4.3, -.3), (1.20, 4.92, -.3), (-.95, 4.92, -.3), (-1.20, 4.3, -.3)],
                      [(-.75, 3.05, -1.95), (1.15, 3.05, -1.95), (1.15, 3.25, -1.95), (.80, 3.55, -1.95), (-.45, 3.55, -1.95), (-.75, 3.25, -1.95)]], 'iron', bevel=.05, seg=1),
                girder([(-1.02, 3.96, 1.12), (.16, 4.02, 1.20)], .98, .50, 'rust', c=.36, back=.02, ends=(0, .12), **B),
                girder([(.22, 4.02, 1.20), (1.86, 3.96, 1.05)], .98, .50, 'rust', c=.36, back=.02, ends=(.12, -.35), **B),
                girder([(1.46, 3.60, .62), (1.42, 2.66, .70)], .60, .80, 'rust', c=.30, back=.2, **B)], 0))
    # 2 横: the jaw
    m.add(part([girder([(-1.05, 2.36, .20), (1.75, 2.36, .20)], .58, 1.6, 'iron', c=.15, back=.3, **B),
                girder([(-1.05, 2.36, .95), (2.02, 2.36, .85)], .74, .50, 'rust', c=.34, back=.02, ends=(0, -.45), **B)], 3))
    # 3 撇: the leg
    leg = [(-1.40, 4.44, .95), (-1.42, 2.7, .62), (-1.80, 1.50, .95), (-2.45, .34, .55)]
    deep = [1.0, 1.2, 1.2, 1.5]
    m.add(part([girder(leg, [.62, .72, .84, 1.10], deep, 'iron', c=.15, back=.25, **B),
                girder(leg, [.80, .86, .98, 1.28], [.46]*4, 'rust', c=.32, back=.02, span=(0, .47), on=deep, proud=.14, **B),
                girder(leg, [.80, .86, .98, 1.28], [.46]*4, 'rust', c=.32, back=.02, span=(.51, 1), on=deep, proud=.14, **B),
                loft([[(-3.25, 0, -.6), (-1.60, 0, -.6), (-1.60, 0, 2.1), (-3.25, 0, 2.1)], [(-3.0, .55, -.45), (-1.82, .55, -.45), (-1.82, .38, 1.6), (-3.0, .38, 1.6)]], 'ember', bevel=.05, seg=1)], 1))
    # the fire in the mouth, teeth
    m.add(part([turned((.12, 3.10, -.25), (.12, 3.10, .20), [(0, .44), (1, .38)], 'raw', 12, bevel=.03),
                turned((.12, 3.10, .15), (.12, 3.10, .24), [(0, .32), (1, .28)], 'molten', 12, bevel=0, fine=True),
                box((.12, 3.42, -.35), (.5, .5, .4), 'raw', bevel=0)], 0, 'joint'))
    m.add(part([loft([[(x - .16, 2.70, .72), (x + .16, 2.70, .72), (x + .16, 2.70, 1.05), (x - .16, 2.70, 1.05)],
                      [(x - .03, 3.10, .98), (x + .03, 3.10, .98), (x + .03, 3.10, 1.04), (x - .03, 3.10, 1.04)]], 'raw', bevel=0) for x in (-.55, .12, .79)], 3, 'joint'))
    # the pile
    m.add(part([turned((1.95, 2.35, -.65), (1.95, 2.35, .75), [(0, .36), (1, .36)], 'raw', 10, bevel=.04),
                rod((1.98, 2.2, .0), (2.12, 1.2, -.25), .17, 'raw', 8, bevel=0),
                loft([[(1.80, 1.50, -.60), (2.46, 1.50, -.60), (2.46, 1.50, .15), (1.80, 1.50, .15)],
                      [(1.84, .85, -.58), (2.48, .85, -.58), (2.48, .85, .12), (1.84, .85, .12)],
                      [(2.12, .0, -.28), (2.24, .0, -.28), (2.24, .0, -.18), (2.12, .0, -.18)]], 'soot', bevel=.05, seg=1)], 2, 'joint'))
    finish(m, 'corpse', folder, size=512, scale=SCALE, edge=.12)
