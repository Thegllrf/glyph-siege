"""字骨變形: 車, 尸 and 死. The strokes are the machine: nothing stands behind them, what is not a stroke is a
joint, a wheel, a blade or the core, and grows out of the end or the crossing of strokes.

    Blender -t 4 --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/bone/machines.py -- <output folder> [車 尸 死] [draft]
"""
import sys
from math import cos, pi, radians, sin, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from ink import *

PART = 10.      # the phase of everything that is not a stroke


def wall(ridge=.10, crown=.30, fine=3):
    """A deep limb: a flank of car paint with a crease runs far back from the ridge in front."""
    pts, mats, hard = limb(ridge, crown, fine)
    keep = 2*fine + 4       # the shell up to its polished edges
    side = [(1.06, -.26, FLANK, False), (.98, -.50, FLANK, True), (.72, -.66, STEEL, True), (.60, -.66, LIGHT, True), (.55, -.73, FLANK, True), (.30, -1.0, STEEL, True)]
    back = [(-s, n, m, h) for (s, n, _, h), m in zip(side[::-1], (FLANK, LIGHT, STEEL, FLANK, FLANK, FLANK))]
    pts, mats, hard = list(map(tuple, pts[:keep - 1])), mats[:keep - 1], hard[:keep - 1]
    for s, n, m, h in side + back:
        pts.append((s, n)), mats.append(m), hard.append(h)
    return np.array(pts), mats, hard


def recolour(section, swap):
    return section[0], [swap.get(m, m) for m in section[1]], section[2]


# ------------------------------------------------------------ 車
# The character lies on the line of the machine: from the ram at the ground it sweeps up over the nose and the
# cabin to the tail. v is the way along that line, u the way across, lift the way out of it.
LINE = np.array(((0, 70), (.6, 64), (1.3, 48), (3., 32), (5.7, 12)), float)
_v = np.linspace(0, 5.7, 400)
_phi = np.radians(np.interp(_v, LINE[:, 0], LINE[:, 1]))
_step = _v[1] - _v[0]
_y = .42 + np.concatenate(([0], np.cumsum(np.cos(_phi[1:])*_step)))
_z = 2.55 - np.concatenate(([0], np.cumsum(np.sin(_phi[1:])*_step)))


def out(v):
    p = np.interp(v, _v, _phi)
    return np.array((0, sin(p), cos(p)))


def on(u, v, lift=0., back=0.):
    return np.array((u, np.interp(v, _v, _y), np.interp(v, _v, _z) - back)) + out(v)*lift


def lying(p, t=0):
    return out(np.interp(-p[2], -_z, _v))


def row(p, w, d):
    return (*p, w, d)


TIP = ((0, .74), (.24, 1.08), (.62, .78), (1, .02))         # a plate that ends in a point
HEEL = ((0, .55), (.55, 1.0), (.82, 1.08), (1, .60))        # heavy at its end
THIN = ((0, .8), (.25, 1.), (.7, .75), (1, .05))


