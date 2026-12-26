"""The five that come once a game: 奶奶, 熙 with 区 inside it, 雨 with 鸡 inside it.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/rare.py -- [output.glb]

Built with the part kit of the player's machines (kit.py), but without its baked textures: the finish of a face
is written into its vertices, with the shadow of its surroundings. Every form is a node with one mesh per
piece that moves; game/specials/rare_rig.gd moves them by name. Drawn in the units of kit.py (a character is about
4.6 high) and scaled to metres on export. y is the height above the board, +Z looks at the camera.
A piece with the extra `lean` hangs on the plate with the character, which tilts towards the camera;
`on` names the piece that carries it, `copies` says how often the game sets it.
Vertex data, read by game/specials/rare.gdshader: colour = paint with its shadow, UV = (metallic, glow),
UV2 = (number of the lamp from 1, 0 for what always shines, 11 and more for a crack that shines when
lamp n - 10 is out; roughness).
"""
import sys
from math import cos, pi, sin, tau
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
import kit  # noqa: E402
from kit import *  # noqa: E402,F403


def stack(levels, sides=8, fins='frame', turn=0., stretch=(1, 1), bevel=.01, edge='edge', cap_fin=None):
    """Like the one of the kit, but turned on a lathe: no chamfers along its sides, which costs a third."""
    out, b = Soup(), min(bevel*1.6, .3*min(r for r, _ in levels)) if bevel else 0
    spans = [(a, c, fins) for a, c in zip(levels, levels[1:])]
    if b:
        (r0, h0), (r1, h1) = levels[0], levels[-1]
        up = 1 if h1 > h0 else -1
        spans[0] = ((r0, h0 + up*b), spans[0][1], fins)
        spans[-1] = (spans[-1][0], (r1, h1 - up*b), fins)
        spans = [((r0 - b, h0), (r0, h0 + up*b), edge), *spans, ((r1, h1 - up*b), (r1 - b, h1), edge)]
    at = [(cos(turn + tau*i/sides), sin(turn + tau*i/sides)) for i in range(sides + 1)]
    spot = lambda i, r, h: (at[i][0]*r*stretch[0], at[i][1]*r*stretch[1], h)
    up = 1 if levels[-1][1] >= levels[0][1] else -1
    for (r, h), (q, g), fin in spans:
        n = unit((up*(g - h), up*(r - q)))
        for i in range(sides):
            ends = ((i, r, h), (i + 1, r, h), (i + 1, q, g), (i, q, g))[::up]
            normal = [(*(np.array(at[j])*n[0]), n[1]) if sides > 7 else (*(unit(np.add(at[i], at[i + 1]))*n[0]), n[1]) for j, _, _ in ends]
            out.add([spot(*e) for e in ends], normal, [(0, 0)]*4, [(0, 0)]*4, fin)
    for (r, h), e in ((spans[0][0], -up), (spans[-1][1], up)):
        if r > .03:
            row = range(sides)[::e]
            out.add([spot(i, r, h) for i in row], [(0, 0, e)]*sides, [(0, 0)]*sides, [(0, 0)]*sides, cap_fin or fins)
    return out


def ring(radius, width, high, sides=28, face='obsidian', trim='gold', start=0., arc=tau):
    r, w, b = radius, width/2, width*.10
    return revolve((0, 0, 0), [(r - w, -high), (r - w, 0), (r - w + b, high*.25), (r - w*.45, high*.5), (r + w*.45, high*.5), (r + w - b, high*.25), (r + w, 0), (r + w, -high)],
                   ['frame', trim, face, face, face, trim, 'frame', 'frame'], sides, start, arc, 0)


kit.stack, kit.ring = stack, ring


