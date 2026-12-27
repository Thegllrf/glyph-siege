"""龍. The left half is its face: 立 is crest, brow, two burning eyes and snout, 月 the open jaw with the furnace
behind its bars, whose sides end in claws. The right half is its body: one coil from the horn down to the hook, with
fins along it. The rest of the body is a chain of links, see game/dragon/chain.gd.

    $S/blender-slots.sh blender/bone/build.sh dragon.py [show] [draft]

`show` writes the dragon as it stands in the game, for show.gd. Without it: the pieces for the game.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

HORN = ((0, .62), (.30, 1.04), (.62, .82), (1, .01))    # a stroke that ends in a point
SPUR = ((0, 1.), (.35, .95), (1, .05))                  # and how thin it gets
BEAM = ((0, .78), (.22, 1.04), (.78, 1.0), (1, .80))
EVEN = ((0, .8), (.25, 1.), (.75, 1.), (1, .8))
FRONT = np.array((0, .05, 1.))


def roof(swap=None):
    """An armour plate that lies over a stroke: a ridge, two broad faces, polished rims."""
    pts = [(.05, .60, LACQUER), (.80, .26, CUT), (1., .0, FLANK), (.92, -.42, STEEL), (-.92, -.42, FLANK), (-1., .0, CUT), (-.80, .26, LACQUER)]
    return np.array([p[:2] for p in pts]), [(swap or {}).get(p[2], p[2]) for p in pts], [True]*len(pts), [0, 1, 6]


def core(path, w, d, front=FRONT, mat=LIGHT):
    """As bone(), but no part of a stroke."""
    s = bone(path, w, d, front, 4, mat)
    s.uv2 = [[(u, PART) for u, _ in face] for face in s.uv2]
    return s


def claw(path, w, d, front=FRONT, phase=PART, mat=CUT):
    """A curved talon of polished metal."""
    return sweep([(*path[0], w, d), (*path[1], w*.72, d*.72), (*path[2], .006, .006)], (np.array([(-1, 0), (-.1, .9), (1, 0), (-.1, -.9)]), [mat, mat, FLANK, FLANK], [True]*4), front, 7, phase=phase)


def dragon(m):
    pieces = []

    def piece(name, at, stage=0, role='', **q):
        label = 'dragon_%02d_%s' % (len(pieces), name)
        s = m.node(label, at)
        m.notes[label] = dict(at=[float(x) for x in at], stage=stage, role=role, **q)
        pieces.append(name)
        return s

    def slab(path, w, d, keys=EVEN, thick=EVEN, skew=(.5, -.5), stations=6, **q):
        q.setdefault('section', lean_tier())
        return plate(path, w, d, FRONT, keys, thick, skew, stations=stations, fine=q.pop('fine', 2), **q)

    def talon(path, w, d, phase=0.):
        """The polished end of a stroke that is a claw."""
        return sweep([(*path[0], w, d), (*path[1], w*.80, d*.80), (*path[2], .006, .006)], (np.array([(-1, -.2), (-.05, .62), (1, -.2), (0, -.75)]), [CUT, CUT, FLANK, FLANK], [True]*4), FRONT, 8, phase=phase, caps=(FLANK, CUT))

    skull = dict(role='head', pivot=[-1.55, 3.9, -.5])
    full = dict(section=tier())
    # ---- 立
    s = piece('crest', (-1.5, 6.1, .3), **skull)       # 1, the dot: a horn that runs far back over the skull
    s.merge(slab([(-1.20, 5.72, 1.10), (-1.52, 6.36, .62), (-2.10, 7.24, -1.25)], .34, .56, HORN, SPUR, (.2, 0), stations=9, crisp=False, phase=0., **full))
    s = piece('brow', (-1.55, 5.5, .5), **skull)      # 2: two wings that meet over the eyes
    wings = ((0, .02), (.13, .90), (.29, 1.08), (.5, .86), (.71, 1.08), (.87, .90), (1, .02))
    deep = ((0, .06), (.13, .8), (.29, .95), (.5, 1.), (.71, .95), (.87, .8), (1, .06))
    s.merge(slab([(-3.20, 5.82, -.85), (-2.42, 5.53, .92), (-1.55, 5.46, 1.42), (-.68, 5.53, .92), (.10, 5.82, -.85)], .32, .98, wings, deep, (0, 0), stations=5, phase=.25, sink=0, caps=(FLANK, FLANK), tips=(0, 0), **full))
    s.merge(core([(-1.55, 5.4, .0), (-1.55, 4.7, -.20), (-1.55, 4.0, .0)], .15, .26, mat=FLANK))
    for name, e in (('eye_l', -1), ('eye_r', 1)):       # 3 and 4 slant like the eyes of an angry beast, and are its eyes
        s = piece(name, (-1.55 + .60*e, 4.75, .8), **skull)
        s.merge(slab([(-1.55 + 1.02*e, 5.26, .62), (-1.55 + .64*e, 4.78, .98), (-1.55 + .30*e, 4.30, 1.20)], .25, .34, ((0, .08), (.36, 1.), (.72, .86), (1, .10)), ((0, .4), (.5, 1), (1, .5)), (0, 0), stations=7, section=roof({LACQUER: CORE, FLANK: SHELL}), tips=(0, 0), sink=0))
    s = piece('snout', (-1.55, 4., .8), **skull)     # 5: the upper jaw, a beak thrown forward
    s.merge(slab([(-3.22, 4.10, -.60), (-2.38, 4.05, 1.16), (-1.55, 4.08, 2.45), (-.72, 4.05, 1.16), (.12, 4.10, -.60)], .34, 1.15, wings, deep, (0, 0), stations=5, phase=.25, sink=0, caps=(FLANK, FLANK), tips=(0, 0), **full))
    for e in (-1, 1):       # fangs
        s.merge(talon([(-1.55 + .60*e, 3.86, 1.76), (-1.55 + .58*e, 3.62, 1.98), (-1.55 + .48*e, 3.24, 2.08)], .14, .17))
    # ---- 月
    s = piece('claw_l', (-2.5, 1.8, .4), role='claw', side=-1., pivot=[-2.5, 3.4, .2])      # 6
    s.merge(slab([(-2.54, 3.46, .60), (-2.56, 2.7, .42), (-2.56, 1.84, .02)], .33, .72, ((0, .66), (.35, 1.05), (1, .74)), skew=(-.7, .5), phase=.75, **full))
    s.merge(slab([(-2.56, 1.96, .10), (-2.62, 1.36, .42), (-2.78, .70, 1.0)], .39, .66, ((0, .62), (.34, 1.05), (1, .62)), skew=(-.5, .5), phase=0., **full))
    s.merge(talon([(-2.70, .98, .86), (-2.86, .46, 1.35), (-3.14, -.10, 2.2)], .36, .52))
    s.merge(joint((-2.55, 1.88, -.14), (1, 0, 0), .27, .74, 20))
    s = piece('jaw', (-1.4, 3.2, .4))        # 7
    s.merge(slab([(-2.24, 3.20, .62), (-1.4, 3.18, .80), (-.10, 3.22, .62)], .215, .72, skew=(0, -.6), phase=.25, **full))
    s.merge(core([(-1.5, 3.9, -.2), (-1.5, 3.2, .0), (-1.5, 2.6, -.6)], .24, .24, mat=FLANK))
    s = piece('claw_r', (-.45, 1.8, .4), role='claw', side=1., pivot=[-.45, 3.2, .2])
    s.merge(slab([(-.42, 3.14, .60), (-.42, 2.5, .42), (-.42, 1.84, .02)], .33, .72, ((0, .66), (.35, 1.05), (1, .74)), skew=(-.7, .5), phase=.75, **full))
    s.merge(slab([(-.42, 1.96, .10), (-.42, 1.2, .52), (-.46, .26, 1.10)], .37, .68, ((0, .62), (.34, 1.05), (1, .72)), skew=(-.5, .7), phase=0., **full))
    s.merge(talon([(-.26, .44, 1.06), (-.86, .30, 1.42), (-1.70, .80, 2.15)], .34, .48))
    s.merge(joint((-.42, 1.88, -.14), (1, 0, 0), .27, .74, 20))
    for name, y, way in (('bar_u', 2.42, 1.), ('bar_d', 1.60, -1.)):        # 8 and 9 close the furnace. They part for the breath.
        s = piece(name, (-1.48, y, .3), role='bar', side=way)
        s.merge(slab([(-2.24, y, .16), (-1.48, y, .38), (-.72, y, .16)], .20, .50, skew=(0, 0), section=low_tier(), phase=.25, bow=.03, tips=(0, 0), sink=0))
    s = piece('furnace', (-1.48, 2., -.5), role='core')
    s.merge(ball((-1.48, 2.02, -.62), .62, CORE, 12, 22, (1, 1, .7)))
    s.merge(turn([(.62, -.10), (.74, -.10), (.80, .02), (.74, .14), (.66, .14), (.62, .04)], [STEEL, FLANK, CUT, CUT, STEEL, STEEL], [True]*6, 28, PART), place((-1.48, 2.02, -.62)))

    # ---- the right half. The body of the dragon is one coil: horn, bar, corner, bar, spine, foot, hook.
    X = .68
    s = piece('horn', (X, 5.7, .1), role='horn', side=1.)       # 10
    s.merge(slab([(X, 4.86, .46), (X + .03, 5.75, .14), (X + .20, 7.10, -1.75)], .35, .72, ((0, .85), (.32, 1.04), (.66, .80), (1, .01)), SPUR, (.4, 0), stations=9, crisp=False, phase=.0, **full))
    s = piece('wing', (1.9, 5.7, -.1), role='fin', side=0., pivot=[.8, 5.66, .1])     # 11
    s.merge(slab([(X + .34, 5.64, .20), (X + 1.22, 5.66, .12), (X + 2.72, 5.98, -1.45)], .29, .56, ((0, .70), (.34, 1.06), (.70, .84), (1, .01)), SPUR, (.3, 0), stations=8, phase=.5, **full))
    s = piece('coil_a', (1.7, 4.6, .4))       # 12: the bar and its corner
    s.merge(slab([(X - .24, 4.72, .46), (X + .5, 4.71, .60), (X + 1.30, 4.70, .64)], .285, .74, skew=(-.5, .2), phase=.25, **full))
    s.merge(slab([(X + 1.02, 4.72, .60), (X + 1.6, 4.73, .66), (X + 2.36, 4.80, .46)], .33, .86, ((0, .72), (.5, 1.05), (1, .66)), skew=(.3, -.7), phase=.75, **full))
    s.merge(slab([(X + 2.06, 4.66, .58), (X + 2.08, 4.2, .62), (X + 2.0, 3.56, .44)], .33, .76, skew=(-.7, .6), phase=0., **full))
    s = piece('coil_b', (1.6, 3.85, .3))      # 13
    s.merge(slab([(X + 1.96, 3.82, .34), (X + 1., 3.81, .44), (X - .16, 3.84, .30)], .24, .70, skew=(0, 0), phase=.25, **full))
    s = piece('spine', (X, 2.4, .0))         # 14, the long one: scale over scale down the back
    for a, b, z0, z1, k in ((4.10, 3.02, .44, .08, .75), (3.30, 2.22, .28, -.10, 0.), (2.50, 1.42, .20, .02, .75), (1.70, .66, .30, .36, 0.)):
        s.merge(slab([(X, a, z0 - .14), (X, a*.6 + b*.4, z0*.6 + z1*.4 + .14), (X, b, z1 + .10)], .39, .84, ((0, .60), (.42, 1.06), (.72, .92), (1, .44)), skew=(0, 0), phase=k, tips=(0, .55), **full))
    s.merge(bone([(X, 3.9, .1), (X, 2.4, -.35), (X + .08, .8, .0)], .17, .3, mat=LIGHT))
    s = piece('foot', (1.8, .6, .5))
    s.merge(slab([(X - .22, .74, .36), (X + .6, .54, .70), (X + 1.46, .50, .84)], .37, .95, ((0, .60), (.4, 1.04), (1, .84)), skew=(.9, .2), phase=.75, **full))
    s.merge(slab([(X + 1.12, .52, .74), (X + 1.8, .52, .80), (X + 2.54, .72, .54)], .41, .95, ((0, .72), (.4, 1.06), (1, .66)), skew=(.2, -.7), phase=0., **full))
    s.merge(joint((X + 2.16, .78, -.14), (.35, 0, -.94), .35, .9, 20))
    s = piece('hook', (3.2, 1.2, .4), role='hook', side=1., pivot=[X + 2.3, .7, .3])
    s.merge(slab([(X + 2.32, .60, .62), (X + 2.52, 1.04, .58), (X + 2.60, 1.60, .28)], .36, .60, ((0, .7), (.4, 1.04), (1, .62)), EVEN, skew=(.7, -.3), phase=0., **full))
    s.merge(talon([(X + 2.59, 1.36, .38), (X + 2.62, 1.95, .10), (X + 2.42, 2.66, -.60)], .30, .44))
    for i, y in enumerate((3.02, 2.27, 1.52)):      # 15 to 17: fins that sweep back from the spine
        s = piece('fin_%d' % (i + 1), (1.8, y, .1), role='fin', side=1. + i, pivot=[X + .3, y, .0])
        s.merge(slab([(X + .34, y, .12), (X + 1.10, y, .16), (X + 2.30 - .10*i, y + .13, -1.25)], .22, .50, ((0, .72), (.34, 1.04), (.72, .84), (1, .02)), SPUR, (.3, 0), stations=8, phase=.25, **full))

    # ---- armour that comes off. Below it lies the same stroke, burning.
    head = dict(role='head', pivot=skull['pivot'])
    loose = [('brow_l', 2, [(-1.82, 5.58, 1.46), (-2.42, 5.62, 1.14), (-3.00, 5.80, .10)], .35, head), ('brow_r', 1, [(-1.28, 5.58, 1.46), (-.68, 5.62, 1.14), (-.10, 5.80, .10)], .35, head),
             ('snout_l', 1, [(-1.80, 4.14, 2.06), (-2.40, 4.09, 1.52), (-3.02, 4.12, .40)], .36, head), ('snout_r', 2, [(-1.30, 4.14, 2.06), (-.70, 4.09, 1.52), (-.08, 4.12, .40)], .36, head),
             ('corner', 1, [(X + 1.20, 4.76, 1.04), (X + 1.7, 4.77, 1.08), (X + 2.46, 4.88, .84)], .38, {}), ('back_u', 2, [(X, 4.02, .90), (X, 3.5, .82), (X, 2.86, .58)], .43, {}),
             ('back_d', 1, [(X, 2.38, .64), (X, 1.9, .64), (X, 1.24, .60)], .43, {}), ('heel', 2, [(X + 1.30, .56, 1.26), (X + 1.8, .56, 1.28), (X + 2.56, .76, 1.02)], .44, {})]
    for name, stage, path, w, notes in loose:
        s = piece(name, path[1], stage, **notes)
        s.merge(plate(path, w, .42, FRONT, ((0, .50), (.38, 1.), (1, .36)), ((0, .6), (.4, 1), (1, .4)), (0, 0), section=roof(), stations=6, phase=.5 if name == 'corner' else 0., tips=(.1, .9)))
    return m


# ------------------------------------------------------------ the body behind it: y is up, it flies along +Z.
# All of it is no stroke. 20 and more: painted like a plate.

UP = (0, 1, 0)


SCALE = ((0, .62), (.42, 1.06), (.72, .92), (1, .44))      # the same as those of the spine


def link(s, o):
    """A piece of the body, as thick as the last long stroke: dark scales over a burning core."""
    o = np.array(o)
    s.merge(core([o + (0, -.10, -.62), o + (0, -.08, 0), o + (0, -.10, .66)], .22, .34, UP))
    for z in (.30, -.32):
        s.merge(plate([o + (0, -.02, z + .42), o + (0, .02, z + .06), o + (0, -.02, z - .44)], .36, .62, UP, SCALE, EVEN, (0, 0), section=lean_tier(), stations=4, fine=1, phase=20.25, tips=(0, .5), swap={LACQUER: SECOND}))
    s.merge(plate([o + (0, -.30, .52), o + (0, -.34, .0), o + (0, -.30, -.56)], .27, .30, (0, -1, 0), EVEN, EVEN, (0, 0), section=lean_tier(), stations=4, fine=1, phase=20.25, tips=(-.3, .5), swap={LACQUER: FLANK}))


def scale(s, o):
    """The armour over it: two scales like those of the spine, and the dorsal fin."""
    o = np.array(o)
    for z, k in ((.32, 20.25), (-.30, 20.)):
        s.merge(plate([o + (0, .13, z + .44), o + (0, .25, z + .08), o + (0, .19, z - .50)], .385, .46, UP, SCALE, EVEN, (0, 0), section=roof(), stations=4, fine=1, phase=k, tips=(0, .7)))
    s.merge(sweep([(*(o + (0, .40, .10)), .25, .06), (*(o + (0, .72, -.18)), .18, .05), (*(o + (0, 1.02, -.80)), .006, .006)], (np.array([(-1, 0), (-.2, 1), (1, 0), (-.2, -1)]), [LACQUER, CUT, CUT, LACQUER], [True]*4), (1, 0, 0), 6, phase=20.25))
    for e in (-1, 1):       # low fins
        s.merge(claw([o + (e*.33, .0, .10), o + (e*.52, -.06, -.22), o + (e*.62, -.04, -.74)], .11, .05, UP))


def haunch(s, o):
    """Both hind legs, folded back along the body, with three talons each. The joint is in the origin."""
    o = np.array(o)
    for e in (-1, 1):
        hip, knee, heel = (o + np.array(v)*(e, 1, 1) for v in ((.30, -.14, -.20), (.62, -.02, .46), (.66, -.16, -.62)))
        s.merge(plate([hip, (hip + knee)/2 + (e*.05, .04, 0), knee], .23, .34, (e*.7, .7, 0), EVEN, EVEN, (0, 0), section=lean_tier(), stations=4, phase=20.25))
        s.merge(plate([knee + (0, .02, .12), (knee + heel)/2 + (e*.08, .06, .10), heel], .27, .36, (e*.6, .8, 0), ((0, .6), (.3, 1.06), (1, .5)), EVEN, (0, 0), section=lean_tier(), stations=5, phase=20.))
        for a in (-.16, 0, .16):
            s.merge(claw([heel + (a*.5, .02, .10), heel + (a, .0, -.26), heel + (a*1.6, -.16, -.62)], .10, .09, UP))


def tail(s, o):
    """The last link: it narrows into three blades around a flame."""
    o = np.array(o)
    s.merge(plate([o + (0, .0, .62), o + (0, .04, .0), o + (0, .0, -.86)], .36, .56, UP, ((0, .66), (.3, 1.), (1, .28)), ((0, .8), (.3, 1.), (1, .4)), (0, 0), section=tier(), stations=6, phase=20., tips=(-.3, .4)))
    s.merge(core([o + (0, -.04, .7), o + (0, -.02, 0), o + (0, 0, -.7)], .18, .22, UP))
    s.merge(edge_blade(o + (0, .10, -.30), o + (0, 1.15, -2.6), (1, 0, 0), .40, .08, phase=20., count=14))
    for e in (-1, 1):
        s.merge(edge_blade(o + (e*.16, .0, -.36), o + (e*1.15, -.16, -2.1), (0, 1, 0), .30*e, .07, phase=20., count=12))
    s.merge(lamp(o + (0, .02, -.7), o + (0, .10, -2.0), .13, .10, UP, phase=PART, fine=8))


BODY = {'link': (link, 0), 'scale': (scale, 1), 'haunch': (haunch, 0), 'tail': (tail, 0)}


def chain(m):
    """Far from each other, or they would lie in each other's shadow."""
    for i, (name, (make, stage)) in enumerate(BODY.items()):
        at = (20. + 8*i, 5., 0.)
        s = m.node('%s_00_%s' % (name, name), at)
        m.notes['%s_00_%s' % (name, name)] = dict(at=[0., 0., 0.], stage=stage, role=name)
        make(s, at)