def chariot():
    m = Machine()
    m.node('Armor')
    m.node('Iris', on(0, 2.92, -.40), 'Armor')
    m.node('Cart', (0, 1.60, .40), 'Armor')
    hub, radius = np.array((2.62, 1.60, .40)), 1.60
    both = lambda soup, piece: (soup.merge(piece), soup.merge(piece, MIRROR))

    # 1, the shoulders: two wings on the spine, swept back.
    s = m.node('Stroke_1', on(0, 4.62), 'Armor')
    both(s, plate([on(.10, 4.60, .05), on(1.0, 4.63, .08, .06), on(2.15, 4.86, .0, .62)], .50, .80, out(4.62), ((0, .58), (.62, 1.0), (.84, 1.08), (1, .55)), ((0, .7), (.6, 1), (1, .5)), (.2, -1.1), phase=.5))
    m.soups['Armor'].merge(joint(on(0, 4.60, -.1), (1, 0, 0), .24, .9))
    m.soups['Cart'].merge(joint((0, 1.35, 1.2), (1, 0, 0), .20, 1.6))
    # 2 and 3, the flanks: from the front two uprights, from the side the haunches of the machine.
    for name, e in (('Stroke_2', -1), ('Stroke_3', 1)):
        s = m.node(name, on(1.2*e, 2.9), 'Armor')
        flip = MIRROR if e < 0 else None
        s.merge(plate([on(1.28, 4.18, .04), on(1.22, 3.0, .12), on(1.17, 1.60, .04)], .45, 2.15, lying, ((0, .52), (.20, 1.0), (.80, 1.02), (1, .62)), ((0, .55), (.20, 1.0), (.55, .86), (1, .30)), (-1.0, .8), rake=-.75), flip)
        s.merge(bone([on(1.22, 3.9, -.5), on(1.16, 1.9, -.5)], .16, .35, out(2.9)), flip)
    m.soups['Stroke_3'].merge(plate([on(-1.0, 3.76, .0), on(0, 3.79, -.02), on(1.02, 3.80, .0)], .29, .85, out(3.75), ((0, .9), (.5, .82), (1, 1.)), skew=(.5, .0), phase=.25))
    # 4 lies deep in the cage and carries the core, 5 is its lip.
    s = m.node('Stroke_4', on(0, 2.92), 'Armor')
    s.merge(plate([on(-1.0, 2.90, -.22), on(0, 2.92, -.26), on(1.0, 2.90, -.22)], .24, .55, out(2.92), ((0, 1), (.5, .82), (1, 1)), skew=(0, 0), phase=.25))
    s = m.node('Stroke_5', on(0, 2.04), 'Armor')
    s.merge(plate([on(-1.0, 2.02, .02), on(0, 2.04, .02), on(1.0, 2.02, .02)], .30, .85, out(2.04), ((0, 1), (.5, .84), (1, 1)), skew=(0, 0), phase=.25))
    # 6, the axle: the face of the machine with its eyes, and two arms to the hubs.
    s = m.node('Stroke_6', on(0, 1.18), 'Armor')
    c = on(0, 1.18)
    s.merge(plate([on(-1.12, 1.20, .0, .10), on(0, 1.14, .10), on(1.12, 1.20, .0, .10)], .47, 1.0, out(1.18), ((0, .72), (.22, 1.05), (.5, .9), (.78, 1.05), (1, .72)), ((0, .7), (.22, 1), (.78, 1), (1, .7)), (-.5, .5), phase=.25))
    both(s, plate([(1.16, c[1] + .03, c[2] - .14), (1.9, c[1] + .12, c[2] - .42), (2.44, hub[1] - .22, hub[2] + .24)], .48, .92, out(1.18), ((0, .72), (.35, 1.05), (.8, .82), (1, .6)), skew=(-.6, .2)))
    both(s, bone([(.9, c[1], c[2] - .3), (1.8, c[1] + .1, c[2] - .5), (2.55, hub[1], hub[2])], .20, .30, out(1.18)))
    # 7, the spine: tail, keel and ram.
    s = m.node('Stroke_7', on(0, 2.6), 'Armor')
    s.merge(plate([on(0, 5.95, .10, .75), on(0, 5.2, .32, .08), on(0, 4.55, .46), on(0, 3.98, .48)], .37, 1.05, lying, ((0, .02), (.45, .82), (.80, 1.06), (1, .80)), ((0, .1), (.5, .8), (1, 1)), (0, .5), stations=16, crisp=False))
    s.merge(plate([on(0, 3.90, .50), on(0, 2.9, .50), on(0, 1.72, .50)], .34, .85, lying, ((0, .86), (.2, .96), (.8, 1.06), (1, .90)), ((0, .9), (.5, 1), (1, .95)), (-.5, .5), stations=16, crisp=False))
    s.merge(plate([on(0, 1.64, .52), on(0, 1.05, .56), on(0, .5, .52), (0, .20, 4.10)], .60, 1.05, lying, ((0, .66), (.30, 1.06), (.52, .92), (1, .01)), ((0, 1.), (.35, 1.), (1, .03)), (-.5, 0), stations=20, crisp=False))
    both(s, lamp(on(.08, .60, 1.00), on(.42, 1.36, .915), .075, .075, out(.9)))
    s.merge(bone([on(0, 4.8, .0), on(0, 3.0, .0), on(0, 1.3, .0)], .15, .5, lying, 12))

    # The core sits where 4 and 7 cross.
    core, face = on(0, 2.92, -.40), out(2.92)
    frame = place(core, x=(1, 0, 0), y=np.cross(face, (1, 0, 0)), z=face)
    m.soups['Iris'].merge(ball(core, .74, CORE, 16, 36))
    m.soups['Iris'].merge(turn([(.74, .12), (.81, -.02), (.74, -.16), (.68, -.16), (.65, -.02), (.68, .12)], [FLANK, FLANK, CUT, STEEL, LIGHT, CUT], [True]*6, 56, PART), frame)

    for e, side in ((-1, 'L'), (1, 'R')):
        flip = MIRROR if e < 0 else None
        axis = unit((1, -.06, .20))
        up = unit(np.array((0, 1, 0)) - axis*axis[1])
        seat = place(hub, x=np.cross(up, axis), y=up, z=axis)
        s = m.node('Wheel' + side, hub*(e, 1, 1), 'Cart')
        r = radius
        rim = turn([(r - .30, -.36), (r - .12, -.40), (r - .02, -.28), (r, -.05), (r - .05, -.03), (r - .05, .03), (r, .05), (r - .02, .28), (r - .11, .37), (r - .16, .37), (r - .23, .26), (r - .33, .20)],
                   [STEEL, RUBBER, RUBBER, RUBBER, LIGHT, RUBBER, RUBBER, RUBBER, CUT, LACQUER, FLANK, STEEL], [True, False, False, False, True, True, False, False, True, True, False, True], 96, PART)
        w = Soup().merge(rim, seat)
        w.merge(turn([(r - .34, .05), (r - .34, .15), (r - .40, .15), (r - .40, .05)], [LIGHT]*4, [True]*4, 96, PART), seat)
        w.merge(turn([(.02, .50), (.10, .50), (.13, .56), (.21, .52), (.25, .40), (.40, .24), (.42, -.40), (.02, -.40)], [LIGHT, STEEL, CUT, FLANK, SECOND, CUT, STEEL, STEEL], [True]*8, 48, PART), seat)
        for i in range(6):      # six falling strokes
            a = i*tau/6
            ray = [(.26, .02, .22), (.60, .20, .20), (.95, .18, .14), (r - .30, -.06, .06)]
            w.merge(plate([(x*cos(a) - y*sin(a), x*sin(a) + y*cos(a), z) for x, y, z in ray], .24, .26, (0, 0, 1), ((0, .7), (.4, 1.05), (1, .30)), section=lean_tier(), stations=16, phase=PART, skew=(0, -.5), sink=0, fine=4, bow=.05, crisp=False, tips=(0, 0)), seat)
        s.merge(w, flip)

        # The blades grow out of the ends of 1 and lie folded back along the tail.
        end = on(2.10, 4.85, -.05, .62)
        root, elbow, hand = end + (-.12, .0, .06), end + (.08, .02, -.20), end + (.18, .03, -.48)
        flat = unit((-.70, .70, .1))
        s = m.node('Arm' + side, root*(e, 1, 1), 'Armor')
        s.merge(joint(root, (1, .1, .5), .25, .86), flip)
        s = m.node('Fore' + side, elbow*(e, 1, 1), 'Arm' + side)
        s.merge(sweep([(*(root + (.02, 0, 0)), .13, .13), (*elbow, .16, .16), (*hand, .13, .13)], recolour(limb(fine=1), {LACQUER: STEEL}), (0, 1, 0), 6, phase=PART), flip)
        s = m.node('Rail' + side, hand*(e, 1, 1), 'Fore' + side)
        s.merge(plate([hand + (-.02, -.02, .10), hand + (.06, .10, -.22), hand + (.16, .24, -.62)], .30, .30, flat, phase=PART, skew=(.5, -.8), stations=8), flip)
        s.merge(edge_blade(hand + (.13, .19, -.50), hand + unit((.32, .42, -1))*4.7, flat, .54, .12, count=30), flip)
        s = m.node('Fin' + side, hub*(e, 1, 1), 'Cart')
        s.merge(joint(hub - axis*.44, axis, .33, .30), flip)
    return m


