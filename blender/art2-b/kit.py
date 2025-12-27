"""Heavy industry kit: bevelled girders and slabs, one mask map per machine, GLB written by hand.

Coordinates are the game's: X right, Y up, +Z to the camera, the ground at Y = 0.
A machine is a dict of nodes. Every piece is one closed convex-ish solid with one paint; bevels carry the
light (hardened normals), the mask map carries R occlusion, G worn edges, B dirt in the corners. Paint is a
vertex colour in sRGB, its alpha the material: 0 paint, .33 steel, .66 rubber, 1 light.
"""
import json
import struct
import sys
import time
from math import cos, hypot, pi, radians, sin, tau
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

PAINT = dict(
    # the player's army
    bone=('CBBFA2', 0), blue=('6C838E', 0), deep=('3B4951', 0), hazard=('BD851A', 0), black=('1B1D1E', 0),
    steel=('8E908F', .33), dark=('4A4D4F', .33), rubber=('1D2227', .66), tread=('57534A', .66), plasma=('0E9BE4', 1), lamp=('FFE4B4', 1), glass=('A8702E', 1),
    # the enemy's
    rust=('74412D', 0), gore=('84352A', 0), scale=('8E6C5A', 0), ember=('3C261D', 0), iron=('3A3633', 0), soot=('29231F', 0), raw=('6A625C', .33), molten=('FF7408', 1), white=('FFD48A', 1),
)


def vec(a):
    return np.asarray(a, float)


def unit(a):
    a = vec(a)
    return a / max(1e-9, np.linalg.norm(a))


class Piece:
    def __init__(self, verts, faces, paint, bevel=.05, seg=2, fine=False):
        self.verts, self.faces = [tuple(map(float, v)) for v in verts], [tuple(f) for f in faces]
        self.paint, self.bevel, self.seg, self.fine = paint, bevel, seg, fine
        self.part, self.role = 0, None      # the limb it moves with; stroke or joint
        self.uv = None          # for marks: their own place on the sheet


class Machine:
    def __init__(self):
        self.nodes = {}         # name: dict(pivot, parent, pieces, extras)
        self.now = None

    def node(self, name, pivot=(0, 0, 0), parent=None, **extras):
        self.nodes.setdefault(name, dict(pivot=vec(pivot), parent=parent, pieces=[], extras=extras, mirror=None))
        self.now = name
        return self

    def add(self, *pieces):
        for p in pieces:
            if isinstance(p, (list, tuple)):
                self.add(*p)
            else:
                self.nodes[self.now]['pieces'].append(p)
        return self

    def mirror(self, name, other, **extras):
        a = self.nodes[other]
        self.nodes[name] = dict(pivot=a['pivot'] * (-1, 1, 1), parent=a['parent'], pieces=[], extras=extras, mirror=other)


# ------------------------------------------------------------------ solids

def loft(rings, paint, bevel=.05, seg=2, fine=False):
    """Skins rings of equal length, capped. The winding is put right afterwards."""
    n, verts, faces = len(rings[0]), [], []
    for r in rings:
        verts += [tuple(p) for p in r]
    for k in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            faces.append((k*n + i, k*n + j, k*n + n + j, k*n + n + i))
    faces.append(tuple(reversed(range(n))))
    faces.append(tuple(range((len(rings) - 1)*n, len(rings)*n)))
    return Piece(verts, faces, paint, bevel, seg, fine)


def ccw(poly):
    p = vec(poly)
    x, y = p.T
    return p if (x*np.roll(y, -1) - np.roll(x, -1)*y).sum() > 0 else p[::-1]


def inset(poly, d):
    """Moves every edge of the polygon inwards by d."""
    p = ccw(poly)
    out = []
    for i in range(len(p)):
        a, b, c = p[i-1], p[i], p[(i+1) % len(p)]
        n1, n2 = unit((a[1]-b[1], b[0]-a[0])), unit((b[1]-c[1], c[0]-b[0]))
        out.append(b + d*(n1 + n2)/max(.25, 1 + n1 @ n2))
    return np.array(out)


def frame(origin=(0, 0, 0), u=(1, 0, 0), v=(0, 1, 0)):
    u, v = vec(u), vec(v)
    n = np.cross(u, v)
    o = vec(origin)
    return lambda p, k: o + p[0]*u + p[1]*v + k*n


