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
GUN = TURN + (0, 1.0, 0)                        # the trunnion
AIM = unit((-.70, .50, .50))                    # where the gun rests
FLAT = unit((AIM[0], 0, AIM[2]))
TRACK, WIDE = 2.72, .42                         # the middle and half the width of a track
WHEELS = ((.72, 1.04, .42), (.10, .58, .48), (-.98, .58, .48), (-2.06, .58, .48), (-2.75, 1.06, .42))
LINKS = 30

TIP = ((0, .74), (.24, 1.08), (.62, .84), (1, .02))
FULL = ((0, .82), (.2, 1.), (.8, 1.), (1, .82))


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
    s.merge(plate(line, wide, .24, (e, 0, 0), ((0, .5), (.3, 1.), (.75, .95), (1, .50)), skew=(-.5*e, .7*e), phase=.75, stations=10))


def fire(m):
    """火: two dots on the recoil cylinders, the spine with the left trail, the right trail."""
    s = m.node('Stroke_1', on(-2.4, 3.4), 'Armor')
    s.merge(plate([on(-2.42, 4.22, .08), on(-2.56, 3.56, .24), on(-2.82, 2.72, .08)], .42, .95, lying, ((0, .16), (.40, 1.), (.72, 1.06), (1, .50)), ((0, .3), (.4, 1), (.8, .95), (1, .5)), (.2, .9)))
    housing(s, -2.60, .26, -1, [at(3.90, -.05), at(2.86, -.05), at(2.62, -.50), (-1.75, 1.66), (-2.20, 1.92), (-1.98, 2.24), (-1.00, 2.92)], [(-2.60, 2.36, .05), (-2.62, 2.42, -.70), (-2.60, 2.18, -1.85)], .36)
    s = m.node('Stroke_2', on(-.8, 3.5), 'Armor')
    s.merge(plate([on(-.40, 4.42, .08), on(-.64, 3.72, .24), on(-1.02, 2.92, .08)], .38, 1.40, lying, ((0, .52), (.30, 1.06), (.62, .92), (1, .10)), ((0, .5), (.35, 1), (.8, .8), (1, .3)), (-.7, -.2)))
    s = m.node('Stroke_3', on(SPINE, 3.), 'Armor')
    # The spine: a hood over a long plate, and behind them the web that carries the gun.
    s.merge(plate([on(SPINE, 4.96, .06), on(SPINE, 4.55, .42), on(SPINE, 3.92, .44)], .46, .95, lying, ((0, .34), (.40, .92), (1, 1.06)), ((0, .4), (.5, 1.), (1, .9)), skew=(0, .0), tips=(.5, .55), stations=8))
    s.merge(plate([on(SPINE, 4.30, .14), on(SPINE, 3.3, .22), on(SPINE - .02, 2.30, .18)], .40, 1.25, lying, ((0, .8), (.20, 1.0), (.72, .92), (1, .74)), skew=(0, .5), phase=.75))
    s.merge(web(SPINE, .24, [at(4.75, -.05), at(4.3, -.10), at(2.45, -.25), at(1.9, -.55), (-1.30, 1.75), (-2.95, 1.80), (-3.30, 2.02), (-3.05, 2.28), (-2.10, 3.00)]))
    for e in (-1, 1):
        s.merge(plate([(SPINE + .22*e, 2.35, -.72), (SPINE + .24*e, 2.48, -1.60), (SPINE + .22*e, 2.08, -2.90)], .42, .22, (e, 0, 0), ((0, .5), (.3, 1.), (1, .62)), skew=(-.4*e, .5*e), phase=.75, stations=8))
    s.merge(plate([on(SPINE - .02, 2.36, .24), on(-1.96, 1.40, .44), (-2.40, .60, 2.02)], .54, 1.15, lying, ((0, .58), (.30, 1.06), (1, .80)), ((0, .7), (.3, 1.), (1, .7)), (-.5, .5), phase=.75))
    s.merge(plate([(-2.34, .66, 2.02), (-2.66, .34, 2.38), (-3.26, .02, 2.86)], .46, .62, (0, .8, .6), ((0, .70), (.28, 1.06), (1, .01)), ((0, 1), (.28, 1), (1, .05)), (-.4, 0), stations=8))
    s = m.node('Stroke_4', on(-1.0, 1.2), 'Armor')
    s.merge(plate([on(-1.42, 2.14, .04), on(-1.02, 1.42, .28), (-.20, .16, 2.18)], .47, 1.15, lying, ((0, .26), (.55, .92), (.80, 1.08), (1, .36)), ((0, .6), (.6, 1.), (1, .35)), (.3, -1.1), phase=.5))


