"""拼装模型 part kit: the strokes are the limbs. Few large bevelled beams, one paint atlas per model, own GLB writer.

Coordinates are those of the game: X right, Y up, +Z to the camera. A piece belongs to a node; `both` makes its
mirror image too (a node name in R gets its partner in L) and both share the same place in the atlas. Nodes whose
name begins with Stroke are strokes; everything else is a joint, wheel, weapon or core.
Bake: colour with ink in the seams and bare edges, and one map with occlusion, roughness and metal.
"""
import json
import struct
import sys
from math import cos, pi, radians, sin
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

# Colour, roughness, metal, light.
PAINT = {
    'pale': ('B9C3CE', .30, .0, 0),
    'white': ('E9E3D4', .27, .0, 0), 'cream': ('C9C0AC', .40, .0, 0), 'teal': ('0C6672', .24, .0, 0), 'ink': ('0B3A44', .36, .0, 0),
    'copper': ('E08A3C', .30, .45, 0), 'dark': ('30343D', .50, .35, 0), 'black': ('17191E', .62, .1, 0), 'rubber': ('1D1E21', .82, .0, 0),
    'steel': ('B4BCC6', .28, .85, 0), 'gun': ('5A616C', .36, .75, 0), 'mint': ('1FE8B6', .3, .0, 1),
    'red': ('C9241B', .27, .0, 0), 'verm': ('E2492C', .27, .0, 0), 'blood': ('B0211A', .34, .0, 0), 'coal': ('2B2C33', .48, .35, 0), 'soot': ('15151A', .62, .1, 0),
    'bone': ('80603F', .40, .0, 0), 'amber': ('FF8E10', .3, .0, 1), 'brass': ('D79A32', .32, .75, 0),
}
I4 = Matrix.Identity(4)
MIRROR = np.array((-1., 1., 1.))


def T(x=0, y=0, z=0):
    return Matrix.Translation((x, y, z))


def R(axis, deg):
    return Matrix.Rotation(radians(deg), 4, axis.upper())


def S(x, y=None, z=None):
    return Matrix.Diagonal((x, x if y is None else y, x if z is None else z, 1))


def linear(code):
    c = np.array([int(code[i:i + 2], 16)/255 for i in (0, 2, 4)])
    return np.where(c <= .04045, c/12.92, ((c + .055)/1.055)**2.4)


# ---------------------------------------------------------------- shapes, each a bmesh

def soften(bm, width, seg=2, over=24):
    if width <= 0:
        return bm
    bm.normal_update()
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > radians(over)]
    bmesh.ops.bevel(bm, geom=edges, offset=width, segments=seg, profile=.55, affect='EDGES', clamp_overlap=True)
    return bm


def curve(points, n=4):
    """Catmull-Rom through points of any dimension."""
    p = np.array(points, float)
    q = np.vstack((2*p[0] - p[1], p, 2*p[-1] - p[-2]))
    out = []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        for t in np.arange(n)/n:
            out.append(.5*(2*b + (c - a)*t + (2*a - 5*b + 4*c - d)*t*t + (3*b - a - 3*c + d)*t**3))
    return np.array([*out, p[-1]])


