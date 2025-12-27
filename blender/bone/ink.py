"""The kernel of 字骨變形: every stroke is a limb, swept along a curve with a designed cross section.

Coordinates are those of the game: X right, Y up, Z to the viewer. One material for a machine; the paint
sits in the vertices: UV = (paint, light along the stroke 0..1), UV2 = (across the stroke, phase), COLOR = occlusion.
"""
import json
import struct
from math import cos, degrees, pi, sin, tau

import bpy
import numpy as np

LACQUER, CUT, STEEL, RUBBER, LIGHT, FLANK, CORE, SHELL, SECOND = range(9)


def unit(a):
    a = np.asarray(a, float)
    return a/max(np.linalg.norm(a), 1e-9)


def curve(keys, count, ease=0.):
    """Catmull-Rom through rows of numbers, the first three are the place. Even steps along the way."""
    k = np.array(keys, float)
    gap = np.maximum(np.linalg.norm(np.diff(k[:, :3], axis=0), axis=1), 1e-6)**.5
    at = np.concatenate(([0], np.cumsum(gap)))
    pad = np.vstack((2*k[0] - k[1], k, 2*k[-1] - k[-2]))
    knots = np.concatenate(([-gap[0]], at, [at[-1] + gap[-1]]))

    def point(t):
        i = min(max(np.searchsorted(at, t, 'right') - 1, 0), len(k) - 2)
        p, q = pad[i:i + 4], knots[i:i + 4]
        lerp = lambda a, b, x, y: (a*(y - t) + b*(t - x))/(y - x)
        a = [lerp(p[j], p[j + 1], q[j], q[j + 1]) for j in range(3)]
        b = [lerp(a[j], a[j + 1], q[j], q[j + 2]) for j in range(2)]
        return lerp(b[0], b[1], q[1], q[2])
    fine = np.array([point(t) for t in np.linspace(0, at[-1], 400)])
    way = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(fine[:, :3], axis=0), axis=1))))
    steps = np.linspace(0, 1, count) if np.isscalar(count) else np.asarray(count)
    return np.array([np.interp(steps*way[-1], way, fine[:, c]) for c in range(k.shape[1])]).T


# ---------------------------------------------------------------- cross sections: points (s, n), the paint of the
# side that follows each point, and the points with a hard edge. s runs across, n to the viewer.

def limb(ridge=.10, crown=.36, fine=3, deep=1.):
    """An armour shell with a ridge and polished edges, over a steel bone. Light leaks out between the two."""
    pts, mats, hard = [], [], []

    def add(s, n, mat, sharp=False):
        pts.append((s, n)), mats.append(mat), hard.append(sharp)
    add(-1.0, -.08, CUT)
    for i in range(fine + 1):       # left face, slightly convex
        t = i/fine
        add(-.88 + (ridge + .88)*t, .12 + (crown - .12)*(t + .20*t*(1 - t)*2), LACQUER, i == fine)
    for i in range(1, fine + 1):
        t = 1 - i/fine
        add(.88 - (.88 - ridge)*t, .12 + (crown - .12)*(t + .20*t*(1 - t)*2), LACQUER if i < fine else CUT)
    add(1.0, -.08, FLANK)
    add(.93, -.46*deep, STEEL, True)
    add(.70, -.46*deep, LIGHT, True)
    add(.64, -.60*deep, STEEL, True)
    add(.40, -1.0*deep, STEEL)
    add(-.40, -1.0*deep, STEEL)
    add(-.64, -.60*deep, LIGHT, True)
    add(-.70, -.46*deep, STEEL, True)
    add(-.93, -.46*deep, FLANK, True)
    return np.array(pts), mats, hard


def lite():
    """The same limb for the crowd."""
    return (np.array([(-1, -.10), (-.80, .16), (.08, .38), (.82, .16), (1, -.10), (.86, -.55), (.62, -.70), (-.62, -.70), (-.86, -.55)]),
            [CUT, LACQUER, LACQUER, CUT, FLANK, LIGHT, STEEL, LIGHT, FLANK], [False, False, True, False, False, True, True, True, True])


def blade():
    """A blade: lacquer spine, polished edge, a line of light where the two meet."""
    return (np.array([(-1, 0), (-.30, .52), (-.22, .56), (.45, .72), (.80, .40), (.80, -.40), (.45, -.72), (-.22, -.56), (-.30, -.52)]),
            [CUT, LIGHT, LACQUER, LACQUER, FLANK, LACQUER, LACQUER, LIGHT, CUT], [True, True, True, False, True, True, False, True, True])


def pod(square=2.6, count=24, front=SHELL, under=STEEL, cut=-.35):
    """A smooth hull, a superellipse: car paint above, steel below a crisp line."""
    a = np.linspace(0, tau, count, endpoint=False) + pi/2
    pts = np.array([(np.sign(cos(t))*abs(cos(t))**(2/square), np.sign(sin(t))*abs(sin(t))**(2/square)) for t in a])
    mid = (pts[:, 1] + np.roll(pts[:, 1], -1))/2
    mats = [under if y < cut else front for y in mid]
    hard = [mats[i] != mats[i - 1] for i in range(count)]
    return pts, mats, hard