SIDE = lambda x=0.: frame((x, 0, 0), (0, 0, -1), (0, 1, 0))    # polygons in (-z, y), extruded along +X
FRONT = lambda z=0.: frame((0, 0, z))                          # polygons in (x, y), extruded along +Z
TOP = lambda y=0.: frame((0, y, 0), (1, 0, 0), (0, 0, -1))     # polygons in (x, -z), extruded along +Y


def slab(poly, at, k0, k1, paint, cham=0., both=False, bevel=.05, seg=2, fine=False, run=None):
    """A plate cut to a polygon. cham slopes its outer rim, run is how far the slope goes back."""
    p = ccw(poly)
    run = run if run is not None else cham
    s = 1 if k1 > k0 else -1
    levels = [(k0, cham if both else 0)] + ([(k0 + s*run, 0)] if both and cham else []) + ([(k1 - s*run, 0)] if cham else []) + [(k1, cham)]
    return loft([[at(q, k) for q in (inset(p, d) if d else p)] for k, d in levels], paint, bevel, seg, fine)


def box(center, size, paint, taper=(1, 1), turn=None, **kw):
    x, y, z = vec(size)/2
    r = lambda h, t: [(-x*t[0], h, -z*t[1]), (x*t[0], h, -z*t[1]), (x*t[0], h, z*t[1]), (-x*t[0], h, z*t[1])]
    m = np.array(turn.to_3x3()) if turn else np.eye(3)
    return loft([[vec(center) + m @ vec(p) for p in ring] for ring in (r(-y, (1, 1)), r(y, taper))], paint, **kw)


def basis(axis):
    a = unit(axis)
    s = unit(np.cross((0, 1, 0) if abs(a[1]) < .9 else (0, 0, 1), a))
    return a, s, np.cross(a, s)


def turned(a, b, radii, paint, n=16, bevel=.03, seg=1, fine=False, phase=.5):
    """A lathe part from a to b: radii are (share of the way, radius)."""
    a, b = vec(a), vec(b)
    _, s, t = basis(b - a)
    p = loft([[a + (b-a)*k + r*(cos(tau*(i+phase)/n)*s + sin(tau*(i+phase)/n)*t) for i in range(n)] for k, r in radii], paint, bevel, seg, fine)
    p.role = 'joint'
    return p


def joint(*pieces):
    for p in pieces:
        p.role = 'joint'
    return list(pieces)


def rod(a, b, r, paint, n=10, **kw):
    return turned(a, b, [(0, r), (1, r)], paint, n, **kw)


def piston(a, b, r, body='dark', shaft='steel', at=.55):
    a, b = vec(a), vec(b)
    m = a + (b-a)*at
    return [turned(a, m, [(0, r), (.88, r), (.9, r*1.18), (1, r*1.18)], body, 12, bevel=.02), rod(m, b, r*.62, shaft, 10, bevel=0, fine=True)]


def girder(path, wide, deep, paint, c=.22, back=.12, bevel=.05, seg=2, span=(0, 1), grow=0., z=0., ends=(0, 0), on=None, proud=.10):
    """A beam along a path of 3D points. Its width lies in the picture plane, its depth along Z, so from the front
    it is exactly the stroke. wide and deep: one number or one per point. span cuts out a share of the length,
    ends skews the two cuts. c: chamfer of the front, back: of the rear, as shares of the width."""
    p = [vec(q) for q in path]
    wide = [wide]*len(p) if np.isscalar(wide) else wide
    deep = [deep]*len(p) if np.isscalar(deep) else deep
    run = np.concatenate([[0], np.cumsum([hypot(*(b-a)[:2]) for a, b in zip(p, p[1:])])])
    lo, hi = span[0]*run[-1], span[1]*run[-1]
    keep = [lo] + [r for r in run if lo + 1e-4 < r < hi - 1e-4] + [hi]
    pick = lambda table, r: np.array([np.interp(r, run, np.asarray(table)[:, i]) for i in range(np.asarray(table).shape[1])])
    rings = []
    for k, r in enumerate(keep):
        o = pick(p, r)
        w, d = np.interp(r, run, wide)/2 + grow, np.interp(r, run, deep)/2
        lift = z + (np.interp(r, run, on)/2 + proud - d if on is not None else 0)     # on: stands proud of a beam of these depths
        i = int(np.clip(np.searchsorted(run, r + 1e-6) - 1, 0, len(p) - 2))
        t = unit((p[i+1] - p[i])[:2])
        m = np.array((-t[1], t[0]))
        if 0 < k < len(keep) - 1:       # mitre
            u = unit((p[i] - p[i-1])[:2])
            n0 = np.array((-u[1], u[0]))
            m = (n0 + m)/max(.35, 1 + n0 @ m)
            skew = 0
        else:
            skew = ends[0 if k == 0 else 1]
        cw, bw = min(c, .45)*2*w, min(back, .45)*2*w
        prof = [(-w, d - cw), (-w + cw, d), (w - cw, d), (w, d - cw), (w, -d + bw), (w - bw, -d), (-w + bw, -d), (-w, -d + bw)]
        rings.append([(*(o[:2] + a*m + skew*a*t), o[2] + lift + q) for a, q in prof])
    return loft(rings, paint, bevel, seg)