def beam(path, wide, deep, cham=.12, cuts=(0, 0), bevel=.04, seg=2, back=None, tip=(0, 0)):
    """A stroke with a body: a path (x, y, z) seen from the front as a band `wide` across, `deep` from front to
    back, with broad chamfers. cuts: slope of the ends in degrees. back: chamfer behind. tip: how far each end
    is drawn in, like a cap."""
    p = np.array(path, float)
    n = len(p)
    w = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(np.atleast_1d(wide))), np.atleast_1d(wide))/2
    d = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(np.atleast_1d(deep))), np.atleast_1d(deep))/2
    back = cham if back is None else back
    rows = []
    flat = p[:, :2]

    def ring(i, shrink=0., out=0.):
        a = flat[max(i, 1)] - flat[max(i, 1) - 1]
        b = flat[min(i, n - 2) + 1] - flat[min(i, n - 2)]
        a, b = a/np.linalg.norm(a), b/np.linalg.norm(b)
        m = (a + b)/np.linalg.norm(a + b)
        m = np.array((-m[1], m[0]))
        k = 1/max(.45, m @ np.array((-a[1], a[0])))
        lean = {0: np.tan(radians(cuts[0])), n - 1: np.tan(radians(cuts[1]))}.get(i, 0)
        across = m*k + a*lean
        h, e = w[i] - shrink, d[i] - shrink
        c, g = min(cham, h*.7, e*.7), min(back, h*.7, e*.7)
        spots = [(-h, e - c), (-h + c, e), (h - c, e), (h, e - c), (h, -e + g), (h - g, -e), (-h + g, -e), (-h, -e + g)]
        return [(*(flat[i] + across*s + a*out), p[i, 2] + z) for s, z in spots]

    if tip[0]:
        rows.append(ring(0, tip[0], -tip[0]))
    rows += [ring(i) for i in range(n)]
    if tip[1]:
        rows.append(ring(n - 1, tip[1], tip[1]))
    bm = bmesh.new()
    vs = [[bm.verts.new(q) for q in r] for r in rows]
    for a, b in zip(vs, vs[1:]):
        for j in range(8):
            bm.faces.new((a[j], a[(j + 1) % 8], b[(j + 1) % 8], b[j]))
    bm.faces.new(vs[0])
    bm.faces.new(vs[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return soften(bm, bevel, seg)


def slab(outline, depth, bevel=.04, seg=2, cham=0., lift=None, front=1., dent=None, groove=None, back=0.):
    """An outline in XY, thick in Z from 0 to depth. cham/lift: a broad chamfer around the front, back: behind.
    front: the front is that much smaller. dent=(inset, depth): a recessed panel. groove=(inset, width, depth)."""
    bm = bmesh.new()
    lift = cham*.9 if lift is None else lift
    p = [bm.verts.new((x, y, 0)) for x, y in outline]
    base = bm.faces.new(p)
    base.normal_update()
    if base.normal.z > 0:
        base.normal_flip()
    top = bmesh.ops.extrude_face_region(bm, geom=[base])
    verts = [v for v in top['geom'] if isinstance(v, bmesh.types.BMVert)]
    middle = sum((v.co for v in verts), Vector())/len(verts)
    for v in verts:
        v.co = middle + (v.co - middle)*front
        v.co.z = depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for sign, c in ((1, cham), (-1, back)):
        if c:
            face = max((f for f in bm.faces if f.normal.z*sign > .9), key=lambda f: f.calc_area())
            h = lift if sign > 0 else c*.9
            for v in face.verts:
                v.co.z -= sign*h
            bm.normal_update()
            bmesh.ops.inset_region(bm, faces=[face], thickness=c, depth=h, use_even_offset=True)
            bm.normal_update()
    soften(bm, bevel, seg)
    if groove or dent:
        bm.normal_update()
        face = max((f for f in bm.faces if f.normal.z > .98), key=lambda f: f.calc_area())
        if groove:
            a, w, d = groove
            for t, h in ((a, 0), (w, -d), (w*.6, 0), (w, d)):
                bmesh.ops.inset_region(bm, faces=[face], thickness=t, depth=h, use_even_offset=True)
        else:
            bmesh.ops.inset_region(bm, faces=[face], thickness=dent[0], depth=0, use_even_offset=True)
            bmesh.ops.inset_region(bm, faces=[face], thickness=abs(dent[1])*.6, depth=dent[1], use_even_offset=True)
    return bm


SIDE = Matrix(((0, 0, 1, 0), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1)))    # an outline in (z, y), thick in X


def side(outline, wide, **how):
    """The same with an outline in (z, y), thick in X from 0 to wide."""
    bm = slab(outline, wide, **how)
    bm.transform(SIDE)
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm


def keel(outline, wide, cham=.14, **how):
    """The same, centred, with a broad chamfer on both flanks: for prows, blades and feet."""
    bm = side(outline, wide, cham=cham, back=cham, **how)
    bm.transform(T(-wide/2))
    return bm


def along(path, a, b):
    """The part of a path between two shares of its length, with its corners, and the shares of its points."""
    p = np.array(path, float)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p[:, :2], axis=0), axis=1))]
    far /= far[-1]
    t = np.r_[a, far[(far > a + .012) & (far < b - .012)], b]
    return np.stack([np.interp(t, far, p[:, k]) for k in range(3)], 1), t