class Form(Machine):
    """finish: name -> (colour, metallic, roughness, glow, lamp)."""

    def __init__(self, glyph, name, pivot, scale, finish):
        super().__init__()
        self.glyph, self.name, self.pivot, self.scale, self.finish = glyph, name, pivot, scale, finish
        self.notes = {}

    def node(self, name, at, lean=False, on=None, **notes):
        self.joint(name, at)
        self.notes[name] = {'lean': int(lean), **({'on': on} if on else {}), **notes}
        return name

    def write(self):
        k = self.scale
        root = bpy.data.objects.new(self.name, None)
        root['pivot'], root['glyph'] = self.pivot*k, self.glyph
        bpy.context.scene.collection.objects.link(root)
        verts, polys = [], []
        for pieces in self.nodes.values():
            for piece in pieces:
                base = len(verts)
                verts += [Vector(v) for v in piece.verts]
                polys += [[base + j for j in f] for f in piece.soup.faces]
        polys.append(range(len(verts), len(verts) + 4))
        verts += [Vector(v) for v in ((-14, 0, -14), (-14, 0, 14), (14, 0, 14), (14, 0, -14))]
        tree = BVHTree.FromPolygons(verts, [list(f) for f in polys])
        rng = np.random.default_rng(7)
        z, a = rng.random(32), rng.random(32)*tau
        dome = np.stack([np.sqrt(z)*np.cos(a), np.sqrt(z)*np.sin(a), np.sqrt(1 - z)], 1)
        far, total = 1.5, 0

        def open_(p, n):
            x = unit(np.cross(n, (0, 1, 0) if abs(n[1]) < .9 else (1, 0, 0)))
            way = dome @ np.stack([x, np.cross(n, x), n])
            hits = [tree.ray_cast(Vector(p + n*.02), Vector(w), far)[3] for w in way]
            return np.mean([1. if h is None else min(1., h/far)**.7 for h in hits])

        for name, pieces in self.nodes.items():
            at, before = np.array(self.joints[name][0]), total
            spots, faces, normals, paint, uv, uv2, known = [], [], [], [], [], [], {}
            for piece in pieces:
                s = piece.soup
                for i, f in enumerate(s.faces):
                    tint, metal, rough, glow, lamp = (*self.finish[s.finish[i]], 0, 0)[:5]
                    tint = srgb(tint)
                    corners = list(zip(f, piece.normals[i]))[::-1 if piece.flip else 1]
                    middle = np.mean([piece.verts[j] for j in f], 0)
                    faces.append(range(len(spots), len(spots) + len(f)))
                    total += len(f) - 2
                    for j, n in corners:
                        p = piece.verts[j]
                        q = (p - at)*k
                        spots.append((q[0], -q[2], q[1]))
                        normals.append((n[0], -n[2], n[1]))
                        light = 1.
                        if glow <= .5:
                            key = tuple(np.round((*p, *n), 2))
                            if key not in known:
                                known[key] = open_(p + (middle - p)*.08, np.array(n))
                            light = .16 + .94*known[key]**1.35
                        paint.append((*(tint*light), 1.))
                        uv.append((metal, 1. - glow))       # glTF turns V over
                        uv2.append((float(lamp), 1. - rough))
            print('  %-8s %6d' % (name, total - before))
            mesh = bpy.data.meshes.new(self.name + '_' + name)
            mesh.from_pydata(spots, [], [list(f) for f in faces])
            mesh.polygons.foreach_set('use_smooth', [True]*len(faces))
            colour = mesh.color_attributes.new('Paint', 'FLOAT_COLOR', 'CORNER')
            colour.data.foreach_set('color', np.array(paint, 'f').ravel())
            for label, data in (('Finish', uv), ('Lamp', uv2)):
                mesh.uv_layers.new(name=label).data.foreach_set('uv', np.array(data, 'f').ravel())
            mesh.normals_split_custom_set(normals)
            mesh.materials.append(material())
            o = bpy.data.objects.new(mesh.name, mesh)
            o.location, o.parent = (at[0]*k, -at[2]*k, at[1]*k), root
            for key, value in self.notes[name].items():
                o[key] = value
            bpy.context.scene.collection.objects.link(o)
        print('%s %s: %d triangles, %d pieces' % (self.glyph, self.name, total, len(self.nodes)))


def material():
    m = bpy.data.materials.get('Rare')
    if not m:
        m = bpy.data.materials.new('Rare')
        m.use_nodes = True
        n = m.node_tree.nodes.new('ShaderNodeVertexColor')
        n.layer_name = 'Paint'
        m.node_tree.links.new(n.outputs[0], m.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
    return m


# ------------------------------------------------------------ parts that the kit does not have

def written(lines, height, x=0., y=0., wide=.2, own=None, **opts):
    """The strokes of a character from points read off a picture of it, with the middle at x, y.
    A line: (points, start, end) with the lengths of the brush points in pixels or None, then its own light."""
    spots = np.concatenate([np.array(line[0], float) for line in lines])
    low, high = spots.min(0), spots.max(0)
    k = (height - 2*wide)/(high - low)[1]
    out = []
    for i, (points, start, end, *light) in enumerate(lines):
        if own is None or i in own:
            q = (np.array(points, float) - (low + high)/2)*k + (x, y)
            out.append(brush(q, wide, tuple(t and t*k for t in (start, end)), light=light[0] if light else 'ink', z=.004*i, res=.8, **opts))
    return out


def border(outline, width, z0, z1, face='obsidian', side='frame', trim='gold', bevel=.03):
    """A frame around an outline (counter-clockwise), mitred at its corners."""
    p = np.array(outline, float)
    rings = []
    for i in range(len(p)):
        d, e = unit(p[i] - p[i-1]), unit(p[(i+1) % len(p)] - p[i])
        n = unit(np.array((-d[1], d[0])) + np.array((-e[1], e[0])))
        q = p[i] + n*width/max(.4, n @ (-d[1], d[0]))
        rings.append([(*p[i], z0), (*p[i], z1), (*q, z1), (*q, z0)])
    return loft(Soup(), rings, [side, face, side, side], bevel, closed=True, edge=['frame', trim, trim, 'frame'], crease=5)


def slab(outline, z0, z1, face='obsidian', side='obsidian', trim='edge', bevel=.04, shrink=1., back=None):
    """An armour plate in the XY plane; `shrink` tapers its back, a list of (z, share) gives it more depth."""
    p, c = np.array(outline, float), np.mean(outline, 0)
    steps = back or [(z0, shrink)]
    rings = [[(*(c + (q - c)*k), z) for q in p] for z, k in steps] + [[(*q, z1) for q in p]]
    return loft(Soup(), rings, side, bevel, cap_fin=face, edge=trim, crease=8)


def bolt(r=.07, fin='edge'):
    return stack([(r, 0), (r, .045), (r*.62, .07)], 6, fin, bevel=0)


def bolts(m, node, spots, z, r=.07, fin='edge', matrix=None):
    for x, y in spots:
        m.put(node, bolt(r, fin), (np.eye(4) if matrix is None else matrix) @ move(x, y, z))


def rod(m, node, points, r, fin='obsidian', edge='edge', sides=8):
    """A tube through 3D points."""
    p, rings = np.array(points, float), []
    for i in range(len(p)):
        t = unit(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])
        n = unit(np.cross(t, (0, 0, 1) if abs(t[2]) < .9 else (1, 0, 0)))
        b, w = np.cross(n, t), r[i] if isinstance(r, (list, tuple)) else r
        rings.append([p[i] + (n*cos(a) + b*sin(a))*w for a in (tau*j/sides for j in range(sides))])
    m.put(node, loft(Soup(), rings, fin, .008, edge=edge, crease=50))