def shell(path, wide, thick, face, paint, cuts, gap=.05, c=.2, **kw):
    """Armour on the front of a girder: the same path in segments, with a shadow gap between them."""
    p = [vec(q) for q in path]
    total = sum(hypot(*(b-a)[:2]) for a, b in zip(p, p[1:]))
    edge = [0, *cuts, 1]
    out = []
    for k in range(len(edge) - 1):
        s = (edge[k] + (gap/total/2 if k else 0), edge[k+1] - (gap/total/2 if k < len(edge) - 2 else 0))
        out.append(girder(p, wide, thick, paint if isinstance(paint, str) else paint[k % len(paint)], c=c, back=0.02, span=s, z=face - thick/2, **kw))
    return out


def clip(poly, a, b):
    """The part of a convex polygon to the left of the line a-b."""
    out, a, b = [], vec(a), vec(b)
    side = lambda q: (b[0]-a[0])*(q[1]-a[1]) - (b[1]-a[1])*(q[0]-a[0])
    p = ccw(poly)
    for i in range(len(p)):
        q, r = p[i], p[(i+1) % len(p)]
        s, t = side(q), side(r)
        if s >= 0:
            out.append(q)
        if s*t < 0:
            out.append(q + (r-q)*s/(s-t))
    return np.array(out)


def panels(poly, cuts, at, k0, k1, paint, gap=.05, margin=.08, cham=.05, **kw):
    """Armour plates on a flank: the polygon cut along lines, each part a plate of its own."""
    parts = [ccw(poly)]
    for a, b in cuts:
        nxt = []
        for q in parts:
            for one in (clip(q, a, b), clip(q, b, a)):
                if len(one) > 2:
                    nxt.append(one)
        parts = nxt
    base = inset(poly, margin - gap/2)
    out = []
    for i, q in enumerate(parts):
        q = inset(q, gap/2 + (0 if margin <= gap/2 else 0))
        if len(q) > 2:
            out.append(slab(q, at, k0, k1, paint if isinstance(paint, str) else paint[i % len(paint)], cham, **kw))
    return out


def mark(center, u, v, cell, paint, lift=.012):
    """A stencil: a quad that looks along u x v. cell is (column, row, columns, rows) of the 4 x 4 sheet."""
    o, u, v = vec(center), vec(u)/2, vec(v)/2
    n = unit(np.cross(u, v))
    p = Piece([o - u - v + n*lift, o + u - v + n*lift, o + u + v + n*lift, o - u + v + n*lift], [(0, 1, 2, 3)], paint, 0)
    c, r, w, h = cell
    p.uv = [(c/4, (r+h)/4), ((c+w)/4, (r+h)/4), ((c+w)/4, r/4), (c/4, r/4)]
    return p


def bolts(points, axis, r, paint='steel', h=.05):
    a = unit(axis)
    return [turned(vec(p) - a*.02, vec(p) + a*h, [(0, r), (.6, r), (1, r*.7)], paint, 6, bevel=0, fine=True) for p in points]


def rail(points, up=(0, .42, 0), r=.022, paint='dark', posts=.5):
    """A railing for men: it says how large everything else is."""
    out, up = [], vec(up)
    for a, b in zip(points, points[1:]):
        a, b = vec(a), vec(b)
        for k in (.55, 1):
            out.append(rod(a + up*k, b + up*k, r, paint, 4, bevel=0, fine=True))
        n = max(1, round(np.linalg.norm(b-a)/posts))
        for i in range(n + 1):
            q = a + (b-a)*i/n
            out.append(rod(q, q + up, r, paint, 4, bevel=0, fine=True))
    return out