def wrap(m):
    """包: the shield folds over the loader, the hook is the plough."""
    s = m.node('Stroke_5', on(.4, 4.3), 'Armor')
    s.merge(plate([on(1.12, 5.36, -.20), on(.66, 4.52, .28), on(-.14, 3.56, .14)], .38, 1.15, lying, ((0, .30), (.30, 1.06), (.6, .92), (1, .02)), ((0, .5), (.3, 1), (1, .12)), (-.7, 0)))
    s = m.node('Stroke_6', on(2.2, 3.2), 'Armor')
    s.merge(plate([on(.60, 4.40, .06), on(1.4, 4.46, .16), on(2.36, 4.50, .10)], .36, 1.35, out(4.4), ((0, .7), (.5, .94), (1, 1.)), skew=(.5, -.2), phase=.5))
    # The corner: a heavier plate laps over it, cut off on a slant.
    s.merge(plate([on(1.66, 4.58, .26), on(2.24, 4.64, .34), on(2.92, 4.70, .02, .35)], .47, 1.10, out(4.4), ((0, .72), (.45, 1.04), (1, .70)), ((0, .7), (.4, 1), (1, .4)), (.6, -.9), stations=8))
    s.merge(plate([on(2.46, 4.42, .10), on(2.48, 3.3, .26), on(2.36, 1.98, .18)], .44, 1.35, lying, ((0, .66), (.16, 1.04), (.74, .92), (1, .62)), ((0, .55), (.2, 1.), (.6, .85), (1, .45)), (-.5, .7), phase=.75))
    housing(s, 2.46, .30, 1, [at(4.45, -.10), at(2.30, -.10), at(1.95, -.60), (-1.10, 1.62), (-2.55, 1.70), (-2.95, 2.02), (-2.70, 2.40), (-1.45, 3.42)], [(2.46, 2.10, .20), (2.48, 2.46, -.85), (2.46, 2.12, -2.55)], .50)
    s.merge(plate([on(2.44, 1.94, .24), on(2.04, 2.0, .26), on(1.62, 2.36, .14)], .32, .65, out(2.), ((0, .84), (.4, 1.), (1, .02)), ((0, 1.), (1, .1)), (.6, 0), phase=.25))
    s = m.node('Stroke_7', on(.9, 3.2), 'Armor')
    s.merge(plate([on(.14, 3.44, -.16), on(.8, 3.46, -.12), on(1.54, 3.48, -.14)], .26, .85, out(3.4), FULL, skew=(.4, -.5), phase=.25))
    s.merge(plate([on(1.42, 3.62, -.14), on(1.42, 2.9, -.08), on(1.40, 2.00, -.14)], .26, .95, lying, ((0, .7), (.25, 1.04), (1, .72)), skew=(-.7, .5)))
    s = m.node('Stroke_8', on(.85, 2.4), 'Armor')
    s.merge(plate([on(.46, 2.26, -.18), on(.84, 2.26, -.16), on(1.26, 2.26, -.18)], .24, .75, out(2.4), ((0, 1), (.5, .86), (1, 1)), skew=(0, 0), phase=.25))
    s = m.node('Stroke_9', on(1., 1.2), 'Armor')
    s.merge(plate([on(.26, 3.32, -.02), on(.26, 2.1, .10), on(.28, .92, .08)], .32, 1.15, lying, ((0, .72), (.2, 1.), (.8, .95), (1, .8)), skew=(-.4, .5)))
    s.merge(plate([on(.06, .58, .10), on(1.2, .52, .26), on(2.44, .58, .12)], .46, 1.45, out(.55), ((0, .66), (.2, 1.), (.8, .98), (1, .80)), skew=(-.5, .6), phase=.5))
    s.merge(plate([on(2.30, .46, .18), on(2.80, .92, .34), on(3.00, 2.12, .50)], .42, .80, lying, ((0, .72), (.28, 1.06), (1, .01)), ((0, 1), (.3, .95), (1, .05)), (.6, 0)))


