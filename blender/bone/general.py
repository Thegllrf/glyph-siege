"""字骨變形: 將, the enemy general. 爿 is its left side: the raised glaive, the hip and two legs under a tall standard.
The upper right is the helmet that is a shoulder as well: crest, brow with the eyes, a cloak of blades and two tusks.
寸 is the great sword, the right leg that rises behind it and the burning heart. Air separates the three groups:
only black joints lead across.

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
    """A limb with an open seam of light along its middle, which a cover hides. Its flanks are plain."""
    half = [(.08, .14, STEEL), (.15, .44, CUT), (.23, .44, LACQUER), (.86, .22, SECOND), (1., -.05, FLANK), (.90, -.44, FLANK), (.76, -.58, STEEL), (.36, -1., STEEL)]
    pts = half + [(-half[i][0], half[i][1], half[i - 1][2] if i else LIGHT) for i in range(len(half) - 1, -1, -1)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [i for i, p in enumerate(pts) if p[1] > .2]


def calm():
    """The folded cover, but one gold line on each side is enough, and its flanks have no lights."""
    pts, mats, hard, top = tier()
    return pts, [FLANK if x == LIGHT else SECOND if x == CUT and abs(p[0]) > .7 else x for p, x in zip(pts, mats)], hard, top


def tone(soup, swap):
    soup.m = [swap.get(x, x) for x in soup.m]
    soup.uv = [[(swap.get(int(a), a), b) for a, b in u] for u in soup.uv]
    return soup


GILT = {SECOND: CUT}                        # A gold lower layer: the rank of the general, on breast, arm and shoulder only.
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
    cover = dict(a, section=calm(), keys=BLOCK, thick=FLAT, tips=(.20, .34))
    folded = dict(section=calm(), stations=8)
    raised = lambda path, h: [tuple(np.array(p) + unit(UP)*h) for p in path]
    S, B, R = -1.70, -3.08, 1.95      # The three uprights: standard, glaive, right leg.

    # ---- 爿
    glaive = dict(role='glaive', pivot=[S, 3.55, .20])
    s = piece('stroke1', (-2.7, 4.1, .6), -1, **glaive)
    s.merge(plate([(S - .10, 3.58, .34), (-2.35, 3.54, .54), (B - .24, 3.48, .68)], .25, .54, **dict(base, skew=(0, .5))))
    s.merge(plate([(B, 3.30, .70), (B, 3.72, .74), (B, 4.14, .68)], .31, .64, **dict(base, skew=(.4, 0))))
    s.merge(edge_blade((B + .10, 3.94, .68), (B - .12, 5.74, .48), (0, .1, 1), .64, .20, phase=.5, sweep_=.03, count=14))
    s.merge(joint((B, 3.50, .34), (0, 0, 1), .26, .78, 16))
    s = piece('stroke2', (-2.7, 2.28, .3), -1)
    s.merge(plate([(S + .05, 2.32, .28), (-2.65, 2.25, .46), (-3.72, 2.19, .16)], .27, .54, **dict(base, keys=((0, .8), (.35, 1.05), (1, .30)), skew=(0, -.3))))
    s.merge(joint((S, 2.30, -.16), (1, 0, 0), .26, .78, 16))
    limb3 = dict(role='leg', pivot=[-2.92, 2.22, .15], knee=[-2.98, 1.28, .55])
    s = piece('stroke3', (-3.1, 1.1, .5), -1, **limb3)
    s.merge(plate([(-2.90, 2.04, .30), (-2.94, 1.66, .50), (-2.98, 1.33, .66)], .29, .62, **dict(base, skew=(0, .4))))
    s.merge(plate([(-2.98, 1.28, .70), (-3.12, .76, .52), (-3.82, .02, 1.05)], .38, .58, **dict(base, keys=POINT, thick=THIN_END, skew=(-.4, 0))).below())
    s.merge(joint((-2.98, 1.28, .47), (1, 0, 0), .25, .64, 16))
    s = piece('stroke4', (S, 4.2, 0), -1)
    s.merge(plate([(S, 6.05, -.54), (S, 5.52, -.17), (S, 4.86, .08)], .35, .64, UP, ((0, .02), (.55, 1.0), (1, .82)), ((0, .08), (.5, 1), (1, .9)), (0, .4), phase=.25, tips=(0, .2), **folded))
    s.merge(plate([(S, 4.80, .10), (S, 4.0, .26), (S, 3.04, .34)], .39, 1.0, **dict(base, keys=((0, .85), (.25, 1.05), (1, .78)), stations=9)))
    s.merge(bone([(S, 4.9, -.2), (S, 3.7, -.1), (S, 2.3, -.15)], .20, .36, mat=STEEL))
    shank = dict(role='leg', pivot=[S, 2.92, .10], knee=[S, 1.58, .66])
    s = piece('stroke4b', (S, 1.4, .5), -1, **shank)
    s.merge(plate([(S, 2.97, .32), (S, 2.28, .60), (S, 1.68, .86)], .38, .96, **base))
    s.merge(plate([(S, 1.52, .92), (S, .90, .68), (S, .40, .34)], .45, .96, **base).below())
    s.merge(plate([(S, .54, -.10), (S, .39, .76), (S, .14, 1.80)], .58, .46, (0, 1, .25), ((0, .7), (.45, 1.05), (.75, .95), (1, .30)), ((0, .8), (.5, 1), (1, .35)), (0, 0), phase=.25, **folded).below())
    s.merge(joint((S, 1.58, .60), (1, 0, 0), .33, .86, 24))
    s.merge(joint((S, .44, .20), (1, 0, 0), .26, .80, 16).below())
    s.merge(joint((S, 2.92, .0), (1, 0, 0), .29, .78, 16))

    # ---- The upper right: helmet and shoulder. It stands forward of the standard on a black neck, right above 寸.
    s = piece('stroke5', (.4, 4.9, .6), 1)
    crest = [(1.38, 5.92, -.20), (.80, 5.28, .40), (.14, 4.70, .54), (-.52, 4.22, .20)]
    s.merge(plate(crest, .29, .70, UP, ((0, .42), (.20, 1.0), (.45, 1.04), (.80, .80), (1, .30)), ((0, .4), (.3, 1), (.8, .9), (1, .4)), (-1.1, .3), phase=.25, stations=10, section=groove(), fine=1))
    s.merge(bone([(S, 4.10, .0), (-1.0, 4.16, -.06), (-.34, 4.34, .02)], .13, .22, mat=STEEL))
    s = piece('stroke6', (1.3, 4.0, .6), 1)
    brow, face = [(.92, 4.92, .36), (1.66, 4.94, .62), (2.60, 5.04, .38)], unit((0, .24, 1))
    s.merge(plate(brow, .47, 1.04, face, ((0, .92), (.24, 1.0), (.55, .95), (1, .90)), FLAT, (.2, -.2), phase=.25, section=calm(), stations=10))
    fall = [(2.78, 5.04, .12), (2.62, 4.40, .26), (1.96, 3.74, .34), (.94, 3.24, .32), (-.55, 2.88, .10)]
    s.merge(plate(fall, .30, .74, UP, ((0, .95), (.22, 1.02), (.5, .95), (.75, .78), (1, .20)), ((0, .8), (.3, 1), (.7, .85), (1, .3)), (.4, -.3), phase=.25, stations=12, section=groove(), fine=1))
    on_brow = lambda x, v, h: np.array(curve(brow, 40))[int(39*(x - .92)/1.68)] + face*h + np.cross(face, (1, 0, 0))*v
    for e, x in ((-1, 1.28), (1, 2.07)):     # The eyes.
        s.merge(lamp(on_brow(x - .31*e, -.17, .535), on_brow(x + .34*e, .13, .515), .11, .10, face, fine=10))
    s.merge(bone([(2.34, 4.1, .04), (2.20, 3.5, -.12), (R, 2.5, -.12)], .17, .24, mat=STEEL))
    # The two dots are tusks that grow out of the cloak.
    for name, from_, to in (('stroke7', (.80, 4.38, .52), (1.46, 3.96, .52)), ('stroke8', (-.04, 3.94, .50), (.60, 3.51, .46))):
        s = piece(name, tuple((np.array(from_) + to)/2), 1)
        s.merge(plate([from_, tuple((np.array(from_) + to)/2 + (.03, .03, .10)), to], .17, .32, UP, ((0, .10), (.45, .95), (.8, 1.05), (1, .8)), ((0, .2), (.5, 1), (1, .9)), (0, 0), phase=.25, stations=8, swap={LACQUER: CUT, SECOND: CUT}, fine=1))

    # ---- 寸. It stands clear of 爿: only a black arm leads from the standard to the sword.
    sword = dict(role='sword', pivot=[S + .35, 2.02, .45])
    s = piece('stroke9', (1.2, 2.05, .9), 1, **sword)
    s.merge(bone([(S + .10, 2.00, .10), (-.95, 2.00, .50), (-.20, 2.03, .84)], .12, .22, mat=STEEL))
    s.merge(plate([(-.42, 2.02, .90), (.0, 2.03, .98), (.48, 2.05, 1.0)], .27, .50, **dict(cover, phase=.25)))
    s.merge(edge_blade((.32, 2.06, 1.02), (3.30, 2.24, .92), (0, -.30, -1), .45, .18, phase=.5, sweep_=.02, count=16))
    right = dict(role='leg', pivot=[R, 2.70, .0], knee=[R, 1.42, .30])
    s = piece('stroke10', (R, 1.4, .2), 1, **right)
    s.merge(plate([(R, 2.76, .16), (R, 2.1, .28), (R, 1.52, .42)], .37, .92, **base))
    s.merge(plate([(R, 1.36, .46), (R, .86, .34), (R, .40, .18)], .43, .92, **base).below())
    s.merge(plate([(R + .28, .46, -.30), (R - .35, .39, .36), (R - .80, .34, .86)], .41, .76, UP, ((0, .70), (.4, 1.04), (1, .72)), FLAT, (.7, -.3), phase=.25, section=calm(), stations=7).below())
    s.merge(plate([(R - .62, .32, .84), (R - 1.02, .54, 1.04), (R - 1.42, 1.14, 1.00)], .35, .52, UP, POINT, THIN_END, (.5, 0), phase=.25, section=calm(), stations=7).below())
    s.merge(joint((R, 1.42, .22), (1, 0, 0), .32, .84, 24))
    s.merge(joint((R, .44, .10), (1, 0, 0), .25, .78, 16).below())
    s.merge(joint((R, 2.70, -.05), (1, 0, 0), .28, .76, 16))
    s = piece('stroke11', (.0, 1.2, .9), 1)
    s.merge(plate([(-.52, 1.60, .80), (-.20, 1.32, 1.02), (.14, .84, 1.06)], .28, .46, UP, ((0, .08), (.55, 1.), (.78, 1.05), (1, .4)), ((0, .1), (.5, 1), (1, .5)), (0, .4), swap={LACQUER: CORE, FLANK: SHELL}, stations=8))
    s.merge(piston((S + .2, 1.80, .3), (-.28, 1.44, .66), .09))

    # ---- Covers. What comes off first, then what comes off last.
    s = piece('fore', (B, 3.7, .9), -1, 1, **glaive)
    s.merge(plate(raised([(B, 3.18, .72), (B, 3.68, .76), (B, 4.24, .70)], .31), .41, .38, **dict(cover, phase=.5, swap=GILT)))
    s = piece('hip', (-3.0, 2.3, .6), -1, 1)
    s.merge(plate(raised([(-2.14, 2.30, .34), (-2.9, 2.25, .42), (-4.0, 2.21, .10)], .32), .38, .40, **dict(cover, keys=((0, .72), (.35, 1.05), (1, .12)), skew=(.3, -.3))))
    s = piece('breast', (S, 4.4, .6), -1, 1)
    s.merge(plate(raised([(S, 4.98, .06), (S, 4.52, .18), (S, 3.90, .28)], .47), .66, .70, **dict(cover, phase=.75, swap=GILT)))
    s = piece('shin', (S, 1.0, 1.1), -1, 1, **shank)
    s.merge(plate(raised([(S, 1.68, .92), (S, .96, .70), (S, .38, .40)], .42), .62, .58, **dict(cover, phase=.5)).below())
    s = piece('greave', (R, 1.0, .6), 1, 1, **right)
    s.merge(plate(raised([(R, 1.50, .46), (R, .95, .37), (R, .40, .22)], .40), .56, .56, **dict(cover, phase=.5)).below())
    s = piece('plume', (.5, 5.1, .9), 1, 1)
    s.merge(plate(raised(crest[:3], .30), .36, .38, UP, ((0, .40), (.35, 1.0), (.7, 1.02), (1, .70)), FLAT, (-1.1, .3), **folded))
    # The shoulder: three layers over the corner, then the cloak falls from it in overlapping blades.
    s = piece('shoulder', (2.7, 4.8, .6), 1, 2)
    s.merge(plate([(2.12, 5.14, .42), (2.66, 5.22, .34), (3.20, 4.96, -.16)], .64, 1.02, UP, ((0, .76), (.4, 1.), (1, .55)), FLAT, (0, -.5), swap=GILT, phase=.75, section=calm(), stations=7))
    s.merge(plate([(2.74, 5.00, .46), (2.82, 4.56, .48), (2.62, 4.10, .48)], .45, .68, UP, ((0, .8), (.4, 1.), (1, .42)), FLAT, (.2, 0), section=calm(), stations=7, tips=(.1, .5)))
    s = piece('cloak1', (2.0, 3.8, .9), 1, 1)
    s.merge(plate([(2.58, 4.36, .58), (2.08, 3.84, .68), (1.34, 3.42, .64)], .37, .44, UP, ((0, .75), (.35, 1.), (1, .50)), FLAT, (0, 0), section=calm(), stations=7, tips=(.1, .7)))
    s = piece('cloak2', (.9, 3.2, .9), 1, 2)
    s.merge(plate([(1.62, 3.59, .60), (.88, 3.25, .64), (-.20, 2.97, .42)], .31, .38, UP, ((0, .75), (.35, 1.), (1, .22)), FLAT, (0, 0), section=calm(), stations=7, tips=(.1, .7)))
    s = piece('gorget', (S, 3.5, .7), -1, 2)
    s.merge(plate(raised([(S, 3.98, .26), (S, 3.48, .32), (S, 2.98, .34)], .40), .47, .46, **dict(cover, phase=0)))
    s = piece('thigh', (S, 2.4, 1.0), -1, 2, **shank)
    s.merge(plate(raised([(S, 2.95, .34), (S, 2.28, .60), (S, 1.74, .84)], .40), .52, .50, **dict(cover, phase=.75)))
    s = piece('cuisse', (R, 2.2, .6), 1, 2, **right)
    s.merge(plate(raised([(R, 2.68, .18), (R, 2.2, .28), (R, 1.60, .42)], .37), .49, .46, **dict(cover, phase=.75)))
    s = piece('talon', (-3.2, .7, .9), -1, 2, **limb3)
    s.merge(plate(raised([(-2.98, 1.38, .70), (-3.12, .76, .54), (-3.68, .15, .95)], .27), .46, .42, **dict(cover, keys=((0, .62), (.28, 1.06), (1, .20)), thick=THIN_END)).below())

    # Behind the uprights, where the front view hides them, a war coat of long blades trails.
    for i, (x, top, low, back, wide) in enumerate(((S, 4.7, 1.5, -2.6, .70), (S, 3.6, .75, -1.75, .58), (2.30, 4.6, 3.1, -1.8, .62), (R, 2.62, .75, -1.7, .58))):
        s = piece('tail%d' % i, (x, (top + low)/2, -1.), -1 if x < 0 else 1, 0, 'tail', pivot=[x, top, -.3])
        s.merge(joint((x, top, -.30), (1, 0, 0), .22, .52, 16))
        s.merge(tone(edge_blade((x, top - .1, -.38), (x, low, back), (1, 0, 0), wide, .15, phase=20.5, sweep_=-.10, count=14), {CUT: SECOND}))
    return m


def tablet():
    """The order that falls: a folded tablet with a gold edge, and 令 burns on it as five strokes."""
    m = Machine()
    s = m.node('tablet', (0, 0, 0))
    m.notes['tablet'] = dict(at=[0., 0., 0.])
    s.merge(plate([(0, -1.28, 0), (0, .2, 0), (0, 1.22, 0)], .74, .34, (0, 0, 1), ((0, .90), (.12, 1.), (.80, 1.), (1, .56)), ((0, .8), (.12, 1.), (.9, 1.), (1, .7)), (0, 0), section=calm(), phase=PART, swap=GILT, tips=(0, 0)))
    s.merge(plate([(-.30, 1.30, 0), (0, 1.40, 0), (.30, 1.30, 0)], .16, .26, (0, 0, 1), ((0, .5), (.5, 1.), (1, .5)), section=calm(), phase=PART, swap={LACQUER: CUT, SECOND: CUT}))
    z = .20
    for path, w, keys in (
            ([(.02, .78, z), (-.16, .48, z), (-.50, .18, z)], .085, ((0, .8), (.4, 1), (1, .1))),
            ([(.00, .70, z), (.20, .44, z), (.52, .20, z)], .095, ((0, .5), (.6, 1), (1, .3))),
            ([(-.17, .20, z), (.0, .19, z), (.19, .20, z)], .065, ((0, .9), (.5, .8), (1, 1.))),
            ([(-.34, -.10, z), (.02, -.09, z), (.36, -.07, z)], .070, ((0, .9), (.5, .8), (1, 1.1))),
            ([(.34, -.05, z), (.20, -.34, z), (.02, -.52, z)], .080, ((0, 1.), (.5, .9), (1, .1))),
            ([(-.20, -.38, z), (-.02, -.60, z), (.16, -.84, z)], .095, ((0, .3), (.6, 1), (1, .5)))):
        s.merge(plate(path, w, .10, (0, 0, 1), keys, FLAT, (0, 0), swap={LACQUER: CORE, FLANK: CUT, LIGHT: CUT}, section=lean_tier(), phase=PART, stations=4, fine=1))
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
    small = tablet()
    build(small, samples, 1.8)
    save(small, str(Path(args[0])/'tablet.glb'), None, 3500)