def armour(p):
    """Bolts and the like belong to the plate they sit on."""
    for q in p if isinstance(p, (list, tuple)) else [p]:
        q.role = 'stroke'
    return p


def studs(path, wide, front, spans, r=.05, step=.45, paint='raw', inset=.17):
    """Two rows of bolts along the edges of the armour on a girder."""
    p = [vec(q) for q in path]
    run = np.concatenate([[0], np.cumsum([hypot(*(b-a)[:2]) for a, b in zip(p, p[1:])])])
    pts = []
    for a, b in spans:
        lo, hi = a*run[-1] + step*.5, b*run[-1] - step*.5
        n = max(1, int((hi - lo)/step))
        for k in range(n + 1):
            r0 = lo + (hi - lo)*k/n
            i = int(np.clip(np.searchsorted(run, r0) - 1, 0, len(p) - 2))
            t = unit((p[i+1] - p[i])[:2])
            o = p[i] + (p[i+1] - p[i])*(r0 - run[i])/(run[i+1] - run[i])
            w = np.interp(r0, run, wide)*(.5 - inset)
            for e in (-1, 1):
                pts.append((o[0] - t[1]*w*e, o[1] + t[0]*w*e, o[2] + np.interp(r0, run, front)))
    return armour(bolts(pts, (0, 0, 1), r, paint, r))


def ladder(a, b, across, w=.2, step=.2, r=.018, paint='dark'):
    a, b, s = vec(a), vec(b), unit(across)*w/2
    n = int(np.linalg.norm(b-a)/step)
    return [rod(a + e*s, b + e*s, r, paint, 4, bevel=0, fine=True) for e in (-1, 1)] + \
           [rod(a + (b-a)*(i+.5)/n - s, a + (b-a)*(i+.5)/n + s, r*.8, paint, 4, bevel=0, fine=True) for i in range(n)]


def lens(at, way, r, paint, n=16, rise=.42):
    """Glass or fire that bulges: the shader makes it hot where it looks at the eye."""
    at, way = vec(at), unit(way)
    return turned(at, at + way*r*rise, [(0, r), (.50, r*.86), (.86, r*.50), (1, r*.10)], paint, n, bevel=0, fine=True)


def lathe(at, way, prof, paint, n=16, **kw):
    """A closed tube around an axis; prof is a loop of (along, radius), so it can be hollow."""
    at, (a, s, t) = vec(at), basis(way)
    k = len(prof)
    verts = [at + a*h + r*(cos(tau*(i+.5)/n)*s + sin(tau*(i+.5)/n)*t) for h, r in prof for i in range(n)]
    faces = [(j*n + i, j*n + (i+1) % n, ((j+1) % k)*n + (i+1) % n, ((j+1) % k)*n + i) for j in range(k) for i in range(n)]
    p = Piece(verts, faces, paint, **{'bevel': 0, 'seg': 1, 'fine': True, **kw})
    p.role = 'joint'
    return p


def light(at, way, r, glow='lamp', can='dark', n=16):
    """A searchlight: a barrel one looks into, a bright cone inside, amber glass at the bottom and the bulb before it."""
    at, way = vec(at), unit(way)
    _, s, t = basis(way)
    bars = [rod(at + way*r*.60 - d*r*1.04, at + way*r*.60 + d*r*1.04, r*.055, can, 4, bevel=0, fine=True) for d in (s, t)]
    return [turned(at - way*r*1.2, at - way*r*.1, [(0, r*.50), (.35, r*.92), (1, r*1.06)], can, n, bevel=.02),
            lathe(at, way, [(-r*.2, r*1.06), (r*.52, r*1.16), (r*.68, r*1.16), (r*.68, r*1.0), (-r*.12, r*.74), (-r*.2, r*.74)], can, n),
            lathe(at, way, [(-r*.10, r*.60), (r*.42, r*.95), (r*.42, r*.91), (-r*.06, r*.56)], 'steel', n),
            lens(at - way*r*.08, way, r*.70, 'glass', n, .45),
            lens(at + way*r*.16, way, r*.30, glow, 10, .80), *bars]


# ------------------------------------------------------------------ from pieces to arrays

TO_BLENDER = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))