def limb(m, node, paint, path, wide, deep, cuts=(), gap=.07, cham=.16, ends=(0, 0), tip=(.05, .05), frame='dark', inner=.74,
         plate=None, plates=None, rise=.05, bevel=.022, steps=None, seg=2, paints=None, rear=None, **how):
    """A stroke as a limb: armour sleeves on a dark frame that shows in the gaps between them, each with a raised
    plate on its front. wide and deep run along the path, cuts are the shares of its length where a gap is."""
    p = np.array(path, float)
    total = np.linalg.norm(np.diff(p[:, :2], axis=0), axis=1).sum()
    size = lambda a, t: np.interp(t, np.linspace(0, 1, len(np.atleast_1d(a))), np.atleast_1d(a))
    g = gap/total/2
    marks = [0, *cuts, 1]
    if cuts:
        q, t = along(p, .02, .98)
        m.put(node, frame, beam(q, size(wide, t)*inner, size(deep, t)*inner, cham*.5, bevel=0), **how)
    for i, (a, b) in enumerate(zip(marks, marks[1:])):
        first, last = i == 0, i == len(marks) - 2
        q, t = along(p, a if first else a + g, b if last else b - g)
        k = steps[i] if steps else 1.
        w, d = size(wide, t)*k, size(deep, t)*k
        caps = (tip[0] if first else .035, tip[1] if last else .035)
        colour = paints[i] if paints and paints[i] else paint
        m.put(node, colour, beam(q, w, d, cham, (ends[0] if first else 0, ends[1] if last else 0), bevel, seg, tip=caps), **how)
        show = plates[i] if plates else plate
        if show:
            edge = .13/total
            q, t = along(p, a + edge + g, b - edge - g)
            q[:, 2] += size(deep, t)*k/2 + rise - .12
            lean = [np.degrees(np.arctan(np.tan(radians(e))*.9)) for e in (ends[0] if first else 0, ends[1] if last else 0)]
            m.put(node, show, beam(q, np.maximum(.05, size(wide, t)*k - 2*cham - .06), .24, rise*.8, lean, min(bevel, .012), 1, back=0.001), **how)
        if rear:
            edge = .13/total
            q, t = along(p, a + edge + g, b - edge - g)
            q[:, 2] -= size(deep, t)*k/2 + rise - .12
            m.put(node, rear, beam(q, np.maximum(.05, size(wide, t)*k - 2*cham - .06), .24, .001, (0, 0), min(bevel, .012), 1, back=rise*.8), **how)


def bolt(r=.07, h=.05):
    """A hexagon socket, looking along +Z."""
    return lathe([(0, 0), (r, 0), (r, h*.7), (r*.8, h), (r*.5, h), (r*.42, h*.3), (0, h*.3)], 6)


def louvre(m, node, at, w, h, n=3, depth=.07, dark='black', slat='gun', **how):
    """A dark opening with slats across, looking along +Z of the frame `at`."""
    m.put(node, dark, box(w, h, depth, .01, 1), at, **how)
    for i in range(n):
        y = -h/2 + h*(i + .5)/n
        m.put(node, slat, box(w*.88, h/n*.45, depth*.9, .008, 1), at @ T(0, y, depth*.35) @ R('x', 28), **how)


def piston(m, node, a, b, r=.08, **how):
    a, b = Vector(a), Vector(b)
    m.put(node, 'gun', rod(a, a.lerp(b, .55), r, n=12, bevel=.015), **how)
    m.put(node, 'steel', rod(a.lerp(b, .5), b, r*.6, n=10, bevel=.01), **how)


