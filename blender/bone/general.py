"""字骨變形: 將, the enemy general. 爿 is its left side: the raised glaive, the hip and two legs under a tall standard.
The upper right is the helmet that is a shoulder as well: crest, brow with the eyes, a cloak of blades and two tusks.
寸 is the great sword at the belt, the right leg and the burning heart.

    blender-slots.sh blender/bone/build.sh general.py [draft]

Under the lacquer every stroke has a burning groove. The covers of stage 1 and 2 come off and lay it bare.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

UP = np.array((0, .10, 1.))


def groove():
    """A limb with an open seam of light along its middle, which a cover hides."""
    half = [(.08, .14, STEEL), (.15, .44, CUT), (.23, .44, LACQUER), (.86, .22, CUT), (1., -.05, FLANK), (.90, -.44, LIGHT), (.76, -.58, STEEL), (.36, -1., STEEL)]
    pts = half + [(-half[i][0], half[i][1], half[i - 1][2] if i else LIGHT) for i in range(len(half) - 1, -1, -1)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [i for i, p in enumerate(pts) if p[1] > .2]


GILT = {SECOND: CUT}                        # The lower layer of a cover is gold: the rank of the general.
BLOCK = ((0, .80), (.22, 1.02), (.74, .96), (1, .78))
FLAT = ((0, .75), (.2, 1.), (.8, 1.), (1, .7))
POINT = ((0, .62), (.28, 1.06), (1, .01))
THIN_END = ((0, .9), (.28, 1), (1, .05))


def general():
    m = Machine()
    count = [0]

    def piece(name, at, side, stage=0, role='', **q):
        label = 'general_%02d_%s' % (count[0], name)
        count[0] += 1
        s = m.node(label, at)
        m.notes[label] = dict(at=[float(x) for x in at], stage=stage, role=role, side=float(side), **q)
        return s
    a = dict(front=UP, stations=6)
    base = dict(a, section=groove(), phase=.25, keys=BLOCK, thick=FLAT, tips=(.1, .15), fine=1)
    cover = dict(a, swap=GILT, keys=BLOCK, thick=FLAT, tips=(.20, .34))
    raised = lambda path, h: [tuple(np.array(p) + unit(UP)*h) for p in path]
    S, B, R = -1.45, -3.02, 2.32      # The three uprights: standard, glaive, right leg.

    # ---- 爿
    glaive = dict(role='glaive', pivot=[S, 4.06, .20])
    s = piece('stroke1', (-2.6, 4.6, .6), -1, **glaive)
    s.merge(plate([(S - .10, 4.10, .34), (-2.2, 4.05, .56), (B - .26, 3.98, .70)], .26, .56, **dict(base, skew=(0, .5))))
    s.merge(plate([(B, 3.80, .72), (B, 4.25, .76), (B, 4.72, .70)], .32, .66, **dict(base, skew=(.4, 0))))
    s.merge(edge_blade((B + .10, 4.50, .70), (B - .12, 6.46, .50), (0, .1, 1), .66, .20, phase=.5, sweep_=.03, count=14))
    s.merge(joint((B, 4.00, .36), (0, 0, 1), .27, .80, 16))
    s = piece('stroke2', (-2.6, 2.62, .3), -1)
    s.merge(plate([(S + .05, 2.66, .28), (-2.5, 2.58, .46), (-3.74, 2.52, .16)], .28, .56, **dict(base, keys=((0, .8), (.35, 1.05), (1, .30)), skew=(0, -.3))))
    s.merge(joint((S, 2.64, -.16), (1, 0, 0), .27, .80, 16))
    limb3 = dict(role='leg', pivot=[-2.86, 2.56, .15], knee=[-2.94, 1.46, .60])
    s = piece('stroke3', (-3.0, 1.2, .5), -1, **limb3)
    s.merge(plate([(-2.84, 2.34, .30), (-2.88, 1.9, .54), (-2.94, 1.52, .72)], .30, .66, **dict(base, skew=(0, .4))))
    s.merge(plate([(-2.94, 1.46, .76), (-3.10, .85, .56), (-3.90, .02, 1.15)], .40, .60, **dict(base, keys=POINT, thick=THIN_END, skew=(-.4, 0))).below())
    s.merge(joint((-2.94, 1.46, .52), (1, 0, 0), .26, .66, 16))
    s = piece('stroke4', (S, 4.8, 0), -1)
    s.merge(plate([(S, 6.86, -.62), (S, 6.30, -.20), (S, 5.60, .08)], .36, .66, UP, ((0, .02), (.55, 1.0), (1, .82)), ((0, .08), (.5, 1), (1, .9)), (0, .4), phase=.25, stations=8, tips=(0, .2)))
    s.merge(plate([(S, 5.54, .10), (S, 4.6, .28), (S, 3.50, .36)], .41, 1.06, **dict(base, keys=((0, .85), (.25, 1.05), (1, .78)), stations=9)))
    s.merge(bone([(S, 5.6, -.2), (S, 4.2, -.1), (S, 2.6, -.15)], .20, .36))
    shank = dict(role='leg', pivot=[S, 3.36, .10], knee=[S, 1.80, .72])
    s = piece('stroke4b', (S, 1.6, .5), -1, **shank)
    s.merge(plate([(S, 3.42, .34), (S, 2.6, .66), (S, 1.92, .94)], .40, 1.02, **base))
    s.merge(plate([(S, 1.74, 1.00), (S, 1.0, .74), (S, .42, .36)], .48, 1.02, **base).below())
    s.merge(plate([(S, .56, -.10), (S, .40, .80), (S, .14, 1.96)], .62, .48, (0, 1, .25), ((0, .7), (.45, 1.05), (.75, .95), (1, .30)), ((0, .8), (.5, 1), (1, .35)), (0, 0), phase=.25, stations=8).below())
    s.merge(joint((S, 1.80, .66), (1, 0, 0), .35, .90, 24))
    s.merge(joint((S, .46, .22), (1, 0, 0), .27, .84, 16).below())
    s.merge(joint((S, 3.36, .0), (1, 0, 0), .30, .80, 16))

    # ---- The upper right: helmet and shoulder. It stands forward of the standard, as a head on a bent neck.
    s = piece('stroke5', (.3, 5.4, .7), 1)
    crest = [(1.66, 6.58, .20), (.86, 5.78, .98), (-.06, 5.04, 1.10), (-.98, 4.46, .56)]
    s.merge(plate(crest, .31, .76, UP, ((0, .42), (.20, 1.0), (.45, 1.04), (.80, .80), (1, .30)), ((0, .4), (.3, 1), (.8, .9), (1, .4)), (-1.1, .3), phase=.25, stations=10, section=groove(), fine=1))
    s.merge(joint((-1.06, 4.46, .15), (.5, 0, 1), .24, .70, 16))
    s = piece('stroke6', (1.4, 4.5, .7), 1)
    brow, face = [(.98, 5.48, .96), (1.86, 5.50, 1.28), (2.96, 5.62, .96)], unit((0, .24, 1))
    s.merge(plate(brow, .54, 1.14, face, ((0, .92), (.24, 1.0), (.55, .95), (1, .90)), FLAT, (.2, -.2), phase=.25, stations=10))
    fall = [(3.16, 5.66, .60), (2.86, 4.88, .78), (2.04, 4.02, .92), (.84, 3.40, .84), (-.92, 2.92, .42)]
    s.merge(plate(fall, .32, .80, UP, ((0, .95), (.22, 1.02), (.5, .95), (.75, .78), (1, .20)), ((0, .8), (.3, 1), (.7, .85), (1, .3)), (.4, -.3), phase=.25, stations=12, section=groove(), fine=1))
    on_brow = lambda x, v, h: np.array(curve(brow, 40))[int(39*(x - .98)/1.98)] + face*h + np.cross(face, (1, 0, 0))*v
    for e, x in ((-1, 1.40), (1, 2.32)):     # The eyes.
        s.merge(lamp(on_brow(x - .36*e, -.20, .585), on_brow(x + .39*e, .15, .565), .12, .10, face, fine=10))
    s.merge(bone([(2.62, 4.7, .46), (2.5, 4.2, .30), (R, 3.6, -.05)], .20, .24, mat=STEEL))
    # The two dots are tusks that grow out of the cloak.
    for name, from_, to in (('stroke7', (.92, 4.82, 1.04), (1.80, 4.20, 1.00)), ('stroke8', (-.06, 4.32, 1.02), (.86, 3.66, .94))):
        s = piece(name, tuple((np.array(from_) + to)/2), 1)
        s.merge(plate([from_, tuple((np.array(from_) + to)/2 + (.03, .03, .10)), to], .20, .36, UP, ((0, .10), (.45, .95), (.8, 1.05), (1, .8)), ((0, .2), (.5, 1), (1, .9)), (0, 0), phase=.25, stations=8, swap={LACQUER: CUT, SECOND: CUT}, fine=1))

    # ---- 寸
    sword = dict(role='sword', pivot=[S + .40, 2.26, .60])
    s = piece('stroke9', (1.4, 2.26, 1.1), 1, **sword)
    s.merge(plate([(-1.0, 2.20, .84), (-.3, 2.25, 1.08), (.40, 2.30, 1.16)], .31, .58, **dict(cover, phase=.25)))
    s.merge(edge_blade((.24, 2.34, 1.20), (4.10, 2.62, 1.04), (0, -.30, -1), .50, .19, phase=.5, sweep_=.02, count=16))
    s.merge(joint((-1.0, 2.26, .50), (0, 0, 1), .25, .80, 16))
    right = dict(role='leg', pivot=[R, 3.56, .0], knee=[R, 1.80, .24])
    s = piece('stroke10', (R, 1.8, .1), 1, **right)
    s.merge(plate([(R, 3.74, .10), (R + .06, 2.7, .30), (R + .13, 1.92, .40)], .40, 1.02, **base))
    s.merge(plate([(R + .13, 1.74, .42), (R + .10, 1.1, .06), (R + .02, .52, -.34)], .48, 1.02, **base).below())
    s.merge(plate([(R + .30, .56, -.46), (1.72, .46, .30), (1.10, .40, .92)], .45, .84, UP, ((0, .70), (.4, 1.04), (1, .72)), FLAT, (.7, -.3), phase=.25, stations=7).below())
    s.merge(plate([(1.18, .38, .88), (.86, .62, 1.10), (.58, 1.36, 1.06)], .38, .56, UP, POINT, THIN_END, (.5, 0), phase=.25, stations=7).below())
    s.merge(joint((R + .12, 1.80, .14), (1, 0, 0), .35, .90, 24))
    s.merge(joint((R, .50, -.42), (1, 0, 0), .27, .84, 16).below())
    s.merge(joint((R, 3.56, -.05), (1, 0, 0), .30, .80, 16))
    s = piece('stroke11', (.0, 1.4, .9), 1)
    s.merge(plate([(-.58, 1.82, .76), (-.16, 1.42, 1.02), (.38, .78, .90)], .33, .50, UP, ((0, .08), (.55, 1.), (.78, 1.05), (1, .4)), ((0, .1), (.5, 1), (1, .5)), (0, .4), swap={LACQUER: CORE, FLANK: SHELL}, stations=8))
    s.merge(piston((S + .2, 2.10, .3), (-.32, 1.62, .62), .10))

    # ---- Covers. What comes off first, then what comes off last.
    s = piece('fore', (B, 4.2, .9), -1, 1, **glaive)
    s.merge(plate(raised([(B, 3.66, .74), (B, 4.2, .78), (B, 4.82, .72)], .32), .42, .40, **dict(cover, phase=.5)))
    s = piece('hip', (-2.9, 2.64, .6), -1, 1)
    s.merge(plate(raised([(-1.94, 2.64, .34), (-2.8, 2.58, .42), (-4.04, 2.54, .10)], .34), .40, .42, **dict(cover, keys=((0, .72), (.35, 1.05), (1, .12)), skew=(.3, -.3))))
    s = piece('breast', (S, 4.9, .6), -1, 1)
    s.merge(plate(raised([(S, 5.72, .06), (S, 5.2, .18), (S, 4.50, .30)], .50), .72, .74, **dict(cover, phase=.75)))
    s = piece('shin', (S, 1.1, 1.1), -1, 1, **shank)
    s.merge(plate(raised([(S, 1.92, 1.00), (S, 1.1, .76), (S, .40, .42)], .44), .68, .62, **dict(cover, phase=.5)).below())
    s = piece('greave', (R, 1.1, .5), 1, 1, **right)
    s.merge(plate(raised([(R + .14, 1.92, .42), (R + .11, 1.2, .10), (R + .02, .50, -.28)], .44), .68, .62, **dict(cover, phase=.5)).below())
    s = piece('plume', (.5, 5.6, 1.0), 1, 1)
    s.merge(plate(raised(crest[:3], .32), .38, .40, UP, ((0, .40), (.35, 1.0), (.7, 1.02), (1, .70)), FLAT, (-1.1, .3), swap=GILT, stations=8))
    # The shoulder: three layers over the corner, then the cloak falls from it in overlapping blades.
    s = piece('shoulder', (3.0, 5.4, .7), 1, 2)
    s.merge(plate([(2.44, 5.72, .98), (3.06, 5.84, .88), (3.98, 5.46, .18)], .78, 1.25, UP, ((0, .76), (.4, 1.), (1, .55)), FLAT, (0, -.5), swap=GILT, phase=.75, stations=7))
    s.merge(plate([(3.12, 5.60, .98), (3.24, 5.10, 1.00), (2.94, 4.52, .98)], .54, .80, UP, ((0, .8), (.4, 1.), (1, .42)), FLAT, (.2, 0), swap=GILT, stations=7, tips=(.1, .5)))
    s = piece('cloak1', (2.2, 4.2, 1.1), 1, 1)
    s.merge(plate([(2.86, 4.84, 1.10), (2.26, 4.18, 1.26), (1.42, 3.64, 1.22)], .42, .50, UP, ((0, .75), (.35, 1.), (1, .50)), FLAT, (0, 0), swap=GILT, stations=7, tips=(.1, .7)))
    s = piece('cloak2', (1.0, 3.5, 1.1), 1, 2)
    s.merge(plate([(1.74, 3.84, 1.16), (.86, 3.42, 1.18), (-.46, 3.02, .84)], .34, .42, UP, ((0, .75), (.35, 1.), (1, .22)), FLAT, (0, 0), swap=GILT, stations=7, tips=(.1, .7)))
    s = piece('gorget', (S, 4.0, .7), -1, 2)
    s.merge(plate(raised([(S, 4.60, .28), (S, 4.0, .34), (S, 3.42, .36)], .42), .50, .48, **dict(cover, phase=0)))
    s = piece('thigh', (S, 2.7, 1.1), -1, 2, **shank)
    s.merge(plate(raised([(S, 3.40, .36), (S, 2.6, .66), (S, 1.98, .92)], .42), .55, .54, **dict(cover, phase=.75)))
    s = piece('cuisse', (R, 2.9, .6), 1, 2, **right)
    s.merge(plate(raised([(R, 3.60, .12), (R + .05, 2.9, .28), (R + .12, 2.02, .40)], .40), .55, .54, **dict(cover, phase=.75)))
    s = piece('talon', (-3.1, .8, .9), -1, 2, **limb3)
    s.merge(plate(raised([(-2.94, 1.58, .76), (-3.10, .85, .58), (-3.76, .16, 1.04)], .28), .48, .44, **dict(cover, keys=((0, .62), (.28, 1.06), (1, .20)), thick=THIN_END)).below())

    # Behind the uprights, where the front view hides them, a war coat of long blades trails.
    for i, (x, top, low, back, wide) in enumerate(((S, 5.35, 1.7, -2.9, .74), (S, 4.1, .8, -1.9, .62), (R + .30, 5.2, 1.9, -2.7, .74), (R + .20, 3.9, 1.0, -1.9, .62))):
        s = piece('tail%d' % i, (x, (top + low)/2, -1.), -1 if x < 0 else 1, 0, 'tail', pivot=[x, top, -.3])
        s.merge(joint((x, top, -.34), (1, 0, 0), .24, .56, 16))
        s.merge(edge_blade((x, top - .1, -.42), (x, low, back), (1, 0, 0), wide, .15, phase=20.5, sweep_=-.10, count=14))
    return m


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    machine = general()
    samples = 0 if 'draft' in args else 64
    # The strokes are shaded without their covers, or they would be black when those are gone.
    bare = Machine()
    for name in [n for n, q in machine.notes.items() if not q['stage']]:
        for book in ('soups', 'at', 'parent', 'notes'):
            getattr(bare, book)[name] = getattr(machine, book)[name]
    shades = {}
    for name, thing in build(bare, samples, 1.8).items():
        shades[name] = np.empty(len(thing.data.loops)*4, 'f')
        thing.data.color_attributes['Shade'].data.foreach_get('color', shades[name])
    made = build(machine, samples, 1.8)
    for name, shade in shades.items():
        made[name].data.color_attributes['Shade'].data.foreach_set('color', shade)
    whole, loose = share(machine)
    print('GLB of the volume of general %.0f%% are strokes' % (100*whole/(whole + loose)))
    save(machine, str(Path(args[0])/'general.glb'), None, 45000)