# ---------------------------------------------------------------- meshes

class Soup:
    def __init__(self):
        self.v, self.f, self.m, self.uv, self.uv2, self.sharp = [], [], [], [], [], set()
        self.size = []      # of the plate each face belongs to: length, half width, 1 below a knee
        self.hang = []      # each corner of a machine of the crowd: its joint, and its weight on the board (see Trooper)

    def add(self, verts, faces, mats, uv, uv2, sharp=()):
        base = len(self.v)
        self.v += [tuple(p) for p in verts]
        self.f += [tuple(base + i for i in f) for f in faces]
        self.m += mats
        self.uv += uv
        self.uv2 += uv2
        self.size += [(0., 0., 0.)]*len(faces)
        self.hang += [[(0, 0.)]*len(f) for f in faces]
        self.sharp |= {frozenset((base + a, base + b)) for a, b in sharp}
        return self

    def merge(self, other, matrix=None):
        v = np.array(other.v)
        flip = False
        if matrix is not None:
            v = v @ matrix[:3, :3].T + matrix[:3, 3]
            flip = np.linalg.det(matrix[:3, :3]) < 0
        base = len(self.v)
        self.v += [tuple(p) for p in v]
        self.f += [tuple(base + i for i in (reversed(f) if flip else f)) for f in other.f]
        self.m += other.m
        self.uv += [list(reversed(u)) if flip else u for u in other.uv]
        self.uv2 += [list(reversed(u)) if flip else u for u in other.uv2]
        self.size += other.size
        self.hang += [list(reversed(h)) if flip else h for h in other.hang]
        self.sharp |= {frozenset(base + i for i in e) for e in other.sharp}
        return self

    def below(self):
        """Marks it as lying below a knee or an elbow: the shader bends it."""
        self.size = [(a, b, 1.) for a, b, _ in self.size]
        return self


def sweep(keys, section, front=(0, 0, 1), count=24, skew=(0, 0), cuts=(), caps=(CUT, CUT), phase=0., gap=.05, closed=False, slash=.5, glow=1.):
    """Keys are rows (x, y, z, half width, depth). `front` is a vector or a function of the place.
    `skew` slants the two ends as a brush does, `cuts` are slanted joints with light inside."""
    pts, mats, hard = section
    steps = list(np.linspace(0, 1, count))
    marks = {}
    length = np.sum(np.linalg.norm(np.diff(np.array(keys, float)[:, :3], axis=0), axis=1))
    for c in cuts:
        c, wide, slant = c if isinstance(c, tuple) else (c, gap, slash)
        half = wide*.5/length
        steps = [s for s in steps if abs(s - c) > half + .012]
        for k, (off, inner) in enumerate(((-half, 0), (-half + 1e-4, 1), (half - 1e-4, 1), (half, 0))):
            steps.append(c + off)
            marks[c + off] = (c, inner, k, slant)
    steps.sort()
    rows = curve(keys, steps)
    place = rows[:, :3]
    way = np.gradient(place, np.array(steps), axis=0)
    verts, n = [], len(pts)
    for i, t in enumerate(steps):
        tangent = unit(way[i])
        face = np.asarray(front(place[i], t) if callable(front) else front, float)
        normal = unit(face - tangent*np.dot(face, tangent))
        side = np.cross(tangent, normal)
        w, d = max(rows[i, 3], .004), max(rows[i, 4], .004)
        p = pts.copy()
        lean = skew[0]*max(0, 1 - t/.22)**1.5 + skew[1]*max(0, 1 - (1 - t)/.22)**1.5
        if t in marks:
            lean = marks[t][3]
            if marks[t][1]:
                p = p*np.array((.84, .80))
        for s, h in p:
            verts.append(place[i] + side*s*w + normal*h*d + tangent*s*w*lean)
    faces, paint, uv, uv2, sharp = [], [], [], [], []
    for i in range(len(steps) - 1):
        a, b = marks.get(steps[i]), marks.get(steps[i + 1])
        inside = a and b and a[0] == b[0] and a[2] == 1
        wall = a and b and a[0] == b[0] and a[2] in (0, 2)
        for j in range(n):
            k = (j + 1) % n
            faces.append((i*n + j, i*n + k, (i + 1)*n + k, (i + 1)*n + j))
            m = LIGHT if inside else (CUT if wall and mats[j] in (LACQUER, CUT, FLANK) else (STEEL if wall else mats[j]))
            paint.append(m)
            g = steps[i]*glow, steps[i + 1]*glow
            uv.append([(m, g[0]), (m, g[0]), (m, g[1]), (m, g[1])])
            uv2.append([(j/n, phase), ((j + 1)/n, phase), ((j + 1)/n, phase), (j/n, phase)])
            if hard[j]:
                sharp.append((i*n + j, (i + 1)*n + j))
        if a:
            sharp += [(i*n + j, i*n + (j + 1) % n) for j in range(n)]
        if b:
            sharp += [((i + 1)*n + j, (i + 1)*n + (j + 1) % n) for j in range(n)]
    last = (len(steps) - 1)*n
    for cap, base, order in ((caps[0], 0, range(n - 1, -1, -1)), (caps[1], last, range(n))):
        if cap is None:
            continue
        # The cut face is a low roof over its middle, not a flat lid.
        ring = [base + j for j in range(n)]
        centre = len(verts)
        verts.append(np.mean([verts[j] for j in ring], 0) + unit(way[0 if base == 0 else -1])*(-1 if base == 0 else 1)*rows[0 if base == 0 else -1, 3]*.18)
        order = list(order)
        for q in range(n):
            faces.append((base + order[q], base + order[(q + 1) % n], centre))
            paint.append(cap)
            uv.append([(cap, 0 if base == 0 else glow)]*3)
            uv2.append([(.5, phase)]*3)
        sharp += [(base + j, base + (j + 1) % n) for j in range(n)]
    soup = Soup().add(verts, faces, paint, uv, uv2, sharp)
    if volume(soup) < 0:
        soup.f = [tuple(reversed(f)) for f in soup.f]
        soup.uv = [list(reversed(u)) for u in soup.uv]
        soup.uv2 = [list(reversed(u)) for u in soup.uv2]
    return soup