def box(w, h, d, bevel=.04, seg=2, front=1., cham=0., **how):
    bm = slab([(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], d, bevel, seg, cham, front=front, **how)
    bm.transform(T(0, 0, -d/2))
    return bm


def lathe(profile, n=40, bevel=0.):
    """(radius, height) turned about the Z axis."""
    bm = bmesh.new()
    rows = []
    for r, z in profile:
        if r < 1e-4:
            rows.append([bm.verts.new((0, 0, z))]*n)
        else:
            rows.append([bm.verts.new((r*cos(2*pi*i/n), r*sin(2*pi*i/n), z)) for i in range(n)])
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            j = (i + 1) % n
            c = (a[i], a[j], b[j], b[i])
            corners = [v for k, v in enumerate(c) if v not in c[:k]]
            if len(corners) > 2:
                bm.faces.new(corners)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return soften(bm, bevel, 2, 35) if bevel else bm


def rod(a, b, r, r2=None, n=16, bevel=.03):
    """A cylinder from a to b."""
    a, b = Vector(a), Vector(b)
    long = (b - a).length
    r2 = r if r2 is None else r2
    e = min(bevel, r*.4, r2*.4, long*.3)
    bm = lathe([(0, 0), (r - e, 0), (r, e), (r2, long - e), (r2 - e, long), (0, long)], n)
    bm.transform(Matrix.Translation(a) @ (b - a).to_track_quat('Z', 'Y').to_matrix().to_4x4())
    return bm


def ball(r, n=20, squash=1.):
    rows = max(5, n//2)
    return lathe([(r*sin(pi*i/rows), -r*squash*cos(pi*i/rows)) for i in range(rows + 1)], n)


def arc(r0, r1, a0, a1, n=12):
    """An outline: part of a ring."""
    turn = [radians(a0 + (a1 - a0)*i/n) for i in range(n + 1)]
    return [(r1*cos(a), r1*sin(a)) for a in turn] + [(r0*cos(a), r0*sin(a)) for a in turn[::-1]]


# ---------------------------------------------------------------- the model

def soft_normals(v, tri, over=38):
    """Each corner takes the faces around it that turn away less than `over`, weighted by their area."""
    a, b, c = v[tri[:, 0]], v[tri[:, 1]], v[tri[:, 2]]
    big = np.cross(b - a, c - a)
    unit = big/np.maximum(np.linalg.norm(big, axis=1, keepdims=True), 1e-12)
    corner = tri.reshape(-1)
    face = np.repeat(np.arange(len(tri)), 3)
    order = np.argsort(corner, kind='stable')
    starts = np.flatnonzero(np.r_[True, np.diff(corner[order]) > 0])
    out = np.zeros((len(corner), 3))
    limit = cos(radians(over))
    for s, e in zip(starts, np.r_[starts[1:], len(order)]):
        k = order[s:e]
        f = face[k]
        out[k] = ((unit[f] @ unit[f].T) > limit) @ big[f]
    return out/np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


class Model:
    scale = 1.          # of the wear: 1 for a machine about five units high
    lift = 0.           # 1: light from above is in the paint itself. Tops are lighter, undersides darker.
    flank = 1.          # The paint of what does not look to the front is that much darker: the character stands out.

    def __init__(self, name):
        self.name, self.pieces, self.tree, self.notes, self.strokes = name, [], {}, {}, ('Stroke',)

    def node(self, name, at=(0, 0, 0), under=None):
        self.tree[name] = (np.array(at, float), under)
        if name.endswith('R') and name[:-1] + 'L' not in self.tree:
            self.tree[name[:-1] + 'L'] = (np.array(at, float)*MIRROR, under[:-1] + 'L' if under and under.endswith('R') else under)

    def put(self, node, paint, bm, m=I4, both=False, joint=0, foot=0., tint=0.):
        bm.transform(m)
        if m.determinant() < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
        bm.verts.index_update()
        v = np.array([p.co[:] for p in bm.verts], float)
        tri = np.array([[p.index for p in f.verts] for f in bm.faces])
        bm.free()
        big = np.linalg.norm(np.cross(v[tri[:, 1]] - v[tri[:, 0]], v[tri[:, 2]] - v[tri[:, 0]]), axis=1)
        tri = tri[big > 1e-7]
        a, b, c = v[tri[:, 0]], v[tri[:, 1]], v[tri[:, 2]]
        size = float(np.sum(a*np.cross(b, c))/6)
        if size < 0:
            tri, size = tri[:, ::-1], -size
        self.pieces.append(dict(node=node, paint=paint, v=v, tri=tri, n=soft_normals(v, tri), both=both, joint=joint, foot=foot, tint=tint, size=size))

    def is_stroke(self, p):
        return p['node'].startswith(self.strokes)

    def triangles(self):
        return sum(len(p['tri'])*(2 if p['both'] else 1) for p in self.pieces)

    def share(self):
        """Of the volume: what is not a stroke."""
        both = [sum(p['size']*(2 if p['both'] else 1) for p in self.pieces if self.is_stroke(p) == k) for k in (False, True)]
        return both[0]/sum(both)

    # ------------------------------------------------------------ bake
    def bake(self, size, samples, folder, wear=1., ink=1.):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = 'CYCLES'
        scene.cycles.device = 'CPU'
        scene.cycles.samples = samples
        scene.world = bpy.data.worlds.new('w')

        def make(name, pieces, flip):
            v = np.concatenate([p['v']*(MIRROR if flip else 1) for p in pieces])
            off = np.cumsum([0] + [len(p['v']) for p in pieces])
            tri = np.concatenate([(p['tri'][:, ::-1] if flip else p['tri']) + o for p, o in zip(pieces, off)])
            me = bpy.data.meshes.new(name)
            me.from_pydata(v.tolist(), [], tri.tolist())
            ob = bpy.data.objects.new(name, me)
            scene.collection.objects.link(ob)
            return ob

        ob = make('all', self.pieces, False)
        pairs = [p for p in self.pieces if p['both']]
        if pairs:
            make('mirror', pairs, True)
        paints = sorted({p['paint'] for p in self.pieces})
        me = ob.data
        images = {}
        for what in ('colour', 'orm'):
            images[what] = bpy.data.images.new(what, size, size, alpha=False)
            if what == 'orm':
                images[what].colorspace_settings.name = 'Non-Color'
        graphs = [self._skin(k, images, wear, ink) for k in paints]
        for g in graphs:
            me.materials.append(g[0])
        me.polygons.foreach_set('material_index', np.concatenate([np.full(len(p['tri']), paints.index(p['paint'])) for p in self.pieces]).astype(np.int32))
        me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool))
        me.normals_split_custom_set(np.concatenate([p['n'] for p in self.pieces]).tolist())
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.smart_project(angle_limit=radians(62), island_margin=.0025 if size > 700 else .005, area_weight=.3)
        bpy.ops.object.mode_set(mode='OBJECT')
        uv = np.zeros(len(me.loops)*2, np.float32)
        me.uv_layers[0].data.foreach_get('uv', uv)
        uv = uv.reshape(-1, 2)
        at = 0
        for p in self.pieces:
            p['uv'] = uv[at:at + len(p['tri'])*3]
            at += len(p['tri'])*3
        self.maps = {}
        for what in ('colour', 'orm'):
            for mat, nodes in graphs:
                tree = mat.node_tree
                tree.nodes.active = nodes['image_' + what]
                tree.links.new(nodes[what], nodes['out'].inputs[0])
            bpy.ops.object.bake(type='EMIT', margin=6, use_clear=True)
            path = str(Path(folder)/f'{self.name}_{what}.jpg')
            images[what].filepath_raw = path
            images[what].file_format = 'JPEG'
            images[what].save(quality=90)
            self.maps[what] = Path(path).read_bytes()
            Path(path).unlink()

    def _skin(self, paint, images, wear, ink):
        code, rough, metal, light = PAINT[paint]
        mat = bpy.data.materials.new(paint)
        mat.use_nodes = True
        t = mat.node_tree
        t.nodes.clear()
        new, link = t.nodes.new, t.links.new
        nodes = {'out': new('ShaderNodeOutputMaterial')}
        for what in images:
            nodes['image_' + what] = new('ShaderNodeTexImage')
            nodes['image_' + what].image = images[what]

        def maths(op, a, b=None, clamp=False):
            n = new('ShaderNodeMath')
            n.operation, n.use_clamp = op, clamp
            for i, x in enumerate((a, b)):
                if isinstance(x, (int, float)):
                    n.inputs[i].default_value = x
                elif x is not None:
                    link(x, n.inputs[i])
            return n.outputs[0]

        def noise(scale, detail=3.):
            n = new('ShaderNodeTexNoise')
            n.inputs['Scale'].default_value = scale
            n.inputs['Detail'].default_value = detail
            link(new('ShaderNodeNewGeometry').outputs['Position'], n.inputs['Vector'])
            return n.outputs[0]

        def occlusion(far):
            n = new('ShaderNodeAmbientOcclusion')
            n.inputs['Distance'].default_value = far
            n.samples = 16
            return n.outputs['AO']

        def ramp(x, a, b):
            n = new('ShaderNodeMapRange')
            n.interpolation_type = 'SMOOTHSTEP'
            n.inputs['From Min'].default_value, n.inputs['From Max'].default_value = (a, b) if a < b else (b, a)
            if a > b:
                n.inputs['To Min'].default_value, n.inputs['To Max'].default_value = 1, 0
            link(x, n.inputs[0])
            return n.outputs[0]

        def mix(f, a, b):
            n = new('ShaderNodeMix')
            n.data_type = 'RGBA'
            for i, x in ((0, f), (6, a), (7, b)):
                if isinstance(x, (float, int)):
                    n.inputs[i].default_value = x
                elif isinstance(x, np.ndarray):
                    n.inputs[i].default_value = (*x, 1)
                else:
                    link(x, n.inputs[i])
            return n.outputs[2]

        c = linear(code)
        k = self.scale
        flank = self.flank
        dull = light == 0
        geo = new('ShaderNodeNewGeometry')
        bend = new('ShaderNodeBevel')
        bend.samples = 6
        bend.inputs['Radius'].default_value = .055*k
        dot = new('ShaderNodeVectorMath')
        dot.operation = 'DOT_PRODUCT'
        link(geo.outputs['True Normal'], dot.inputs[0])
        link(bend.outputs[0], dot.inputs[1])
        broad, fine = occlusion(1.3*k), occlusion(.16*k)
        # An edge is where the rounded normal leaves the true one and nothing is close by.
        edge = maths('MULTIPLY', ramp(dot.outputs['Value'], .985, .90), ramp(fine, .75, .97))
        chips = maths('MULTIPLY', edge, ramp(noise(5.5/k, 5.), .52, .60))
        # Paint: a little cloudy, ink in the seams, lighter on the edges, chipped here and there.
        soft = mix(ramp(noise(1.1/k, 4.), .3, .7), c*.90, np.minimum(1, c*1.06))
        if flank < 1 and dull:
            part = new('ShaderNodeSeparateXYZ')
            link(geo.outputs['True Normal'], part.inputs[0])
            soft = mix(ramp(part.outputs['Z'], .30, .62), c*flank, soft)
        if self.lift and dull:
            part = new('ShaderNodeSeparateXYZ')
            link(geo.outputs['True Normal'], part.inputs[0])
            soft = mix(ramp(part.outputs['Y'], .25, .75), soft, np.minimum(1, c*1.45 + .06))
            soft = mix(ramp(part.outputs['Y'], -.20, -.70), soft, c*.22)
        lit = mix(maths('MULTIPLY', edge, .55*dull + .25*self.lift*dull), soft, np.minimum(1, c*(1.18 + .2*self.lift) + .045 + .06*self.lift))
        bare = np.array((.30, .31, .34)) if metal < .2 else np.array((.55, .57, .6))
        worn = mix(maths('MULTIPLY', chips, wear*.75*dull), lit, bare)
        seam = maths('MULTIPLY', ramp(fine, .62, .12), .82*ink*dull)
        dirty = mix(seam, worn, c*.10 + np.array((.006, .007, .010)))
        final = mix(maths('MULTIPLY', ramp(broad, .75, .10), .45*dull), dirty, c*c*.55)
        emit = new('ShaderNodeEmission')
        link(final, emit.inputs[0])
        nodes['colour'] = emit.outputs[0]
        r = maths('ADD', maths('ADD', maths('MULTIPLY', ramp(noise(3.2/k, 4.), .35, .7), .12), rough - .05), maths('MULTIPLY', seam, .3), clamp=True)
        m = maths('MAXIMUM', metal, maths('MULTIPLY', chips, .5*wear))
        pack = new('ShaderNodeCombineColor')
        link(ramp(broad, .02, .85), pack.inputs[0])
        link(r, pack.inputs[1])
        link(m, pack.inputs[2])
        emit = new('ShaderNodeEmission')
        link(pack.outputs[0], emit.inputs[0])
        nodes['orm'] = emit.outputs[0]
        return mat, nodes

    # ------------------------------------------------------------ write
    def write(self, path, body='Armor', root='Chassis', lying=False, single=False, merge=None):
        """lying: the pieces of a lord, on their backs. single: one surface a mesh, light and tint in the colour."""
        blob, views, access = bytearray(), [], []

        def view(data, target=None):
            while len(blob) % 4:
                blob.append(0)
            views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': len(data), **({'target': target} if target else {})})
            blob.extend(data)
            return len(views) - 1

        def accessor(a, kind, code, limits=False):
            a = np.ascontiguousarray(a)
            access.append({'bufferView': view(a.tobytes(), 34963 if kind == 'SCALAR' else 34962), 'componentType': code, 'count': len(a), 'type': kind,
                           **({'min': a.min(0).tolist(), 'max': a.max(0).tolist()} if limits else {})})
            return len(access) - 1

        images = [{'bufferView': view(self.maps[k]), 'mimeType': 'image/jpeg', 'name': k} for k in ('colour', 'orm')]
        mats, index = [], {}

        def material(stroke, paint):
            light = PAINT[paint][3] and not single
            key = (bool(stroke), paint if light else '')
            if key not in index:
                index[key] = len(mats)
                m = {'name': ('stroke' if stroke else 'body') + (paint if light else ''),
                     'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicRoughnessTexture': {'index': 1}},
                     'occlusionTexture': {'index': 1}}
                if light:
                    m['emissiveFactor'] = [float(x) for x in linear(PAINT[paint][0])]
                mats.append(m)
            return index[key]

        parts = {}
        for p in self.pieces:
            for flip in ((False, True) if p['both'] else (False,)):
                name = merge or p['node']
                if flip and name.endswith('R'):
                    name = name[:-1] + 'L'
                tri = p['tri'].reshape(-1)
                v, n, uv = p['v'][tri], p['n'], p['uv']
                turn = np.arange(len(tri)).reshape(-1, 3)
                if flip:
                    v, n, turn = v*MIRROR, n*MIRROR, turn[:, ::-1]
                turn = turn.reshape(-1)
                v = v[turn] - self.tree.get(name, (0,))[0]
                n = n[turn]
                if lying:
                    v, n = (np.stack((a[:, 0], a[:, 2], -a[:, 1]), 1) for a in (v, n))
                joint = p['joint'][1 if flip else 0] if isinstance(p['joint'], tuple) else p['joint']
                rows = [v, n, np.stack((uv[turn][:, 0], 1 - uv[turn][:, 1]), 1)]
                if single:
                    rows += [np.tile((PAINT[p['paint']][3], p['tint'], float(self.is_stroke(p)), 1.), (len(v), 1)), np.tile((joint, p['foot']), (len(v), 1))]
                parts.setdefault(name, {}).setdefault(material(name.startswith('Stroke'), p['paint']), []).append(np.concatenate(rows, 1))
        nodes, meshes, names = [], [], {}
        for name in [*(self.tree if not merge else ()), *(k for k in parts if k not in self.tree)]:
            at, under = self.tree.get(name, (np.zeros(3), None))
            base = self.tree[under][0] if under else 0
            n = {'name': name}
            if not lying and np.any(at - base):
                n['translation'] = (at - base).tolist()
            if name in self.notes:
                n['extras'] = self.notes[name]
            if name in parts:
                prims = []
                for mat, rows in parts[name].items():
                    a = np.concatenate(rows).astype(np.float32)
                    _, first, back = np.unique(np.round(a, 5), axis=0, return_index=True, return_inverse=True)
                    a = a[first]
                    at_ = {'POSITION': accessor(a[:, :3], 'VEC3', 5126, True), 'NORMAL': accessor(a[:, 3:6], 'VEC3', 5126), 'TEXCOORD_0': accessor(a[:, 6:8], 'VEC2', 5126)}
                    if single:
                        at_['COLOR_0'] = accessor(a[:, 8:12], 'VEC4', 5126)
                        at_['TEXCOORD_1'] = accessor(a[:, 12:14], 'VEC2', 5126)
                    prims.append({'attributes': at_, 'indices': accessor(back.reshape(-1).astype(np.uint32), 'SCALAR', 5125), 'material': mat})
                meshes.append({'name': name, 'primitives': prims})
                n['mesh'] = len(meshes) - 1
            names[name] = len(nodes)
            nodes.append(n)
        tops = []
        for name, i in names.items():
            under = self.tree.get(name, (0, None))[1] or (body if body and name != body else None)
            if under:
                nodes[names[under]].setdefault('children', []).append(i)
            else:
                tops.append(i)
        nodes.append({'name': root, 'children': tops})
        doc = {'asset': {'version': '2.0', 'generator': 'art2-a'}, 'scene': 0, 'scenes': [{'nodes': [len(nodes) - 1]}], 'nodes': nodes, 'meshes': meshes,
               'materials': mats, 'images': images, 'samplers': [{'magFilter': 9729, 'minFilter': 9987}], 'textures': [{'source': i, 'sampler': 0} for i in (0, 1)],
               'accessors': access, 'bufferViews': views, 'buffers': [{'byteLength': len(blob)}]}
        while len(blob) % 4:
            blob.append(0)
        doc['buffers'][0]['byteLength'] = len(blob)
        text = json.dumps(doc, ensure_ascii=False).encode()
        text += b' '*(-len(text) % 4)
        Path(path).write_bytes(struct.pack('<4sIIII', b'glTF', 2, 28 + len(text) + len(blob), len(text), 0x4E4F534A) + text + struct.pack('<II', len(blob), 0x004E4942) + bytes(blob))
        print(f'{self.name}: {self.triangles()} triangles, {Path(path).stat().st_size/1e6:.2f} MB, {len(meshes)} meshes')

    # ------------------------------------------------------------ quick look
    def look(self, path, views=((0, 8), (38, 14), (0, 42), (90, 4)), span=9., centre=(0, 0, 0), size=520, only=None):
        """Clay in paint colours, one picture for each (turn, height) of the camera. only: True the strokes, False the rest."""
        bpy.ops.wm.read_factory_settings(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = 'BLENDER_WORKBENCH'
        sh = scene.display.shading
        sh.light, sh.color_type, sh.show_cavity, sh.cavity_type = 'STUDIO', 'MATERIAL', True, 'BOTH'
        sh.show_shadows, sh.shadow_intensity = True, .4
        scene.display.render_aa = '8'
        scene.view_settings.view_transform = 'Standard'
        scene.world = bpy.data.worlds.new('w')
        scene.world.color = (.13, .15, .17)
        mats = {}
        for p in self.pieces:
            if only is not None and self.is_stroke(p) != only:
                continue
            if p['paint'] not in mats:
                mats[p['paint']] = m = bpy.data.materials.new(p['paint'])
                m.diffuse_color = (*linear(PAINT[p['paint']][0]), 1)
                m.roughness = .4
            for flip in ((False, True) if p['both'] else (False,)):
                me = bpy.data.meshes.new('p')
                v = p['v']*(MIRROR if flip else 1)
                me.from_pydata(v.tolist(), [], (p['tri'][:, ::-1] if flip else p['tri']).tolist())
                me.materials.append(mats[p['paint']])
                me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool))
                n = p['n'].reshape(-1, 3, 3)
                me.normals_split_custom_set(((n*MIRROR)[:, ::-1] if flip else n).reshape(-1, 3).tolist())
                scene.collection.objects.link(bpy.data.objects.new('p', me))
        cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
        cam.data.type, cam.data.ortho_scale = 'ORTHO', span
        scene.collection.objects.link(cam)
        scene.camera = cam
        scene.render.resolution_x = scene.render.resolution_y = size
        shots = []
        for i, (turn, high) in enumerate(views):
            way = Vector((sin(radians(turn))*cos(radians(high)), sin(radians(high)), cos(radians(turn))*cos(radians(high))))
            right = Vector((0, 1, 0)).cross(way).normalized()
            m = Matrix((right, way.cross(right), way)).transposed().to_4x4()
            m.translation = Vector(centre) + way*40
            cam.matrix_world = m
            f = f'{path}.{i}.png'
            scene.render.filepath = f
            bpy.ops.render.render(write_still=True)
            im = bpy.data.images.load(f)
            a = np.zeros(size*size*4, np.float32)
            im.pixels.foreach_get(a)
            shots.append(a.reshape(size, size, 4))
            Path(f).unlink()
        sheet = np.concatenate(shots, 1)
        im = bpy.data.images.new('sheet', sheet.shape[1], size)
        im.pixels.foreach_set(sheet.reshape(-1))
        im.filepath_raw, im.file_format = path, 'PNG'
        im.save()


def run(make, name, size=1024, **how):
    """-- look <picture> [strokes|rest] | bake <model.glb> [draft]"""
    args = sys.argv[sys.argv.index('--') + 1:]
    m = make()
    print(f'{name}: {m.triangles()} triangles, {100*m.share():.0f}% of the volume is not a stroke')
    if args[0] == 'look':
        m.look(args[1], only={'strokes': True, 'rest': False}.get(args[2] if len(args) > 2 else '', None), **{k: how[k] for k in ('views', 'span', 'centre') if k in how})
    else:
        draft = 'draft' in args
        m.bake(size//2 if draft else size, 6 if draft else 24, Path(args[1]).parent, how.get('wear', 1.), how.get('ink', 1.))
        m.write(args[1], **{k: how[k] for k in ('body', 'root', 'lying', 'single', 'merge') if k in how})
