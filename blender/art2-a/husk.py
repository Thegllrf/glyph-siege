"""尸: a dead soldier, three strokes and little else. Metres, the pivot in the middle of the character.

1 is the back with the fore wall, 2 the jaw, 3 the one long leg on which it lurches. In the open box hangs its eye.
Joints of foe.gdshader: 0 the body, 1 the leg, 2 the strut, 3 the arms.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

GROUND = .92


def make():
    m = Model('尸')
    m.scale = .32
    m.flank = .50
    m.lift = 1.
    m.strokes = ('Stroke',)
    m.node('Stroke_a')
    m.node('rest')
    b = dict(bevel=.012, seg=1)
    r = dict(bevel=0, tint=1)
    # 1 the back and the fore wall.
    m.put('Stroke_a', 'red', beam([(-.72, .60, -.10), (.06, .60, .0)], (.33, .30), (.62, .60), .085, (-14, 0), tip=(.04, .015), **b), tint=1)
    m.put('Stroke_a', 'red', beam([(.09, .60, .0), (.64, .60, .0), (.60, -.04, .08)], (.30, .33, .29), (.60, .62, .44), .085, (0, 0), tip=(.015, .03), **b), tint=1)
    # 2 the jaw.
    m.put('Stroke_a', 'red', beam([(-.50, .07, .10), (.43, .07, .12)], .25, (.42, .50), .07, **b), tint=1)
    # 3 the leg.
    m.put('Stroke_a', 'red', beam([(-.60, .42, .0), (-.64, .02, .08), (-.74, -.30, .14)], (.27, .31, .33), (.44, .46, .46), .08, tip=(.02, .015), **b), joint=1, foot=.6, tint=1)
    m.put('Stroke_a', 'red', beam([(-.76, -.36, .14), (-.90, -.60, .12), (-1.12, -.80, .06)], (.33, .36, .46), (.46, .50, .66), .09, (0, -24), tip=(.015, .04), **b), joint=1, foot=1., tint=1)
    # What shows between them.
    m.put('rest', 'coal', beam([(-.5, .60, -.02), (.4, .60, .02)], .20, .4, .04, bevel=0))
    m.put('rest', 'coal', beam([(-.70, -.2, .13), (-.82, -.46, .13)], .22, .32, .05, bevel=0), joint=1, foot=.8)
    # Eye, strut, claws.
    m.put('rest', 'coal', lathe([(0, -.16), (.13, -.16), (.17, -.04), (.17, .06), (.13, .10), (0, .10)], 8), T(.03, .335, .12))
    m.put('rest', 'amber', lathe([(0, .0), (.105, .0), (.08, .05), (0, .06)], 8), T(.03, .335, .22))
    m.put('rest', 'coal', rod((.52, -.06, .02), (.72, -.44, .16), .085, n=8, bevel=0), joint=2, foot=.5)
    m.put('rest', 'gun', beam([(.72, -.36, .17), (.60, -.82, -.02)], (.19, .13), (.22, .16), .04, bevel=0), joint=2, foot=.8)
    m.put('rest', 'coal', keel([(-.20, -.92), (.30, -.92), (.24, -.80), (.02, -.68), (-.16, -.72)], .27, .05, bevel=0), T(.60), joint=2, foot=1.)
    for x, y in ((-.44, .02), (.70, .06)):
        m.put('rest', 'coal', rod((x, y, .16), (x + .02, y - .06, .56), .062, n=7, bevel=0), joint=3)
        m.put('rest', 'gun', box(.17, .13, .16, .012, 1), T(x + .02, y - .06, .58), joint=3)
        for s in (-1, 1):
            m.put('rest', 'bone', slab([(-.03, 0), (.03, 0), (.01, .26)], .05, 0), T(x + .02 + .05*s, y - .06, .64) @ R('y', 8*s) @ R('x', 100), joint=3)
    # Teeth on the jaw: the open box is its mouth.
    for x in (-.36, -.20, .24, .38):
        m.put('rest', 'bone', beam([(x, .17, .24), (x, .30, .26)], (.10, .02), (.10, .02), .02, bevel=0))
    # Horn stubs on the back.
    for x, a in ((-.52, 14), (.56, -14)):
        m.put('rest', 'bone', beam([(x, .72, -.05), (x - .06*np.sign(a), .92, .04)], (.13, .03), (.13, .03), .03, bevel=0))
    return m


if __name__ == '__main__':
    run(make, '尸', 512, span=2.6, centre=(0, 0, 0), views=((0, 8), (38, 14), (-38, 14), (0, 43), (90, 4)), body=None, root='army', single=True, merge='尸')