# ------------------------------------------------------------ 尸

def corpse():
    m = Trooper('尸', (1.4, 1.36), tempo=6.5, stride=.20, step=.10)
    # It drags itself along: the back rolls, the front claw reaches ahead, rears up for the blow and comes down.
    m.joint('body', (0, .7, -.3), None, bob=((3, 0, 0), (0, .03, 0)), sin=((0, 0, 4), (.03, 0, 0)), warn=((-20, 0, 4), (0, .10, -.16)), strike=((24, 0, -5), (0, -.10, .34)),
            hit=((-14, 0, 7), (0, 0, -.12)), fall=((30, 0, 14), (0, -.34, .10)))
    lean = radians(24)
    face = np.array((0, sin(lean), cos(lean)))
    q = lambda u, v, lift=0.: np.array((u, .04 + v*cos(lean), .45 - v*sin(lean))) + face*lift
    # Its hunch goes straight towards the high camera: from there the character stays square, from the low one the back is a hump.
    up = np.array((0, sin(radians(44)), cos(radians(44))))
    m.joint('claw', q(-.64, 1.36, .05), 'body', 0., warn=((-46, 0, -10), (0, .10, 0)), strike=((26, 0, 6), (0, 0, .10)))
    m.joint('arm', q(.70, 1.46, .0) - up*.1, 'body', pi, sin=((-9, 0, 0), (0, 0, 0)), warn=((-30, 0, 12), (0, 0, 0)), strike=((34, 0, -8), (0, 0, .06)))
    m.joint('jaw', q(0, 1.2, .1), 'body', idle=((5, 0, 0), (0, 0, 0)), warn=((-26, 0, 0), (0, -.02, .02)), strike=((14, 0, 0), (0, 0, .04)))
    a = dict(front=face, section=lean_tier(), sink=0, stations=5, fine=1, tips=(0, .2), caps=(FLANK, FLANK))
    # The ridge of the bars lies low, so that their broad face looks up to the light and the camera.
    bar = dict(a, section=low_tier(), phase=1.25, fine=2, bow=.03, tips=(0, 0))
    # 1: brow and back with two slanted eyes, then the corner and the short arm.
    m.add(plate([q(-.80, 1.34, -.02) - up*.10, q(-.42, 1.39, .04) + up*.12, q(-.04, 1.42, .08) + up*.34, q(.36, 1.45, .05) + up*.20, q(.70, 1.47, .0) - up*.12], .225, .70, keys=((0, .5), (.25, .95), (.5, 1.04), (.75, .95), (1, .8)), thick=((0, .35), (.25, .9), (.5, 1.15), (.8, .9), (1, .5)), skew=(.5, -.3), **dict(bar, stations=7)))
    m.add(plate([q(.70, 1.58, -.02) - up*.12, q(.71, 1.10, .18) - up*.04, q(.66, .62, .20) - up*.06], .22, .55, keys=((0, .7), (.3, 1.08), (1, .55)), skew=(-.6, .5), phase=1., **a), 'arm')
    for e in (-1, 1):
        m.add(lamp(q(-.03 + .08*e, 1.32, .42) + up*.29, q(-.03 + .36*e, 1.46, .37) + up*(.18 + .03*e), .055, .06, face, fine=7, phase=1.))
    m.add(plate([q(-.48, .86, .02), q(.0, .84, .0) - up*.10, q(.60, .86, -.04)], .165, .56, skew=(0, 0), keys=((0, 1), (.5, .85), (1, 1)), **dict(bar, phase=2.25)))       # 2: hip
    # 3: thigh and shin. It stands on it.
    stand = m.stance(q(0, 1.3)[1])
    m.add(plate([q(-.64, 1.46, .0) - up*.04, q(-.70, 1.06, .26), q(-.66, .68, .28)], .23, .60, keys=((0, .7), (.3, 1.06), (1, .8)), skew=(-.7, .5), phase=3., **a), 'claw', stand)
    m.add(plate([q(-.67, .64, .26), q(-.80, .26, .20), q(-1.36, -.36, .66)], .21, .44, keys=((0, .75), (.35, 1.04), (1, .02)), thick=((0, .9), (.3, 1), (1, .05)), skew=(-.5, 0), front=face, section=lean_tier(), sink=0, stations=7, fine=1, tips=(.1, 0), crisp=False, caps=(FLANK, FLANK), phase=3.), 'claw', stand)
    for e in (-1, 1):       # fangs
        m.add(sweep([(*q(.02 + .30*e, 1.25, .16), .075, .07), (*q(.02 + .28*e, 1.14, .22), .05, .05), (*q(.02 + .22*e, 1.04, .24), .004, .004)], (np.array([(-1, 0), (0, 1), (1, 0), (0, -1)]), [CUT]*4, [False]*4), face, 4, phase=PART), 'jaw')
    # The haunches: knees high beside the back, feet far behind it.
    leg = (np.array([(cos(t), sin(t)) for t in np.linspace(0, tau, 8, endpoint=False)]), [SECOND]*4 + [FLANK]*4, [False]*8)
    for e, name in ((1, 'right'), (-1, 'left')):
        m.joint(name, (.40*e, .72, -.10), 'body', pi*.5 if e > 0 else pi*1.5)
        m.add(sweep([(.40*e, .72, -.10, .15, .17), (.62*e, 1.06, -.50, .21, .23), (.62*e, .84, -.86, .13, .15), (.60*e, .34, -.80, .11, .12), (.62*e, .0, -.52, .012, .02)], leg, (0, .4, 1), 10, phase=PART), name, m.stance(.80))
    return m