def joint(centre, axis, radius, length, sides=36, steel=STEEL):
    """A steel drum with polished rims and a ring of light in the middle."""
    h, r = length/2, radius
    s = turn([(.02, h*1.0), (r*.30, h*1.0), (r*.36, h*.70), (r*.52, h*.70), (r*.58, h*1.02), (r*.9, h*1.02), (r, h*.8), (r, h*.14), (r*.90, h*.12), (r*.90, -h*.12), (r, -h*.14), (r, -h*.8), (r*.9, -h*1.02), (r*.58, -h*1.02), (r*.52, -h*.70), (r*.36, -h*.70), (r*.30, -h), (.02, -h)],
             [STEEL, STEEL, LIGHT, STEEL, STEEL, CUT, steel, steel, LIGHT, steel, steel, CUT, STEEL, STEEL, LIGHT, STEEL, STEEL, STEEL], [True]*18, sides, 10.)
    z = unit(axis)
    x = unit(np.cross((0, 1, 0) if abs(z[1]) < .9 else (0, 0, 1), z))
    return Soup().merge(s, place(centre, x=x, y=np.cross(z, x), z=z))


def volume(soup):
    v, total = np.array(soup.v), 0.
    for f in soup.f:
        for i in range(1, len(f) - 1):
            total += np.dot(v[f[0]], np.cross(v[f[i]], v[f[i + 1]]))
    return total


def turn(profile, mats, hard, count=40, phase=0.):
    """A closed profile (radius, height) turned about Z."""
    n = len(profile)
    verts = [(r*cos(a), r*sin(a), h) for a in np.linspace(0, tau, count, endpoint=False) for r, h in profile]
    faces, paint, uv, uv2, sharp = [], [], [], [], []
    for i in range(count):
        for j in range(n):
            k, o = (j + 1) % n, (i + 1) % count
            faces.append((i*n + j, o*n + j, o*n + k, i*n + k))
            paint.append(mats[j])
            uv.append([(mats[j], i/count), (mats[j], (i + 1)/count), (mats[j], (i + 1)/count), (mats[j], i/count)])
            uv2.append([(j/n, phase)]*4)
            if hard[j]:
                sharp.append((i*n + j, o*n + j))
    soup = Soup().add(verts, faces, paint, uv, uv2, sharp)
    if volume(soup) < 0:
        soup.f = [tuple(reversed(f)) for f in soup.f]
        soup.uv = [list(reversed(u)) for u in soup.uv]
        soup.uv2 = [list(reversed(u)) for u in soup.uv2]
    return soup


def ball(centre, radius, mat=CORE, rows=8, count=16, squash=(1, 1, 1), phase=10.):
    prof = [(radius*sin(a), radius*cos(a)) for a in np.linspace(.02, pi - .02, rows)]
    s = turn(prof, [mat]*rows, [False]*rows, count, phase)
    s.v = [tuple(np.array(p)*squash + centre) for p in s.v]
    return s


def place(at=(0, 0, 0), x=(1, 0, 0), y=(0, 1, 0), z=(0, 0, 1), scale=1.):
    m = np.eye(4)
    m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = np.array(x)*scale, np.array(y)*scale, np.array(z)*scale, at
    return m


MIRROR = np.diag((-1., 1, 1, 1))


# ---------------------------------------------------------------- Blender