def trail(m):
    """The chain as it hangs behind the dragon, for the pictures. The same numbers as in chain.gd."""
    bulk = lambda i: 1.24 - .76*max(0., (i - 4)/10)**1.05
    line = curve([(2.75, .66, -.05), (3.75, .62, -1.05), (5.1, .85, -1.95), (6.5, 2.0, -2.1), (6.8, 3.8, -1.9), (5.8, 5.3, -1.8), (6.1, 6.9, -2.2), (7.8, 7.6, -3.0)], 400)
    way = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))))
    on_ = lambda t: np.array([np.interp(t, way, line[:, c]) for c in range(3)])
    s, at = m.node('Tail', (0, 0, 0)), 0.
    for i in range(14):
        far = 1.24*bulk(i)
        a, b = on_(at), on_(at + far)
        at += far
        z = unit(a - b)
        up = unit(np.array((0, .45, 1.)) - z*np.dot((0, .45, 1.), z))
        seat = place((a + b)/2, np.cross(up, z)*bulk(i), up*bulk(i), z*bulk(i))
        one = Soup()
        for make in [link, scale] + ([haunch] if i == 8 else []):
            make(one, (0, 0, 0))
        s.merge(one, seat)
        if i == 13:
            one = Soup()
            tail(one, (0, 0, 0))
            s.merge(one, seat @ place((0, 0, -.93)))


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    show = 'show' in args
    machine = dragon(Machine())
    whole, loose = share(machine)
    print('GLB of the volume of the character %.0f%% are strokes' % (100*whole/(whole + loose)))
    (trail if show else chain)(machine)
    if show:
        whole, loose = share(machine)
        print('GLB with the tail of 14 links %.0f%%' % (100*whole/(whole + loose)))
    build(machine, 0 if 'draft' in args else 48, 1.6)
    save(machine, str(Path(args[0])/('dragon_show.glb' if show else 'dragon.glb')), None, 90000 if show else 45000)