def harden(pieces):
    """Bevels with hardened normals; leaves verts, polygons, corner normals of every piece."""
    col = bpy.context.collection
    made = []
    for p in pieces:
        me = bpy.data.meshes.new('p')
        bm = bmesh.new()
        vs = [bm.verts.new(v) for v in p.verts]
        for f in p.faces:
            try:
                bm.faces.new([vs[i] for i in f])
            except ValueError:
                pass
        if p.uv is None:
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
            bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            f.smooth = p.bevel > 0 or p.fine
        if p.fine and not p.bevel:
            for e in bm.edges:
                if len(e.link_faces) == 2 and e.calc_face_angle(0) > radians(50):
                    e.smooth = False
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new('p', me)
        col.objects.link(ob)
        if p.bevel:
            b = ob.modifiers.new('b', 'BEVEL')
            b.width, b.segments, b.limit_method, b.angle_limit = p.bevel, p.seg, 'ANGLE', radians(24)
            b.harden_normals, b.use_clamp_overlap, b.miter_outer = True, True, 'MITER_ARC' if p.seg > 1 else 'MITER_SHARP'
        made.append(ob)
    deps = bpy.context.evaluated_depsgraph_get()
    for p, ob in zip(pieces, made):
        ev = ob.evaluated_get(deps)
        me = ev.to_mesh()
        me.calc_loop_triangles()
        p.v = np.array([v.co for v in me.vertices]).reshape(-1, 3)
        p.f = [tuple(q.vertices) for q in me.polygons]
        p.loop = np.array([l.vertex_index for l in me.loops])
        p.n = np.array([n.vector for n in me.corner_normals]).reshape(-1, 3)
        p.tri = np.array([t.loops for t in me.loop_triangles]).reshape(-1, 3)
        ev.to_mesh_clear()
        bpy.data.meshes.remove(ob.data)


def triangles(machine):
    return {k: sum(len(p.tri) for p in v['pieces']) for k, v in machine.nodes.items()}


def bake(machine, name, size, folder, samples=24, reach=1.1, edge=.10, ground=True):
    """One mask for the whole machine. Nodes that mirror another share its texels."""
    t0 = time.time()
    solid = [p for v in machine.nodes.values() for p in v['pieces'] if p.uv is None]
    big = [p for p in solid if not p.fine]

    def body(label, pieces, flip=False):
        verts, faces, base = [], [], 0
        for p in pieces:
            verts.append(p.v * ((-1, 1, 1) if flip else (1, 1, 1)))
            faces += [tuple(base + i for i in (reversed(f) if flip else f)) for f in p.f]
            base += len(p.v)
        me = bpy.data.meshes.new(label)
        me.from_pydata(np.concatenate(verts), [], faces)
        ob = bpy.data.objects.new(label, me)
        bpy.context.collection.objects.link(ob)
        return ob
    target = body('target', big)
    twins = [p for v in machine.nodes.values() if v['mirror'] for p in machine.nodes[v['mirror']]['pieces'] if p.uv is None]
    if twins:
        body('twins', twins, True)
    if ground:
        me = bpy.data.meshes.new('ground')
        me.from_pydata([(-60, -.02, 60), (60, -.02, 60), (60, -.02, -60), (-60, -.02, -60)], [], [(0, 1, 2, 3)])
        bpy.context.collection.objects.link(bpy.data.objects.new('ground', me))
    bpy.context.view_layer.objects.active = target
    target.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=radians(60), island_margin=2.5/size, area_weight=.3, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    uv = np.empty(len(target.data.loops)*2)
    target.data.uv_layers.active.data.foreach_get('uv', uv)
    uv = uv.reshape(-1, 2)*.985 + .0135
    target.data.uv_layers.active.data.foreach_set('uv', uv.ravel())
    at = 0
    for p in solid:
        if p.fine:
            p.st = np.full((len(p.loop), 2), .004)
        else:
            p.st = uv[at:at+len(p.loop)]
            at += len(p.loop)
    mat = bpy.data.materials.new('mask')
    mat.use_nodes = True
    t = mat.node_tree
    t.nodes.clear()
    new = lambda kind, **kw: (lambda n: [setattr(n, k, v) for k, v in kw.items()] and n or n)(t.nodes.new(kind))
    img = bpy.data.images.new('mask', size, size, alpha=False, float_buffer=True)
    img.colorspace_settings.name = 'Non-Color'
    tex = new('ShaderNodeTexImage', image=img)
    ao, near = new('ShaderNodeAmbientOcclusion', samples=8), new('ShaderNodeAmbientOcclusion', samples=8)
    ao.inputs['Distance'].default_value, near.inputs['Distance'].default_value = reach, .30
    bev, geo = new('ShaderNodeBevel', samples=6), new('ShaderNodeNewGeometry')
    bev.inputs['Radius'].default_value = edge
    dot = new('ShaderNodeVectorMath', operation='DOT_PRODUCT')
    t.links.new(bev.outputs[0], dot.inputs[0])
    t.links.new(geo.outputs['True Normal'], dot.inputs[1])
    turn = new('ShaderNodeMath', operation='SUBTRACT')
    turn.inputs[0].default_value = 1
    t.links.new(dot.outputs['Value'], turn.inputs[1])
    mix = new('ShaderNodeCombineColor')
    t.links.new(ao.outputs['AO'], mix.inputs[0])
    t.links.new(turn.outputs[0], mix.inputs[1])
    t.links.new(near.outputs['AO'], mix.inputs[2])
    em, out = new('ShaderNodeEmission'), new('ShaderNodeOutputMaterial')
    t.links.new(mix.outputs[0], em.inputs[0])
    t.links.new(em.outputs[0], out.inputs[0])
    t.nodes.active = tex
    target.data.materials.append(mat)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device, s.cycles.samples, s.cycles.use_denoising = 'CPU', samples, False
    s.render.bake.margin = 6
    bpy.ops.object.bake(type='EMIT', margin=6)
    px = np.array(img.pixels[:]).reshape(size, size, -1)[::-1, :, :3]
    low = np.clip(px[..., 2], 0, 1)
    out = np.dstack([np.clip(px[..., 0], 0, 1)**1.15, np.clip(px[..., 1]*3.2, 0, 1)*np.clip(low*1.7 - .45, 0, 1), low])
    out[-int(size*.012):, :int(size*.012)] = (.85, .30, .9)
    save_png(folder/f'{name}_mask.png', out)
    print(f'baked {name} in {time.time() - t0:.0f}s')