class Machine:
    def __init__(self):
        self.soups, self.at, self.parent, self.notes = {}, {}, {}, {}

    def node(self, name, at=(0, 0, 0), parent=None, **notes):
        self.soups[name], self.at[name], self.parent[name], self.notes[name] = Soup(), np.array(at, float), parent, notes
        return self.soups[name]

    def triangles(self):
        return {n: sum(len(f) - 2 for f in s.f) for n, s in self.soups.items()}


CHANNELS = ('sin', 'cos', 'bob', 'idle', 'roll', 'warn', 'strike', 'hit', 'fall')


class Trooper(Machine):
    """One of the crowd: a single mesh that game/bone/army.gdshader moves. It stands on the board at y = 0 and looks
    along +Z. `character` is the width and height of the character in metres.
    tempo: radians of the step a second. stride, step: how far and how high a foot goes. flutter: of loose parts.
    glance: how far the character turns to where it walks, in radians. More than .6 and it is hard to read."""

    def __init__(self, name, character, **gait):
        super().__init__()
        self.name, self.names, self.joints = name, [], []
        self.whole, self.minor = Soup(), Soup()
        self.gait = {'tempo': 8.5, 'stride': .15, 'step': .12, 'flutter': .10, 'glance': .5, **gait}
        self.character = [float(v) for v in character]

    def joint(self, name, at, under='body', phase=0., wheel=0., **poses):
        """poses: channel = (turn in degrees x y z, shift x y z), added up, so each may be left out. The first joint is
        'body', under None. A second one under None is a chassis that turns all the way to where it walks.
        wheel: the radius of a wheel that turns about X at `at`. It rolls as far as the machine goes and stands when it stands."""
        assert not set(poses) - set(CHANNELS), poses
        assert self.names or (name == 'body' and under is None), 'the first joint is the body, under None'
        self.names.append(name)
        self.joints.append({'at': [float(v) for v in at], 'under': -1 if under is None else self.names.index(under), 'phase': float(phase),
                            'poses': {k: [float(x) for v in p for x in v] for k, p in poses.items()}})
        if wheel:
            assert 'roll' not in poses, 'a wheel rolls by itself'
            self.joints[-1]['drive'] = True
            self.joints[-1]['poses']['roll'] = [degrees(1/wheel), 0., 0., 0., 0., 0.]
        assert len(self.joints) <= 20

    def add(self, soup, joint='body', foot=0., fine=False, matrix=None):
        """joint: a name, or a function of the place: a piece may hang on two joints and bends between them.
        foot: how far a corner stays on the board, 0 to 1, below zero how loose it is; a number or a function of the place.
        fine: what is left out from far away. Strokes never are."""
        made = Soup().merge(soup, matrix)
        name = joint if callable(joint) else lambda p: joint
        weight = foot if callable(foot) else lambda p: foot
        spots = [np.array(p) for p in made.v]
        hang = [(self.names.index(name(p)), float(weight(p))) for p in spots]
        made.hang = [[hang[i] for i in f] for f in made.f]
        (self.minor if fine else self.whole).merge(made)

    def stance(self, hip, stiff=1.):
        """The weight of a leg: 0 at the height of its hip, 1 on the board."""
        return lambda p: float(np.clip((hip - p[1])/hip, 0, 1))**stiff

    def finish(self):
        if not self.soups:
            far = sum(len(f) - 2 for f in self.whole.f)
            low = min(p[1] for p in self.whole.v)
            print('GLB %s far %d triangles, lowest point %.2f' % (self.name, far, low))
            assert abs(low) < .06, 'It has to stand on the board at y = 0'
            self.node(self.name, character=self.character, ground=0., far=far, joints=json.dumps(self.joints), **self.gait).merge(self.whole).merge(self.minor)


def heap(points):
    """How a piece lies when it has come off: the direction that points up then, across its flattest side, and the few points it can rest on."""
    ways = [unit(w) for w in np.array(np.meshgrid((-1, 0, 1), (-1, 0, 1), (-1, 0, 1))).reshape(3, -1).T if any(w)]
    golden = np.arange(400) + .5
    high, turn_ = 1 - golden/400, golden*pi*(1 + 5**.5)     # half a sphere
    some = np.stack((np.sin(np.arccos(high))*np.cos(turn_), np.sin(np.arccos(high))*np.sin(turn_), high), 1)
    along = points @ some.T
    up = some[np.argmin(along.max(0) - along.min(0))]
    picks = {int(np.argmax(points @ w)) for w in ways + [up, -up]}
    return dict(rest=[float(x) for x in up], hull=[float(x) for i in sorted(picks) for x in points[i]])


