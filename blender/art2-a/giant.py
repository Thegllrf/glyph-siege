"""死: a giant three storeys high whose limbs are the strokes. Metres, the origin on the board under its middle.

1 is the shoulder beam. 2 is the left arm that reaches forward. 3, the bent one, is the hip and the left leg, wide
apart. 4 is the heart that hangs between them. 6 is the right leg with its foot turned up. 5 crosses it as the
right arm, raised with the fist. Head, horns, fists, claws and drums grow from ends and crossings.
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

RED = 'red'
HOW = dict(frame='coal', bevel=.026, plate='verm', rear='verm', rise=.05)


def drum(m, node, a, b, r, cap='gun', light=None):
    """A joint: a turned drum with a bolted cap in front."""
    a, b = Vector(a), Vector(b)
    m.put(node, 'coal', rod(a, b, r, n=28, bevel=.05))
    way = (b - a).normalized()
    m.put(node, cap, rod(b - way*.02, b + way*.07, r*.72, n=6, bevel=.03))
    m.put(node, light or 'soot', rod(b + way*.06, b + way*.10, r*.36, n=20, bevel=.02))


def make():
    m = Model('giant')
    m.strokes = ('giant_s',)
    m.scale = 1.15
    m.flank = .50
    m.lift = 1.

    def piece(name, at, stage=0, **notes):
        m.node(name, at)
        m.notes[name] = {'at': [float(x) for x in at], 'stage': stage, **notes}

    # 1 the shoulder beam: silkworm head, swallow tail.
    piece('giant_s1', (0, 4.45, -.1))
    limb(m, 'giant_s1', 'verm', curve([(-2.70, 4.30, -.40), (-1.75, 4.42, -.14), (-.50, 4.46, 0)], 5), (1.42, 1.18, .94, .84), (2.0, 1.85, 1.6, 1.5), (.52,), .10, .26, (-16, 0), (.16, .04), **HOW)
    limb(m, 'giant_s1', 'verm', curve([(.50, 4.46, 0), (1.75, 4.46, -.14), (2.78, 4.70, -.44)], 5), (.84, .94, 1.18, 1.46), (1.5, 1.6, 1.85, 2.1), (.48,), .10, .26, (0, 24), (.04, .16), **HOW)
    m.put('giant_s1', 'coal', box(1.3, .62, 1.24, .04), T(0, 4.46, 0))
    m.put('giant_s1', 'verm', box(.88, .84, 1.56, .03, cham=.18), T(0, 4.44, 0))        # the beam goes through under the head
    louvre(m, 'giant_s1', T(0, 4.42, .78), .44, .30, 3, .06, 'soot', 'gun')
    # 2 the left arm.
    arm = dict(role='arm', side=-1, pivot=[-.75, 4.1, .1])
    piece('giant_s2', (-1.45, 3.1, .6), **arm)
    limb(m, 'giant_s2', RED, curve([(-.60, 4.00, .10), (-1.25, 3.35, .55), (-2.00, 2.50, 1.30)], 5), (.62, .78, .92, 1.06), (.8, .95, 1.1, 1.25), (.40,), .11, .18, (18, 0), (.04, .12), paints=('blood', None), **HOW)
    # 3 hip and left leg.
    left = dict(role='leg', side=-1, pivot=[-.1, 3.0, 0.])
    piece('giant_s3', (-.7, 1.6, 0), **left)
    limb(m, 'giant_s3', RED, [(-1.14, 3.02, -.05), (.24, 3.02, -.02), (.0, 2.38, .14)], (.60, .74, .80), (1.0, 1.2, 1.15), (), .1, .19, tip=(.08, .04), **HOW)
    limb(m, 'giant_s3', RED, curve([(-.04, 2.27, .17), (-.42, 1.48, .36), (-1.08, .80, .22), (-1.86, .50, .0)], 5), (.80, .92, 1.0, 1.06, 1.12), (1.1, 1.3, 1.3, 1.45, 1.7), (.40,), .11, .21, (0, -18), (.04, .12), paints=('blood', None), **HOW)
    # 4 the heart.
    piece('giant_s4', (-1.0, 1.95, .1))
    limb(m, 'giant_s4', 'red', [(-1.34, 2.34, .10), (-.72, 1.62, .18)], (.46, .76), (.7, .95), (), .1, .16, (-24, 12), (.05, .10), **HOW)
    # 6 the right leg and its foot.
    right = dict(role='leg', side=1, pivot=[.98, 3.5, 0.])
    piece('giant_s6', (1.2, 1.9, 0), **right)
    limb(m, 'giant_s6', RED, [(.98, 3.74, 0), (.98, 2.00, .05)], (.78, .96), (1.1, 1.3), (), .1, .2, tip=(.05, .04), **HOW)
    limb(m, 'giant_s6', RED, [(.98, 1.88, .05), (.98, .50, .0), (2.04, .50, .16)], (.96, 1.06, .98), (1.3, 1.5, 1.6), (.60,), .10, .22, tip=(.04, .04), **{**HOW, 'plates': ['verm', None]})
    limb(m, 'giant_s6', RED, [(2.13, .50, .16), (2.44, .54, .16), (2.58, 1.50, .34)], (.98, .92, .44), (1.6, 1.5, .8), (), .1, .19, (0, 26), (.04, .08), **{**HOW, 'plate': None, 'rear': None})
    # 5 the right arm across it.
    fist = dict(role='arm', side=1, pivot=[.98, 2.45, .5])
    piece('giant_s5', (1.5, 2.8, .8), **fist)
    limb(m, 'giant_s5', RED, curve([(.34, 2.10, .98), (1.10, 2.52, 1.02), (1.85, 3.02, 1.06), (2.25, 3.40, 1.10)], 5), (.56, .74, .90, 1.02), (.6, .75, .92, 1.05), (.56,), .11, .17, (0, 0), (.10, .10), paints=('blood', None), **HOW)

    # Feet: three armoured toes, each with its claw, a spur at the heel and a guard over the ankle.
    toe = [(-.40, -.18), (-.40, .30), (.22, .32), (.60, .06), (.64, -.18)]
    nail = [(.30, -.17), (.36, .10), (.68, .06), (1.10, -.18)]
    for node, feet in (('giant_s3', ((-1.20, .30, -6), (-1.68, .24, -14), (-2.14, .24, -24))), ('giant_s6', ((.86, .20, -6), (1.42, .20, 0), (1.98, .20, 8)))):
        for x, y, a in feet:
            at = T(x, y, .74) @ R('y', a)
            m.put(node, 'red', keel(toe, .44, .11, bevel=.02), at)
            m.put(node, 'bone', keel(nail, .26, .08, bevel=.012), at)
    for node, at in (('giant_s3', T(-1.62, .40, -.66) @ R('y', 160)), ('giant_s6', T(1.10, .36, -.62) @ R('y', 180))):
        m.put(node, 'coal', keel([(-.2, -.30), (-.2, .30), (.30, .16), (.44, -.30)], .56, .14, bevel=.02), at)
        m.put(node, 'bone', keel(nail, .24, .08, bevel=.012), at)
    m.put('giant_s6', 'blood', keel([(-.1, -.30), (-.1, .34), (.16, .24), (.22, -.22)], .74, .12, bevel=.02), T(.98, 1.42, .72))
    m.put('giant_s6', 'gun', bolt(.13, .10), T(.98, 1.42, .93))
    for x, y in ((-2.45, 4.62), (-2.35, 4.02), (2.35, 4.98), (2.42, 4.28)):
        m.put('giant_s1', 'gun', bolt(.10, .08), T(x, y, .70 if x < 0 else .72) @ R('y', 10*np.sign(x)))
    # What is not a stroke: drums, pistons, head, fists, claws.
    piece('giant_j1', (0, 3.6, -.3), role='trunk')
    drum(m, 'giant_j1', (.98, 3.84, -.66), (.98, 3.84, .70), .33)
    m.put('giant_j1', 'coal', rod((-.10, 3.0, -.52), (.98, 3.0, -.42), .30, n=20))
    drum(m, 'giant_j1', (-.72, 4.02, -.55), (-.72, 4.02, .62), .30)
    for x in (.70, 1.26):
        piston(m, 'giant_j1', (x, 3.70, -.62), (x, 1.70, -.66), .10)
    piston(m, 'giant_j1', (-.15, 3.0, -.62), (-.95, 1.0, -.62), .11)
    piece('giant_j2', (.98, 2.45, .9), **fist)
    drum(m, 'giant_j2', (.98, 2.45, .5), (.98, 2.45, 1.46), .34, 'gun', 'amber')

    # Behind: an engine between the shoulder blades with two stacks, and spines down to the hip.
    m.put('giant_j1', 'coal', keel([(-.62, 4.10), (-.62, 4.80), (-1.00, 4.74), (-1.14, 4.40), (-1.00, 4.10)], .84, .18, bevel=.03))
    louvre(m, 'giant_j1', T(0, 4.42, -1.11) @ R('y', 180), .48, .40, 3, .10, 'soot', 'gun')
    for x in (-.60, .60):
        way = T(x, 4.66, -.92) @ R('x', -146) @ R('y', 10*np.sign(x)) @ S(.78)
        m.put('giant_j1', 'gun', lathe([(0, -.5), (.25, -.5), (.25, .2), (.31, .28), (.31, .62), (.22, .62), (.20, .3), (0, .3)], 12, .015), way)
        m.put('giant_j1', 'amber', lathe([(0, .30), (.19, .30), (.12, .36), (0, .37)], 12), way)
    for y, z in ((3.62, -.66), (3.22, -.62), (2.86, -.58)):
        m.put('giant_j1', 'bone', keel([(.1, -.18), (.1, .18), (-.26, .10), (-.62, .30), (-.34, -.14)], .22, .06, bevel=.012), T(.42, y, z))

    # The head of an ox, deep between the shoulders: one slit, two horns.
    piece('giant_h', (0, 5.2, .2), role='head')
    skull = [(-.30, 4.70), (.62, 4.70), (.98, 4.92), (.98, 5.16), (.70, 5.56), (.20, 5.74), (-.50, 5.60), (-.62, 5.10)]
    m.put('giant_h', 'coal', keel(skull, .84, .20, bevel=.03))
    m.put('giant_h', 'red', keel([(.20, 5.30), (1.10, 5.24), (.78, 5.62), (.22, 5.84), (-.58, 5.68), (-.62, 5.36)], .94, .24, bevel=.03))
    m.put('giant_h', 'amber', box(.62, .13, .20, .02), T(0, 5.14, .92))
    m.put('giant_h', 'coal', box(.50, .26, .30, .04, cham=.08), T(0, 4.84, .90))
    horn = curve([(.36, 5.42, .30), (.95, 5.42, .42), (1.32, 5.78, .62), (1.30, 6.30, .78)], 4)
    m.put('giant_h', 'bone', beam(horn, (.40, .36, .24, .05), (.40, .34, .22, .05), .09, bevel=.012, seg=1), both=True)
    m.put('giant_h', 'gun', beam(horn[:3], (.46, .43), (.46, .43), .10, bevel=.012, seg=1), both=True)

    piece('giant_f1', (-2.2, 2.1, 1.5), **arm)
    hand = T(-2.16, 2.30, 1.46) @ R('z', -34) @ R('x', 22)
    m.put('giant_f1', 'coal', box(.98, .46, .92, .05, cham=.12), hand)
    for i in range(3):
        a = hand @ T(-.34 + .34*i, -.18, .16) @ R('z', 13*(i - 1))
        m.put('giant_f1', 'gun', rod((-.15, 0, 0), (.15, 0, 0), .15, n=12), a)
        m.put('giant_f1', 'bone', keel([(-.16, .06), (.20, .06), (.26, -.38), (.06, -.98), (-.10, -.44)], .26, .07, bevel=.015), a)
    piece('giant_f2', (2.45, 3.7, 1.2), **fist)
    hand = T(2.60, 3.76, 1.16) @ R('z', -46)
    m.put('giant_f2', 'coal', box(1.22, .84, 1.16, .05, cham=.18), hand)
    m.put('giant_f2', 'red', slab([(-.66, -.2), (.66, -.2), (.60, .36), (-.60, .36)], .24, .03, cham=.10), hand @ T(0, -.05, .52))
    for i in range(4):
        m.put('giant_f2', 'bone', slab([(-.13, -.15), (.13, -.15), (.13, .15), (-.13, .15)], .34, .02, cham=.10), hand @ T(-.45 + .30*i, .34, .22) @ R('x', -90))
    return m


if __name__ == '__main__':
    run(make, 'giant', span=8.2, centre=(0, 3.1, 0), views=((0, 6), (38, 10), (-38, 10), (0, 43), (180, 10)), body=None, root='lord', lying=True, single=True)
