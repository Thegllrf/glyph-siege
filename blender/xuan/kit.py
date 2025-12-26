"""玄光 part kit: strokes as jade armour, obsidian limbs, reactor, blades, bake and GLB.

A machine script defines one function and hands it to run():

    from kit import *

    def make(o):                       # o = 0 closed, 1 armour open; same parts in both
        m = Machine()
        m.joint('LegL', (-.6, -1.6, -.4))            # pivot of a node, parent is Armor
        m.joint('ShinL', (-1., -2.5, .1), 'LegL')
        m.put('Stroke_1', brush([(-2, 1.6), (2, 1.6)], .2))
        thigh(m, 'LegL', (-.6, -1.6, -.4), (-1., -2.5, .1))
        return m

    run('chariot', make, strokes=7)

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python machine.py -- [look|bake|full] [output folder] [draft]

look  hero, open, sheet and small pictures with procedural surfaces, no maps
bake  two texture sets and <name>.glb
full  bake, then the same pictures of the baked model

Coordinates are those of the game: X right, Y up, +Z to the camera, the character in the XY
plane. put() always takes model coordinates, the pivots are subtracted on export. All that
moves when the weapon is empowered goes through o: the two states become one blend shape.

Finishes: pale shade (the strokes only), obsidian edge frame jade gold (the body),
lights: ink (jade) arc (white core) sun (gold) ember (orange).
Nodes the game knows: Armor Head Iris Stroke_n ArmL ForeL RailL LegL ShinL FinL and their R.
"""
import json
import struct
import sys
from math import ceil, cos, pi, radians, sin, tau
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

HEX = dict(pale='D3DFD2', shade='93A99C', obsidian='0C1114', edge='4A5A61', frame='262E33', jade='0A574D', gold='D0A244',
           ink='1CEBC4', arc='D2FFF0', sun='FFC24A', ember='FF7A2A')
# Metallic and roughness.
SURFACE = dict(pale=(.0, .34), shade=(.0, .45), obsidian=(.15, .16), edge=(.55, .20), frame=(.70, .42), jade=(.30, .27), gold=(.92, .30))
LIGHTS = ('ink', 'arc', 'sun', 'ember')
SOLID = tuple(SURFACE)
LAMP_BAND = .945            # the strip of each atlas above this height holds the lights


def unit(a):
    a = np.asarray(a, float)
    n = np.linalg.norm(a, axis=-1, keepdims=True)
    return a / np.where(n < 1e-12, 1, n)


def srgb(code):
    c = np.array([int(code[i:i+2], 16)/255 for i in (0, 2, 4)])
    return np.where(c <= .04045, c/12.92, ((c + .055)/1.055)**2.4)


def flat(v):
    return lambda s: v


def prof(*keys):
    """Smooth profile through (position, value) keys, without overshoot."""
    x, y = np.array(keys, float).T
    h, d = np.diff(x), np.diff(y) / np.diff(x)
    m = np.zeros(len(x))
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(x) - 1):
        if d[i-1] * d[i] > 0:
            m[i] = 2 * d[i-1] * d[i] / (d[i-1] + d[i])

    def value(s):
        s = min(max(s, x[0]), x[-1])
        i = min(int(np.searchsorted(x, s, 'right')) - 1, len(h) - 1)
        t = (s - x[i]) / h[i]
        return float(y[i]*(1+2*t)*(1-t)**2 + m[i]*h[i]*t*(1-t)**2 + y[i+1]*t*t*(3-2*t) + m[i+1]*h[i]*t*t*(t-1))
    return value


# ------------------------------------------------------------ solids

class Soup:
    """Faces with their own normals, atlas UV, surface UV and finish."""

    def __init__(self):
        self.verts, self.faces, self.normals = [], [], []
        self.uvs, self.flows, self.finish = [], [], []

    def add(self, points, normals, uvs, flows, finish):
        base = len(self.verts)
        self.verts.extend(tuple(map(float, p)) for p in points)
        self.faces.append(tuple(range(base, base + len(points))))
        self.normals.append([tuple(map(float, n)) for n in normals])
        self.uvs.append([tuple(map(float, u)) for u in uvs])
        self.flows.append([tuple(map(float, f)) for f in flows])
        self.finish.append(finish)

    def join(self, *others):
        for s in others:
            for i, f in enumerate(s.faces):
                self.add([s.verts[j] for j in f], s.normals[i], s.uvs[i], s.flows[i], s.finish[i])
        return self

    def bend(self, f):
        """Moves every point through f and turns the normals with it."""
        e = 1e-4
        for i, face in enumerate(self.faces):
            out = []
            for j, n in zip(face, self.normals[i]):
                p = np.array(self.verts[j])
                jac = np.array([(np.array(f(p + d)) - np.array(f(p - d))) / (2*e) for d in np.eye(3)*e]).T
                out.append(tuple(unit(np.linalg.inv(jac).T @ np.array(n))))
            self.normals[i] = out
        self.verts = [tuple(map(float, f(np.array(v)))) for v in self.verts]
        return self

    def triangles(self):
        return sum(len(f) - 2 for f in self.faces)


def _chamfer(ring, b):
    prev, nxt = np.roll(ring, 1, 0) - ring, np.roll(ring, -1, 0) - ring
    lp, ln = np.linalg.norm(prev, axis=1), np.linalg.norm(nxt, axis=1)
    d = np.minimum(b, .3 * np.minimum(lp, ln))[:, None]
    out = np.empty((len(ring) * 2, 3))
    out[0::2] = ring + unit(prev) * d
    out[1::2] = ring + unit(nxt) * d
    return out


def loft(soup, rings, fins, bevel=.012, closed=False, caps=True, cap_fin=None, edge='edge', crease=12., flow=None):
    """Skins corner rings into a chamfered solid with weighted normals.

    fins[j] is the finish between corner j and j+1, edge the finish of the chamfers: one name,
    or one per corner. None takes the finish of the facet next to it. Caps need convex rings.
    """
    rings = np.asarray(rings, float)
    count = rings.shape[1]
    fins = [fins] * count if isinstance(fins, str) else list(fins)
    edges = [edge] * count if isinstance(edge, str) or edge is None else list(edge)
    edges = [e or fins[j] for j, e in enumerate(edges)]
    if bevel:
        body = np.array([_chamfer(r, bevel) for r in rings])
        strips = [k for j in range(count) for k in ((edges[j], True), (fins[j], False))]
    else:
        body, strips = rings.copy(), [(f, False) for f in fins]
    m, k = body.shape[1], len(body)
    mids = body.mean(1)
    first, last = body[0], body[-1]
    if caps and not closed and bevel:
        ends = []
        for end, near in ((0, 1), (-1, -2)):
            pull = min(bevel / max(np.linalg.norm(mids[near] - mids[end]), 1e-9), .3)
            tip = body[end].copy()
            body[end] = tip + (body[near] - tip) * pull
            away = tip - tip.mean(0)
            r = np.linalg.norm(away, axis=1, keepdims=True)
            ends.append(tip.mean(0) + away * np.maximum(1 - bevel / np.maximum(r, 1e-9), .4))
        first, last = ends
    spans = k if closed else k - 1
    cur, nxt = body[:spans], np.roll(body, -1, 0)[:spans]
    qn = unit(np.cross(np.roll(nxt, -1, 1) - cur, nxt - np.roll(cur, -1, 1)))
    centre = (cur + nxt + np.roll(cur, -1, 1) + np.roll(nxt, -1, 1)) / 4
    out = centre - ((mids[:spans] + np.roll(mids, -1, 0)[:spans]) / 2)[:, None]
    flip = (qn * out).sum() < 0
    if flip:
        qn = -qn
    limit = cos(radians(crease))

    def corner(span, strip, end):
        near = span + (1 if end else -1)
        if closed:
            near %= spans
        own = qn[span, strip]
        return unit(own + qn[near, strip]) if 0 <= near < spans and own @ qn[near, strip] > limit else own

    wide = np.linalg.norm(np.roll(body, -1, 1) - body, axis=2)
    v = np.concatenate([np.zeros((k, 1)), np.cumsum(wide, 1)], 1)
    v -= v[:, [m // 2]]
    u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(body, axis=0), axis=2).mean(1))])
    if closed:
        u = np.append(u, u[-1] + np.linalg.norm(body[0] - body[-1], axis=1).mean())
        v = np.vstack([v, v[:1]])
    # A new island begins where the finish changes, so that colour borders follow the geometry.
    kin = [dict(edge='obsidian', shade='pale').get(f, f) for f, _ in strips]
    lane = np.cumsum([12. * (j > 0 and kin[j] != kin[j-1]) for j in range(m)])
    # Long parts are cut into short islands, they fill the atlas better.
    chunk = [12. * m * int(x/1.1) for x in u]
    flow = flow or (lambda p: (p[1], p[0]))

    def emit(pts, nrm, tex, finish):
        if flip:
            pts, nrm, tex = pts[::-1], nrm[::-1], tex[::-1]
        soup.add(pts, nrm, tex, [flow(p) for p in pts], finish)

    for s in range(spans):
        t = (s + 1) % k
        for j, (finish, soft) in enumerate(strips):
            q, c, d = (j + 1) % m, j, j
            if soft:
                c, d = (j - 1) % m, (j + 1) % m
            emit([body[s, j], body[s, q], body[t, q], body[t, j]], [corner(s, c, 0), corner(s, d, 0), corner(s, d, 1), corner(s, c, 1)],
                 [(u[a], v[a, b] + lane[j] + chunk[s]) for a, b in ((s, j), (s, j+1), (s+1, j+1), (s+1, j))], finish)
    if closed or not caps:
        return soup
    fin = cap_fin or max(set(fins), key=fins.count)
    for end, cap in ((0, first), (k - 1, last)):
        axis = mids[0] - mids[1] if end == 0 else mids[-1] - mids[-2]
        cn = unit(sum(np.cross(cap[j] - cap.mean(0), cap[(j+1) % m] - cap.mean(0)) for j in range(m)))
        cn = -cn if cn @ axis < 0 else cn
        span, side = (0, 0) if end == 0 else (spans - 1, 1)
        if bevel:
            for j, (_, soft) in enumerate(strips):
                q = (j + 1) % m
                a, b = corner(span, (j - 1) % m if soft else j, side), corner(span, q if soft else j, side)
                ring, nrm = [body[end, j], body[end, q], cap[q], cap[j]], [a, b, cn, cn]
                du = -bevel if end == 0 else bevel
                row = u[end] + 1000. * (1 + side)
                tex = [(row, v[end, j]), (row, v[end, j+1]), (row + du, v[end, j+1]), (row + du, v[end, j])]
                if end == 0:
                    ring, nrm, tex = ring[::-1], nrm[::-1], tex[::-1]
                emit(ring, nrm, tex, edges[0] if len(set(edges)) == 1 else 'edge' if fin in ('obsidian', 'frame') else fin)
        ax = unit(np.cross(cn, (0, 0, 1) if abs(cn[2]) < .9 else (0, 1, 0)))
        ay = np.cross(cn, ax)
        plane = [((p - cap[0]) @ ax, (p - cap[0]) @ ay - 100. * (1 + side)) for p in cap]
        for j in range(1, m - 1):
            tri = [0, j, j + 1] if end else [0, j + 1, j]
            emit([cap[i] for i in tri], [cn]*3, [plane[i] for i in tri], fin)
    return soup