def hose(m, node, a, b, sag, r=.09, n=9):
    """A ribbed cable that hangs between two points."""
    a, b = np.array(a, float), np.array(b, float)
    path = [a*(1 - t) + b*t + np.array(sag)*4*t*(1 - t) for t in np.linspace(0, 1, n)]
    rod(m, node, path, r, 'rubber', 'rubber', 6)
    for p, q in zip(path[1:-1:2], path[2::2]):
        rod(m, node, [p, p + unit(q - p)*r*.8], r*1.25, 'frame', 'edge', 6)


def optic(m, node, at, r, deep=.42, lens='ink', core='arc', frame=np.eye(4)):
    """A round lamp in an armoured barrel, looking along +Z."""
    f = frame @ move(*at)
    m.put(node, stack([(r*1.0, -deep), (r*1.30, -deep*.6), (r*1.30, 0)], 14, 'obsidian', edge='edge', bevel=.02), f)
    m.put(node, ring(r*1.16, r*.36, .10, 18, 'jade', 'gold'), f @ move(0, 0, .05))
    m.put(node, stack([(r*.98, -.02), (r*.90, .06)], 16, lens, bevel=0), f)
    m.put(node, ring(r*.62, r*.10, .02, 16, 'obsidian', 'obsidian'), f @ move(0, 0, .075))
    m.put(node, stack([(r*.40, .05), (r*.22, .12)], 10, core, bevel=0), f)
    for i in range(4):
        a = tau*(i + .5)/4
        m.put(node, bolt(r*.10, 'gold'), f @ move(cos(a)*r*1.17, sin(a)*r*1.17, .10))


def wheel(m, node, at, r, wide):
    """A tyre with lugs on a spoked hub, turning about X."""
    f = move(*at) @ spin(90, 'y')
    h = wide/2
    m.put(node, revolve((0, 0, 0), [(r*.62, -h), (r*.94, -h), (r, -h*.6), (r, h*.6), (r*.94, h), (r*.62, h)], 'rubber', 18, bevel=.02, edge='frame'), f)
    for i in range(10):
        m.put(node, plate([(-.08, -h*.9), (.08, -h*.9), (.08, h*.9), (-.08, h*.9)], 0, .07, 'frame', bevel=0), f @ spin(i*36) @ move(r - .01) @ spin(90, 'y') @ spin(90))
    for e in (-1, 1):
        g = f @ (np.eye(4) if e > 0 else spin(180, 'y'))
        m.put(node, ring(r*.56, r*.16, .05, 18, 'jade', 'gold'), g @ move(0, 0, h*.92))
        m.put(node, stack([(r*.22, 0), (r*.20, h*1.15), (r*.10, h*1.30)], 8, 'obsidian', edge='gold'), g)
        for i in range(5):
            m.put(node, plate([(r*.14, -.06), (r*.55, -.045), (r*.55, .045), (r*.14, .06)], h*.55, h*.85, 'frame', bevel=0), g @ spin(72*i))