def build(machine, samples=48, reach=1.6, dim=True):
    """Blender objects with weighted normals and occlusion in the vertex colours."""
    crowd = isinstance(machine, Trooper)
    if crowd:
        machine.finish()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    skin = bpy.data.materials.new('Lacquer')
    made = {}
    for name, soup in machine.soups.items():
        mesh = bpy.data.meshes.new(name)
        origin = machine.at[name]
        if soup.v:
            mesh.from_pydata([tuple(np.array(p) - origin) for p in soup.v], [], soup.f)
            for label, data in (('Paint', soup.uv), ('Along', soup.uv2)) + ((('Joint', soup.hang),) if crowd else ()):
                layer = mesh.uv_layers.new(name=label)
                flat = np.array([c for f in data for c in f], 'f')
                flat[:, 1] = 1 - flat[:, 1]     # glTF turns V over
                layer.data.foreach_set('uv', flat.ravel())
            shade = mesh.color_attributes.new('Shade', 'FLOAT_COLOR', 'CORNER')
            shade.data.foreach_set('color', np.ones(len(mesh.loops)*4, 'f'))
            for e in mesh.edges:
                e.use_edge_sharp = frozenset(e.vertices) in soup.sharp
            mesh.polygons.foreach_set('use_smooth', [True]*len(mesh.polygons))
            mesh.validate()
        mesh.materials.append(skin)
        thing = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(thing)
        notes = machine.notes[name]
        for k, v in (notes | heap(np.array(soup.v) - origin) if 'stage' in notes and soup.v else notes).items():
            thing[k] = v
        made[name] = thing
        if soup.v:
            w = thing.modifiers.new('Weighted', 'WEIGHTED_NORMAL')
            w.keep_sharp, w.weight, w.mode = True, 60, 'FACE_AREA_WITH_ANGLE'
    for name, up in machine.parent.items():
        if up:
            made[name].parent = made[up]
            made[name].location = machine.at[name] - machine.at[up]
        else:
            made[name].location = machine.at[name]
    if samples:
        scene = bpy.context.scene
        scene.render.engine = 'CYCLES'
        scene.cycles.samples = samples
        scene.world = bpy.data.worlds.new('World')
        scene.world.light_settings.distance = reach
        scene.render.bake.target = 'VERTEX_COLORS'
        covers = [thing for name, thing in made.items() if machine.notes[name].get('stage')]
        for thing in made.values():
            if len(thing.data.vertices):
                for cover in covers:        # They come off: what lies under them must not be black.
                    cover.hide_render = thing not in covers
                thing.data.color_attributes.active_color = thing.data.color_attributes['Shade']
                bpy.ops.object.select_all(action='DESELECT')
                thing.select_set(True)
                bpy.context.view_layer.objects.active = thing
                bpy.ops.object.bake(type='AO')
    for name, soup in machine.soups.items():
        if soup.v:      # beside the occlusion: length/8 and half width of the plate, and what does not bend
            mesh = made[name].data
            shade = mesh.color_attributes['Shade']
            flat = np.empty(len(mesh.loops)*4, 'f')
            shade.data.foreach_get('color', flat)
            flat = flat.reshape(-1, 4)
            size = np.repeat(np.array(soup.size, 'f'), [len(f) for f in soup.f], axis=0)
            flat[:, 1], flat[:, 2], flat[:, 3] = size[:, 0]/8, size[:, 1], 1 - size[:, 2]
            shade.data.foreach_set('color', flat.ravel())
    return made