def revolve(centre, poly, fins, sides=24, start=0., arc=tau, bevel=.01, edge='edge', **opts):
    """Turns a closed (radius, height) polygon about the Z axis. An open arc gets caps."""
    whole = arc >= tau - 1e-6
    rings = [[(centre[0] + r*cos(a), centre[1] + r*sin(a), centre[2] + h) for r, h in poly]
             for a in (start + arc*i/sides for i in range(sides if whole else sides + 1))]
    return loft(Soup(), rings, fins, bevel, closed=whole, caps=not whole, edge=edge, crease=30, **opts)


def stack(levels, sides=8, fins='frame', turn=0., stretch=(1, 1), bevel=.01, edge='edge', cap_fin=None):
    """Polygons of (radius, height) along +Z: gems, drums, lenses, nozzles."""
    rings = [[(r*cos(turn + tau*i/sides)*stretch[0], r*sin(turn + tau*i/sides)*stretch[1], h) for i in range(sides)] for r, h in levels]
    return loft(Soup(), rings, fins, bevel, edge=edge, cap_fin=cap_fin, crease=50 if sides > 9 else 8)


def wire(points, size, fin='gold'):
    """A square rod through 3D points, also used for light seams."""
    p = np.asarray(points, float)
    rings = []
    for i in range(len(p)):
        t = unit(p[min(i+1, len(p)-1)] - p[max(i-1, 0)])
        n = unit(np.cross(t, (0, 0, 1) if abs(t[2]) < .95 else (1, 0, 0)))
        b = np.cross(n, t)
        rings.append([p[i] + n*size/2, p[i] + b*size/2, p[i] - n*size/2, p[i] - b*size/2])
    return loft(Soup(), rings, fin, 0, crease=40)


def plate(poly, z0, z1, top='obsidian', side=None, edge='edge', bevel=.012):
    """A convex plate in the XY plane with chamfered faces."""
    return loft(Soup(), [[(x, y, z) for x, y in poly] for z in (z0, z1)], side or top, bevel, cap_fin=top, edge=edge)


# ------------------------------------------------------------ placing

def move(x=0, y=0, z=0):
    m = np.eye(4)
    m[:3, 3] = x, y, z
    return m


def spin(degrees, axis='z'):
    a, m = radians(degrees), np.eye(4)
    i, j = dict(z=(0, 1), x=(1, 2), y=(2, 0))[axis]
    m[i, i], m[i, j], m[j, i], m[j, j] = cos(a), -sin(a), sin(a), cos(a)
    return m