# ------------------------------------------------------------ 死

APART = .58     # how far the right half of 死 stands from the left

def giant():
    """Every limb is bare steel with a burning groove, covers of lacquer lie on it. Those of stage 1 and 2 are shot off."""
    m = Machine()
    front = np.array((0, .06, 1.))
    pieces = []

    def piece(name, at, stage=0, role='', **q):
        label = 'giant_%02d_%s' % (len(pieces), name)
        s = m.node(label, at)
        m.notes[label] = dict(at=[float(x) for x in at], stage=stage, role=role, **q)
        pieces.append(name)
        return s
    drum = lambda *q: joint(*q, 28, FLANK)
    full = dict(front=front, stations=10)
    bare = dict(front=front, stations=6, section=groove(), fine=1, caps=(FLANK, FLANK), sink=.03, phase=.25, tips=(.1, .15), keys=((0, .74), (.24, 1.), (.74, .95), (1, .76)))
    cover = lambda path, h, w, d, **q: plate(raised(path, h, front), w, d, **{**dict(front=front, stations=8, keys=((0, .74), (.22, 1.04), (.74, .96), (1, .78)), thick=((0, .75), (.2, 1.), (.8, 1.), (1, .7)), tips=(.22, .34), caps=(FLANK, FLANK)), **q})
    # The lines of the limbs, for them and for their covers. The right half stands APART from the left.
    arm = [(-.98, 4.62, .40), (-1.12, 4.1, .66), (-1.40, 3.62, .84)]
    claw = [(-1.40, 3.66, .90), (-1.85, 3.05, 1.20), (-2.95, 2.02, 2.25)]
    thigh = [(-.02, 4.08, .15), (-.06, 3.2, .48), (-.40, 2.36, .72)]
    shin = [(-.40, 2.24, .78), (-.72, 1.62, .62), (-1.30, .92, .32)]
    cleaver = [(1.50, 3.28, 1.10), (2.15, 3.70, 1.45), (3.0, 4.28, 1.70)]
    post = [(.66, 4.62, .20), (.64, 3.6, .43), (.62, 2.62, .58)]
    shank = [(.62, 2.48, .66), (.64, 1.75, .38), (.76, .98, -.14)]
    # 1: the yoke, shoulders and brow in one. Two slanted eyes burn in its middle.
    s = piece('stroke1', (0, 4.95, .5))
    s.merge(plate([(-1.22, 4.98, .80), (0, 4.88, 1.10), (1.22, 5.00, .80)], .60, 1.10, front, ((0, .74), (.24, 1.0), (.5, .93), (.76, 1.0), (1, .74)), ((0, .75), (.24, 1.), (.76, 1.), (1, .75)), (-.6, .6), phase=.25))
    beam = {e: [np.array(curve([(1.02*e, 5.0 + y, .70), (2.15*e, 5.12 + y, .35), (3.72*e, 4.42 + y, -.72)], [t]))[0] for t in np.linspace(0, 1, 101)] for e, y in ((-1, 0), (1, .04))}
    # The last of three plates of the shoulder is the stroke itself and runs out in a point.
    lame = lambda e, from_, to, lift, wide, thick_, ends, deep, **q: plate([beam[e][int(100*t)] + np.array((0, .22*lift, lift)) for t in (from_, (from_ + to)/2, to)], wide, thick_, front, ends, deep, **{**dict(skew=(-.15*e, .3*e), tips=(.0, .62), stations=8, caps=(FLANK, FLANK), sink=.10), **q})
    SWELL = ((0, .70), (.72, 1.08), (1, .98))       # widest at its outer end, so that the next one comes out from under it
    for e in (-1, 1):
        s.merge(plate([beam[e][0], beam[e][34], beam[e][68]], .36, .86, **dict(bare, tips=(0, 0))))
        s.merge(lame(e, .55, 1., .0, .52, .92, ((0, 1.0), (.30, 1.0), (1, .02)), ((0, .9), (.4, 1.), (1, .06))))
    s.merge(bone([(-2.0, 4.9, .0), (0, 4.9, .3), (2.0, 4.95, .0)], .20, .4, mat=FLANK))
    for e in (-1, 1):
        s.merge(lamp((.15*e, 4.76, 1.60), (.94*e, 5.08, 1.40), .10, .09, front))
    # 2: the left arm hangs from it and ends in a blade.
    left = dict(role='arm', side=-1., pivot=[-.95, 4.6, .3], knee=[-1.40, 3.64, .75])
    s = piece('stroke2', (-1.6, 3.7, .7), **left)
    s.merge(plate(arm, .42, .72, **{**full, 'keys': ((0, .74), (.3, 1.05), (1, .78))}))
    s.merge(plate(claw, .36, .52, **dict(bare, keys=((0, .62), (.22, 1.08), (1, .01)), thick=((0, .9), (.22, 1), (1, .05)), stations=8)).below())
    s.merge(drum((-1.40, 3.64, .70), (.8, .5, 0), .30, .82))
    s.merge(drum((-.98, 4.52, .20), (0, 0, 1), .32, 1.0))
    # 3: the rib from the arm to the hip, the corner, and the left leg.
    walk = dict(role='leg', side=-1., pivot=[-.1, 3.7, .0], knee=[-.38, 2.28, .62])
    s = piece('stroke3', (-.6, 2, .5), **walk)
    s.merge(plate([(-1.12, 3.40, .30), (-.5, 3.55, .25), (.04, 3.72, .20)], .28, .65, skew=(.6, 0), **full))
    s.merge(plate(thigh, .37, .98, **bare))
    s.merge(plate(shin, .42, .92, **bare).below())
    s.merge(plate([(-1.28, .98, .50), (-1.75, .52, .95), (-2.90, .05, 2.05)], .45, .62, keys=((0, .62), (.24, 1.08), (1, .01)), thick=((0, .9), (.24, 1), (1, .05)), skew=(-.4, 0), **full).below())
    s.merge(drum((-.38, 2.28, .55), (1, .2, 0), .40, 1.10))
    s.merge(drum((-1.30, .96, .30), (1, .5, .2), .28, .92).below())
    # 4: the dot is the heart. It hangs in the ribs.
    s = piece('stroke4', (-1.05, 2.75, .4))
    s.merge(plate([(-1.50, 3.02, .20), (-1.18, 2.72, .42), (-.80, 2.28, .30)], .30, .42, front, ((0, .02), (.5, 1.), (.75, 1.05), (1, .4)), ((0, .1), (.5, 1), (1, .5)), (0, .5), swap={LACQUER: CORE, FLANK: SHELL}, stations=10))
    # 5: the right arm is raised, heavy as a cleaver at its end.
    right = dict(role='arm', side=1., pivot=[.7 + APART, 2.85, .2], knee=[1.52 + APART, 3.30, .85])
    s = piece('stroke5', (1.5 + APART, 3.3, .8), **right)
    s.merge(plate([(.74, 2.86, .45), (1.15, 3.08, .80), (1.55, 3.34, 1.05)], .33, .58, **full))
    s.merge(plate(cleaver, .60, .42, keys=((0, .50), (.30, .82), (.78, 1.12), (1, .72)), thick=((0, 1), (.6, .8), (1, .4)), skew=(.4, -1.1), phase=.5, **full).below())
    s.merge(drum((1.52, 3.30, .85), (.4, -.8, 0), .27, .78))
    s.merge(drum((.72, 2.84, .20), (0, .3, 1), .33, 1.0))
    # 6: the right leg, the long foot and the hook.
    stand = dict(role='leg', side=1., pivot=[.6 + APART, 4.2, .0], knee=[.63 + APART, 2.55, .45])
    s = piece('stroke6', (1.2 + APART, 2.4, .4), **stand)
    s.merge(plate(post, .37, .98, **bare))
    s.merge(plate(shank, .42, .92, **bare).below())
    s.merge(plate([(.62, .78, .05), (1.35, .46, .55), (2.36, .40, 1.15)], .40, .85, keys=((0, .70), (.22, 1.04), (.72, .92), (1, .62)), skew=(.8, -.5), **full).below())
    s.merge(plate([(2.30, .36, 1.18), (2.70, .95, 1.35), (2.86, 2.45, .95)], .38, .60, keys=((0, .70), (.26, 1.06), (1, .01)), thick=((0, 1), (.3, .95), (1, .05)), skew=(.6, 0), **full).below())
    s.merge(drum((.63, 2.55, .40), (1, 0, 0), .40, 1.04))
    s.merge(drum((.72, .90, -.12), (1, .3, 0), .32, 1.0).below())
    s.merge(drum((2.34, .45, 1.0), (.3, .5, 1), .24, .8).below())
    s.merge(drum((.66, 4.50, .10), (0, 0, 1), .34, 1.2))
    # The covers. First the middle plates of the shoulders with their horns, a shin, a thigh and the edge of the claw go, then the rest.
    for e, side in ((-1, 'left'), (1, 'right')):
        s = piece('lame_' + side, (2.1*e, 5.3, .5), 1)
        s.merge(lame(e, .26, .67, .25, .68, 1.06, SWELL, ((0, .9), (.45, 1.), (1, .85))))
        s.merge(plate([(1.75*e, 5.52, .10), (2.45*e, 5.78, -.25), (3.55*e, 6.30, -1.25)], .30, .50, (0, .5, 1), ((0, .5), (.3, 1.), (1, .02)), ((0, .6), (.3, 1), (1, .05)), (.6*-e, 0)))
        s = piece('crown_' + side, (1.5*e, 5.2, .9), 2)
        s.merge(lame(e, .03, .36, .48, .80, 1.14, SWELL, ((0, .9), (.4, 1.), (1, .9)), phase=.75))
    s = piece('guard', (-2.1, 2.9, 1.5), 1, **left)
    s.merge(cover(claw, .22, .47, .36, keys=((0, .62), (.24, 1.06), (1, .10)), thick=((0, .9), (.24, 1), (1, .1)), tips=(.2, 0)).below())
    s = piece('greave_left', (-.8, 1.6, 1.0), 1, **walk)
    s.merge(cover(shin, .40, .54, .50, phase=.75).below())
    s = piece('cuisse_right', (.64 + APART, 3.6, .9), 1, **stand)
    s.merge(cover(post, .40, .46, .50, phase=.75))
    s = piece('cuisse_left', (-.1, 3.2, .9), 2, **walk)
    s.merge(cover(thigh, .40, .46, .50, phase=.75))
    s = piece('greave_right', (.66 + APART, 1.8, .8), 2, **stand)
    s.merge(cover(shank, .40, .54, .50, phase=.75).below())
    for label, soup in m.soups.items():
        if label.endswith(('stroke5', 'stroke6', 'cuisse_right', 'greave_right')):
            soup.v = [(x + APART, y, z) for x, y, z in soup.v]
    return m


def share(machine):
    """The volume of the strokes and of all the rest, piece by piece."""
    total = [0., 0.]
    for soup in machine.soups.values():
        for loose in (0, 1):
            pick = [i for i, u in enumerate(soup.uv2) if (u[0][1] >= 9.5) == bool(loose)]
            if pick:
                part = Soup()
                part.v, part.f = soup.v, [soup.f[i] for i in pick]
                total[loose] += abs(volume(part))
    return total


MODELS = {'車': ('chariot', chariot, 60000), '尸': ('corpse', corpse, 2500), '死': ('giant', giant, 60000)}

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    for text in [a for a in args[1:] if a in MODELS] or MODELS:
        name, make, limit = MODELS[text]
        machine = make()
        build(machine, 0 if 'draft' in args else 64, .5 if text == '尸' else (1.8 if text == '死' else 1.2))
        whole, loose = share(machine)
        print('GLB of the volume of', name, '%.0f%% are strokes' % (100*whole/(whole + loose)))
        save(machine, str(Path(args[0])/(name + '.glb')), 'Chassis' if text == '車' else None, limit)