def heavy_leg(m, node, x, high, z, cap, k=1.):
    """A short leg with open hydraulics on a foot like a tracked crane's."""
    f = move(x, 0, z)
    m.put(node, drum(.42*k, 1.10*k), f @ move(0, high, 0))
    m.put(node, hull(((0, .24*k, .24*k, -.24*k, 0), (high - .7, .20*k, .20*k, -.20*k, 0)), 'frame', 'frame', trim=None), f @ move(0, high, 0))
    m.put(node, hull(((.30, .40*k, .30*k, .06*k, .10*k), (.75, .56*k, .46*k, .08*k, .14*k), (high - .85, .44*k, .34*k, .04*k, .08*k)), 'jade', 'obsidian', bevel=.035), f @ move(0, high, .12*k))
    for e in (-1, 1):
        piston(m, node, (x + e*.52*k, high - .10, z - .10), (x + e*.60*k, .62, z - .02), .085*k)
    m.put(node, drum(.36*k, 1.30*k), f @ move(0, .70, 0))
    ahead = f @ move(0, .02, .15) @ spin(-90, 'x')          # -Y runs towards the camera, +Z up
    m.put(node, hull(((-1.35*k, .62*k, .22, 0, .02), (-.9*k, .86*k, .26, 0, .02), (1.30*k, .92*k, .26, 0, .02), (1.62*k, .70*k, .20, 0, .02)), 'frame', 'rubber', trim='edge', bevel=.03), ahead)
    m.put(node, hull(((-1.10*k, .44*k, .52*k, .10, .06), (-.55*k, .62*k, .80*k, .10, .08), (.20*k, .66*k, .74*k, .10, .08)), 'obsidian', 'obsidian', trim='gold', bevel=.035), ahead)
    m.put(node, hull(((.16*k, .74*k, .72*k, .12, .10), (.62*k, .84*k, .74*k, .12, .12), (1.22*k, .78*k, .50*k, .12, .08), (1.52*k, .50*k, .28*k, .12, .04)), cap, cap, trim='gold', bevel=.045), ahead)
    for e in (-1, 1):
        bolts(m, node, [(e*.36*k, -.48*k), (e*.36*k, -1.0*k)], .70*k, .07, 'gold', ahead @ spin(-9, 'x'))


# ------------------------------------------------------------ 奶奶

MILK = [([(68, -72), (32, -238), (110, -300)], None, 26), ([(108, -141), (95, -215), (62, -288), (22, -338)], None, 60), ([(14, -141), (118, -141)], None, None),
        ([(124, -99), (250, -99), (221, -191), (267, -191), (262, -306), (240, -335), (198, -335)], None, 34), ([(166, -99), (163, -190), (141, -268), (100, -338)], None, 70)]
OLD_GOLD = dict(
    pale=('FFCB52', .35, .34, .34), shade=('D08E22', .55, .40, .12), gold=('E2A63E', .95, .28), jade=('A46E1C', .92, .40),
    obsidian=('15110E', .55, .30), edge=('6E5430', .90, .34), frame=('2C2620', .80, .48), rubber=('121110', .0, .80),
    red=('A81C12', .35, .34), paper=('F4E8C8', .0, .80, .30), seal=('D8261A', .0, .70, .45), text=('5A2A10', .0, .80), steel=('B9B4A8', 1., .22),
    green=('2F7A3A', .45, .36), ink=('FFC24E', 0., .4, 1.), arc=('FFF0C4', 0., .4, 1.), ember=('FF6A1E', 0., .4, 1.), sun=('FFA22C', 0., .4, .72))