def bone(a, b, front=(0, 0, 1)):
    """Frame at a whose -Y axis points to b and whose +Z axis looks to the front."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    y = unit(a - b)
    x = unit(np.cross(y, np.asarray(front, float)))
    m = np.eye(4)
    m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = x, y, np.cross(x, y), a
    return m


def dist(a, b):
    return float(np.linalg.norm(np.subtract(b, a)))


class Piece:
    def __init__(self, soup, matrix, texel):
        turn = np.linalg.inv(matrix[:3, :3]).T
        self.soup, self.texel, self.flip = soup, texel, np.linalg.det(matrix[:3, :3]) < 0
        self.verts = np.array(soup.verts) @ matrix[:3, :3].T + matrix[:3, 3]
        self.normals = [unit(np.array(n) @ turn.T) for n in soup.normals]
        # Parts of the same shape share one place in the atlas, also when mirrored.
        self.key = hash((np.round(np.array(soup.verts), 3).tobytes(), tuple(soup.finish), texel))


class Machine:
    def __init__(self):
        self.nodes, self.joints = {}, {'Armor': ((0., 0., 0.), None)}

    def joint(self, name, at, parent='Armor'):
        self.joints[name] = (tuple(map(float, at)), parent)

    def put(self, name, soup, matrix=None, mirror=False, texel=1.):
        """Adds a solid to a node, in model coordinates. mirror flips it in X."""
        m = np.eye(4) if matrix is None else np.asarray(matrix, float)
        self.nodes.setdefault(name, []).append(Piece(soup, np.diag((-1., 1, 1, 1)) @ m if mirror else m, texel))

    def both(self, name, soup, matrix=None, **opts):
        """The solid and its mirror image, in the nodes nameL and nameR, or in name itself."""
        for mirror in (False, True):
            side = name + ('L' if mirror else 'R')
            self.put(side if side in self.joints else name, soup, matrix, mirror, **opts)


# ------------------------------------------------------------ strokes

def brush(points, width, taper=(None, None), cuts=(), gap=.030, slot=.016, deep=.24, z=0., light='ink', lean=.4, res=3.5, clasp=None):
    """One stroke of a character as jade armour with a light seam along its centre line.

    points  corners of the stroke in writing order, (x, y)
    width   half width: a number, or a function of the distance from the start
    taper   (start, end): None is a slanted cut, a number the length of a brush point
    cuts    distances at which the armour is split by a slanted gap
    clasp   finish of the thin bands that hold the plates on both sides of a cut, or None
    """
    p = np.array(points, float)
    legs = np.linalg.norm(np.diff(p, axis=0), axis=1)
    at = np.concatenate([[0], np.cumsum(legs)])
    total = at[-1]
    base = width if callable(width) else flat(width)

    def half(s):
        k = 1.
        for d, t in ((s, taper[0]), (total - s, taper[1])):
            if t and d < t:
                k = min(k, max(d/t, 0)**.72)
        return max(base(s)*k, .010)

    def frame(s):
        i = int(np.clip(np.searchsorted(at, s, 'right') - 1, 0, len(legs) - 1))
        d = (p[i+1] - p[i]) / legs[i]
        n = np.array((-d[1], d[0]))
        for c in range(1, len(p) - 1):
            if abs(s - at[c]) < 1e-6:
                e = (p[c] - p[c-1]) / legs[c-1]
                n = np.array((-e[1], e[0])) + n
                n = n / (n @ (-d[1], d[0]))
        return p[i] + d*(s - at[i]), n

    def ring(s, side, cut=0., sink=0.):
        h = half(s)
        c, k = min(slot, .30*h), min(max(h/.18, .08), 1.1)
        top = deep*k - sink
        w = h - c
        out = []
        for x, y in ((c + w*.40, -.20*k), (c, -.10*k), (c, top - .028*k), (c + .20*w, top), (c + w*.74, top - .008*k),
                     (h, top - .10*k), (h, top - .17*k), (h - .16*w, top - .19*k), (h - .10*w, -.12*k)):
            q, n = frame(min(max(s + cut*x, 0), total)) if cut else frame(s)
            q = q + n*side*x
            out.append((q[0], q[1], y + z))
        return out

    solid, seam = Soup(), Soup()
    marks = [0., *cuts, total]
    for side in (1, -1):
        for i, (a, b) in enumerate(zip(marks, marks[1:])):
            ca, cb = lean*side*bool(i or not taper[0]), lean*side*bool(i < len(marks) - 2 or not taper[1])
            a, b = a + (gap/2 if i else 0), b - (gap/2 if i < len(marks) - 2 else 0)
            slack = .5*max(half(a), half(b)) + .06
            inner = [c for c in at[1:-1] if a + .02 < c < b - .02]
            n = max(1, ceil((b - a - 2*slack)*res))
            for s in np.linspace(a + slack, b - slack, n + 1) if b - a > 2.4*slack else [(a + b)/2]:
                if all(abs(s - c) > .16 for c in inner):
                    inner.append(s)
            rings = [ring(a, side, ca, .05 if i or not taper[0] else 0)] + ([ring(a + .05, side, ca)] if i or not taper[0] else [])
            rings += [ring(s, side) for s in sorted(inner)]
            rings += ([ring(b - .05, side, cb)] if cb else []) + [ring(b, side, cb, .05 if cb else 0)]
            part = loft(Soup(), rings, ['frame', 'frame', 'shade', 'pale', 'pale', 'pale', 'gold', 'frame', 'frame'], .011,
                        edge=['frame', 'frame', 'pale', 'pale', 'pale', 'pale', 'gold', 'frame', 'frame'], cap_fin='shade', crease=26)
            solid.join(part)
        for c in cuts if clasp else ():
            for at_ in (c - gap/2 - .055, c + gap/2 + .055):
                rows = []
                for ds in (-.013, .013):
                    r_ = [ring(at_ + ds, side, lean*side)[j] for j in (2, 3, 4, 5)]
                    up = [(x, y, q + .010) for x, y, q in r_]
                    rows.append([*up, *[(x, y, q - .03) for x, y, q in r_[::-1]]])
                solid.join(loft(Soup(), rows, clasp, 0, cap_fin=clasp))
    # The seam lies deep in the slot, as wide as the slot is.
    lo, hi = (taper[0] or 0)*.45 + .03, total - (taper[1] or 0)*.45 - .03
    marks = sorted({lo, hi, *[c for c in at[1:-1]], *np.linspace(lo, hi, max(2, ceil((hi - lo)*2)))})
    rows = []
    for s in marks:
        q, n = frame(s)
        c, k = min(slot, .30*half(s))*1.3, min(half(s)/.18, 1.)
        rows.append([(*(q + n*e*c), z + y*k) for e, y in ((1, .11), (0, .13), (-1, .11), (0, .02))])
    loft(seam, rows, light, 0)
    return solid.join(seam)


# ------------------------------------------------------------ armour forms

def hull(sections, front='obsidian', side='obsidian', back='frame', trim='gold', bevel=.024):
    """A faceted solid along -Y. Section: (distance, half width, front, back, ridge).

    trim is the finish of the two edges that frame the front facets, None for no line.
    """
    rings = [[(x, -y, z) for x, z in ((-w*.55, zb), (w*.55, zb), (w, zb*.45), (w, zf*.30), (w*.52, zf),
                                      (0, zf + r), (-w*.52, zf), (-w, zf*.30), (-w, zb*.45))] for y, w, zf, zb, r in sections]
    t = trim or 'edge'
    return loft(Soup(), rings, [back, side, side, side, front, front, side, side, side], bevel,
                edge=['edge', 'edge', 'edge', 'edge', t, 'edge', t, 'edge', 'edge'], cap_fin=side, crease=6)


def shells(sections, gap=.014, front='obsidian', side='obsidian', trim='gold', bevel=.024):
    """The same solid split along its ridge: (right half, left half). The gap shows the machine."""
    out = []
    for e in (1, -1):
        rings = [[(e*(x + gap), -y, z) for x, z in ((0., zb), (w*.55, zb), (w, zb*.45), (w, zf*.30), (w*.52, zf), (0., zf + r))]
                 for y, w, zf, zb, r in sections]
        out.append(loft(Soup(), rings, ['frame', side, side, side, front, 'frame'], bevel,
                        edge=['edge', 'edge', 'edge', 'edge', trim or 'edge', trim or 'edge'], cap_fin=side, crease=6))
    return out


def cut(sections, a, b, grow=0.):
    """The part of a hull between the distances a and b, optionally thicker by grow."""
    s = np.array(sections, float)
    def at(y):
        w, zf, zb, r = (np.interp(y, s[:, 0], s[:, i]) for i in range(1, 5))
        return (y, w + grow, zf + grow, zb - grow, r)
    return [at(a)] + [at(y) for y in s[:, 0] if a + .02 < y < b - .02] + [at(b)]


def plated(m, node, sections, matrix, splits=(), gap=.035, mirror=False, front='obsidian', side='obsidian', trim='gold', core=.86, step=.012):
    """Armour in overlapping plates over a dark core, with a shadow gap at every split."""
    s = np.array(sections, float)
    lo, hi = s[0, 0], s[-1, 0]
    inner = [(y, w*core, f*core, b*core, r) for y, w, f, b, r in cut(sections, lo + .03, hi - .03)]
    m.put(node, hull(inner, 'frame', 'frame', trim=None, bevel=.012), matrix, mirror, texel=.6)
    marks = [lo, *splits, hi]
    for i, (a, b) in enumerate(zip(marks, marks[1:])):
        m.put(node, hull(cut(sections, a + (gap/2 if i else 0), b - (gap/2 if b < hi else 0), -step*i), front, side, trim=trim), matrix, mirror)


def leaf(path, width, depth, across, fins=('obsidian', 'jade', 'frame', 'frame'), edge='gold', stations=9, ridge=.35, bevel=.014, seam=.022, light='ink', fuller=(.08, .88)):
    """A blade of diamond section along path(t), t in 0..1, with light along its ridge.

    across is the direction of its width. seam=0 leaves the light out. edge is the finish of
    the two cutting edges, or a pair.
    """
    rings, spine = [], []
    left, right = (edge, edge) if isinstance(edge, str) else edge
    marks = np.linspace(0, 1, stations)
    for t in marks:
        p = np.array(path(t), float)
        d = unit(np.array(path(t + .01), float) - np.array(path(t - .01), float))
        n = np.asarray(across, float)
        n = unit(n - d*(n @ d))
        up = np.cross(d, n)
        up = up if up[2] > 0 else -up
        w, h = max(width(t), .008), max(depth(t), .006)
        crest = p + n*w*ridge + up*h
        rings.append([p - n*w, crest, p + n*w, p + n*w*ridge - up*h*.8])
        if fuller[0] <= t <= fuller[1]:
            spine.append(crest + up*.004)
    s = loft(Soup(), rings, fins, bevel, edge=[left, 'edge', right, 'edge'], cap_fin='frame', crease=20)
    return s.join(wire(spine, seam, light)) if seam and len(spine) > 1 else s


# ------------------------------------------------------------ small mechanics

def drum(radius, length, rim='gold', sides=14):
    """A load-bearing joint along X, with a hub and a rim on both ends."""
    h = length/2
    s = Soup()
    s.join(stack([(radius*.86, -h*.62), (radius*.86, h*.62)], sides, 'frame'),
           *[stack([(radius*.80, e*h*.55), (radius, e*h*.68), (radius, e*h*.92), (radius*.86, e*h)], sides, 'obsidian', edge=rim) for e in (1, -1)],
           *[stack([(radius*.42, e*h*.95), (radius*.42, e*h*1.10), (radius*.30, e*h*1.14)], 8, 'frame', edge=rim, bevel=.008) for e in (1, -1)])
    turn = spin(90, 'y')[:3, :3]
    return s.bend(lambda p: turn @ p)


def piston(m, node, a, b, r=.045, mirror=False):
    """A gold rod in a dark sleeve between two points."""
    a, b = np.array(a, float), np.array(b, float)
    n = dist(a, b)
    f = bone(a, b)
    for rad, p, q, fin in ((r*1.7, 0, n*.55, 'frame'), (r*1.95, n*.46, n*.56, 'obsidian'), (r, n*.5, n, 'gold')):
        m.put(node, stack([(rad, p), (rad, q)], 8, fin, bevel=.006), f @ spin(90, 'x'), mirror, texel=.6)


def vents(count, width, step, fin='frame', light=None):
    """Slanted louvres in a row along -Y, with an optional light behind them."""
    s = Soup()
    for i in range(count):
        y = -i*step
        s.join(loft(Soup(), [[(x, y, .0), (x, y - step*.55, .0), (x, y - step*.75, .045), (x, y - step*.30, .045)] for x in (-width/2, width/2)], fin, .005))
        if light:
            s.join(loft(Soup(), [[(x, y - step*.80, .0), (x, y - step*.95, .0), (x, y - step*.95, .014), (x, y - step*.80, .014)] for x in (-width*.42, width*.42)], light, 0))
    return s


def ticks(count, step, size=(.05, .010), light='ink'):
    """A row of very small lights along -Y: the measure of how big everything else is."""
    x, h = size
    return Soup().join(*[loft(Soup(), [[(a, -i*step + b, z) for a, b in ((-x, -h), (x, -h), (x, h), (-x, h))] for z in (-.02, .012)], light, 0) for i in range(count)])


def jet(radius, length, light='ink'):
    """A flame along -Y."""
    s = stack([(radius, .02), (radius*.62, length*.3), (radius*.06, length)], 8, light, bevel=0)
    turn = spin(90, 'x')[:3, :3]
    return s.bend(lambda p: turn @ p)


def nozzle(radius, length, trim='gold'):
    """A thruster bell along -Y, open at its end."""
    r, n = radius, length
    s = revolve((0, 0, 0), [(r*.55, 0), (r*.70, 0), (r*.92, n*.45), (r, n), (r*.86, n), (r*.72, n*.5)],
                ['frame', 'obsidian', 'obsidian', 'gold', 'frame', 'frame'], 12, edge=['edge', 'edge', 'edge', trim, trim, 'frame'])
    turn = spin(90, 'x')[:3, :3]
    return s.bend(lambda p: turn @ p)


def ring(radius, width, high, sides=28, face='obsidian', trim='gold', start=0., arc=tau):
    """A reactor ring about Z: a bevelled face between two trim lines."""
    r, w = radius, width/2
    return revolve((0, 0, 0), [(r - w, -high), (r - w*.9, 0), (r - w*.45, high*.5), (r + w*.45, high*.5), (r + w, 0), (r + w, -high)],
                   ['frame', face, face, face, face, 'frame'], sides, start, arc, .010, edge=['frame', trim, 'edge', 'edge', trim, 'frame'])


def iris(m, node, centre, radius, blades=6, twist=1.3, o=0., light='ink', core='arc'):
    """Turning shutter blades over a pool of light. They open with o."""
    x, y, z = centre
    m.put(node, stack([(radius, -.05), (radius, -.03)], 24, light, bevel=0), move(x, y, z))
    m.put(node, stack([(radius*.24, -.02), (radius*.24, .05), (radius*.12, .10)], 6, core, bevel=0), move(x, y, z))
    for i in range(blades):
        a = i*tau/blades
        near = .26 + .36*o
        def path(t, a=a):
            r = radius*(1.02 - (1.02 - near)*max(t, 0)**1.2)
            return r*cos(a + twist*t), r*sin(a + twist*t), .015
        m.put(node, leaf(path, prof((0, .02), (.40, radius*.27), (1, .01)), flat(.035), (cos(a + .7), sin(a + .7), 0), ('obsidian', 'jade', 'frame', 'frame'),
                         stations=7, bevel=.006, seam=0), move(x, y, z))


# ------------------------------------------------------------ limbs

def thigh(m, node, hip, knee, k=1., mirror=False, front='obsidian'):
    n, f = dist(hip, knee), bone(hip, knee)
    m.put(node, drum(.27*k, .56*k), move(*hip), mirror)
    plated(m, node, ((.02, .25*k, .22*k, -.26*k, .05*k), (n*.42, .35*k, .33*k, -.36*k, .10*k), (n - .10, .23*k, .22*k, -.25*k, .04*k)), f, (n*.52,), mirror=mirror, front=front)
    piston(m, node, (f @ (0, -.10, -.36*k, 1))[:3], (f @ (0, -n + .02, -.30*k, 1))[:3], .045*k, mirror)


def shin(m, node, knee, ankle, k=1., o=0., mirror=False, light='ink', front='jade'):
    """Knee wedge, two shells that open over a lit frame, a calf engine."""
    n, f = dist(knee, ankle), bone(knee, ankle)
    m.put(node, drum(.25*k, .60*k), f, mirror)
    m.put(node, hull(((0, .19*k, .19*k, -.21*k, 0), (n, .16*k, .16*k, -.18*k, 0)), 'frame', 'frame', trim=None), f, mirror, texel=.6)
    m.put(node, wire([(0, -.40*k, .42*k), (0, -n*.55, .43*k), (0, -n + .12, .30*k)], .045*k, light), f, mirror)
    secs = ((.04, .29*k, .30*k, -.34*k, .04*k), (n*.27, .44*k, .41*k, -.62*k, .13*k), (n*.55, .46*k, .36*k, -.58*k, .12*k),
            (n - .02, .27*k, .26*k, -.30*k, .06*k), (n + .14, .13*k, .25*k, -.14*k, .02*k))
    for s, e in zip(shells(secs, .014, front), (1, -1)):
        m.put(node, s, f @ move(e*.17*k*o, 0, .02*o), mirror)
    m.put(node, hull(((-.38*k, .05*k, .20*k, .0, .05*k), (-.08*k, .28*k, .42*k, -.04*k, .13*k), (.28*k, .25*k, .52*k, .04*k, .12*k), (.58*k, .04*k, .47*k, .12*k, .02*k)),
                     'obsidian', 'obsidian'), f @ move(0, .04*o, .04 + .10*o), mirror)
    m.put(node, vents(4, .20*k, .085*k), f @ move(0, -n*.50, -.60*k) @ spin(180, 'y'), mirror, texel=.6)
    m.put(node, ticks(4, .08), f @ move(.445*k, -n*.42, .02) @ spin(90, 'y'), mirror)


def foot(m, node, ankle, toe, k=1., mirror=False, claws='jade'):
    """Heel, ankle guard and a split toe. toe is the tip of the foot."""
    n = dist(ankle, toe)
    d = unit(np.subtract(toe, ankle))
    up = np.cross(d, (1, 0, 0))
    f = bone(ankle, toe, up if up[2] > 0 or up[1] > .5 else -up)
    m.put(node, drum(.19*k, .48*k), move(*ankle), mirror)
    m.put(node, hull(((-.42*k, .16*k, .10*k, -.26*k, .02*k), (0, .31*k, .28*k, -.30*k, .07*k), (n*.45, .37*k, .21*k, -.22*k, .07*k), (n*.88, .26*k, .09*k, -.14*k, .03*k)),
                     'obsidian', 'obsidian'), f, mirror)
    for e in (1, -1):
        m.put(node, leaf(lambda u, e=e: (e*(.16 + .09*u)*k, -.16*k - (n + .06*k)*u, (.17 - .17*u)*k), prof((0, .11*k), (.4, .16*k), (1, .02)), prof((0, .13*k), (1, .03)),
                         (1, 0, 0), (claws, claws, 'frame', 'frame'), stations=5, seam=0), f, mirror)


def pauldron(m, node, root, tip, k=1., o=0., mirror=False, front='obsidian', light='ink'):
    """Shoulder armour in three layers that slide apart and up when o goes to 1."""
    root, tip = np.array(root, float), np.array(tip, float)
    n, f = dist(root, tip), bone(root, tip, (0, .5, 1))
    big = ((0, .32*k, .32*k, -.40*k, .08*k), (n*.32, .55*k, .50*k, -.62*k, .13*k), (n*.68, .42*k, .40*k, -.50*k, .10*k), (n, .05*k, .07*k, -.10*k, .0))
    m.put(node, hull(cut(big, .02, n*.80, -.11*k), 'frame', 'frame', trim=None), f, mirror, texel=.6)
    m.put(node, wire([(0, -n*.12, .30*k), (0, -n*.40, .44*k), (0, -n*.72, .34*k)], .06*k, light), f, mirror)
    lift = f[:3, :3].T @ np.array((0, 1., 0))
    for i, (a, b, grow, fin) in enumerate(((0, .36, .0, front), (.33, .66, .022, 'jade'), (.63, 1., .0, front))):
        shift = lift*(.10 + .10*i)*k*o + np.array((0, -.07*i*k*o, .03*k*o))
        m.put(node, hull(cut(big, n*a, n*b, grow*k), fin, 'obsidian', bevel=.024), f @ move(*shift), mirror)


def forearm(m, node, elbow, wrist, k=1., o=0., mirror=False, light='ink', front='jade'):
    n, f = dist(elbow, wrist), bone(elbow, wrist)
    m.put(node, drum(.23*k, .54*k), f, mirror)
    m.put(node, hull(((0, .17*k, .17*k, -.18*k, 0), (n + .02, .16*k, .16*k, -.16*k, 0)), 'frame', 'frame', trim=None), f, mirror, texel=.6)
    m.put(node, wire([(0, -.16, .30*k), (0, -n*.5, .37*k), (0, -n + .10, .27*k)], .045*k, light), f, mirror)
    secs = ((-.18*k, .15*k, .20*k, -.32*k, .03*k), (n*.18, .37*k, .36*k, -.46*k, .09*k), (n*.62, .42*k, .37*k, -.38*k, .09*k), (n - .02, .29*k, .27*k, -.28*k, .06*k))
    for s, e in zip(shells(secs, .014, front), (1, -1)):
        m.put(node, s, f @ move(e*.19*k*o, 0, .02*o), mirror)
    m.put(node, vents(3, .16*k, .08*k), f @ move(.40*k, -n*.40, -.02) @ spin(90, 'y'), mirror, texel=.6)


def upper_arm(m, node, shoulder, elbow, k=1., mirror=False):
    n, f = dist(shoulder, elbow), bone(shoulder, elbow)
    m.put(node, drum(.29*k, .64*k), move(*shoulder), mirror)
    plated(m, node, ((.05, .21*k, .21*k, -.22*k, .03*k), (n*.5, .27*k, .25*k, -.28*k, .05*k), (n - .08, .19*k, .19*k, -.20*k, .02*k)), f, (n*.45,), mirror=mirror)
    piston(m, node, (f @ (0, -.12, -.30*k, 1))[:3], (f @ (0, -n + .04, -.27*k, 1))[:3], .04*k, mirror)


def hand(m, node, wrist, along, k=1., mirror=False):
    """A closed fist with knuckles and a thumb. Returns the centre of the grip."""
    f = bone(wrist, np.asarray(wrist, float) + along)
    m.put(node, stack([(.17*k, -.02), (.19*k, .03), (.19*k, .09), (.16*k, .12)], 10, 'obsidian', edge='gold'), f @ spin(90, 'x'), mirror)
    m.put(node, hull(((.08*k, .17*k, .12*k, -.15*k, .02*k), (.22*k, .21*k, .14*k, -.17*k, .03*k), (.36*k, .18*k, .12*k, -.14*k, .02*k)), 'obsidian', 'obsidian', trim=None), f, mirror)
    for i in range(4):
        m.put(node, hull(((0, .045*k, .05*k, -.05*k, .01), (.16*k, .05*k, .06*k, -.05*k, .01), (.22*k, .035*k, .03*k, -.05*k, 0)), 'frame', 'frame', trim=None, bevel=.01),
              f @ move((i - 1.5)*.098*k, -.14*k, .19*k), mirror, texel=.6)
    m.put(node, hull(((0, .05*k, .05*k, -.05*k, .01), (.18*k, .04*k, .05*k, -.04*k, .01)), 'frame', 'frame', trim=None, bevel=.01), f @ move(-.24*k, -.12*k, .08*k) @ spin(20), mirror, texel=.6)
    return (f @ (0, -.24*k, .10*k, 1))[:3]


def sword(m, node, grip, direction, across, length, width, light='ink', fins=('obsidian', 'obsidian', 'obsidian', 'obsidian'), curve=.05, o=None):
    """A brush-stroke blade: dark, gold at the edges, one line of light, a leaf-shaped guard.

    With o it is the broad blade of 車: a cutting edge of light, and when o is 1 a longer blade
    of light comes out of the steel.
    """
    d, x = unit(direction), unit(across)
    g = np.asarray(grip, float)
    m.put(node, wire([g - d*.46, g, g + d*.30], .11, 'frame'))
    m.put(node, stack([(.03, -.62), (.075, -.52), (.075, -.44)], 6, 'gold', bevel=.006), _along(g, d))
    m.put(node, leaf(lambda t: g + d*(.32 + .20*(2*t - 1)**2) + x*(t - .5)*max(.9, width*4.2), prof((0, .01), (.5, .10), (1, .01)), flat(.075), d, ('gold', 'gold', 'frame', 'frame'),
                     stations=7, seam=0))
    def path(grow):
        return lambda t: g + d*(.36 + (length*grow - .36)*t) + x*curve*length*t*t
    wide = prof((0, width*.45), (.10, width), (.72, width*.88), (1, .008))
    broad = o is not None
    m.put(node, leaf(path(1), wide, prof((0, .05), (.2, .065 + .03*broad), (1, .008)), x, fins, stations=12, ridge=.1, seam=.036 if broad else .026,
                     light=light, edge=('gold', light) if broad else 'gold', bevel=.030 if broad else .014))
    if broad:
        m.put(node, leaf(path(1 + .10*o), lambda t: wide(t)*(.80 + .42*o) + .004, flat(.020), x, (light,)*4, edge=light, stations=10, seam=0, bevel=.004))


def _along(at, d):
    """Frame whose +Z axis is d."""
    return bone(at, np.asarray(at) - unit(d), (0, 0, 1) if abs(unit(d)[2]) < .9 else (1, 0, 0)) @ spin(-90, 'x')


# ------------------------------------------------------------ Blender: meshes

def mesh_of(name, pieces, origin, opened=None, chosen=None):
    """One mesh of the pieces. chosen maps a piece to atlas UVs, one list per solid face."""
    verts, wide, faces, normals, uvs, flows, mats = [], [], [], [], [], [], []
    slots = SOLID + LIGHTS
    for k, piece in enumerate(pieces):
        s, seen, solid = piece.soup, {}, 0
        other = opened[k].verts if opened else piece.verts
        place = chosen.get((SETS(name), piece.key)) if chosen else None
        turn = (lambda x: list(x)[::-1]) if piece.flip else list
        for i, f in enumerate(s.faces):
            ids = []
            for j in f:
                key = tuple(np.round(s.verts[j], 5))
                if key not in seen or seen[key] in ids:
                    seen[key] = len(verts)
                    verts.append(piece.verts[j] - origin), wide.append(other[j] - origin)
                ids.append(seen[key])
            faces.append(turn(ids))
            normals += turn(piece.normals[i])
            fin = s.finish[i]
            if fin in LIGHTS:
                u = (LIGHTS.index(fin) + .5) / len(LIGHTS)
                uvs += turn([(u + .02*(q % 2), (1 + LAMP_BAND)/2 + .008*(q // 2)) for q in range(len(f))])
            else:
                uvs += turn(place[solid] if place else np.array(s.uvs[i])*piece.texel)
                solid += 1
            flows += turn(s.flows[i])
            mats.append(slots.index(fin))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(map(float, v)) for v in verts], [], faces)
    mesh.polygons.foreach_set('material_index', mats)
    mesh.polygons.foreach_set('use_smooth', [True]*len(faces))
    for label, data in (('atlas', uvs), ('flow', flows)):
        layer = mesh.uv_layers.new(name=label)
        layer.data.foreach_set('uv', np.array(data, 'f').ravel())
    mesh.uv_layers.active = mesh.uv_layers['atlas']
    mesh.normals_split_custom_set([tuple(map(float, n)) for n in normals])
    return mesh, np.array(wide) if opened and np.abs(np.array(wide) - np.array(verts)).max() > 1e-4 else None


def thing(name, mesh, parent=None, at=(0, 0, 0)):
    o = bpy.data.objects.new(name, mesh)
    o.location, o.parent = at, parent
    bpy.context.scene.collection.objects.link(o)
    return o


def assemble(shut, wide, skins, chosen=None, label='Chassis'):
    """All nodes under one empty, with the blend shape "open"."""
    top, objects, count = thing(label, None), {}, 0
    order = sorted(shut.nodes, key=lambda n: (n != 'Armor', n))
    for name in order:
        at, _ = shut.joints.get(name, _centre(shut, name))
        a, b = shut.nodes[name], wide.nodes[name]
        if [p.soup.finish for p in a] != [p.soup.finish for p in b]:
            raise ValueError(name + ': the number of parts or faces changes with o. Both states need the same parts')
        mesh, opened = mesh_of(name, a, np.array(at), b, chosen)
        skins(name, mesh)
        o = objects[name] = thing(name, mesh, top, at)
        if opened is not None:
            o.shape_key_add(name='Basis')
            key = o.shape_key_add(name='open')
            key.data.foreach_set('co', opened.astype('f').ravel())
            key.value = 0.          # Blender 5.2 starts a new key at 1
        count += sum(p.soup.triangles() for p in a)
    for name in order:
        parent = shut.joints.get(name, (0, 'Armor'))[1]
        if parent and parent != 'Armor':
            objects[name].parent = objects[parent]
            objects[name].location = np.subtract(shut.joints[name][0], shut.joints[parent][0])
    print(label, count, 'triangles', len(objects), 'nodes')
    return top, objects


def _centre(m, name):
    v = np.vstack([p.verts for p in m.nodes[name]])
    return tuple(np.round((v.min(0) + v.max(0))/2, 3)), 'Armor'


# ------------------------------------------------------------ Blender: surfaces

class Nodes:
    """Short notation for shader trees."""

    def __init__(self, tree):
        self.tree = tree

    def __call__(self, kind, _out=0, _set=None, **inputs):
        n = self.tree.nodes.new('ShaderNode' + kind)
        for k, v in (_set or {}).items():
            setattr(n, k, v)
        for k, v in inputs.items():
            socket = n.inputs[int(k[1:])] if k[0] == 'i' and k[1:].isdigit() else n.inputs[k.replace('_', ' ')]
            self.plug(v, socket)
        return n.outputs[_out]

    def plug(self, v, socket):
        if isinstance(v, bpy.types.NodeSocket):
            self.tree.links.new(v, socket)
        else:
            socket.default_value = (*v, 1) if hasattr(v, '__len__') and len(v) == 3 and socket.type == 'RGBA' else v

    def math(self, op, a, b=0., clamp=False):
        return self('Math', _set=dict(operation=op, use_clamp=clamp), i0=a, i1=b)

    def mix(self, f, a, b):
        n = self.tree.nodes.new('ShaderNodeMix')
        n.data_type = 'RGBA'
        for i, v in ((0, f), (6, a), (7, b)):
            self.plug(v, n.inputs[i])
        return n.outputs[2]

    def ramp(self, value, a, b):
        return self('MapRange', _set=dict(interpolation_type='SMOOTHSTEP'), Value=value, From_Min=a, From_Max=b)


def fresh(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = m.use_backface_culling = True
    m.node_tree.nodes.clear()
    return m, Nodes(m.node_tree)


def close(n, shader):
    out = n.tree.nodes.new('ShaderNodeOutputMaterial')
    n.tree.links.new(shader.outputs[0], out.inputs[0])
    return out


def principled(n, **inputs):
    s = n.tree.nodes.new('ShaderNodeBsdfPrincipled')
    for k, v in inputs.items():
        n.plug(v, s.inputs[k.replace('_', ' ')])
    return s


def lamp_material(name, glow=3.2):
    m, n = fresh(name)
    close(n, principled(n, Base_Color=srgb(HEX[name])*.2, Roughness=.4, Emission_Color=srgb(HEX[name]), Emission_Strength=glow*(2. if name == 'arc' else 1.)))
    return m


def solid_material(name):
    """Procedural surface: facet tone, panel lines, scratches and worn edges."""
    m, n = fresh('raw_' + name)
    tint, (metal, rough) = srgb(HEX[name]), SURFACE[name]
    flow = n('UVMap', _set=dict(uv_map='flow'))
    geo = n.tree.nodes.new('ShaderNodeNewGeometry')
    cloud = n('TexNoise', Vector=geo.outputs[0], Scale=2.1, Detail=4.)
    long = n('VectorMath', _set=dict(operation='MULTIPLY'), i0=flow, i1=(2.5, 40., 1.))
    grain = n('TexNoise', Vector=long, Scale=1., Detail=5., Roughness=.6)
    color = n.mix(n.math('MULTIPLY', n.ramp(cloud, .35, .7), .30), tint, tint*.70)
    sep = n.tree.nodes.new('ShaderNodeSeparateXYZ')
    n.tree.links.new(geo.outputs[1], sep.inputs[0])
    if name == 'obsidian':
        # Facets that look up or outward keep a cold grey, the others fall to black.
        lit = n.ramp(n.math('ADD', n.math('MULTIPLY', sep.outputs[1], .9), n.math('MULTIPLY', n.math('ABSOLUTE', sep.outputs[0]), .4)), -.1, .85)
        color = n.mix(lit, tint*.55, tint*2.6)
        slant = n('VectorMath', 1, _set=dict(operation='DOT_PRODUCT'), i0=flow, i1=(1.1, 1.7, 0.))
        phase = n.math('FRACT', slant)
        band = n.math('MULTIPLY', n.ramp(phase, .50, .52), n.math('SUBTRACT', 1., n.ramp(phase, .55, .80)))
        color = n.mix(n.math('MULTIPLY', band, n.math('ADD', .04, n.math('MULTIPLY', lit, .14))), color, srgb('9FB4B8'))
    height = n.math('MULTIPLY', grain, .05)
    if name in ('obsidian', 'jade', 'frame'):
        size = dict(frame=(.24, .16), jade=(.55, .34), obsidian=(.60, .42))[name]
        brick = n('TexBrick', 1, _set=dict(offset=.37, squash=1.), Vector=flow, Scale=1., Mortar_Size=.0045, Mortar_Smooth=.1, Brick_Width=size[0], Row_Height=size[1])
        color = n.mix(n.math('MULTIPLY', brick, .9), color, tint*.15)
        height = n.math('SUBTRACT', height, brick)
    if name == 'pale':
        # Veins of jade in the white.
        vein = n('TexNoise', Vector=geo.outputs[0], Scale=3.2, Detail=6., Distortion=1.4)
        color = n.mix(n.math('MULTIPLY', n.math('SUBTRACT', 1., n.ramp(n.math('ABSOLUTE', n.math('SUBTRACT', vein, .5)), 0., .05)), .16), color, srgb('8FB8A4'))
    # Wear: where a rounded normal differs from the flat one there is an edge.
    round_ = n('Bevel', _set=dict(samples=4), Radius=.022)
    bent = n('VectorMath', 1, _set=dict(operation='DOT_PRODUCT'), i0=round_, i1=geo.outputs[1])
    wear = n.math('MULTIPLY', n.ramp(bent, .985, .90), n.ramp(n('TexNoise', Vector=geo.outputs[0], Scale=9., Detail=5.), .42, .62), clamp=True)
    if name in ('obsidian', 'jade', 'frame', 'edge'):
        color = n.mix(n.math('MULTIPLY', wear, .55), color, srgb('8D9C9C'))
    bump = n('Bump', Strength=.5, Distance=.008, Height=height)
    roughness = n.math('ADD', rough - .06, n.math('MULTIPLY', grain, .12), clamp=True)
    shader = principled(n, Base_Color=color, Roughness=roughness, Metallic=metal, Normal=bump)
    out = close(n, shader)
    return m, dict(tree=n, out=out, shader=shader, color=color, rough=roughness, metal=metal, bump=bump)


# ------------------------------------------------------------ baking

SETS = lambda name: 'Jade' if name.startswith('Stroke') else 'Obsidian'


def bake(machine, size, effort):
    """Atlas and maps of both sets. Equal parts share texels, the first one is baked."""
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.world = bpy.data.worlds.new('Black')
    scene.world.use_nodes = True
    scene.world.node_tree.nodes['Background'].inputs[0].default_value = (0, 0, 0, 1)
    scene.world.light_settings.distance = .55
    raw = {f: solid_material(f) for f in SOLID}
    mats = [raw[f][0] for f in SOLID] + [lamp_material(f, 5.) for f in LIGHTS]
    groups, seen, rest = {'Jade': [], 'Obsidian': []}, set(), []
    for name, pieces in machine.nodes.items():
        for p in pieces:
            if (SETS(name), p.key) in seen or all(f in LIGHTS for f in p.soup.finish):
                rest.append(p)
            else:
                seen.add((SETS(name), p.key))
                groups[SETS(name)].append(p)
    def body(name, pieces):
        mesh, _ = mesh_of(name, pieces, np.zeros(3))
        for x in mats:
            mesh.materials.append(x)
        return thing(name, mesh)
    body('Rest', rest)
    sources = {k: body(k, v) for k, v in groups.items() if v}
    chosen, images = {}, {}
    for label, obj in sources.items():
        uv = _pack(obj)
        at = 0
        lights = np.array([len(SOLID) <= p.material_index for p in obj.data.polygons])
        face = 0
        for piece in groups[label]:
            mine = chosen[label, piece.key] = []
            for f in piece.soup.faces:
                loops = uv[at:at+len(f)]
                if not lights[face]:
                    mine.append([tuple(map(float, q)) for q in (loops[::-1] if piece.flip else loops)])
                at += len(f)
                face += 1
        images[label] = _compose(label, _bake_set(label, obj, raw, size, effort), size)
    return chosen, images


def _pack(obj):
    """Packs the solid islands below the strip of the lights."""
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    layer = obj.data.uv_layers['atlas']
    before = np.empty(len(layer.data)*2, 'f')
    layer.data.foreach_get('uv', before)
    solid = np.repeat([p.material_index < len(SOLID) for p in obj.data.polygons], [p.loop_total for p in obj.data.polygons])
    obj.data.polygons.foreach_set('select', [p.material_index < len(SOLID) for p in obj.data.polygons])
    bpy.context.scene.tool_settings.mesh_select_mode = (False, False, True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method='FRACTION', margin=.0022, shape_method='AABB')
    bpy.ops.object.mode_set(mode='OBJECT')
    layer = obj.data.uv_layers['atlas']
    uv = np.empty(len(layer.data)*2, 'f')
    layer.data.foreach_get('uv', uv)
    uv = np.where(solid[:, None], uv.reshape(-1, 2)*(1, LAMP_BAND - .01), before.reshape(-1, 2))
    layer.data.foreach_set('uv', uv.astype('f').ravel())
    area = sum(abs(sum(uv[l-1][0]*uv[k][1] - uv[l-1][1]*uv[k][0] for l, k in _edges(p)))/2 for p in obj.data.polygons)
    print(obj.name, 'atlas coverage %.2f' % area)
    return uv


def _edges(p):
    first = p.loop_start
    return [(first + i if i else first + p.loop_total, first + i) for i in range(p.loop_total)]


def _bake_set(label, obj, raw, size, effort):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    scene, result = bpy.context.scene, {}
    for name, kind, samples in (('color', 'EMIT', 12), ('data', 'EMIT', 8), ('normal', 'NORMAL', 8), ('ao', 'AO', 96), ('light', 'DIFFUSE', 160)):
        image = bpy.data.images.new(label + name, size, size, float_buffer=True, is_data=True)
        for slot in obj.data.materials:
            n = Nodes(slot.node_tree)
            spot = slot.node_tree.nodes.new('ShaderNodeTexImage')
            spot.image = image
            slot.node_tree.nodes.active = spot
        for _, k in raw.values():
            n, tree = k['tree'], k['tree'].tree
            source = k['shader'].outputs[0]
            if name == 'color':
                source = n('Emission', Color=k['color'], Strength=1.)
            elif name == 'data':
                source = n('Emission', Color=n('CombineColor', Red=k['rough'], Green=k['metal'], Blue=0.), Strength=1.)
            elif name == 'light':
                source = n('BsdfDiffuse', Color=(.6, .6, .6, 1))
            tree.links.new(source, k['out'].inputs[0])
        scene.cycles.samples = max(4, int(samples*effort))
        opts = dict(pass_filter={'DIRECT', 'INDIRECT'}) if kind == 'DIFFUSE' else {}
        bpy.ops.object.bake(type=kind, margin=4, margin_type='EXTEND', use_clear=True, **opts)
        px = np.empty(size*size*4, 'f')
        image.pixels.foreach_get(px)
        result[name] = px.reshape(size, size, 4)[..., :3].astype(float)
        bpy.data.images.remove(image)
        print('baked', label, name, 'mean %.3f' % result[name].mean(), flush=True)
    return result


def _compose(label, m, size):
    ao = np.clip(m['ao'][..., :1], 0, 1)
    base = m['color']*(.30 + .70*ao)
    orm = np.concatenate([ao, np.clip(m['data'][..., :1], .05, 1), m['data'][..., 1:2]], 2)
    light = blur(m['light'], .8)
    power = light.max(2, keepdims=True)
    emission = np.clip(light/np.maximum(power, 1e-6) * .030*power/(1 + .25*power), 0, 1)
    low = int((LAMP_BAND - .006)*size)
    base[low:], orm[low:], m['normal'][low:] = 0, (1, .4, 0), (.5, .5, 1)
    for i, f in enumerate(LIGHTS):
        emission[low:, i*size//len(LIGHTS):(i+1)*size//len(LIGHTS)] = srgb(HEX[f])
    return dict(base=_image(label + '_base', base, True), normal=_image(label + '_normal', m['normal'], False),
                orm=_image(label + '_orm', orm, False), emission=_image(label + '_emission', emission, True))


def _image(name, rgb, colour):
    rgb = np.clip(rgb, 0, 1)
    if colour:
        rgb = np.where(rgb <= .0031308, rgb*12.92, 1.055*rgb**(1/2.4) - .055)
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    img.colorspace_settings.name = 'sRGB' if colour else 'Non-Color'
    img.pixels.foreach_set(np.dstack([rgb, np.ones((h, w))]).astype('f').ravel())
    img.pack()
    return img


def baked_material(name, images, glow=1.):
    """The maps, wired the way the glTF exporter reads them."""
    m, n = fresh(name)
    uv = n('UVMap', _set=dict(uv_map='atlas'))
    tex = {k: n('TexImage', _set=dict(image=i), Vector=uv) for k, i in images.items()}
    parts = n.tree.nodes.new('ShaderNodeSeparateColor')
    n.tree.links.new(tex['orm'], parts.inputs[0])
    close(n, principled(n, Base_Color=tex['base'], Normal=n('NormalMap', Color=tex['normal'], Strength=1.), Roughness=parts.outputs[1],
                        Metallic=parts.outputs[2], Emission_Color=tex['emission'], Emission_Strength=glow))
    group = bpy.data.node_groups.get('glTF Material Output')
    if not group:
        group = bpy.data.node_groups.new('glTF Material Output', 'ShaderNodeTree')
        group.interface.new_socket('Occlusion', in_out='INPUT', socket_type='NodeSocketFloat')
    extra = n.tree.nodes.new('ShaderNodeGroup')
    extra.node_tree = group
    n.tree.links.new(parts.outputs[0], extra.inputs[0])
    return m


def export(path, strokes):
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=False, export_image_format='JPEG', export_image_quality=92,
                              export_jpeg_quality=92, export_animations=False, export_cameras=False, export_lights=False, export_morph=True,
                              export_morph_normal=True, export_vertex_color='NONE')
    raw = path.read_bytes()
    doc = json.loads(raw[20:20 + struct.unpack('<I', raw[12:16])[0]])
    count, names = 0, [n['name'] for n in doc['nodes']]
    for node in doc['nodes']:
        if 'mesh' in node:
            prims = doc['meshes'][node['mesh']]['primitives']
            size = sum(doc['accessors'][p['indices']]['count']//3 for p in prims)
            print('  %-10s %6d triangles, %d surfaces%s' % (node['name'], size, len(prims), ', opens' if 'targets' in prims[0] else ''))
            count += size
    print('GLB', count, 'triangles', len(doc['materials']), 'materials', len(doc.get('images', [])), 'images', '%.2f MB' % (len(raw)/1e6))
    if any(any(m.get('weights', [])) for m in doc['meshes']):
        raise ValueError('The model would load with its armour open')
    if 'Iris' in names and names.index('Iris') not in doc['nodes'][names.index('Chassis')].get('children', []):
        raise ValueError('Iris must be a child of Armor, the strokes fold into it')
    missing = [x for x in ['Chassis', 'Armor', 'Iris'] + ['Stroke_%d' % (i+1) for i in range(strokes)] if x not in names]
    if missing or count > 60000 or len(doc['materials']) > 6 or len(raw) > 6e6:
        raise ValueError('Outside the frame of the game: %s' % (missing or 'too large'))


# ------------------------------------------------------------ pictures

def aim(o, target):
    o.rotation_euler = (Vector(target) - o.location).to_track_quat('-Z', 'Y').to_euler()


def lamp(kind, at, power, tint, size=1., to=(0, 0, 0)):
    data = bpy.data.lights.new('Lamp', kind)
    data.energy, data.color = power, srgb(tint)
    if kind == 'AREA':
        data.size = size
    else:
        data.angle = size
    o = thing('Lamp', data, None, at)
    aim(o, to)
    return o


def blur(img, sigma):
    pad = int(sigma*3) + 1
    big = np.pad(img, ((pad, pad), (pad, pad), (0, 0)), 'edge')
    fy, fx = np.fft.fftfreq(big.shape[0])[:, None], np.fft.rfftfreq(big.shape[1])[None]
    g = np.exp(-2*(np.pi*sigma)**2*(fy**2 + fx**2))[..., None]
    return np.fft.irfft2(np.fft.rfft2(big, axes=(0, 1))*g, big.shape[:2], axes=(0, 1))[pad:-pad, pad:-pad]


def develop(img, bloom=True):
    """Glare around the lights, then a filmic curve. Returns sRGB 0..1."""
    img = np.maximum(img, 0)
    if bloom:
        s, hot = img.shape[0]/1200, np.clip(img - 1.1, 0, 6)
        img = img + .09*blur(hot, 4*s) + .05*blur(hot, 18*s) + .03*blur(hot, 60*s)
    x = img*.85
    x = np.clip(x*(2.51*x + .03)/(x*(2.43*x + .59) + .14), 0, 1)
    return np.where(x <= .0031308, x*12.92, 1.055*x**(1/2.4) - .055)


def shoot(folder, at, target, lens, size, samples, clear=False, ortho=0.):
    """Linear RGBA, first row at the bottom."""
    scene, r = bpy.context.scene, bpy.context.scene.render
    data = bpy.data.cameras.new('Shot')
    data.lens = lens
    if ortho:
        data.type, data.ortho_scale = 'ORTHO', ortho
    cam = scene.camera = thing('Shot', data, None, at)
    aim(cam, target)
    r.engine, r.film_transparent = 'CYCLES', clear
    r.resolution_x, r.resolution_y, r.resolution_percentage = *size, 100
    scene.cycles.samples, scene.cycles.use_denoising, scene.cycles.max_bounces = samples, True, 5
    r.image_settings.file_format, r.image_settings.color_mode, r.image_settings.color_depth = 'OPEN_EXR', 'RGBA', '32'
    raw = folder / 'shot.exr'
    r.filepath = str(raw)
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(str(raw))
    px = np.empty(size[0]*size[1]*4, 'f')
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    raw.unlink()
    return px.reshape(size[1], size[0], 4).astype(float)


def save(path, rgb):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new('out', w, h)
    img.pixels.foreach_set(np.dstack([np.clip(rgb, 0, 1), np.ones((h, w))]).astype('f').ravel())
    img.filepath_raw, img.file_format = str(path), 'PNG'
    img.save()
    bpy.data.images.remove(img)
    print('saved', path, flush=True)


def shrink(img, height):
    h, w = img.shape[:2]
    def weights(n, m):
        edges, k = np.linspace(0, n, m + 1), np.arange(n)
        return np.clip(np.minimum(edges[1:, None], k + 1) - np.maximum(edges[:-1, None], k), 0, 1)*m/n
    return np.einsum('ab,bcd,ec->aed', weights(h, height), img, weights(w, round(w*height/h)), optimize=True)


def pictures(folder, top, objects, low, high, broad, draft, only=(), hover=.35, side=-1):
    """hero.png, open.png, sheet.png and small.png. World Z is up, the machine faces -Y."""
    def opened(v):
        for o in objects.values():
            if o.data.shape_keys:
                o.data.shape_keys.key_blocks['open'].value = v
    scene = bpy.context.scene
    n, k = (20, .5) if draft else (72, 1.)
    px = lambda w, h: (int(w*k), int(h*k))
    world = scene.world = bpy.data.worlds.new('Dusk')
    world.use_nodes = True
    sky = world.node_tree.nodes['Background'].inputs[0]
    top.rotation_euler = (radians(90), 0, 0)
    mid, span = (low + high)/2, max((high - low)*1.08, broad*1.05*860/1000)
    if not only or 'sheet' in only:
        sky.default_value = (.10, .125, .13, 1)
        kit = [lamp('AREA', (-6, -9, 9), 1500, 'FFF4E4', 5), lamp('AREA', (9, -8, 1), 420, 'CDEBEE', 5), lamp('AREA', (4, 9, 8), 1500, 'E2FFF8', 5)]
        views = [shoot(folder, at, (0, 0, mid), 50, px(1000, 860), n//2, True, span*1000/860) for at in ((0, -40, mid), (-40, 0, mid), (0, 40, mid))]
        on = lambda img, g: develop(img[..., :3] + srgb(g)*(1 - img[..., 3:]), False)
        save(folder / 'sheet.png', np.hstack([on(v, '56625F') for v in views] + [1 - np.repeat(views[0][..., 3:], 3, 2)*.97]))
        ground = srgb('313F3B')
        front = views[0][..., :3] + ground*(1 - views[0][..., 3:])
        small = develop(shrink(front, 170), False)
        grey = blur(np.repeat((small @ (.2126, .7152, .0722))[..., None], 3, 2), 2.)
        tiles = [develop(shrink(front, 430 if draft else 450), False), small, grey, np.kron(grey, np.ones((2, 2, 1))), develop(shrink(front, 100), False)]
        canvas = np.tile(develop(ground[None, None], False), (520, 40 + sum(t.shape[1] + 40 for t in tiles), 1))
        x = 40
        for t in tiles:
            canvas[35:35 + t.shape[0], x:x + t.shape[1]] = t
            x += t.shape[1] + 40
        save(folder / 'small.png', canvas)
        for l in kit:
            l.hide_render = True
    # Dusk: the sun stands low behind the machine, so that its shadow runs to the camera.
    lamp('SUN', (-11*side, 10, 4.6), 6.5, 'FFD9A6', .012)
    lamp('AREA', (8*side, -10, 7), 1500, 'F2F7F2', 3.5, (0, 0, .3))
    lamp('AREA', (6*side, 8, 4), 1800, '9FF0E4', 3)
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, low - hover))
    m, tree = fresh('Ground')
    close(tree, principled(tree, Base_Color=srgb('4A5450'), Roughness=.95, Specular_IOR_Level=.15))
    bpy.context.object.data.materials.append(m)
    t = Nodes(world.node_tree)
    sep = world.node_tree.nodes.new('ShaderNodeSeparateXYZ')
    world.node_tree.links.new(t('TexCoord'), sep.inputs[0])
    ramp = world.node_tree.nodes.new('ShaderNodeValToRGB')
    world.node_tree.links.new(sep.outputs[2], ramp.inputs[0])
    world.node_tree.links.new(ramp.outputs[0], sky)
    for e, where, code in zip(ramp.color_ramp.elements, (0., .46), ('A79A80', '1B282C')):
        e.position, e.color = where, (*srgb(code), 1)
    size = high - low
    if hover:
        top.rotation_euler = (radians(82), radians(5*side), 0)
    for v, name in ((0., 'hero'), (1., 'open')):
        if only and name not in only:
            continue
        opened(v)
        save(folder / (name + '.png'), develop(shoot(folder, (.70*side*size, -1.28*size, low + .16*size), (.05*side*size, 0, mid - .02*size), 33, px(1600, 1200), n)[..., :3]))
    opened(0.)
    top.rotation_euler = (radians(90), 0, 0)


# ------------------------------------------------------------ command

def run(name, make, strokes, folder=None, hover=.35, side=-1):
    """Reads stage, output folder and options after "--" and does the work.

    For the pictures: hover is the gap below the machine, 0 stands it on the ground without a
    lean. side is where the camera of the hero picture stands, -1 left and 1 right.
    """
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    stage = args[0] if args else 'look'
    folder = Path(args[1]) if len(args) > 1 else Path(folder or '.')
    folder.mkdir(parents=True, exist_ok=True)
    draft = 'draft' in args
    only = [a for a in args[2:] if a in ('hero', 'open', 'sheet')]
    scene = bpy.context.scene
    scene.render.threads_mode, scene.render.threads = 'FIXED', 6
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    shut, wide = make(0.), make(1.)
    v = np.vstack([p.verts for k, q in shut.nodes.items() for p in q])
    core = np.vstack([p.verts for k, q in shut.nodes.items() if k[:4] not in ('Rail', 'Fin_', 'FinL', 'FinR') for p in q])
    print('Machine: %.2f to %.2f high, body %.2f, %.2f wide' % (v[:, 1].min(), v[:, 1].max(), core[:, 1].max() - core[:, 1].min(), np.ptp(v[:, 0])))
    if stage == 'look':
        mats = [solid_material(f)[0] for f in SOLID] + [lamp_material(f) for f in LIGHTS]
        def skins(_, mesh):
            for x in mats:
                mesh.materials.append(x)
        top, objects = assemble(shut, wide, skins)
    else:
        chosen, images = bake(shut, 512 if draft else 1024, .25 if draft else 1.)
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o)
        finals = {k: baked_material(k, i) for k, i in images.items()}
        def skins(node, mesh):
            mesh.materials.append(finals[SETS(node)])
            mesh.polygons.foreach_set('material_index', [0]*len(mesh.polygons))
            mesh.uv_layers.remove(mesh.uv_layers['flow'])
        top, objects = assemble(shut, wide, skins, chosen)
        export(folder / (name + '.glb'), strokes)
        for m in finals.values():
            next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED').inputs['Emission Strength'].default_value = 3.
    if stage in ('look', 'full'):
        pictures(folder, top, objects, core[:, 1].min(), v[:, 1].max(), 2*np.abs(v[:, 0]).max(), draft, only, float(hover), side)
    if stage == 'full':
        bpy.ops.wm.save_as_mainfile(filepath=str(folder / (name + '.blend')), compress=True)