def save(machine, path, root=None, limit=60000):
    """A machine of the crowd is written as foe_<name>.glb, so that the game finds it."""
    if isinstance(machine, Trooper):
        folder, name = str(path).rsplit('/', 1)
        path = '%s/foe_%s' % (folder, name)
    if root:
        top = bpy.data.objects.new(root, None)
        bpy.context.scene.collection.objects.link(top)
        for name, up in machine.parent.items():
            if not up:
                bpy.data.objects[name].parent = top
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=False, export_normals=True, export_tangents=False, export_apply=True,
                              export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_extras=True, export_materials='EXPORT', export_animations=False)
    raw = open(path, 'rb').read()
    doc = json.loads(raw[20:20 + struct.unpack('<I', raw[12:16])[0]])
    total = sum(doc['accessors'][p['indices']]['count']//3 for m in doc['meshes'] for p in m['primitives'])
    print('GLB', path, total, 'triangles', '%.2f MB' % (len(raw)/1e6), machine.triangles())
    if total > limit:
        raise ValueError('Too many triangles')


# ---------------------------------------------------------------- armour: a stroke is a chain of plates

def tier(ridge=.05, high=.50):
    """Two layers of armour: a wide shell with a polished edge, a lacquer plate on it, a lit slot behind.
    A polished edge is a narrow bevel of its own, hard on both sides."""
    half = [(.60, .34, CUT, 1), (.65, .27, FLANK, 1), (.67, .10, LIGHT, 1), (.73, .12, SECOND, 1), (.95, -.02, CUT, 1), (1., -.09, FLANK, 1), (.94, -.32, FLANK, 1), (.78, -.62, STEEL, 1),
            (.62, -.64, LIGHT, 1), (.56, -.72, FLANK, 1), (.26, -1., FLANK, 1)]
    pts = [(ridge, high, LACQUER, 1)] + half
    pts += [(-half[i][0], half[i][1], half[i - 1][2] if i else LACQUER, half[i][3]) for i in range(len(half) - 1, -1, -1)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [bool(p[3]) for p in pts], [i for i, p in enumerate(pts) if p[1] > .2]


def ease(keys, t):
    """A smooth curve through the keys that never overshoots."""
    x, y = np.array([k[0] for k in keys], float), np.array([k[1] for k in keys], float)
    h, d = np.diff(x), np.diff(y)/np.diff(x)
    m = np.concatenate(([d[0]], [0 if a*b <= 0 else 2*a*b/(a + b) for a, b in zip(d[:-1], d[1:])], [d[-1]]))
    t = np.asarray(t, float)
    i = np.clip(np.searchsorted(x, t, 'right') - 1, 0, len(h) - 1)
    u = (t - x[i])/h[i]
    return (2*u**3 - 3*u**2 + 1)*y[i] + (u**3 - 2*u**2 + u)*h[i]*m[i] + (3*u**2 - 2*u**3)*y[i + 1] + (u**3 - u**2)*h[i]*m[i + 1]


def lean_tier():
    pts = [(.05, .46, LACQUER), (.70, .22, CUT), (.88, .02, FLANK), (.84, -.50, LIGHT), (.60, -.62, FLANK), (-.60, -.62, LIGHT), (-.84, -.50, FLANK), (-.88, .02, CUT), (-.70, .22, LACQUER)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [0, 1, 8]


def low_tier(side=1):
    """As lean_tier, but the ridge lies near one edge: one broad face and one narrow one."""
    pts = [(-.52, .44, LACQUER), (.74, .16, CUT), (.90, -.04, FLANK), (.84, -.50, LIGHT), (.60, -.62, FLANK), (-.60, -.62, LIGHT), (-.84, -.50, FLANK), (-.90, .0, CUT), (-.74, .26, LACQUER)]
    if side < 0:
        flipped = [(-u, v) for u, v, _ in pts]
        order = [0] + list(range(len(pts) - 1, 0, -1))
        paints = [p[2] for p in pts]
        return np.array([flipped[i] for i in order]), [paints[(i - 1) % len(pts)] for i in order], [True]*len(pts), [0, 1, 8]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [0, 1, 8]


def groove():
    """The bare limb of a boss: a burning seam runs along its middle. Its covers hide it until they are shot off."""
    half = [(.08, .14, FLANK), (.15, .44, CUT), (.23, .44, LACQUER), (.86, .22, CUT), (1., -.05, FLANK), (.90, -.44, LIGHT), (.76, -.58, FLANK), (.36, -1., FLANK)]
    pts = half + [(-half[i][0], half[i][1], half[i - 1][2] if i else LIGHT) for i in range(len(half) - 1, -1, -1)]
    return np.array([p[:2] for p in pts]), [p[2] for p in pts], [True]*len(pts), [i for i, p in enumerate(pts) if p[1] > .2]


def raised(path, h, front=(0, 0, 1)):
    """The line of a cover that lies `h` in front of a limb."""
    return [tuple(np.array(p, float) + unit(front)*h) for p in path]


def refine(section, w, d, fine=2, bow=.02):
    """Folded steel: every edge stays hard. A lacquer face is bowed by `bow` of its width, just enough to move a gleam."""
    pts, mats, hard, _ = section
    made, real = [], np.array((w, d))
    for j, a in enumerate(pts):
        b = pts[(j + 1) % len(pts)]
        count = fine if mats[j] in (LACQUER, SECOND) else 1
        along = (b - a)*real
        out_ = np.array((along[1], -along[0]))
        out_ = unit(out_ if np.dot(out_, (a + b)*real) > 0 else -out_)
        for k in range(count):
            t = k/count
            made.append((*(a + (b - a)*t + out_*bow*np.linalg.norm(along)*4*t*(1 - t)/real), mats[j], hard[j] and k == 0))
    return np.array([m[:2] for m in made]), [m[2] for m in made], [m[3] for m in made], [i for i, m in enumerate(made) if m[1] > .2]


EDGE = ((0, .70), (.16, 1.06), (.62, .96), (1, .72))       # how the width of a plate swells and falls off


def plate(path, w, d, front=(0, 0, 1), keys=EDGE, thick=((0, .7), (.2, 1.), (.7, .95), (1, .65)), skew=(.7, -.7), section=None, stations=12, caps=(CUT, CUT), phase=0., swap=None, sink=.055, crisp=True, rake=0., fine=2, bow=.02, tips=(.22, .30), bevel=.022):
    """Armour. `crisp` is folded: flat from key to key, each fold is a narrow bevel (metres). Otherwise it is drawn in one curve.
    `sink` is the bevel at both ends (metres), `tips` how far the ridge runs in at the start and out at the end.
    `rake` slants the back of a deep plate."""
    pts, mats, hard, top = refine(section or tier(), w, d, fine, bow)
    mats = [swap.get(x, x) for x in mats] if swap else mats
    path = [tuple(map(float, p)) for p in path]
    if len(path) == 2:
        path = [path[0], tuple((np.array(path[0]) + path[1])/2), path[1]]
    long = float(np.sum(np.linalg.norm(np.diff(np.array(curve(path, np.linspace(0, 1, 24)))[:, :3], axis=0), axis=1)))
    sink = min(.12, sink/long) if sink else 0
    folds = sorted({round(k[0], 4) for k in list(keys) + list(thick)} | {0., 1.})
    inner = [t for t in folds if 0 < t < 1] if crisp else []
    half = bevel/long
    rings = {round(t + e*half, 5) for t in inner for e in (-1, 1)}
    fixed = sorted({0., 1.} | rings | ({round(sink, 5), round(1 - sink, 5)} if sink else set()) | (set() if crisp else set(folds)))
    steps = sorted(set(fixed) | {round(t, 5) for t in np.linspace(0, 1, stations) if min(abs(t - c) for c in fixed) > .035})
    if crisp:
        turns = [0.] + inner + [1.]
        grow = lambda k, t: np.interp(t, *zip(*k))
        corner = np.array(curve(path, turns))
        place_ = np.stack([np.interp(steps, turns, corner[:, q]) for q in range(3)], 1)
        bend = np.gradient(corner, np.array(turns), axis=0) if len(turns) > 2 else np.repeat(corner[1:] - corner[:1], 2, 0)
        way = np.stack([np.interp(steps, turns, bend[:, q]) for q in range(3)], 1)
    else:
        grow = ease
        place_ = curve(path, steps)
        way = np.gradient(place_, np.array(steps), axis=0)
    size = np.maximum(grow(keys, steps), 0)*w
    deep = np.maximum(grow(thick, steps), 0)*d
    verts, n = [], len(pts)
    for i, t in enumerate(steps):
        tangent = unit(way[i])
        face = np.asarray(front(place_[i], t) if callable(front) else front, float)
        normal = unit(face - tangent*np.dot(face, tangent))
        side = np.cross(tangent, normal)
        p = pts.copy()
        if sink and (t == 0 or t == 1):     # the upper plate ends in a slope
            for j in top:
                p[j] = p[j]*(.93, .62)
        lean = skew[0]*max(0, 1 - t/.3) + skew[1]*max(0, 1 - (1 - t)/.3)
        point = tips[0]*max(0, 1 - t/.3) + tips[1]*max(0, 1 - (1 - t)/.3)
        for s, h in p:
            verts.append(place_[i] + side*s*max(size[i], .004) + normal*h*max(deep[i], .006) + tangent*(s*max(size[i], .004)*lean + (1 - abs(s))*size[i]*point + min(h, 0)*rake*deep[i]))
    faces, paint, uv, uv2, sharp = [], [], [], [], []
    for i in range(len(steps) - 1):
        for j in range(n):
            k = (j + 1) % n
            faces.append((i*n + j, i*n + k, (i + 1)*n + k, (i + 1)*n + j))
            m = CUT if sink and i in (0, len(steps) - 2) and mats[j] == LACQUER else mats[j]
            paint.append(m)
            uv.append([(m, steps[i]), (m, steps[i]), (m, steps[i + 1]), (m, steps[i + 1])])
            a_, b_ = .5 + pts[j][0]*.25, .5 + pts[k][0]*.25       # half of it is the middle of the plate
            uv2.append([(a_, phase), (b_, phase), (b_, phase), (a_, phase)])
            if hard[j]:
                sharp.append((i*n + j, (i + 1)*n + j))
        if steps[i] in rings or sink and steps[i] in (round(sink, 5), round(1 - sink, 5)):
            sharp += [(i*n + j, i*n + (j + 1) % n) for j in range(n)]
    last = (len(steps) - 1)*n
    for cap, base, s in ((caps[0], 0, -1), (caps[1], last, 1)):
        middle = len(verts)
        verts.append(np.mean(verts[base:base + n], 0) + unit(way[0 if base == 0 else -1])*s*size[0 if base == 0 else -1]*.10)
        for q in range(n):
            a, b = base + q, base + (q + 1) % n
            faces.append((a, b, middle) if s > 0 else (b, a, middle))
            paint.append(cap)
            uv.append([(cap, float(s > 0))]*3)
            uv2.append([(.5, phase)]*3)
        sharp += [(base + j, base + (j + 1) % n) for j in range(n)]
    soup = Soup().add(verts, faces, paint, uv, uv2, sharp)
    soup.size = [(long, w, 0.)]*len(faces)
    if volume(soup) < 0:
        soup.f = [tuple(reversed(f)) for f in soup.f]
        soup.uv = [list(reversed(u)) for u in soup.uv]
        soup.uv2 = [list(reversed(u)) for u in soup.uv2]
    return soup


def bone(path, w, d=None, front=(0, 0, 1), count=6, mat=LIGHT):
    """The dark core of a limb that shows in its joints."""
    return sweep([(*p, w, d or w) for p in (path if len(path) > 2 else [path[0], tuple((np.array(path[0]) + path[1])/2), path[1]])],
                 (np.array([(-1, -.4), (-1, .4), (-.4, 1), (.4, 1), (1, .4), (1, -.4), (.4, -1), (-.4, -1)]), [mat]*8, [True]*8), front, count, caps=(mat, mat))


def piston(a, b, r=.07):
    """A cylinder and its polished rod."""
    a, b = np.array(a, float), np.array(b, float)
    ring = (np.array([(cos(t), sin(t)) for t in np.linspace(0, tau, 10, endpoint=False)]), [STEEL]*10, [False]*10)
    s = sweep([(*a, r, r), (*(a + (b - a)*.3), r, r), (*(a + (b - a)*.58), r, r)], ring, (0, .3, 1), 4, phase=10.)
    return s.merge(sweep([(*(a + (b - a)*.5), r*.55, r*.55), (*(a + (b - a)*.75), r*.55, r*.55), (*b, r*.55, r*.55)], (ring[0], [CUT]*10, ring[2]), (0, .3, 1), 4, phase=10.))


def edge_blade(root, tip, flat, w, d, phase=20.5, sweep_=.10, count=22):
    """A long single-edged blade: a straight spine in lacquer, a polished edge that bows out, a slanted point."""
    root, tip, flat = np.array(root, float), np.array(tip, float), unit(flat)
    way = unit(tip - root)
    flat = unit(flat - way*np.dot(flat, way))
    wide = np.cross(flat, way)
    long = np.linalg.norm(tip - root)
    steps = [0, .02, .06, .10] + list(np.linspace(.16, .86, count - 9)) + [.90, .94, .975, 1.]
    edge = ease([(0, .34), (.06, .40), (.10, .78), (.45, 1.), (.86, .84), (1., .0)], steps)*w
    back = ease([(0, -.34), (.10, -.36), (.5, -.30), (.86, -.12), (1., .0)], steps)*w
    lift = ease([(0, 0), (.5, .02), (1, sweep_)], steps)*long
    # Across: spine, upper face, line of light, bevel, edge.
    shape = [(0., .0, FLANK), (.04, .9, LACQUER), (.50, 1.0, LIGHT), (.54, .96, CUT), (1., 0., CUT), (.54, -.96, LIGHT), (.50, -1.0, LACQUER), (.04, -.9, FLANK)]
    n, verts, faces, paint, uv, uv2, sharp = len(shape), [], [], [], [], [], []
    for t, a, b, h in zip(steps, back, edge, lift):
        thin = d*(1 - .75*t)
        for x, y, _ in shape:
            verts.append(root + way*long*t + wide*(a + (b - a)*x - h) + flat*y*thin*min(1, (b - a)/(w*.3)))
    for i in range(len(steps) - 1):
        for j in range(n):
            k, m = (j + 1) % n, shape[j][2]
            faces.append((i*n + j, i*n + k, (i + 1)*n + k, (i + 1)*n + j))
            paint.append(m)
            uv.append([(m, steps[i]), (m, steps[i]), (m, steps[i + 1]), (m, steps[i + 1])])
            # The lacquer beside the spine is drawn on like a plate.
            a, b = ((.5 - .155, .5 + .155) if j == 1 else (.5 + .155, .5 - .155)) if m == LACQUER else (.5, .5)
            uv2.append([(a, phase), (b, phase), (b, phase), (a, phase)])
            sharp.append((i*n + j, (i + 1)*n + j))
    faces.append(tuple(range(n)))
    paint.append(STEEL), uv.append([(STEEL, 0)]*n), uv2.append([(.5, phase)]*n)
    soup = Soup().add(verts, faces, paint, uv, uv2, sharp)
    soup.size = [(long, w*.5, 0.)]*len(faces)
    if volume(soup) < 0:
        soup.f = [tuple(reversed(f)) for f in soup.f]
        soup.uv, soup.uv2 = [list(reversed(u)) for u in soup.uv], [list(reversed(u)) for u in soup.uv2]
    return soup


def lamp(a, b, w, d, front=(0, 0, 1), mat=CORE, phase=0., fine=14):
    """A slit of light, pointed at both ends."""
    a, b = np.array(a, float), np.array(b, float)
    return sweep([(*a, .01, d*.3), (*((a*2 + b)/3), w, d), (*((a + b*2)/3), w*.8, d), (*b, .01, d*.3)], (np.array([(-1, 0), (0, 1), (1, 0), (0, -1)]), [mat]*4, [False]*4), front, fine, caps=(mat, mat), phase=phase)