def save_png(path, a):
    a = np.concatenate([a[::-1], np.ones((*a.shape[:2], 1))], 2).astype('f4')
    im = bpy.data.images.new('out', a.shape[1], a.shape[0], alpha=False)
    im.colorspace_settings.name = 'Non-Color'
    im.pixels = a.ravel()
    im.filepath_raw, im.file_format = str(path), 'PNG'
    im.save()


def write(machine, path, scale=1., origin=(0, 0, 0), lying=False):
    """GLB: per node one mesh with up to two surfaces, Machine and Marks."""
    blob, views, access, meshes, nodes = bytearray(), [], [], [], []

    def put(a, kind, comp, target, norm=False):
        while len(blob) % 4:
            blob.append(0)
        views.append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes, target=target))
        blob.extend(a.tobytes())
        d = dict(bufferView=len(views)-1, componentType=comp, count=len(a), type=kind)
        if norm:
            d['normalized'] = True
        if kind == 'VEC3' and comp == 5126 and target == 34962:
            d['min'], d['max'] = a.min(0).tolist(), a.max(0).tolist()
        access.append(d)
        return len(access) - 1
    origin = vec(origin)
    names = list(machine.nodes)
    count = {}
    for name in names:
        v = machine.nodes[name]
        flip = v['mirror'] is not None
        src = machine.nodes[v['mirror']] if flip else v
        prims = []
        for kind, pick in ((0, lambda p: p.uv is None), (1, lambda p: p.uv is not None)):
            rows, tri, base = [], [], 0
            for p in filter(pick, src['pieces']):
                code, alpha = PAINT[p.paint]
                c = [int(code[i:i+2], 16)/255 for i in (0, 2, 4)] + [alpha]
                pos = (p.v[p.loop] - src['pivot'])*scale
                nor = p.n
                st = np.array(p.uv)[p.loop] if kind else np.column_stack([p.st[:, 0], 1 - p.st[:, 1]])
                if flip:
                    pos, nor = pos*(-1, 1, 1), nor*(-1, 1, 1)
                    if kind:                    # stencils stay readable
                        lo, hi = st[:, 0].min(), st[:, 0].max()
                        st = np.column_stack([lo + hi - st[:, 0], st[:, 1]])
                if lying:
                    pos, nor = pos[:, [0, 2, 1]]*(1, 1, -1), nor[:, [0, 2, 1]]*(1, 1, -1)
                rows.append(np.column_stack([pos, nor, st, np.tile(c, (len(pos), 1)), np.full(len(pos), p.part), np.full(len(pos), p.role != 'stroke')]))
                tri.append((p.tri[:, ::-1] if flip else p.tri) + base)
                base += len(pos)
            if not rows:
                continue
            rows, tri = np.concatenate(rows), np.concatenate(tri)
            _, first, back = np.unique(np.round(rows, 4), axis=0, return_index=True, return_inverse=True)
            rows, tri = rows[first], back.ravel()[tri]
            count[name] = count.get(name, 0) + len(tri)
            at = dict(POSITION=put(rows[:, :3].astype('<f4'), 'VEC3', 5126, 34962), NORMAL=put(rows[:, 3:6].astype('<f4'), 'VEC3', 5126, 34962),
                      TEXCOORD_0=put(rows[:, 6:8].astype('<f4'), 'VEC2', 5126, 34962), COLOR_0=put((rows[:, 8:12]*255).round().astype('u1'), 'VEC4', 5121, 34962, True))
            at['TEXCOORD_1'] = put(rows[:, 12:14].astype('<f4'), 'VEC2', 5126, 34962)
            prims.append(dict(attributes=at, indices=put(tri.ravel().astype('<u4'), 'SCALAR', 5125, 34963), material=kind))
        parent = v['parent']
        shift = (v['pivot'] - (machine.nodes[parent]['pivot'] if parent else origin))*scale
        node = dict(name=name, translation=shift.tolist())
        if prims:
            meshes.append(dict(name=name, primitives=prims))
            node['mesh'] = len(meshes) - 1
        if v['extras']:
            node['extras'] = {{'hinge': 'pivot'}.get(k, k): (vec(q).tolist() if isinstance(q, (tuple, np.ndarray)) else q) for k, q in v['extras'].items()}
        nodes.append(node)
    for i, name in enumerate(names):
        kids = [names.index(n) for n in names if machine.nodes[n]['parent'] == name]
        if kids:
            nodes[i]['children'] = kids
    nodes.append(dict(name='Chassis', children=[i for i, n in enumerate(names) if machine.nodes[n]['parent'] is None]))
    while len(blob) % 4:
        blob.append(0)
    doc = json.dumps(dict(asset=dict(version='2.0', generator='art2-b'), scene=0, scenes=[dict(nodes=[len(nodes)-1])], nodes=nodes, meshes=meshes,
                          materials=[dict(name='Machine'), dict(name='Marks')], accessors=access, bufferViews=views, buffers=[dict(byteLength=len(blob))]),
                     ensure_ascii=False).encode()
    doc += b' '*(-len(doc) % 4)
    Path(path).write_bytes(struct.pack('<4sIIII', b'glTF', 2, 28 + len(doc) + len(blob), len(doc), 0x4E4F534A) + doc + struct.pack('<II', len(blob), 0x004E4942) + blob)
    print(Path(path).name, sum(count.values()), 'triangles', Path(path).stat().st_size//1024, 'KB', count)
    return count


def volume(machine):
    """Share of what is not a stroke, by the volume of the solids."""
    sums = {}
    for name, v in machine.nodes.items():
        src = machine.nodes[v['mirror']] if v['mirror'] else v
        for p in src['pieces']:
            if p.uv is None:
                a, b, c = (p.v[p.loop[p.tri[:, i]]] for i in range(3))
                q = abs(np.einsum('ij,ij->i', a, np.cross(b, c)).sum()/6)
                sums[p.role] = sums.get(p.role, 0) + q
    total = sum(sums.values())
    print('volume', {k: f'{100*q/total:.1f}%' for k, q in sums.items()})


def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def finish(machine, name, folder, size=1024, edge=.10, reach=1.1, **kw):
    folder = Path(folder)
    draft = 'draft' in sys.argv
    for key, v in machine.nodes.items():
        stroke = key.startswith('Stroke') or v['extras'].get('is') == 'stroke' or key == 'Corpse'
        for p in v['pieces']:
            p.role = p.role or ('stroke' if stroke else 'joint')
    harden([p for v in machine.nodes.values() for p in v['pieces']])
    volume(machine)
    if 'block' in sys.argv:
        for v in machine.nodes.values():
            for p in v['pieces']:
                p.st = np.full((len(p.loop), 2), .004)
        save_png(folder/f'{name}_mask.png', np.full((16, 16, 3), (.9, .0, .95)))
    else:
        bake(machine, name, size//2 if draft else size, folder, samples=8 if draft else 24, edge=edge, reach=reach)
    return write(machine, folder/f'{name}.glb', **kw)