def granny():
    """奶奶: an old siege machine with a towed magazine. The bun is a sensor dome, the shawl is layered armour,
    the purse a coin drum with a bill in its feed slot, the stick a shock lance."""
    m = Form('奶奶', 'Granny', 4.35, .335, OLD_GOLD)
    # ---- the chest: a black frame with a bay behind each character
    c = m.node('Coat', (0, 4.35, 0), True)
    m.put(c, slab([(-4.3, 2.0), (4.3, 2.0), (4.85, 2.8), (4.95, 5.9), (4.2, 7.0), (1.9, 7.5), (-1.9, 7.5), (-4.2, 7.0), (-4.95, 5.9), (-4.85, 2.8)], 0, -.62,
                  'frame', 'obsidian', 'edge', .06, back=[(-3.0, .42), (-2.4, .72), (-1.5, .94)]))
    for e in (-1, 1):
        bay = [(.30, 1.95), (4.25, 1.95), (4.72, 2.55), (4.72, 6.10), (4.20, 6.78), (.30, 6.78)]
        bay = [(e*x, y) for x, y in bay][::e]
        m.put(c, border(bay, .24, -.70, .10, 'obsidian', 'frame', 'gold', .035))
        x0 = e*2.45
        for y in (2.75, 3.75, 4.75, 5.75):       # struts that carry the strokes
            m.put(c, plate([(x0 - 2.05, y - .10), (x0 + 2.05, y - .10), (x0 + 2.05, y + .10), (x0 - 2.05, y + .10)], -.60, -.32, 'frame', bevel=0))
        for x in (-1.35, 1.35):
            m.put(c, plate([(x0 + x - .16, 2.2), (x0 + x + .16, 2.2), (x0 + x + .16, 6.55), (x0 + x - .16, 6.55)], -.62, -.44, 'obsidian', bevel=0))
        for y in (3.25, 5.25):
            m.put(c, ticks(3, .12, (.10, .018), 'ember'), move(x0 + e*1.86, y, -.40))
        bolts(m, c, [(e*x, y) for x, y in ((.42, 2.07), (.42, 6.66), (4.18, 2.10), (4.60, 2.62), (4.60, 6.05), (4.14, 6.66), (4.60, 4.35), (2.4, 2.07), (2.4, 6.66))], .10, .065, 'gold')
        # Skirt armour, three plates that overlap.
        for i in (2, 1, 0):
            f = move(e*(.95 + 1.45*i), 2.02, .10 - .28*i) @ spin(e*(5 + 9*i), 'y') @ spin(-7, 'x')
            m.put(c, hull(((0, .70, .16, -.10, .05), (.55, .78, .20, -.10, .07), (1.05 - .10*i, .42, .10, -.08, .03)), 'jade' if i == 1 else 'obsidian', 'obsidian', trim='gold', bevel=.035), f)
            bolts(m, c, [(-.42, -.18), (.42, -.18)], .19, .055, 'edge', f)
            if i != 1:
                m.put(c, vents(3, .46, .15, 'frame', 'ember'), f @ move(0, -.38, .245))
    # The spine between the two: segments, a seam of light and three red clamps instead of buttons.
    m.put(c, hull(((0, .22, .10, -.6, .04), (4.9, .22, .10, -.6, .04)), 'frame', 'frame', trim=None), move(0, 6.85, 0))
    m.put(c, wire([(0, 6.7, .20), (0, 2.1, .20)], .07, 'ink'))
    for i, y in enumerate((5.80, 4.35, 2.90)):
        m.put(c, drum(.27, .84, 'gold', 12), move(0, y, .08))
        m.put(c, stack([(.22, 0), (.24, .26), (.14, .34)], 8, 'red', edge='gold', bevel=.02), move(0, y, .10))
    # ---- the shawl over the chest: two rows of plates with panel lines, bolts and vents
    for row, (xs, y, z, tilt) in enumerate((((-3.30, -1.98, -.66, .66, 1.98, 3.30), 7.22, .16, -16), ((-2.62, -1.31, 0, 1.31, 2.62), 7.62, .10, -30))):
        for i, x in enumerate(xs):
            f = move(x, y - .045*x*x, z - .035*abs(x)) @ spin(x*4.5, 'y') @ spin(-x*3.5) @ spin(tilt, 'x')
            gold = (i + row) % 2
            m.put(c, hull(((-.10, .60, .12, -.12, .05), (.38, .68, .17, -.12, .07), (.74, .50, .12, -.10, .05), (.96, .12, .05, -.06, .01)), 'jade' if gold else 'obsidian', 'obsidian', trim='gold', bevel=.03), f)
            bolts(m, c, [(-.44, -.06), (.44, -.06)], .13, .055, 'gold' if not gold else 'edge', f)
            if gold:
                m.put(c, wire([(-.34, -.42, .20), (0, -.60, .235), (.34, -.42, .20)], .035, 'obsidian'), f)
            else:
                m.put(c, vents(2, .40, .14, 'frame', 'ember'), f @ move(0, -.22, .20))
    # Reactor housing and two chimneys on the back.
    for e in (-1, 1):
        rod(m, c, [(e*2.5, 6.9, -1.9), (e*2.7, 8.3, -2.1), (e*3.1, 9.3, -2.35)], [.42, .38, .36], 'obsidian', 'edge', 10)
        for t in (.25, .75):
            q = np.array((e*2.7, 8.3, -2.1))*(1 - t) + np.array((e*3.1, 9.3, -2.35))*t
            m.put(c, ring(.40, .16, .16, 14, 'jade', 'gold'), kit_along(q, (e*.4, 1, -.25)))
        m.put(c, nozzle(.44, .55), kit_along((e*3.1, 9.25, -2.34), (e*.4, 1, -.25)) @ spin(-90, 'x'))
        m.put(c, stack([(.26, 0), (.22, .06)], 10, 'ember', bevel=0), kit_along((e*3.22, 9.52, -2.42), (e*.4, 1, -.25)))
        hose(m, c, (e*1.3, 7.2, -.9), (e*3.9, 6.9, -1.0), (0, .7, -.1), .12)
    for i in range(2):
        for row in written(MILK, 4.66, (-2.44, 2.44)[i], 4.37, .30, slot=.085, deep=.30):
            m.put(c, row, move(0, 0, .02))
    # ---- the shoulders: four broad plates each, like the shawl drawn over the arms
    for name, e in (('ShawlL', -1), ('ShawlR', 1)):
        s = m.node(name, (e*4.5, 6.9, -.5), True)
        for i in reversed(range(4)):
            a = (4.35 + .72*i, 7.45 - .46*i - .16*i*i)
            b = (a[0] + 1.02, a[1] - .62 - .26*i)
            f = bone((e*a[0], a[1], -.55), (e*b[0], b[1], -.50), (0, .55, 1))
            gold = i % 2
            n = dist(a, b)
            m.put(s, hull(((-.10, 1.30 - .06*i, .34, -.40, .10), (n*.55, 1.42 - .08*i, .44, -.50, .14), (n + .12, 1.18 - .10*i, .30, -.34, .08)), 'jade' if gold else 'obsidian', 'obsidian', trim='gold', bevel=.045), f)
            bolts(m, s, [(q, -n - .02) for q in (-.42, 0, .42)], .44, .07, 'edge' if gold else 'gold', f)
            if i == 0:
                for q in (-1, 1):
                    m.put(s, wire([(q*.30, -n*.30, .53), (q*.30, -n*.82, .50)], .05, 'ink'), f)
            elif i == 2:
                m.put(s, vents(3, .62, .17, 'frame', 'ember'), f @ move(0, -n*.22, .52))
        for q in range(4):              # tubes for a fringe
            f = move(e*(6.55 + .12*q), 5.02 - .02*q, .42 - .52*q)
            m.put(s, stack([(.13, 0), (.15, .30), (.10, .42)], 8, 'jade' if q % 2 else 'obsidian', edge='gold', bevel=.015), f @ spin(90, 'x'))
    # ---- the head: a low helmet with two lamps, the sensor dome and its pins behind
    h = m.node('Head', (0, 7.55, -.10), True)
    m.put(h, stack([(.62, 0), (.52, .25), (.56, .45)], 12, 'frame', edge='edge'), move(0, 7.35, -.15) @ spin(-90, 'x'))
    m.put(h, hull(((0, .62, .52, -.90, .10), (.34, 1.02, .84, -1.15, .16), (.95, 1.10, .82, -1.10, .10), (1.42, .72, .70, -.70, .08)), 'obsidian', 'obsidian', trim='gold', bevel=.045), move(0, 9.22, -.10))
    m.put(h, plate([(-.98, 8.34), (.98, 8.34), (1.02, 8.78), (-1.02, 8.78)], .55, .74, 'frame', edge='edge', bevel=.04))
    for e in (-1, 1):
        optic(m, h, (e*.50, 8.52, .92), .34, lens='sun')
        # A brow that comes down towards the middle, and a cheek guard.
        m.put(h, slab([(e*x, y) for x, y in ((.02, 8.66), (.98, 8.88), (1.16, 9.22), (.08, 9.10))][::e], .62, 1.30, 'jade', 'obsidian', 'gold', .035, .92))
        m.put(h, slab([(e*x, y) for x, y in ((.62, 7.72), (1.08, 7.94), (1.16, 8.52), (.96, 8.60), (.72, 8.12))][::e], .30, .86, 'jade', 'obsidian', 'gold', .035, .92))
        m.put(h, drum(.36, .34, 'gold', 12), move(e*1.18, 8.55, -.25))
        m.put(h, stack([(.12, 0), (.10, .05)], 8, 'ember', bevel=0), move(e*1.37, 8.55, -.25) @ spin(e*90, 'y'))
        piston(m, h, (e*.62, 7.45, .10), (e*.80, 8.05, .20), .06)
    m.put(h, plate([(-.46, 7.74), (.46, 7.74), (.60, 8.14), (-.60, 8.14)], .30, .72, 'obsidian', edge='gold', bevel=.04))
    m.put(h, vents(3, .66, .13, 'steel', 'ink'), move(0, 8.10, .73))
    dome = move(0, 9.12, -.62) @ spin(-90, 'x') @ spin(9, 'x')
    m.put(h, stack([(.92, -.10), (.96, .10), (.92, .22)], 16, 'obsidian', edge='gold', bevel=.03), dome)
    m.put(h, stack([(.80, .20), (.80, .30)], 16, 'ink', bevel=0), dome)
    for i in range(8):                  # its shell is eight plates with gaps between them
        lat = [(.88, .28), (.84, .62), (.62, .95), (.28, 1.13)]
        rings = [[(r*cos(a), r*sin(a), z) for a in (tau*(i + .07)/8, tau*(i + .93)/8)] + [(r*.8*cos(a), r*.8*sin(a), z*.92) for a in (tau*(i + .93)/8, tau*(i + .07)/8)] for r, z in lat]
        m.put(h, loft(Soup(), rings, ['steel' if i % 2 else 'jade', 'frame', 'frame', 'frame'], .02, edge='edge', crease=30), dome)
    m.put(h, stack([(.30, 1.05), (.32, 1.18), (.16, 1.30)], 10, 'red', edge='gold', bevel=.02), dome)
    for a, b, tip in (((1.55, 9.42, -.55), (-1.75, 10.55, -.75), 'ember'), ((-1.30, 9.38, -.50), (1.45, 10.95, -.85), 'red')):       # the pins are antennas
        rod(m, h, [a, np.array(a)*.5 + np.array(b)*.5, b], [.045, .055, .028], 'gold', 'gold', 6)
        w = unit(np.subtract(b, a))
        for t in (.70, .78, .86):
            q = np.array(a)*(1 - t) + np.array(b)*t
            rod(m, h, [q - w*.02, q + w*.03], .10, 'steel', 'edge', 8)
        m.put(h, stack([(.05, -.14), (.13, -.04), (.13, .06), (.05, .15)], 8, tip, bevel=0), kit_along(a, -w))
    # ---- right arm with the shock lance
    a = m.node('Cane', (4.9, 6.35, -.55), True)
    shoulder, elbow, wrist = (4.95, 6.35, -.55), (6.35, 4.85, -.45), (7.00, 3.95, .85)
    upper_arm(m, a, shoulder, elbow, 1.30)
    forearm(m, a, elbow, wrist, 1.25, light='ink')
    grip = hand(m, a, wrist, unit((.05, -.35, 1)), 1.45)
    x, z = grip[0] + .02, grip[2] + .06
    rod(m, a, [(x, 5.0, z), (x, 1.55, z)], .17, 'obsidian', 'edge', 10)
    for y, r, fin in ((4.95, .26, 'jade'), (4.30, .23, 'obsidian'), (2.62, .24, 'jade'), (1.62, .28, 'obsidian')):
        m.put(a, ring(r, .16, .12, 12, fin, 'gold'), move(x, y, z) @ spin(-90, 'x'))
    rod(m, a, [(x, 1.6, z), (x, .22, z)], .10, 'steel', 'edge', 10)
    for i in range(5):                  # its spring
        m.put(a, ring(.20, .07, .06, 12, 'red', 'red'), move(x, 1.36 - .22*i, z) @ spin(-90, 'x') @ spin(8, 'x'))
    m.put(a, stack([(.22, 0), (.36, .12), (.36, .24), (.20, .34)], 10, 'obsidian', edge='gold', bevel=.02), move(x, 0, z) @ spin(-90, 'x'))
    crook = move(x - .62, 5.42, z)      # the crook is an open ring with a charge in it
    m.put(a, ring(.66, .34, .26, 26, 'obsidian', 'gold', -.55, 4.15), crook @ move(0, 0, .10))
    m.put(a, revolve((0, 0, 0), [(.50, .10), (.56, .16), (.62, .10)], 'ink', 26, -.35, 3.75, 0), crook @ move(0, 0, .14))
    m.put(a, stack([(.02, -.42), (.15, 0), (.02, .16)], 6, 'arc', bevel=0), crook @ move(.66*cos(3.62), .66*sin(3.62), .02) @ spin(90, 'x'))
    # ---- the coin drum on the right hip
    p = m.node('Purse', (4.9, 2.75, .30), True)
    f = move(5.45, 1.62, .95) @ spin(-6, 'y')
    m.put(p, slab([(-.22, .55), (.22, .55), (.30, 1.35), (-.30, 1.35)], -.62, -.30, 'frame', 'frame', 'gold'), f)
    m.put(p, stack([(.92, -.55), (1.04, -.42), (1.04, .30), (.92, .42)], 18, 'obsidian', edge='edge', bevel=.03), f)
    for z in (-.36, -.06, .24):
        m.put(p, revolve((0, 0, 0), [(1.02, z - .07), (1.10, z - .05), (1.10, z + .05), (1.02, z + .07)], 'jade', 18, edge='gold'), f)
    m.put(p, ring(.80, .20, .10, 18, 'jade', 'gold'), f @ move(0, 0, .46))
    m.put(p, stack([(.62, .38), (.66, .46), (.60, .52)], 16, 'gold', edge='gold', bevel=.02), f)
    m.put(p, border([(-.30, -.30), (.30, -.30), (.30, .30), (-.30, .30)], .08, .46, .60, 'gold', 'gold', 'gold', .015), f)
    m.put(p, plate([(-.20, -.20), (.20, -.20), (.20, .20), (-.20, .20)], .50, .54, 'ink', bevel=0), f)
    bolts(m, p, [(cos(a)*.80, sin(a)*.80) for a in (tau*(i + .5)/8 for i in range(8))], .51, .05, 'edge', f)
    m.put(p, slab([(-.62, .86), (.62, .86), (.54, 1.30), (-.54, 1.30)], -.42, .30, 'jade', 'obsidian', 'gold', .04), f)       # the feed slot
    bill = f @ move(.02, 1.22, -.04) @ spin(-8) @ spin(-6, 'x')
    m.put(p, plate([(-.44, 0), (.44, 0), (.44, 1.02), (.30, .95), (.15, 1.05), (0, .96), (-.15, 1.05), (-.30, .95), (-.44, 1.02)][:3] + [(-.44, 1.02)], -.02, .02, 'paper', bevel=0), bill)
    for i in range(4):
        m.put(p, plate([(-.34, .78 - .14*i), (.02 + .05*(i % 2), .78 - .14*i), (.02 + .05*(i % 2), .82 - .14*i), (-.34, .82 - .14*i)], .02, .03, 'text', bevel=0), bill)
    m.put(p, border([(.08, .30), (.38, .30), (.38, .62), (.08, .62)], .05, .015, .035, 'seal', 'seal', 'seal', 0), bill)
    m.put(p, plate([(.17, .39), (.29, .39), (.29, .53), (.17, .53)], .015, .035, 'seal', bevel=0), bill)
    for i in range(6):                  # a belt of coins runs up behind the chest
        t = i/5
        q = np.array((6.05 - .75*t, 2.55 + 1.6*t, .45 - 1.15*t))
        m.put(p, stack([(.24, -.05), (.27, 0), (.24, .05)], 12, 'gold', edge='gold', bevel=.01), move(*q) @ spin(20 + 14*i, 'y') @ spin(12*i, 'x'))
    # ---- the left arm and the tow bar
    a = m.node('Pull', (-4.9, 6.35, -.55), True)
    shoulder, elbow, wrist = (-4.95, 6.35, -.55), (-5.80, 4.60, -.65), (-6.20, 3.75, .55)
    upper_arm(m, a, shoulder, elbow, 1.30)
    forearm(m, a, elbow, wrist, 1.25, light='ink')
    grip = hand(m, a, wrist, unit((-.05, -.45, 1)), 1.45)
    # ---- the towed magazine: shells in the top, exhausts at the side, two big wheels
    t = m.node('Trolley', (-6.55, .66, -.45))
    f = move(-6.55, .62, -.30)
    rod(m, t, [(-6.95, 3.02, .72), (-5.95, 3.02, .72)], .10, 'steel', 'edge', 8)
    for e in (-1, 1):
        piston(m, t, (-6.45 + e*.42, 1.0, -1.05), (-6.45 + e*.42, 3.02, .70), .085)
    body = [(-.86, .10), (.86, .10), (1.0, .34), (1.0, 2.0), (.80, 2.26), (-.80, 2.26), (-1.0, 2.0), (-1.0, .34)]
    m.put(t, slab(body, -1.0, .42, 'obsidian', 'obsidian', 'gold', .05, back=[(-1.05, .86), (-.9, 1.), (-.2, 1.)]), f)
    m.put(t, border([(-.80, .36), (.80, .36), (.80, 1.92), (-.80, 1.92)], .12, .38, .52, 'jade', 'jade', 'gold', .02), f)
    for i in range(2):                  # four red panels are left of the chequered cloth
        for j in range(2):
            x, y = -.36 + .72*i, .78 + .72*j
            m.put(t, plate([(x - .28, y - .28), (x + .28, y - .28), (x + .28, y + .28), (x - .28, y + .28)], .36, .47, 'red' if (i + j) % 2 else 'obsidian', edge='edge', bevel=.03), f)
            bolts(m, t, [(x + a, y + b) for a in (-.2, .2) for b in (-.2, .2)], .47, .035, 'edge', f)
    m.put(t, vents(6, .7, .22, 'frame', 'ember'), f @ move(1.01, 1.75, -.35) @ spin(90, 'y'))
    for x, z, r, long in ((-.50, -.10, .24, .85), (.06, -.10, .24, 1.10), (.60, -.10, .24, .80), (-.22, -.62, .24, 1.25), (.34, -.62, .24, 1.0)):       # shells
        g = f @ move(x, 2.20, z) @ spin(-90, 'x') @ spin(8, 'y')
        m.put(t, stack([(r*1.18, -.05), (r*1.24, .16), (r*1.10, .22)], 10, 'obsidian', edge='gold', bevel=.02), g)
        m.put(t, stack([(r, 0), (r, long*.55), (r*.96, long*.62)], 10, 'steel', edge='edge', bevel=.01), g)
        m.put(t, stack([(r*.98, long*.60), (r*.80, long*.85), (r*.36, long*1.15), (.02, long*1.30)], 10, 'green', edge='green', bevel=.01), g)
        m.put(t, revolve((0, 0, 0), [(r*.98, long*.40), (r*1.05, long*.42), (r*1.05, long*.48), (r*.98, long*.50)], 'gold', 10, bevel=0), g)
    for z in (-.55, -1.05):             # exhausts
        rod(m, t, [(-7.62, 1.0, z), (-7.86, 1.35, z), (-7.86, 2.9, z), (-8.02, 3.25, z)], [.13, .15, .15, .17], 'steel', 'edge', 8)
        m.put(t, ring(.20, .10, .30, 10, 'obsidian', 'gold'), move(-7.86, 2.2, z) @ spin(-90, 'x'))
        rod(m, t, [(-8.00, 3.22, z), (-8.03, 3.28, z)], .12, 'ember', 'ember', 8)
    for name, x in (('WheelL', -7.62), ('WheelR', -5.48)):
        w = m.node(name, (x, .66, -.95), on='Trolley')
        wheel(m, w, (x, .66, -.95), .66, .40)
    # ---- two heavy legs in red caps
    for name, e in (('FootL', -1), ('FootR', 1)):
        g = m.node(name, (e*1.95, 2.55, -.70))
        heavy_leg(m, g, e*1.95, 2.45, -.70, 'red')
    return m


def kit_along(at, d):
    """Frame at a point whose +Z axis is d."""
    d = unit(d)
    x = unit(np.cross((0, 0, 1) if abs(d[2]) < .9 else (0, 1, 0), d))
    m = np.eye(4)
    m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = x, np.cross(d, x), d, at
    return m


FORMS = [granny]


def forge(forms, path):
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    path = Path(args[0]) if args else Path(__file__).resolve().parents[2]/path
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for make in forms:
        make().write()
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=True, export_normals=True, export_tangents=False,
                              export_vertex_color='ACTIVE', export_extras=True, export_materials='EXPORT', export_animations=False)
    print(path, round(path.stat().st_size/1024), 'KB')


if __name__ == '__main__':
    forge(FORMS, 'game/specials/rare.glb')
