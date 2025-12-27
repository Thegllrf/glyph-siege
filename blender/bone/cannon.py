"""字骨變形 炮: a siege gun on tracks whose body is the character.

火 is the gun carriage: the long stroke is its spine and left trail, the falling stroke the right trail, the two dots
hold the recoil cylinders. The barrel leaves the head of the spine. 包 is the armour beside it: 勹 the gun shield that
folds over, 巳 the loader with the next shell in its chamber, its long hook the plough on the ground.

    blender-slots.sh blender/bone/build.sh cannon.py [draft]
"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from machines import *

# The character leans back like the front of an assault gun: v is the way up along it, u the way across, lift the way out.
SLOPE = np.array(((0, 50), (1.2, 46), (3., 33), (5.4, 20)), float)
V = np.linspace(0, 5.6, 400)
PHI = np.radians(np.interp(V, SLOPE[:, 0], SLOPE[:, 1]))
Y = .10 + np.concatenate(([0], np.cumsum(np.cos(PHI[1:])*(V[1] - V[0]))))
Z = 2.05 - np.concatenate(([0], np.cumsum(np.sin(PHI[1:])*(V[1] - V[0]))))


def out(v):
    p = np.interp(v, V, PHI)
    return np.array((0, sin(p), cos(p)))


def on(u, v, lift=0., back=0.):
    return np.array((u, np.interp(v, V, Y), np.interp(v, V, Z) - back)) + out(v)*lift


def lying(p, t=0):
    return out(np.interp(-p[2], -Z, V))


SPINE = -1.62                                   # where the spine of 火 stands
TURN = np.array((SPINE, 3.62, -2.76))           # the foot of the turntable
GUN = TURN + (0, 1.16, 0)                       # the trunnion
AIM = unit((-.70, .50, .50))                    # where the gun rests
FLAT = unit((AIM[0], 0, AIM[2]))
TRACK, WIDE = 2.72, .42                         # the middle and half the width of a track
WHEELS = ((.72, 1.04, .42), (.10, .58, .48), (-.98, .58, .48), (-2.06, .58, .48), (-2.75, 1.06, .42))
LINKS = 30

TIP = ((0, .74), (.24, 1.08), (.62, .84), (1, .02))
FULL = ((0, .82), (.2, 1.), (.8, 1.), (1, .82))


def calm(side=1, slope=.10, ratio=.4):
    """One broad quiet face, nearly flat, with the fold near one edge. One gold line, a dark chamfer, one lit slot."""
    half = [(.76, .28, CUT), (.83, .19, SECOND), (1., -.06, LIGHT), (.95, -.14, FLANK), (.92, -.50, STEEL), (.62, -.84, FLANK), (.30, -1., FLANK)]
    pts = [(-.50*side, .28 + 1.26*slope*ratio, LACQUER)] + half
    pts += [(-half[i][0], half[i][1], half[i - 1][2] if i else LACQUER) for i in range(len(half) - 1, -1, -1)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [0, 1, len(pts) - 1]


def bright(p, t=0):
    """The faces look up by about 30 degrees: there the paint sees the light in both cameras."""
    a = .5*np.arcsin(lying(p)[1]) + .5*radians(22)
    return np.array((0, sin(a), cos(a)))


def shell(path, w, d, keys, thick, side=1, **more):
    """A stroke of a few broad plates, folded where the keys are."""
    return plate(path, w, d, bright, keys, thick, section=calm(side, ratio=w/d), **{'skew': (0, 0), 'stations': 8, 'phase': .25, **more})


def web(x, w, outline, inset=.09, face=SECOND, phase=0.):
    """A flat plate seen from the side: its outline in (z, y), w half its thickness, with a broad bevel."""
    p = np.array(outline, float)
    mid = p.mean(0)
    if np.sum(p[:, 0]*np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1)*p[:, 1]) < 0:
        p = p[::-1]
    small = p + np.array([unit(mid - q) for q in p])*inset
    n = len(p)
    rings = ((small, w), (p, w*.62), (p, -w*.62), (small, -w))
    verts = [(x + h, q[1], q[0]) for ring, h in rings for q in ring]
    faces, paint, sharp = [], [], []
    for i, m in enumerate((CUT, FLANK, CUT)):
        for j in range(n):
            k = (j + 1) % n
            faces.append((i*n + j, (i + 1)*n + j, (i + 1)*n + k, i*n + k)), paint.append(m)
            sharp += [(i*n + j, i*n + k), ((i + 1)*n + j, (i + 1)*n + k), (i*n + j, (i + 1)*n + j)]
    faces += [tuple(range(n)), tuple(range(4*n - 1, 3*n - 1, -1))]
    paint += [face, face]
    s = Soup().add(verts, faces, paint, [[(m, .5)]*len(f) for f, m in zip(faces, paint)], [[(.5, phase)]*len(f) for f in faces], sharp)
    if volume(s) < 0:
        s.f = [tuple(reversed(f)) for f in s.f]
    return s


def at(v, lift):
    """The same place as `on`, for the outline of a web."""
    p = on(0, v, lift)
    return p[2], p[1]


def housing(s, x, w, e, outline, line, wide):
    """What runs back behind a stroke: a flat box with an armour plate on its outer side."""
    s.merge(web(x, w, outline))
    line = [np.array(p) + (e*w*.95, 0, 0) for p in line]
    s.merge(plate(line, wide, .24, (e, 0, 0), ((0, .5), (.3, 1.), (.75, .95), (1, .50)), section=calm(e), skew=(-.5*e, .7*e), phase=.75, stations=10))


def fire(m):
    """火: two dots on the recoil cylinders, the spine with the left trail, the right trail."""
    s = m.node('Stroke_1', on(-2.4, 3.4), 'Armor')
    s.merge(shell([on(-2.40, 4.24, .08), on(-2.56, 3.56, .24), on(-2.84, 2.68, .08)], .43, 1.05, ((0, .20), (.40, 1.), (.72, 1.06), (1, .40)), ((0, .3), (.4, 1), (.8, .95), (1, .5)), -1, skew=(.2, .9)))
    housing(s, -2.60, .30, -1, [at(3.90, -.05), at(2.86, -.05), at(2.62, -.50), (-1.75, 1.66), (-2.20, 1.92), (-1.98, 2.24), (-1.00, 2.92)], [(-2.62, 2.36, .05), (-2.64, 2.42, -.70), (-2.62, 2.18, -1.85)], .40)
    s = m.node('Stroke_2', on(-.8, 3.5), 'Armor')
    s.merge(shell([on(-.38, 4.44, .08), on(-.64, 3.72, .24), on(-1.02, 2.90, .08)], .40, 1.75, ((0, .52), (.30, 1.06), (.62, .92), (1, .10)), ((0, .5), (.35, 1), (.8, .8), (1, .3)), 1, skew=(-.7, -.2)))
    s = m.node('Stroke_3', on(SPINE, 3.), 'Armor')
    # The spine: a hood over a long plate, and behind them the web that carries the turret ring.
    s.merge(shell([on(SPINE, 4.96, .06), on(SPINE, 4.55, .42), on(SPINE, 3.92, .44)], .48, .95, ((0, .40), (.40, .95), (1, 1.06)), ((0, .4), (.5, 1.), (1, .9)), tips=(.5, .55)))
    s.merge(shell([on(SPINE, 4.30, .14), on(SPINE, 3.3, .22), on(SPINE - .02, 2.30, .18)], .42, 1.30, ((0, .8), (.20, 1.0), (.72, .94), (1, .78)), ((0, .7), (.2, 1.), (.7, .95), (1, .65)), skew=(0, .5), phase=.75))
    s.merge(web(SPINE, .34, [at(4.75, -.05), at(4.3, -.10), at(2.45, -.25), at(1.9, -.55), (-1.30, 1.62), (-2.95, 1.62), (-3.36, 1.78), (-3.10, 2.12), (-2.10, 2.94)]))
    for e in (-1, 1):
        s.merge(plate([(SPINE + .32*e, 2.30, -.62), (SPINE + .52*e, 2.46, -1.70), (SPINE + .42*e, 1.88, -3.16)], .52, .56, (e, .25, 0), ((0, .5), (.35, 1.), (1, .56)), skew=(-.4*e, .5*e), section=calm(e), phase=.25, stations=8))
    s.merge(shell([on(SPINE - .02, 2.36, .24), on(-1.96, 1.40, .44), (-2.40, .60, 2.02)], .55, 1.20, ((0, .60), (.30, 1.06), (1, .82)), ((0, .7), (.3, 1.), (1, .7)), 1, skew=(-.5, .5), phase=.75))
    s.merge(shell([(-2.34, .66, 2.02), (-2.66, .34, 2.38), (-3.26, .02, 2.86)], .46, .62, ((0, .70), (.28, 1.06), (1, .01)), ((0, 1), (.28, 1), (1, .05)), 1, skew=(-.4, 0)))
    s = m.node('Stroke_4', on(-1.0, 1.2), 'Armor')
    s.merge(shell([on(-1.42, 2.14, .04), on(-1.02, 1.42, .28), (-.20, .16, 2.18)], .47, 1.20, ((0, .26), (.55, .92), (.80, 1.08), (1, .36)), ((0, .6), (.6, 1.), (1, .35)), -1, skew=(.3, -1.1), phase=.5))


def wrap(m):
    """包: the shield folds over the loader, the hook is the plough. 勹 has its square shoulder, 巳 is small and thin inside it, and its hook runs out below and turns up outside of 勹."""
    s = m.node('Stroke_5', on(.4, 4.3), 'Armor')
    s.merge(shell([on(1.12, 5.46, -.16), on(.70, 4.62, .24), on(-.20, 3.62, .12)], .42, 1.50, ((0, .34), (.30, 1.06), (.6, .92), (1, .02)), ((0, .5), (.3, 1), (1, .12)), 1, skew=(-.7, 0)))
    s = m.node('Stroke_6', on(2.1, 3.2), 'Armor')
    # A level bar, a square shoulder, straight down, a short hook inwards that ends well above the hook of 巳.
    s.merge(shell([on(.62, 4.50, .08), on(1.6, 4.51, .16), on(2.70, 4.52, .16)], .37, 1.45, ((0, .62), (.3, .94), (1, 1.)), ((0, .55), (.4, 1.), (1, 1.)), -1, skew=(.7, 0)))
    s.merge(shell([on(2.38, 4.90, .22), on(2.38, 3.6, .32), on(2.36, 2.12, .26)], .43, 1.55, ((0, .98), (.12, 1.), (.7, .96), (1, .74)), ((0, .8), (.2, 1.), (.75, .95), (1, .5)), -1, skew=(-.25, .6), tips=(.02, .1)))
    housing(s, 2.36, .32, 1, [at(4.40, -.14), at(2.40, -.14), at(2.05, -.60), (-1.10, 1.62), (-2.55, 1.70), (-2.95, 2.02), (-2.70, 2.40), (-1.45, 3.36)], [(2.38, 2.14, .16), (2.40, 2.46, -.85), (2.38, 2.12, -2.55)], .54)
    s.merge(shell([on(2.56, 2.22, .16), on(2.18, 2.18, .20), on(1.74, 2.50, .10)], .25, .60, ((0, .9), (.5, 1.), (1, .02)), ((0, 1.), (1, .1)), 1, stations=5, skew=(.4, 0)))
    s = m.node('Stroke_7', on(.9, 3.0), 'Armor')
    s.merge(shell([on(.12, 3.18, -.18), on(.7, 3.19, -.16), on(1.36, 3.20, -.18)], .22, .75, ((0, .85), (1, 1.)), ((0, .8), (1, 1.)), -1, stations=5, skew=(.3, -.8)))
    s.merge(shell([on(1.19, 3.10, -.14), on(1.19, 2.5, -.12), on(1.17, 1.92, -.16)], .21, .80, ((0, .9), (.3, 1.), (1, .8)), ((0, .8), (.4, 1.), (1, .7)), -1, stations=5, skew=(0, .5)))
    s = m.node('Stroke_8', on(.8, 2.2), 'Armor')
    s.merge(shell([on(.40, 2.12, -.12), on(.76, 2.13, -.12), on(1.08, 2.12, -.12)], .20, .60, ((0, 1), (1, 1)), ((0, 1), (1, 1)), 1, stations=4))
    s = m.node('Stroke_9', on(1., 1.2), 'Armor')
    s.merge(shell([on(.18, 3.40, -.06), on(.18, 1.02, .12), on(.46, .62, .20), on(2.94, .58, .30), on(3.38, .94, .38), on(3.58, 2.06, .50)], .40, 1.50,
                  ((0, .60), (.2, .74), (.4, 1.02), (.6, 1.06), (.8, .98), (1, .01)), ((0, .5), (.2, .8), (.4, 1.), (.8, .85), (1, .05)), 1, stations=14, skew=(-.4, 0), phase=.5))


def turned(d):
    """A frame at the trunnion: +Z along the gun, +Y up."""
    side = unit(np.cross((0, 1, 0), AIM))
    return place(GUN + AIM*d, x=side, y=np.cross(AIM, side), z=AIM)


def gun(m):
    """The turret ring on the back of the spine, two cheeks on it, the gun in its trunnions between them."""
    side = np.cross((0, 1, 0), FLAT)
    # The ring: a jade skirt that flares down to the spine, hollow, with a toothed steel race on it.
    c = m.soups['Cart']
    c.merge(turn([(.80, -1.80), (.86, -1.08), (1.30, -1.00), (1.32, -.86), (1.08, -.34), (1.08, -.20), (1.16, -.14), (1.16, -.02), (.94, -.02), (.94, -.30), (1.20, -.94), (.79, -1.02), (.75, -1.80)],
                 [SECOND, STEEL, CUT, LACQUER, CUT, LIGHT, SECOND, CUT, STEEL, STEEL, STEEL, STEEL, STEEL], [True]*13, 32, PART), place(TURN, x=(1, 0, 0), y=(0, 0, -1), z=(0, 1, 0)))
    s = m.node('Head', TURN, 'Cart')
    s.merge(turn([(1.02, .02), (1.10, .08), (1.10, .18), (1.02, .26), (.72, .26), (.72, .02)], [CUT, SECOND, CUT, STEEL, STEEL, STEEL], [True]*6, 32, PART), place(TURN, x=(1, 0, 0), y=(0, 0, -1), z=(0, 1, 0)))
    rise = GUN[1] - TURN[1]
    cheek = [(-.98, .14), (.98, .14), (.86, .44), (.46, rise + .10), (.26, rise + .36), (-.26, rise + .36), (-.48, rise + .10), (-.92, .52)]
    for e in (-1, 1):
        s.merge(web(e*1.02, .15, cheek, .13, LACQUER, PART), place(TURN, x=side, y=(0, 1, 0), z=FLAT))
        s.merge(joint(GUN + side*e*1.04, side, .34, .46, 24))
    s = m.node('RailR', GUN, 'Head')
    # One turned tube, open at the mouth: breech, hoops, chase and brake.
    line = [(.52, -.98, STEEL), (.74, -.86, CUT), (.82, -.74, SECOND), (.84, -.24, CUT), (.76, -.18, LIGHT), (.76, -.08, CUT), (.84, -.02, SECOND), (.82, .74, CUT), (.72, .80, LIGHT), (.72, .88, CUT), (.80, .94, SECOND),
            (.74, 1.66, CUT), (.68, 1.74, STEEL), (.57, 1.76, STEEL), (.57, 1.94, CUT), (.65, 1.98, CUT), (.65, 2.12, CUT), (.57, 2.16, SECOND), (.55, 2.92, CUT), (.63, 2.96, CUT), (.63, 3.10, CUT), (.55, 3.14, SECOND), (.54, 3.62, CUT),
            (.76, 3.70, CUT), (.84, 3.80, SECOND), (.84, 4.04, CUT), (.76, 4.10, STEEL), (.57, 4.12, LIGHT), (.57, 4.22, STEEL), (.76, 4.24, CUT), (.83, 4.30, LACQUER), (.77, 4.62, CUT), (.70, 4.68, STEEL),
            (.48, 4.68, STEEL), (.45, 4.5, STEEL), (.45, 2.9, LIGHT), (.45, 2.6, STEEL), (.45, -.6, STEEL), (.02, -.65, STEEL), (.02, -.92, STEEL), (.28, -.92, LIGHT), (.36, -.96, STEEL)]
    s.merge(turn([p[:2] for p in line], [p[2] for p in line], [True]*len(line), 28, PART), turned(0))
    top = turned(0)[:3, 1]
    for e in (-1, 1):
        s.merge(piston(GUN - AIM*.70 + side*e*.60 + top*.66, GUN + AIM*2.06 + side*e*.50 + top*.56, .19))


def belt():
    """Points and directions along the outline of the wheels, one per link and one more."""
    cloud = np.array([(z + (r + .05)*cos(a), y + (r + .05)*sin(a)) for z, y, r in WHEELS for a in np.linspace(0, tau, 60, endpoint=False)])
    p = cloud[np.lexsort((cloud[:, 1], cloud[:, 0]))]

    def half(points):
        line = []
        for q in points:
            while len(line) > 1 and (line[-1] - line[-2])[0]*(q - line[-2])[1] - (line[-1] - line[-2])[1]*(q - line[-2])[0] <= 0:
                line.pop()
            line.append(q)
        return line[:-1]
    line = np.array(half(p) + half(p[::-1]))
    line = np.vstack([line, line[:1]])
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    return (lambda s: np.array([np.interp(s % way[-1], way, line[:, i]) for i in (0, 1)])), way[-1]/LINKS


def link(step):
    """One link of the track: a grouser with a polished edge."""
    h = step*.46
    ring = [(-h, 0, RUBBER), (h, 0, RUBBER), (h*.9, .07, CUT), (h*.45, .12, STEEL), (-h*.45, .12, CUT), (-h*.9, .07, RUBBER)]
    return sweep([(-WIDE, 0, 0, 1, 1), (0, 0, 0, 1, 1), (WIDE, 0, 0, 1, 1)], (np.array([p[:2] for p in ring]), [p[2] for p in ring], [True]*6), (0, 0, 1), 2, phase=PART, caps=(STEEL, STEEL))


def tracks(m, moved=0.):
    at, step = belt()
    one = link(step)
    for e, side in ((-1, 'L'), (1, 'R')):
        s = m.node('Track' + side, (e*TRACK, .8, -.95), 'Cart')
        for i in range(LINKS):          # Driving ahead the links run forward above and back below.
            t = (i - moved)*step
            here, ahead = at(t), at(t + .02) - at(t - .02)
            way = unit((0, ahead[1], ahead[0]))
            s.merge(one, place((e*TRACK, here[1], here[0]), (1, 0, 0), way, np.cross((1, 0, 0), way)))
        for i, (z, y, r) in enumerate(WHEELS):
            wheel = turn([(r, -.26), (r, .28), (r*.88, .34), (r*.80, .24), (r*.70, .20), (r*.56, .22), (r*.36, .26), (r*.30, .38), (.02, .40), (.02, .10), (r*.84, .10), (r*.84, -.26)],
                         [STEEL, CUT, STEEL, LIGHT, STEEL, SECOND, CUT, STEEL, STEEL, STEEL, STEEL, STEEL], [True]*12, 20, PART)
            w = m.node('Wheel%d%s' % (i, side), (e*TRACK, y, z), 'Track' + side)
            w.merge(wheel, place((e*TRACK, y, z), (0, 0, -e), (0, 1, 0), (e, 0, 0)))


def cannon():
    m = Machine()
    m.node('Armor')
    m.node('Cart', (0, .9, -.6), 'Armor')
    fire(m)
    wrap(m)
    gun(m)
    tracks(m)
    # The axle through both tracks, and what holds the two halves of the character together.
    c = m.soups['Armor']
    m.soups['Cart'].merge(joint((0, .92, -.50), (1, 0, 0), .16, 2*(TRACK - .36), 20))
    c.merge(joint(on(-1.62, 3.42, -.72), (1, 0, 0), .16, 1.9, 20))
    c.merge(joint(on(-.60, 2.32, -.80), (1, 0, 0), .16, 1.9, 20))
    # The next shell in the chamber of 巳.
    core = on(.84, 2.86, -.62)
    s = m.node('Iris', core, 'Armor')
    s.merge(turn([(.02, .20), (.09, .18), (.12, .10), (.20, .08), (.25, .0), (.25, -.60), (.02, -.60)], [CORE, CUT, SECOND, CUT, STEEL, STEEL, STEEL], [True]*7, 24, PART), place(core))
    # Two more rounds wait on the cheek of the gun.
    side = np.cross((0, 1, 0), FLAT)
    rack = TURN + side*1.36 + (0, .24, 0) - FLAT*.70
    s = m.node('RailL', rack, 'Head')
    for i in range(2):
        s.merge(turn([(.02, 0), (.18, 0), (.18, .08), (.15, .12), (.15, .84), (.17, .88), (.17, .96), (.12, 1.16), (.02, 1.36)], [CUT, CUT, STEEL, SECOND, CUT, CUT, LIGHT, LIGHT, LIGHT], [True]*9, 14, PART),
                place(rack + (0, .38*i, 0) + side*(.02 - .10*i), side, np.cross(FLAT, side), FLAT))
    # The claws under both trails.
    for e, side, foot in ((-1, 'L', np.array((-2.52, .30, 2.02))), (1, 'R', np.array((-.40, .26, 1.86)))):
        m.node('Fin' + side, foot, 'Cart').merge(joint(foot, (.8, 0, .6*e), .20, .8, 20))
    return m


def finish(machine, path):
    """As ink.save, but the tracks carry a blend shape: every link in the place of the next one."""
    moved = Machine()
    tracks(moved, 1.)
    top = bpy.data.objects.new('Chassis', None)
    bpy.context.scene.collection.objects.link(top)
    bpy.data.objects['Armor'].parent = top
    for thing in [o for o in bpy.data.objects if o.type == 'MESH']:
        bpy.context.view_layer.objects.active = thing
        for change in list(thing.modifiers):
            bpy.ops.object.modifier_apply(modifier=change.name)
    for side in 'LR':
        thing = bpy.data.objects['Track' + side]
        thing.shape_key_add(name='Basis')
        key = thing.shape_key_add(name='Moved')
        spots = np.array(moved.soups['Track' + side].v, 'f') - np.array(machine.at['Track' + side], 'f')
        assert len(spots) == len(key.data)
        key.data.foreach_set('co', spots.ravel())
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=False, export_normals=True, export_tangents=False, export_apply=False, export_morph=True, export_morph_normal=False,
                              export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_extras=True, export_materials='EXPORT', export_animations=False)
    raw = open(path, 'rb').read()
    doc = json.loads(raw[20:20 + struct.unpack('<I', raw[12:16])[0]])
    total = sum(doc['accessors'][q['indices']]['count']//3 for one in doc['meshes'] for q in one['primitives'])
    print('GLB', path, total, 'triangles', '%.2f MB' % (len(raw)/1e6))
    if total > 45000:
        raise ValueError('Too many triangles')


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    machine = cannon()
    build(machine, 0 if 'draft' in args else 64, 1.2)
    whole, loose = share(machine)
    if 'draft' in args:
        for name, soup in machine.soups.items():
            one = Machine()
            one.soups[name] = soup
            print('GLB', name, '%.2f %.2f' % tuple(v/6 for v in share(one)))
    print('GLB of the volume of cannon %.0f%% are strokes' % (100*whole/(whole + loose)))
    finish(machine, str(Path(args[0])/'cannon.glb'))