def turned(d):
    """A frame at the trunnion: +Z along the gun, +Y up."""
    side = unit(np.cross((0, 1, 0), AIM))
    return place(GUN + AIM*d, x=side, y=np.cross(AIM, side), z=AIM)


def gun(m):
    """The pedestal behind the spine, the breech and the barrel."""
    s = m.node('Head', TURN, 'Cart')
    m.soups['Cart'].merge(joint(TURN - (0, .72, 0), (0, 1, 0), .42, 1.10, 28))
    s.merge(joint(TURN + (0, .02, 0), (0, 1, 0), .54, .30))
    side = np.cross((0, 1, 0), FLAT)
    for e in (-1, 1):
        s.merge(plate([TURN + side*e*.56 + (0, .10, 0) - FLAT*.05, TURN + side*e*.70 + (0, .52, 0), TURN + side*e*.72 + (0, 1.20, 0)], .40, .16, side*e, ((0, 1.), (.5, .9), (1, .6)), section=lean_tier(), phase=PART, stations=4, sink=0))
        s.merge(joint(GUN + side*e*.78, side, .27, .20, 24))
    s = m.node('RailR', GUN, 'Head')
    # One turned tube, open at the mouth: breech, hoops, chase and brake.
    line = [(.44, -1.02, STEEL), (.62, -.90, CUT), (.69, -.78, SECOND), (.71, -.24, CUT), (.63, -.18, LIGHT), (.63, -.08, CUT), (.71, -.02, SECOND), (.68, .92, CUT), (.60, .98, LIGHT), (.60, 1.08, CUT), (.67, 1.14, SECOND),
            (.61, 2.06, CUT), (.57, 2.16, STEEL), (.47, 2.18, STEEL), (.47, 2.42, CUT), (.54, 2.46, CUT), (.54, 2.62, CUT), (.47, 2.66, SECOND), (.45, 3.70, CUT), (.52, 3.74, CUT), (.52, 3.90, CUT), (.45, 3.94, SECOND), (.44, 4.56, CUT),
            (.62, 4.64, CUT), (.70, 4.76, SECOND), (.70, 5.06, CUT), (.62, 5.12, STEEL), (.47, 5.14, LIGHT), (.47, 5.26, STEEL), (.62, 5.28, CUT), (.69, 5.34, LACQUER), (.64, 5.76, CUT), (.58, 5.84, STEEL),
            (.40, 5.84, STEEL), (.37, 5.6, STEEL), (.37, 3.6, LIGHT), (.37, 3.3, STEEL), (.37, -.7, STEEL), (.02, -.75, STEEL), (.02, -.96, STEEL), (.24, -.96, LIGHT), (.30, -1.00, STEEL)]
    s.merge(turn([p[:2] for p in line], [p[2] for p in line], [True]*len(line), 28, PART), turned(0))
    up = turned(0)[:3, 1]
    for e in (-1, 1):
        s.merge(piston(GUN - AIM*.75 + side*e*.36 + up*.66, GUN + AIM*2.50 + side*e*.32 + up*.56, .15))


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
    rack = TURN + side*.98 + (0, .16, 0) - FLAT*.72
    s = m.node('RailL', rack, 'Head')
    for i in range(2):
        s.merge(turn([(.02, 0), (.18, 0), (.18, .08), (.15, .12), (.15, .84), (.17, .88), (.17, .96), (.12, 1.16), (.02, 1.36)], [CUT, CUT, STEEL, SECOND, CUT, CUT, LIGHT, LIGHT, LIGHT], [True]*9, 14, PART),
                place(rack + (0, .38*i, 0) + side*(.10 - .10*i), side, np.cross(FLAT, side), FLAT))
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
