"""The rare guests in 字骨變形: 雨, 熙 with 区 inside it, and 奶奶. (鸡 is a plush toy and stays in blender/xuan/rare.py.)

    build.sh rare.py [雨 熙 奶奶 区] [draft]     all four together go into guests.glb, each also into a file of its own

game/specials/rare_rig.gd moves the pieces by name. Every piece hangs on its form; the notes tell the rest:
`lean` it tilts towards the camera with the character, `on` the piece that carries it, `copies` how often the game
sets it, `lamp` the number of the lamp it is, `look` colours of its own, `hide` it is only there when the game needs it.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

HULL = dict(section=lean_tier())
SLIM = dict(section=lean_tier(), stations=2, fine=1, sink=0)
LEAF = ((0, .25), (.35, 1.), (.7, .80), (1, .02))
DROP = ((0, .02), (.30, .52), (.66, 1.), (.88, .84), (1, .30))
FLAT = ((0, .8), (.5, 1.), (1, .8))
FRONT = (0, 0, 1)


def fold(path, w, d, front=FRONT, keys=FLAT, thick=((0, .7), (.4, 1), (1, .7)), skew=(0, 0), tips=(0, 0), stations=2, **q):
    """A plate with few cuts: between two folds it is flat anyway."""
    return plate(path, w, d, front, keys, thick, skew, tips=tips, stations=stations, **q)


def joint(centre, axis, radius, length, sides=12):
    """The joint of ink.py with few cuts: a drum with polished rims and a light in each end."""
    h, r = length/2, radius
    s = turn([(.02, h*.9), (r*.40, h*.9), (r*.46, h), (r*.86, h), (r, h*.82), (r, -h*.82), (r*.86, -h), (r*.46, -h), (r*.40, -h*.9), (.02, -h*.9)],
             [LIGHT, STEEL, STEEL, CUT, STEEL, CUT, STEEL, STEEL, LIGHT, LIGHT], [True]*10, min(sides, 12), 10.)
    z = unit(axis)
    x = unit(np.cross((0, 1, 0) if abs(z[1]) < .9 else (0, 0, 1), z))
    return Soup().merge(s, place(centre, x=x, y=np.cross(z, x), z=z))


def both(soup, piece):
    soup.merge(piece).merge(piece, MIRROR)


def gem(centre, long, r, mat=CORE, sides=8, phase=0.):
    """A cut drop of light, its point up."""
    s = turn([(r*.03, long*.62), (r*.62, long*.12), (r, -long*.16), (r*.62, -long*.36), (r*.03, -long*.42)], [mat]*5, [True]*5, sides, phase)
    return Soup().merge(s, place(centre, x=(1, 0, 0), y=(0, 0, -1), z=(0, 1, 0)))


# ------------------------------------------------------------ 雨

FACE = (0, 2.93, .13)       # the middle of the mask, the eyes are a little above it


def mask(ys, across=(0, .10, .22, .36, .52, .68, .84, 1.), back=-.10, paint=None, at=FACE):
    """Porcelain, folded along the nose and the cheeks. The shader draws the face on it: UV = place in metres + .5."""
    us = [-u for u in across[:0:-1]] + list(across)
    outline = [(-.42, .045, .135), (-.37, .100, .150), (-.29, .165, .150), (-.18, .222, .145), (-.06, .262, .140), (.06, .282, .140), (.18, .276, .135), (.28, .235, .110), (.35, .150, .075)]
    ly, lw, lz = np.array(outline).T
    nose = lambda y: np.interp(y, (-.16, -.105, -.06, .08, .16), (0, .012, .068, .022, 0))
    socket = lambda u, y: -.022*np.exp(-((abs(u)*.28 - .125)/.075)**2 - ((y - .03)/.055)**2)
    verts, n = [], len(us)
    for y in ys:
        w, z = np.interp(y, ly, lw), np.interp(y, ly, lz)
        for u in us:
            verts.append((u*w, y, z*(1 - abs(u)**2.3) + nose(y)*max(0, 1 - abs(u)*w/.052) + socket(u, y)))
    front = len(verts)
    for y in ys:
        w = np.interp(y, ly, lw)
        verts += [(-w*1.02, y, back), (w*1.02, y, back)]
    faces, uv = [], []
    for i in range(len(ys) - 1):
        for j in range(n - 1):
            faces.append((i*n + j, i*n + j + 1, (i + 1)*n + j + 1, (i + 1)*n + j))
        a, b = front + 2*i, front + 2*i + 2
        faces.append((a, i*n, (i + 1)*n, b))
        faces.append((i*n + n - 1, a + 1, b + 1, (i + 1)*n + n - 1))
    for i, up in ((0, False), (len(ys) - 1, True)):
        ring = [i*n + j for j in range(n)] + [front + 2*i + 1, front + 2*i]
        faces.append(tuple(ring) if up else tuple(reversed(ring)))
    s = Soup()
    paints = [[(verts[k][0] + .5, verts[k][1] + .5) if paint is None else (paint, verts[k][1] + .5) for k in f] for f in faces]
    middle = us.index(0)
    crease = [(i*n + middle, (i + 1)*n + middle) for i in range(len(ys) - 1) if -.12 < ys[i] < .14]
    s.add(verts, faces, [paint or 0]*len(faces), paints, [[(.5, 0. if paint is None else PART)]*len(f) for f in faces], crease)
    if volume(s) < 0:
        s.f, s.uv = [tuple(reversed(f)) for f in s.f], [list(reversed(u)) for u in s.uv]
    s.v = [tuple(np.array(p) + at) for p in s.v]
    return s


def cloud():
    """A dancer in the rain. The first stroke is her hat, 冂 are shoulders and long sleeves, the upright is she."""
    m = Machine()
    lean = dict(lean=1)
    roof = (0, .35, 1)
    # 4: collar and bodice down to the waist.
    s = m.node('Body', (0, 1.62, 0), **lean)
    s.merge(fold([(0, 2.66, .06), (0, 2.18, .24), (0, 1.64, .08)], .285, .42, keys=((0, .50), (.38, 1.08), (1, .34)), thick=((0, .5), (.4, 1), (1, .5)), tips=(.3, .5), phase=.5))
    s.merge(joint((0, 1.60, .02), (0, 1, 0), .15, .15, 18))
    s.merge(joint((0, 2.66, .0), (0, 1, 0), .10, .24, 14))
    # 2 and the top of 3: the shoulders, and an eave over each corner.
    both(s, fold([(.06, 2.42, .10), (.58, 2.46, .16), (1.12, 2.42, .08)], .180, .42, (0, .25, 1), ((0, .72), (.45, 1.), (1, .92)), phase=.25))
    both(s, fold([(.86, 2.44, .12), (1.30, 2.47, .13), (1.86, 2.60, -.16)], .245, .50, roof, ((0, .60), (.42, 1.06), (1, .01)), ((0, .8), (.45, 1), (1, .1)), tips=(.3, 0), phase=.0))
    # 4 again: the gown. One long blade in front, petals beside it, the train behind.
    s = m.node('Skirt', (0, 1.58, .02), **lean)
    s.merge(fold([(0, 1.58, .08), (0, 1.20, .30), (.0, .60, .30), (0, .0, .14)], .290, .40, keys=((0, .38), (.30, 1.06), (.70, .86), (1, .04)), thick=((0, .5), (.3, 1), (1, .3)), tips=(.4, 0), phase=.5))
    both(s, fold([(.08, 1.50, .02), (.24, 1.12, .12), (.38, .62, .08), (.56, .06, -.04)], .200, .26, (.45, 0, 1), LEAF, swap={LACQUER: SECOND}, **HULL))
    both(s, fold([(.10, 1.50, -.12), (.32, 1.05, -.22), (.42, .55, -.30), (.46, .10, -.46)], .210, .24, (1, 0, .1), LEAF, swap={LACQUER: SECOND}, **HULL))
    s = m.node('Train', (0, 1.52, -.14), **lean)
    s.merge(fold([(0, 1.54, -.12), (0, 1.02, -.46), (0, .42, -.72), (0, .05, -1.45)], .34, .20, (0, .4, -1), ((0, .36), (.45, 1.), (1, .01)), swap={LACQUER: SECOND}, **HULL))
    # The sleeves: 丨 on the left, 亅 on the right. Plate hangs on plate, each wider than the one above.
    for side, e in (('L', -1), ('R', 1)):
        s = m.node('Arm' + side, (1.38*e, 2.34, .02), on='Body', **lean)
        s.merge(joint((1.38*e, 2.30, -.02), (1, 0, 0), .12, .34, 16))
        spots = [(1.37, 2.26, .10), (1.40, 1.56, .18), (1.48, .84, .14), (1.62, .0, .02)]
        for i in range(3):
            a, b = (np.array(p)*(e, 1, 1) for p in spots[i:i + 2])
            s = m.node('Slv%s%d' % (side, i), a, on='Slv%s%d' % (side, i - 1) if i else 'Arm' + side, **lean)
            w = (.175, .225, .300)[i]
            back = np.array((0, .16, -.06*i))
            if i < 2:           # a plate like a petal, wide at its lower edge and with a point there
                s.merge(fold([a + back, (a*.25 + b*.75) + (0, 0, .03), b + (0, .02, .03)], w, .36, keys=((0, .84), (.70, .98), (1, 1.06)), thick=((0, .7), (.6, 1), (1, .9)), tips=(0, .55), phase=(.5, .0)[i], caps=(FLANK, FLANK)))
            elif e < 0:         # it ends in a long point
                s.merge(fold([a + back, a*.58 + b*.42 + (0, 0, .04), b + (-.12, .0, .10)], w, .36, keys=((0, .80), (.38, 1.08), (1, .01)), thick=((0, .8), (.38, 1), (1, .1)), phase=.5))
            else:               # the hook: a blade that comes back
                s.merge(fold([a + back, (1.54, .52, .10), (1.50, .18, .06)], w, .36, keys=((0, .80), (.62, 1.02), (1, .72)), tips=(0, .1), phase=.5))
                s.merge(fold([(1.70, .18, .05), (1.30, .13, .12), (.68, .60, .22)], w*.86, .36, keys=((0, .46), (.34, 1.), (1, .01)), thick=((0, .8), (.4, 1), (1, .1)), phase=.0))
    # 5 to 8: four drops of light float beside her, she throws them.
    for i, (x, y) in enumerate(((-.72, 1.74), (.72, 1.74), (-.74, 1.00), (.74, 1.00))):
        s = m.node('Dot%d' % i, (x, y, .10), lamp=i + 1, look='滴', **lean)
        s.merge(fold([(x - .16, y + .30, .06), (x - .02, y + .04, .12), (x + .14, y - .23, .10)], .170, .22, keys=DROP, thick=((0, .1), (.6, 1), (1, .5)), tips=(0, .3), swap={LACQUER: LIGHT, LIGHT: SECOND, FLANK: SECOND}, section=lean_tier(), crisp=False))
    m.node('Drop', (0, 0, 0), hide=1, **lean).merge(gem((0, 0, 0), .42, .12, CORE, 8, PART))
    # Behind the mask: a dark hood, two locks that frame it, and a long tail of hair.
    x, y, z = FACE
    s = m.node('Head', (0, 2.66, .02), on='Body', **lean)
    s.merge(ball((0, y + .06, z - .17), .29, SHELL, 8, 14, (1.0, 1.16, 1.), PART))
    s.merge(turn([(.298, .05), (.325, .0), (.298, -.05), (.270, -.02)], [CUT, FLANK, STEEL, STEEL], [True]*4, 24, PART), place((0, y + .02, z - .08), x=(1, 0, 0), y=(0, 1.20, 0), z=(0, 0, 1)))
    for side, e in (('L', -1), ('R', 1)):
        s = m.node('Lock' + side, (e*.25, y + .30, z - .02), on='Head', **lean)
        s.merge(fold([(e*.20, y + .34, z + .02), (e*.34, y + .08, z + .01), (e*.32, y - .22, z + .02), (e*.20, y - .60, z + .12)], .085, .16, (e*.5, 0, 1), ((0, .4), (.4, 1.), (1, .02)), phase=PART, swap={LACQUER: SHELL}, **HULL))
    s = m.node('Tail', (0, y + .28, z - .36), on='Head', **lean)
    s.merge(fold([(0, y + .40, z - .30), (0, y + .10, z - .62), (0, y - .60, z - .66), (0, y - 1.35, z - .50)], .17, .16, (0, .2, -1), LEAF, phase=PART, swap={LACQUER: SHELL}, **HULL))
    m.node('Face', FACE, on='Head', paint='mask', **lean).merge(mask([-.42, -.37, -.29, -.22, -.16, -.105, -.06, -.02, .02, .06, .11, .17, .23, .29, .35]))
    m.node('Fury', FACE, on='Head', paint='mask', hide=1, **lean).merge(mask([-.17, -.13, -.09, -.06, -.02, .02, .06, .11, .17, .23, .29, .35]))
    m.node('Jaw', (0, y - .15, z - .06), on='Fury', paint='mask', hide=1, **lean).merge(mask([-.42, -.37, -.33, -.28, -.235]))
    s = m.node('Fangs', (0, y - .15, z - .06), on='Fury', hide=1, **lean)
    s.merge(ball((0, y - .20, z - .02), .17, SHELL, 7, 12, (1.05, .8, .8), PART))
    for i in range(7):
        x = -.15 + .05*i
        s.merge(sweep([(x, y - .16, z + .135 - 2.2*x*x, .021, .016), (x*.98, y - .21 - .03*(i % 2) - .05*(i in (1, 5)), z + .125 - 2.2*x*x, .003, .003)], (np.array([(-1, 0), (0, 1), (1, 0), (0, -1)]), [CUT]*4, [True]*4), count=3, phase=PART, caps=(CUT, CUT)))
    # 1: the hat, two long eaves on a hub that whirl for every drop. Under the porcelain lies a second roof of cobalt.
    s = m.node('Crown', (0, 3.36, .04), on='Head', **lean)
    s.merge(fold([(-.44, 3.43, .10), (0, 3.50, .24), (.44, 3.43, .10)], .215, .50, roof, ((0, .72), (.5, 1.10), (1, .72)), phase=.25))
    s.merge(joint((0, 3.36, .0), (0, 1, 0), .16, .20, 16))
    s.merge(gem((0, 3.47, .50), .24, .075, CORE, 8, PART))
    for side, e in (('L', -1), ('R', 1)):
        s = m.node('Brim' + side, (e*.36, 3.42, .02), on='Crown', **lean)
        s.merge(fold([(e*.32, 3.47, .12), (e*.98, 3.40, .10), (e*1.46, 3.50, .02), (e*2.02, 3.92, -.16)], .225, .52, roof, ((0, .84), (.35, 1.02), (.68, .84), (1, .01)), ((0, .9), (.4, 1), (1, .1)), tips=(.2, 0), phase=.5))
        s.merge(fold([(e*.30, 3.36, -.16), (e*.90, 3.28, -.20), (e*1.62, 3.44, -.40)], .17, .40, roof, LEAF, swap={LACQUER: SECOND}, phase=PART, **HULL))
    return m


# ------------------------------------------------------------ 熙

def herald():
    """A herald of the sun on four jets. The character is the open frame of its body; 区 sits inside."""
    m = Machine()
    lean = dict(lean=1)
    k = .0082
    q = lambda x, y, z=0.: np.array(((x - 688)*k, (430 - y)*k + .34, z))
    roof = (0, .3, 1)
    calm = {SECOND: FLANK}
    # Every corner of the frame turns on a drum, set back behind the plates.
    drum = lambda s, x, y, z=-.10, r=.15: s.merge(joint(q(x, y, z), (0, 0, 1), r, .46, 14))
    # The left half: 匚 is the heavy shell, 口 the chamber of the heart in front of it.
    s = m.node('HalfL', q(560, 185, 0), **lean)
    s.merge(fold([q(680, 78, .12), q(590, 76, .16), q(505, 62, -.02), q(440, 16, -.62)], .185, .60, roof, ((0, .74), (.36, 1.), (.62, .96), (1, .01)), ((0, .8), (.4, 1), (1, .1)), phase=.5))
    s.merge(fold([q(528, 92, .02), q(512, 180, .26), q(526, 292, .04)], .205, 1.10, keys=((0, .62), (.42, 1.08), (1, .66)), thick=((0, .5), (.42, 1), (1, .5)), phase=.75, swap=calm))
    s.merge(fold([q(500, 296, -.02), q(600, 298, .16), q(684, 292, .10)], .175, .60, roof, ((0, .40), (.45, 1.02), (1, .80)), phase=.25))
    s.merge(fold([q(612, 90, .10), q(612, 112, .24), q(612, 136, .32)], .105, .30, **SLIM))
    s.merge(fold([q(612, 228, .32), q(612, 254, .24), q(612, 282, .14)], .105, .30, **SLIM))
    for y in (146, 221):
        s.merge(fold([q(564, y, .36), q(612, y, .48), q(662, y, .36)], .112, .50, (0, .2, 1), **HULL))
    for x, e in ((575, -1), (650, 1)):
        s.merge(fold([q(x, 134, .38), q(x + 4*e, 184, .46), q(x, 234, .38)], .112, .50, **HULL))
    drum(s, 524, 82), drum(s, 524, 290)
    m.node('Heart', q(613, 184, .30), lamp=5, **lean).merge(ball(q(613, 184, .28), .20, CORE, 9, 16, (1, 1, .7)))
    # The right half: 巳, the last stroke ends in a horn.
    s = m.node('HalfR', q(770, 185, 0), **lean)
    s.merge(fold([q(704, 80, .12), q(770, 80, .16), q(838, 66, -.02), q(906, 16, -.62)], .185, .60, roof, ((0, .74), (.36, 1.), (.60, .96), (1, .01)), ((0, .8), (.4, 1), (1, .1)), phase=.5))
    s.merge(fold([q(818, 92, .08), q(824, 136, .20), q(812, 212, .12)], .175, .80, keys=((0, .72), (.42, 1.06), (1, .60)), tips=(.1, .4), phase=.0, swap=calm))
    s.merge(fold([q(738, 182, .08), q(770, 182, .14), q(806, 182, .10)], .120, .40, roof, **HULL))
    s.merge(fold([q(722, 96, .08), q(712, 180, .28), q(722, 270, .16)], .185, .90, keys=((0, .66), (.4, 1.06), (1, .74)), thick=((0, .5), (.42, 1), (1, .7)), phase=.75, swap=calm))
    s.merge(fold([q(706, 284, .08), q(760, 300, .20), q(818, 294, .24), q(858, 262, .24), q(884, 176, .02)], .185, .66, roof, ((0, .50), (.25, 1.), (.52, 1.0), (.72, .82), (1, .01)), ((0, .8), (.6, 1), (1, .1)), phase=.0))
    drum(s, 720, 86), drum(s, 814, 84), drum(s, 722, 284)
    s = m.node('Spine', q(688, 185, -.45), **lean)
    for y in (100, 270):
        s.merge(joint(q(688, y, -.30), (1, 0, 0), .15, .60, 18))
    # 灬: four burners. The shell is the dot, the fire under it licks at the ground.
    for i, (a, b, c) in enumerate((((556, 338), (532, 384), (494, 428)), ((628, 342), (627, 384), (624, 426)), ((722, 342), (726, 384), (738, 426)), ((802, 336), (826, 380), (866, 426)))):
        a, b, c = q(*a, .06), q(*b, .16), q(*c, .08)
        s = m.node('Dot%d' % i, a, lamp=i + 1, look='灯', **lean)
        s.merge(fold([a, b, c], .195, .42, keys=((0, .22), (.62, 1.06), (1, .60)), thick=((0, .5), (.6, 1), (1, .7)), tips=(.3, .2), swap={LACQUER: LIGHT, LIGHT: LACQUER, FLANK: LACQUER}, section=lean_tier()))
        f = m.node('Flame%d' % i, c + (0, .06, 0), lamp=i + 1, **lean)
        f.merge(fold([c + (0, .06, 0), c + (0, -.12, .02), c + ((c - a)[0]*.25, -.36, 0)], .12, .18, keys=((0, .9), (.35, 1.), (1, .02)), thick=((0, 1), (1, .1)), swap={LACQUER: CORE, CUT: LIGHT, FLANK: LIGHT, STEEL: LIGHT}, section=lean_tier(), fine=1, sink=0, crisp=False, phase=PART))
    # The mask of the sun between the shoulders, with a crest.
    y, z = 3.80, .16
    s = m.node('Head', (0, 3.36, .06), **lean)
    a = dict(phase=PART, **HULL)
    s.merge(joint((0, 3.36, .02), (0, 1, 0), .12, .28, 14))
    s.merge(ball((0, y + .04, z - .16), .28, SHELL, 8, 12, (1., 1.2, 1.), PART))
    both(s, fold([(.17, y + .34, z - .02), (.38, y + .12, z - .06), (.36, y - .20, z - .02), (.16, y - .56, z + .12)], .10, .20, (.6, 0, 1), LEAF, **a))
    s.merge(fold([(0, y + .26, z + .10), (0, y + .52, z + .06), (0, y + 1.02, z - .24)], .125, .20, keys=((0, .30), (.36, 1.), (1, .01)), **a))
    both(s, fold([(.13, y + .30, z + .04), (.36, y + .46, z - .04), (.74, y + .60, z - .30)], .095, .16, (0, .3, 1), LEAF, **a))
    m.node('Face', (0, y, z), on='Head', paint='sun', **lean).merge(mask([-.42, -.37, -.29, -.22, -.16, -.105, -.06, .02, .06, .11, .17, .28, .35], at=(0, y, z)))
    s = m.node('Halo', (0, 2.75, -.75), **lean)
    s.merge(turn([(1.20, .06), (1.26, .10), (1.34, .06), (1.34, -.06), (1.20, -.06)], [CUT, SECOND, FLANK, STEEL, LIGHT], [True]*5, 48, PART), place((0, 2.75, -.75)))
    # A ray, there are nine of them.
    s = m.node('Blade', (0, 2.75, -.90), copies=9, **lean)
    s.merge(fold([(0, 3.60, -.90), (0, 4.20, -.86), (0, 5.05, -.90)], .165, .12, keys=((0, .30), (.42, 1.), (1, .01)), swap={LACQUER: SECOND}, **a))
    return m


# ------------------------------------------------------------ 奶奶

def granny():
    """A stout, bent old lady with her trolley. The first 奶 is she: 女 the skirt and the arm with the cane, 乃 the round
    shoulders, the back, the hip and a leg in one heavy curve. The second is the trolley with her shopping."""
    m = Machine()
    lean = dict(lean=1)
    a = dict(phase=PART, **HULL)
    roof = (0, .3, 1)
    body = dict(swap={LIGHT: FLANK}, **HULL)     # Deep plates: a slit of light would be as broad as a hand.
    WAIST = ((0, .60), (.5, 1.), (1, .72))

    def pen(x0, wide):
        """From a point of the picture of the character to a place. The two halves stand further apart than in print."""
        return lambda x, y, z=0.: np.array((x0 + (x - 1120)*wide, (430 - y)*.0058 + .02, z))

    # 女: cloth, wider towards the hem.
    q = pen(-1.38, .0063)
    s = left = m.node('SideL', q(1010, 200, .1), **lean)
    s.merge(fold([q(1042, 40, .22), q(996, 144, .30), q(950, 262, .30)], .255, .98, keys=((0, .58), (.5, 1.), (1, 1.)), thick=((0, .7), (.5, 1), (1, 1)), tips=(.2, .1), phase=.0, **body))
    s.merge(fold([q(940, 252, .34), q(1008, 318, .42), q(1092, 384, .46)], .215, .56, keys=((0, .70), (.5, 1.), (1, 1.02)), tips=(.1, .45), phase=.5, **body))
    s.merge(fold([q(1098, 138, -.06), q(1056, 268, -.02), q(930, 408, .12)], .215, .62, keys=((0, .60), (.5, .98), (1, 1.10)), tips=(.1, .45), phase=.0, **body))
    s.merge(fold([q(902, 172, .46), q(1008, 148, .66), q(1116, 146, .44)], .215, .70, roof, WAIST, phase=.25, **body))
    s.merge(fold([q(952, 402, .10), q(944, 412, .46), q(928, 396, .78)], .23, .26, (0, 1, .3), ((0, .7), (.5, 1.), (1, .30)), swap={LACQUER: SECOND}, **a))
    # 乃: the top stroke is her shoulders, below it she bends back and out into the hip.
    s = right = m.node('SideR', q(1250, 200, .1), **lean)
    s.merge(fold([q(1190, 104, -.10), q(1180, 244, .06), q(1100, 412, .14)], .215, .62, keys=((0, .70), (.5, 1.), (1, .92)), tips=(.1, .4), phase=.5, **body))
    s.merge(fold([q(1098, 118, .14), q(1158, 76, .32), q(1264, 74, .32), q(1340, 116, .10)], .285, 1.15, roof, ((0, .52), (.32, 1.), (.68, 1.06), (1, .70)), ((0, .6), (.32, 1), (.68, 1), (1, .7)), phase=.25, **body))
    s.merge(fold([q(1306, 104, .0), q(1296, 160, -.08), q(1266, 226, -.10)], .215, 1.05, keys=((0, .80), (.5, 1.), (1, .74)), tips=(.1, .2), phase=.25, **body))
    s.merge(fold([q(1246, 214, .02), q(1300, 208, .06), q(1356, 216, .0)], .190, .90, roof, WAIST, phase=.25, **body))
    s.merge(fold([q(1334, 212, -.12), q(1366, 270, -.22), q(1362, 336, -.18), q(1300, 400, .04)], .330, 1.40, keys=((0, .58), (.33, 1.), (.66, 1.08), (1, .84)), thick=((0, .7), (.33, 1), (.66, 1), (1, .7)), tips=(.1, .1), phase=.0, **body))
    s.merge(fold([q(1326, 402, .10), q(1262, 412, .30), q(1190, 362, .34)], .215, .62, keys=((0, .66), (.42, 1.06), (1, .02)), thick=((0, .8), (.4, 1), (1, .1)), phase=.25, swap={LACQUER: SECOND, LIGHT: FLANK}, **HULL))
    # The head sits on the shoulders and in front of them: white hair in a bun, glasses like lamps, brows that know better.
    k = 1.22
    x, y, z = q(1206, 0)[0], 2.66, .78
    at = lambda u, v, w: (x + u*k, y + v*k, z + w*k)
    s = m.node('Head', (x, 2.30, .30), on='SideR', look='头', **lean)
    face = mask([-.42, -.37, -.29, -.18, -.105, -.06, .02, .06, .11, .17, .28, .35], (0, .16, .36, .60, .82, 1.), -.14, LACQUER, (0, 0, 0))
    s.merge(face, place((x, y, z), x=(1.44*k, 0, 0), y=(0, .84*k, 0), z=(0, 0, 1.1*k)))
    s.merge(ball(at(0, .10, -.18), .43*k, CUT, 9, 16, (1.12, .92, .80), PART))
    s.merge(ball(at(0, .52, -.30), .21*k, CUT, 7, 12, (1.1, .86, 1.), PART))
    s.merge(fold([at(-.42, .50, -.26), at(0, .52, -.08), at(.50, .64, -.30)], .040, .07, swap={LACQUER: SECOND}, **a))
    for e in (-1, 1):
        lens = place(at(.185*e, .03, .19), x=(k, 0, -.22*e*k), y=(0, k, 0), z=unit((.22*e, -.05, 1))*k)
        s.merge(turn([(.115, .03), (.150, .05), (.180, .02), (.180, -.05), (.115, -.05)], [LIGHT, CUT, STEEL, STEEL, STEEL], [True]*5, 18, PART), lens)
        s.merge(turn([(.005, .035), (.118, .0), (.118, -.04), (.005, -.04)], [LIGHT]*4, [False]*4, 14, PART), lens)
        s.merge(fold([at(.16*e, -.02, .245), at(.10*e, .012, .245), at(.05*e, .03, .24)], .030*k, .03, keys=((0, .5), (.4, 1), (1, .2)), swap={LACQUER: SHELL, FLANK: SHELL, CUT: SHELL}, **a))
        s.merge(fold([at(.04*e, .125, .25), at(.20*e, .215, .23), at(.44*e, .31, .05)], .068*k, .11, keys=LEAF, swap={LACQUER: CUT, FLANK: CUT}, **a))
    s.merge(fold([at(-.17, -.245, .13), at(0, -.20, .18), at(.17, -.245, .13)], .036*k, .06, keys=LEAF, swap={LACQUER: SECOND}, **a))
    # The cane in her fist, thick as a club, and the fist that pulls the trolley.
    hand = q(890, 172, .50)
    s = m.node('Cane', hand, on='SideL', **lean)
    s.merge(ball(hand, .19, STEEL, 6, 10, (1, 1, 1), PART))
    s.merge(fold([hand + (.02, .10, .04), hand + (-.02, -.76, .06), hand + (-.06, -1.46, .06)], .125, .17, keys=((0, .9), (.8, .8), (1, 1.2)), swap={LACQUER: SECOND}, **a))
    s.merge(fold([hand + (.06, .06, .04), hand + (.0, .42, .05), hand + (-.22, .60, .06), hand + (-.46, .34, .08)], .135, .18, keys=((0, .8), (.6, 1.15), (1, .02)), swap={LACQUER: SECOND}, **a))
    fist = q(1396, 208, .16)
    m.node('Pull', fist, on='SideR', **lean).merge(ball(fist, .19, STEEL, 6, 10, (1, 1, 1), PART))
    # The trolley: every stroke is as deep as the basket, so from the side it is a box on two big wheels.
    q = pen(1.68, .0050)
    AXLE = (1.80, .36, -.28)
    s = m.node('Trolley', AXLE, look='车', **lean)
    s.merge(fold([q(1040, 48, .10), q(1002, 150, .14), q(956, 262, .14)], .175, 1.20, keys=((0, .62), (.5, 1.), (1, .92)), tips=(.2, .1), phase=.0, **body))
    s.merge(fold([q(948, 250, .18), q(1012, 316, .20), q(1096, 378, .20)], .160, .50, keys=((0, .70), (.5, 1.), (1, .70)), tips=(.1, .3), phase=.25, **body))
    s.merge(fold([q(1098, 144, -.02), q(1060, 262, .0), q(938, 396, .04)], .160, .52, keys=((0, .64), (.5, 1.), (1, .70)), tips=(.1, .3), phase=.0, **body))
    s.merge(fold([tuple(fist + (-.02, .02, -.02)), q(1000, 158, .34), q(1116, 146, .24)], .165, .60, roof, ((0, .50), (.5, 1.), (1, .72)), phase=.25, **body))
    s.merge(fold([q(1186, 104, -.06), q(1176, 240, .0), q(1098, 396, .04)], .160, .56, keys=((0, .70), (.5, 1.), (1, .70)), tips=(.1, .3), phase=.5, **body))
    s.merge(fold([q(1106, 84, .10), q(1214, 78, .16), q(1328, 86, .10)], .190, 1.30, roof, ((0, .62), (.5, 1.04), (1, .78)), phase=.25, **body))
    s.merge(fold([q(1304, 96, .02), q(1294, 156, .02), q(1268, 224, .0)], .168, 1.10, keys=((0, .80), (.5, 1.), (1, .74)), tips=(.1, .2), phase=.25, **body))
    s.merge(fold([q(1250, 214, .04), q(1300, 210, .08), q(1352, 214, .04)], .150, 1.00, roof, WAIST, phase=.25, **body))
    s.merge(fold([q(1334, 216, .0), q(1336, 300, .04), q(1304, 388, .04)], .200, 1.20, keys=((0, .66), (.5, 1.06), (1, .80)), tips=(.1, .1), phase=.0, **body))
    s.merge(fold([q(1326, 392, .06), q(1264, 398, .14), q(1196, 352, .16)], .165, .70, keys=((0, .64), (.42, 1.), (1, .02)), thick=((0, .8), (.4, 1), (1, .1)), phase=.25, **body))
    s.merge(joint(AXLE, (1, 0, 0), .075, 2.0, 10))
    for side, x in (('L', .74), ('R', 2.86)):
        w = m.node('Wheel' + side, (x, *AXLE[1:]), on='Trolley', **lean)
        w.merge(turn([(.02, -.05), (.10, -.10), (.15, -.06), (.25, -.05), (.27, -.10), (.33, -.10), (.36, -.06), (.36, .06), (.33, .10), (.27, .10), (.25, .05), (.15, .06), (.10, .10), (.02, .05)],
                     [CUT, CUT, SECOND, CUT, RUBBER, RUBBER, RUBBER, RUBBER, RUBBER, CUT, SECOND, CUT, CUT, CUT], [True]*14, 16, PART), place((x, *AXLE[1:]), x=(0, 0, 1), y=(0, 1, 0), z=(-1, 0, 0)))
    # A leek, a radish and a fish look out of it.
    s = m.node('Leek', (2.02, 1.8, -.30), on='Trolley', look='区', **lean)
    s.merge(fold([(1.96, 1.60, -.36), (2.02, 2.20, -.34), (2.14, 2.62, -.32)], .13, .18, keys=FLAT, swap={LACQUER: CUT, FLANK: CUT}, **a))
    for dx, dy, bend in ((-.42, .60, -.2), (.06, .84, .05), (.52, .54, .1)):
        s.merge(fold([(2.12, 2.54, -.32), (2.16 + dx*.4, 2.62 + dy*.6, -.30 + bend*.5), (2.20 + dx, 2.60 + dy, -.36 + bend)], .125, .08, (0, .3, 1), LEAF, **a))
    s = m.node('Fish', (2.60, 1.8, -.30), on='Trolley', look='雨', **lean)
    s.merge(fold([(2.52, 1.70, -.40), (2.62, 2.16, -.40), (2.78, 2.50, -.40)], .19, .30, keys=((0, 1.), (.4, .9), (1, .26)), **a))
    for dx, dy in ((-.16, .40), (.38, .22)):
        s.merge(fold([(2.76, 2.46, -.40), (2.78 + dx*.6, 2.48 + dy*.7, -.38), (2.78 + dx, 2.48 + dy, -.40)], .11, .09, keys=((0, .3), (.55, 1.), (1, .1)), swap={LACQUER: SECOND}, **a))
    return m


# ------------------------------------------------------------ 区

def imp():
    """A small imp: an open cage with a grin, two legs under it, and 乂 as the shears with which it snaps."""
    m = Machine()
    lean = dict(lean=1)
    k = .0052
    q = lambda x, y, z=0.: np.array(((x - 1565)*k, (430 - y)*k + .62, z))
    s = m.node('Frame', (0, .84, 0), **lean)
    s.merge(fold([q(1376, 96, .0), q(1565, 84, .24), q(1760, 92, .0)], .215, .56, (0, .3, 1), ((0, .52), (.30, 1.), (.7, 1.), (1, .40)), ((0, .5), (.3, 1), (.7, 1), (1, .4)), phase=.25))
    s.merge(fold([q(1446, 120, .02), q(1432, 240, .16), q(1444, 380, .04)], .200, .66, keys=((0, .70), (.45, 1.06), (1, .70)), phase=.0))
    s.merge(fold([q(1414, 396, .0), q(1570, 398, .22), q(1768, 376, .10)], .205, .56, (0, .3, 1), ((0, .56), (.4, 1.04), (1, .20)), phase=.5))
    s.merge(joint(q(1444, 104, -.12), (0, 0, 1), .15, .40, 14))
    s.merge(joint(q(1444, 384, -.12), (0, 0, 1), .15, .40, 14))
    for e in (-1, 1):
        s.merge(fold([q(1565 + 14*e, 104, .44), q(1565 + 62*e, 84, .46), q(1565 + 118*e, 52, .34)], .135, .08, (0, .25, 1), ((0, .5), (.5, 1.), (1, .3)), swap={LACQUER: SHELL, CUT: SHELL, FLANK: SHELL}, phase=PART, **HULL))
        s.merge(fold([q(1565 + 24*e, 99, .50), q(1565 + 64*e, 84, .52), q(1565 + 108*e, 58, .41)], .085, .08, (0, .25, 1), ((0, .35), (.45, 1.), (1, .1)), swap={LACQUER: LIGHT, CUT: LIGHT, FLANK: LIGHT}, phase=PART, **HULL))
        s.merge(fold([q(1565 + 96*e, 66, .0), q(1565 + 128*e, 30, -.04), q(1565 + 118*e, -22, .02)], .10, .16, keys=((0, 1.), (.4, .8), (1, .02)), swap={LACQUER: SECOND}, phase=PART, **HULL))
    hub = q(1611, 230, .02)
    for name, a, c, z in (('ShearL', (1706, 124), (1484, 346), .10), ('ShearR', (1504, 138), (1728, 348), -.10)):
        s = m.node(name, hub, **lean)
        s.merge(fold([q(*a, z), hub + (0, 0, z), q(*c, z + .06)], .165, .30, keys=((0, .62), (.42, 1.), (1, .02)), thick=((0, .8), (.5, 1), (1, .2)), tips=(.3, 0), phase=.0))
    m.soups['ShearL'].merge(joint(hub + (0, 0, .16), (0, 0, 1), .10, .20, 14))
    for side, e in (('L', -1), ('R', 1)):
        s = m.node('Foot' + side, (.36*e, .72, -.04))
        s.merge(joint((.36*e, .72, -.04), (1, 0, 0), .13, .30, 14))
        s.merge(fold([(.38*e, .74, -.02), (.44*e, .56, .08), (.46*e, .38, .02)], .13, .20, phase=PART, **HULL))
        s = m.node('Shin' + side, (.46*e, .40, .0), on='Foot' + side)
        s.merge(fold([(.46*e, .44, .02), (.48*e, .22, -.12), (.48*e, .04, -.10)], .105, .16, phase=PART, swap={LACQUER: SECOND}, **HULL))
        s.merge(fold([(.48*e, .07, -.22), (.49*e, .09, .06), (.52*e, .03, .42)], .13, .12, (0, 1, .2), keys=((0, .6), (.4, 1.), (1, .02)), phase=PART, **HULL))
    return m


FORMS = {'奶奶': ('Granny', granny, 0.), '熙': ('Herald', herald, 1.0), '区': ('Imp', imp, .84), '雨': ('Cloud', cloud, 0.)}


def gather(texts):
    """All forms in one machine, far enough apart that none shades another."""
    crowd = Machine()
    for i, text in enumerate(texts):
        name, make, pivot = FORMS[text]
        one, away = make(), np.array((30.*i, 0, 0))
        whole, loose = share(one)
        count = sum(one.triangles().values())
        print('GLB', text, count, 'triangles, %.0f%% are strokes' % (100*whole/(whole + loose)))
        if count > 24000:
            raise ValueError('Too many triangles')
        crowd.node(name, away, None, pivot=pivot, glyph=text)
        for piece, soup in one.soups.items():
            crowd.node(name + '_' + piece, one.at[piece] + away, name, **one.notes[piece]).merge(soup, place(away))
    return crowd


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    texts = [t for t in args[1:] if t in FORMS] or list(FORMS)
    crowd = gather(texts)
    build(crowd, 0 if 'draft' in args else 64, 1.0)
    save(crowd, str(Path(args[0])/('guests.glb' if len(texts) == len(FORMS) else 'guest_%s.glb' % FORMS[texts[0]][0].lower())), limit=96000)
