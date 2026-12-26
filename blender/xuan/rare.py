"""The five that come once a game: 奶奶, 熙 with 区 inside it, 雨 with 鸡 inside it.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/rare.py -- [output.glb]

Built with the part kit of the player's machines (kit.py), but without its baked textures: the finish of a face
is written into its vertices, with the shadow of its surroundings. Every form is a node with one mesh per
piece that moves; game/specials/rare_rig.gd moves them by name. Drawn in the units of kit.py (a character is about
4.6 high) and scaled to metres on export. y is the height above the board, +Z looks at the camera.
A piece with the extra `lean` hangs on the plate with the character, which tilts towards the camera;
`on` names the piece that carries it, `copies` says how often the game sets it. `turn` is how far a piece
can turn away from the camera, in degrees: faces that no camera can see then are left out (360: keep all).
Vertex data, read by game/specials/rare.gdshader: colour = paint with its shadow, UV = (metallic, glow),
UV2 = (number of the lamp from 1, 0 for what always shines, 11 and more for a crack that shines when
lamp n - 10 is out; roughness).
The alpha of the colour is 1 on metal; on cloth and wool it is less, down to .2 at the loose end of a strand.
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


def drum(radius, length, rim='gold', sides=12):
    h, s = length/2, Soup()
    s.join(stack([(radius*.86, -h*.62), (radius*.86, h*.62)], sides, 'frame', bevel=0),
           *[stack([(radius, e*h*.62), (radius, e*h*.94), (radius*.80, e*h)], sides, 'obsidian', bevel=0) for e in (1, -1)],
           *[stack([(radius*.46, e*h*.95), (radius*.34, e*h*1.14)], 8, rim, bevel=0) for e in (1, -1)])
    turn = spin(90, 'y')[:3, :3]
    return s.bend(lambda p: turn @ p)


def loft(soup, rings, fins, bevel=.012, *args, **opts):
    """Without the finest chamfers: in the game they are less than half a pixel wide."""
    return FINE(soup, rings, fins, bevel if bevel >= .02 else 0, *args, **opts)


FINE = kit.loft
kit.stack, kit.ring, kit.drum, kit.loft = stack, ring, drum, loft       # lighter than those of the kit


class Form(Machine):
    """finish: name -> (colour, metallic, roughness, glow, lamp)."""

    def __init__(self, glyph, name, pivot, scale, finish):
        super().__init__()
        self.glyph, self.name, self.pivot, self.scale, self.finish = glyph, name, pivot, scale, finish
        self.notes = {}
        self.cloth = False      # What is not metal is cloth, and gets COLOR.a = .99.

    def node(self, name, at, lean=False, on=None, **notes):
        self.joint(name, at)
        self.notes[name] = {'lean': int(lean), **({'on': on} if on else {}), **notes}
        return name

    def write(self):
        k = self.scale
        root = bpy.data.objects.new(self.name, None)
        root['pivot'], root['glyph'] = self.pivot*k, self.glyph
        bpy.context.scene.collection.objects.link(root)
        when = {name: notes.get('when', '') for name, notes in self.notes.items()}
        trees = {}

        def around(stage):
            """Everything that is there in one stage: pieces of different stages must not shade each other."""
            verts, polys = [], []
            for name, pieces in self.nodes.items():
                for piece in pieces if not when.get(name) or stage in when[name] else ():
                    base = len(verts)
                    verts += [Vector(v) for v in piece.verts]
                    polys += [[base + j for j in f] for f in piece.soup.faces]
            polys.append(range(len(verts), len(verts) + 4))
            verts += [Vector(v) for v in ((-14, 0, -14), (-14, 0, 14), (14, 0, 14), (14, 0, -14))]
            return BVHTree.FromPolygons(verts, [list(f) for f in polys])

        rng = np.random.default_rng(7)
        z, a = rng.random(32), rng.random(32)*tau
        dome = np.stack([np.sqrt(z)*np.cos(a), np.sqrt(z)*np.sin(a), np.sqrt(1 - z)], 1)
        far, total, drawn = 1.5, 0, 0

        def open_(p, n):
            x = unit(np.cross(n, (0, 1, 0) if abs(n[1]) < .9 else (1, 0, 0)))
            way = dome @ np.stack([x, np.cross(n, x), n])
            hits = [trees[stage].ray_cast(Vector(p + n*.02), Vector(w), far)[3] for w in way]
            return np.mean([1. if h is None else min(1., h/far)**.7 for h in hits])

        def views(turn):
            """Where the lens can be, seen from a piece that turns by so many degrees to each side."""
            side = np.radians(np.linspace(-turn, turn, 5 if turn < 90 else 9))
            return np.array([(sin(a)*cos(b), sin(b), cos(a)*cos(b)) for a in side for b in np.radians((-22, 5, 32, 62))])

        def unseen(face, n, own, look):
            """No lens can see it: it looks away from all of them or lies behind other parts of the same piece."""
            ways = look[look @ n > -.04]
            middle = np.mean(face, 0)
            for p in (middle, *(np.array(face)*.86 + middle*.14)):
                for w in ways:
                    if own.ray_cast(Vector(p + n*.012 + w*.012), Vector(w))[0] is None:
                        return False
            return True

        for name, pieces in self.nodes.items():
            turn = self.notes[name].pop('turn', 50)
            stage = (when.get(name) or '4')[0]
            if stage not in trees:
                trees[stage] = around(stage)
            look, own = views(turn), None
            if turn < 360:
                own = BVHTree.FromPolygons([Vector(v) for q in pieces for v in q.verts], [[o + j for j in f] for q, o in zip(pieces, np.cumsum([0] + [len(q.verts) for q in pieces])) for f in q.soup.faces])
            at, before = np.array(self.joints[name][0]), total
            spots, faces, normals, paint, uv, uv2, known = [], [], [], [], [], [], {}
            for piece in pieces:
                s = piece.soup
                for i, f in enumerate(s.faces):
                    tint, metal, rough, glow, lamp = (*self.finish[s.finish[i]], 0, 0)[:5]
                    tint = srgb(tint)
                    corners = list(zip(f, piece.normals[i]))[::-1 if piece.flip else 1]
                    middle = np.mean([piece.verts[j] for j in f], 0)
                    drawn += len(f) - 2
                    if own and unseen([piece.verts[j] for j in f], unit(np.mean(piece.normals[i], 0)), own, look):
                        continue
                    faces.append(range(len(spots), len(spots) + len(f)))
                    total += len(f) - 2
                    soft = getattr(s, 'soft', None)     # wool: lighter towards the end, which sways
                    for c, (j, n) in enumerate(corners):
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
                        end, loose = soft[i][c] if soft else (0., 0.)
                        colour = tint
                        if soft:
                            low, high = (np.array(srgb(self.finish[x][0])) for x in ('root', 'tip'))
                            colour = low + (tint - low)*min(1., end/.48) if end < .5 else tint + (high - tint)*(end - .5)/.5
                            light = (.42 + .58*light)*(.70 + .30*min(1., max(0., p[1] - .4)/1.9))    # deeper towards the ground
                        paint.append((*(colour*light), 1. - .8*loose if not (soft or self.cloth and metal == 0 and glow <= .5) else min(.99, 1. - .8*loose)))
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
        print('%s %s: %d triangles, %d pieces, %d hidden triangles left out' % (self.glyph, self.name, total, len(self.nodes), drawn - total))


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

def kit_along(at, d):
    """Frame at a point whose +Z axis is d."""
    d = unit(d)
    x = unit(np.cross((0, 0, 1) if abs(d[2]) < .9 else (0, 1, 0), d))
    m = np.eye(4)
    m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = x, np.cross(d, x), d, at
    return m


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
            out.append(brush(q, wide, tuple(t and t*k for t in (start, end)), light=light[0] if light else 'ink', z=.004*i, res=.4, **{**opts, **({'slot': .10} if light else {})}))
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
    return stack([(r, 0), (r*.72, .065)], 6, fin, bevel=0)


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


def hose(m, node, a, b, sag, r=.09, n=7):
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
    m.put(node, revolve((0, 0, 0), [(r*.62, -h), (r*.94, -h), (r, -h*.6), (r, h*.6), (r*.94, h), (r*.62, h)], 'rubber', 14, bevel=.02, edge='frame'), f)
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
    pale=('FFCB52', .35, .34, .34), shade=('D08E22', .55, .40, .12), gold=('F0B348', .95, .28, .20), jade=('B47A20', .92, .38, .05),
    obsidian=('15110E', .55, .30), edge=('8A6A3A', .90, .32, .10), frame=('2C2620', .80, .48), rubber=('121110', .0, .80),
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
            m.put(s, wire([(-1.02, -.02, .40), (-.62, -.04, .55), (.62, -.04, .55), (1.02, -.02, .40)], .045, 'sun'), f)     # light along its upper edge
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
    h = m.node('Head', (0, 7.55, -.10), True, turn=80)
    m.put(h, stack([(.62, 0), (.52, .25), (.56, .45)], 12, 'frame', edge='edge'), move(0, 7.35, -.15) @ spin(-90, 'x'))
    m.put(h, hull(((0, .62, .52, -.90, .10), (.34, 1.02, .84, -1.15, .16), (.95, 1.10, .82, -1.10, .10), (1.42, .72, .70, -.70, .08)), 'obsidian', 'obsidian', trim='gold', bevel=.045), move(0, 9.22, -.10))
    m.put(h, plate([(-.98, 8.34), (.98, 8.34), (1.02, 8.78), (-1.02, 8.78)], .55, .74, 'frame', edge='edge', bevel=.04))
    for e in (-1, 1):
        optic(m, h, (e*.50, 8.52, .92), .34, lens='sun')
        # A brow that comes down towards the middle, and a cheek guard.
        m.put(h, slab([(e*x, y) for x, y in ((.02, 8.66), (.98, 8.88), (1.16, 9.22), (.08, 9.10))][::e], .62, 1.30, 'jade', 'obsidian', 'gold', .035, .92))
        m.put(h, slab([(e*x, y) for x, y in ((.62, 7.72), (1.08, 7.94), (1.16, 8.52), (.96, 8.60), (.72, 8.12))][::e], .30, .86, 'jade', 'obsidian', 'gold', .035, .92))
        m.put(h, wire([(e*.10, 9.14, 1.24), (e*1.14, 9.27, 1.16)], .05, 'sun'))
        m.put(h, wire([(e*1.05, 9.05, .42), (e*1.16, 8.35, .50), (e*.98, 7.85, .62)], .045, 'sun'))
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
        m.put(a, ring(.20, .08, .06, 8, 'red', 'red'), move(x, 1.36 - .22*i, z) @ spin(-90, 'x') @ spin(8, 'x'))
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
    t = m.node('Trolley', (-6.55, .66, -.45), turn=100)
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
        w = m.node(name, (x, .66, -.95), on='Trolley', turn=360)
        wheel(m, w, (x, .66, -.95), .66, .40)
    # ---- two heavy legs in red caps
    for name, e in (('FootL', -1), ('FootR', 1)):
        g = m.node(name, (e*1.95, 2.55, -.70), turn=100)
        heavy_leg(m, g, e*1.95, 2.45, -.70, 'red')
    return m


# ------------------------------------------------------------ 熙 and 区

GLORY = [([(336, -86), (336, -262)], None, None), ([(328, -96), (454, -96)], None, None), ([(328, -253), (455, -253)], None, None),
         ([(401, -96), (401, -146)], None, None), ([(431, -144), (371, -144), (371, -201), (431, -201), (431, -136)], None, None), ([(401, -201), (401, -253)], None, None),
         ([(468, -96), (559, -96), (559, -168), (478, -168)], None, None), ([(478, -86), (478, -226), (494, -252), (557, -252), (573, -238), (575, -200)], None, 26),
         ([(364, -279), (322, -346)], None, 40, 'lamp1'), ([(406, -283), (424, -350)], None, 40, 'lamp2'),
         ([(471, -281), (492, -350)], None, 40, 'lamp3'), ([(532, -277), (578, -346)], None, 40, 'lamp4')]
CRIMSON = dict(
    pale=('FF5C9E', .30, .32, .34), shade=('B81E62', .50, .38, .12), gold=('E0A846', .95, .28, .14), jade=('9A0F46', .55, .26, .03),
    obsidian=('150C12', .55, .28), edge=('74465A', .90, .32, .05), frame=('2A2026', .80, .46), rubber=('120E11', .0, .80), red=('C8184E', .4, .28),
    steel=('BDB2B8', 1., .22), ink=('FFB4D2', 0., .4, 1.), arc=('FFF0E0', 0., .4, 1.), ember=('FF5A8C', 0., .4, .9), sun=('FFA24A', 0., .4, .8), fire=('FF4A0C', 0., .4, .85),
    lamp1=('FFA23A', 0., .4, 1., 1), lamp2=('FFA23A', 0., .4, 1., 2), lamp3=('FFA23A', 0., .4, 1., 3), lamp4=('FFA23A', 0., .4, 1., 4))


def visor(m, node, at, k, proud, band='jade'):
    """The helmet of 熙 and, without its crest, of 区: a slit of light and two blades like a moustache."""
    f = move(*at) @ spin(-13 if proud else 8, 'x')
    grown = np.diag((k, k, k, 1.))
    put = lambda soup, g=np.eye(4): m.put(node, soup, f @ grown @ g)
    put(hull(((0, .40, .44, -.70, .06), (.35, .80, .72, -.98, .14), (1.0, .84, .70, -.92, .12), (1.55, .46, .58, -.50, .10)), 'obsidian', 'obsidian', trim='gold', bevel=.04), move(0, 1.55, 0))
    put(plate([(-.74, .70), (.74, .70), (.80, .98), (-.80, .98)], .40, .80, 'frame', edge='edge', bevel=.03))
    put(wire([(-.62, .85, .815), (0, .80, .88), (.62, .85, .815)], .10, 'ink'))
    put(stack([(.13, 0), (.09, .10)], 8, 'arc', bevel=0), move(0, .82, .86))
    for e in (-1, 1):
        put(slab([(e*x, y) for x, y in ((.02, .92), (.80, 1.06), (.90, 1.34), (.05, 1.24))][::e], .40, 1.02, band, 'obsidian', 'gold', .03, .9))
        put(slab([(e*x, y) for x, y in ((.10, .10), (.52, .22), (.86, .74), (.12, .70))][::e], .30, .86, band, 'obsidian', 'gold', .03, .9))
        up = .62 if proud else -.70
        path = lambda t, e=e: (e*(.14 + 1.05*t), .42 - .30*sin(t*pi)*(1 if proud else .1) + up*t*t, .92 - .40*t)
        put(leaf(path, prof((0, .07), (.35, .16), (1, .01)), prof((0, .06), (1, .02)), (0, 1, .2), ('gold', 'gold', 'frame', 'frame'), stations=8, seam=0, bevel=.01))
        put(drum(.30, .26, 'gold', 12), move(e*.86, .75, -.20))
    put(vents(2, .40, .13, 'steel'), move(0, .24, .74))


def herald():
    """熙: a parade machine. It opens a fan of blades like a peacock, lights four jets, turns a spotlight on itself,
    and then very little happens. The chest is two doors with a seam between the halves of the character: it bursts there."""
    m = Form('熙', 'Herald', 3.70, .42, CRIMSON)
    for e, name, own in ((-1, 'HalfL', (0, 1, 2, 3, 4, 5, 8, 9)), (1, 'HalfR', (6, 7, 10, 11))):
        c = m.node(name, (e*1.45, 3.7, -.5), True)
        half = lambda o: [(e*x, y) for x, y in o][::e]
        m.put(c, slab(half([(.04, .95), (1.9, .95), (2.42, 1.55), (3.02, 4.5), (3.05, 5.4), (2.5, 6.25), (1.2, 6.75), (.04, 6.8)]), 0, -.62, 'frame', 'obsidian', 'edge', .05, back=[(-2.7, .45), (-2.1, .75), (-1.3, .95)]))
        m.put(c, border(half([(.05, .95), (1.92, .95), (2.45, 1.52), (3.02, 4.5), (3.02, 5.42), (2.45, 6.32), (.05, 6.32)]), .20, -.70, .10, 'jade', 'frame', 'gold', .035))
        for y in (3.1, 4.4, 5.4):
            m.put(c, plate([(e*1.45 - 1.3, y - .09), (e*1.45 + 1.3, y - .09), (e*1.45 + 1.3, y + .09), (e*1.45 - 1.3, y + .09)], -.60, -.34, 'frame', bevel=0))
        bolts(m, c, half([(.15, 1.05), (.15, 6.22), (1.86, 1.06), (2.36, 1.60), (2.92, 5.36), (2.40, 6.20), (2.92, 4.5), (2.64, 3.0)]), .10, .06, 'gold')
        m.put(c, wire([(e*.02, 6.6, .06), (e*.02, 1.0, .06)], .035, 'ink'))
        # Lapels, a collar that is far too high, and the tails of the coat.
        for i in range(3):
            f = move(e*(.62 + .85*i), 6.85 - .16*i*i, .12 - .16*i) @ spin(e*(6 + 14*i), 'y') @ spin(-e*(6 + 9*i)) @ spin(-18, 'x')
            m.put(c, hull(((-.12, .40, .12, -.12, .05), (.30, .46, .17, -.12, .07), (.62, .30, .10, -.10, .03)), 'obsidian' if i == 1 else 'jade', 'obsidian', trim='gold', bevel=.03), f)
            bolts(m, c, [(-.26, 0), (.26, 0)], .14, .05, 'gold', f)
            a, b = np.array((e*(1.0 + .85*i), 1.55, -1.3 - .25*i)), np.array((e*(1.55 + 1.05*i), .42, -2.1 - .15*i))
            m.put(c, hull(((0, .52, .12, -.10, .06), (.8, .60, .14, -.10, .08), (1.35, .30, .07, -.06, .02)), 'jade', 'obsidian', trim='gold', bevel=.03), bone(a, b, (e*.4, .3, 1)))
        m.put(c, slab(half([(.75, 6.55), (1.65, 6.35), (2.35, 7.75), (2.15, 8.35), (1.20, 7.45)]), -.95, -.72, 'jade', 'obsidian', 'gold', .035))
        m.put(c, wire([(e*1.25, 6.9, -.70), (e*2.1, 8.0, -.70)], .05, 'ink'))
        for row in written(GLORY, 4.75, -.16, 3.66, .205, own, slot=.055, deep=.26):
            m.put(c, row, move(0, 0, .03))
        for (x, y) in ((-2.02, 1.02), (-.74, .98)) if e < 0 else ((.42, .98), (1.74, 1.02)):        # a jet under each dot
            m.put(c, nozzle(.30, .42), move(x, y, -.30))
    f = m.node('Flame', (0, .60, -.30), True, copies=4)
    m.put(f, jet(.25, 1.15, 'fire'), move(0, .60, -.30))
    m.put(f, jet(.13, .75, 'arc'), move(0, .60, -.27))
    # ---- arms: a fist on the hip, and a marshal's staff
    for name, e, elbow, wrist, way in (('ArmL', -1, (-4.95, 4.75, -.95), (-3.60, 3.35, .15), (.75, -.5, .3)), ('ArmR', 1, (4.55, 4.55, -.40), (4.80, 3.95, .95), (.05, -.10, 1))):
        a = m.node(name, (e*3.05, 6.0, -.70), True)
        shoulder = (e*3.15, 6.0, -.70)
        upper_arm(m, a, shoulder, elbow, 1.20)
        forearm(m, a, elbow, wrist, 1.15)
        grip = hand(m, a, wrist, unit(way), 1.30)
        kit.pauldron(m, a, (e*2.55, 6.55, -.65), (e*4.75, 5.95, -.55), 1.65)
        for i in range(6):                  # an epaulette with a fringe of tubes
            m.put(a, stack([(.11, 0), (.13, .30), (.09, .44)], 8, 'gold' if i % 2 else 'obsidian', edge='gold', bevel=.012), move(e*(4.05 + .13*i), 5.42 - .03*i, .42 - .34*i) @ spin(90, 'x'))
    x, y, z = grip
    rod(m, a, [(x, 2.3, z), (x, 6.3, z)], .11, 'obsidian', 'gold', 10)
    for h in (2.35, 3.3, 5.0, 6.2):
        m.put(a, ring(.17, .12, .14, 12, 'jade', 'gold'), move(x, h, z) @ spin(-90, 'x'))
    m.put(a, stack([(.05, 0), (.27, .34), (.22, .62), (.02, 1.10)], 6, 'arc', bevel=0), move(x, 6.35, z) @ spin(-90, 'x'))
    for i in range(3):
        g = move(x, 6.35, z) @ spin(120*i + 30, 'y')
        m.put(a, leaf(lambda t: (.16 + .36*sin(t*pi*.8), 1.15*t, 0), prof((0, .06), (.4, .13), (1, .01)), flat(.04), (0, 0, 1), ('gold', 'gold', 'gold', 'gold'), stations=6, seam=0, bevel=.008), g)
    # ---- the head with a crest of blades
    h = m.node('Head', (0, 6.75, -.30), True)
    m.put(h, stack([(.46, 0), (.40, .30), (.46, .55)], 10, 'frame', edge='edge'), move(0, 6.6, -.3) @ spin(-90, 'x'))
    visor(m, h, (0, 7.15, -.20), 1.0, True)
    for i, (x, long) in enumerate(((0, 2.0), (-.30, 1.55), (.30, 1.55), (-.56, 1.10), (.56, 1.10))):
        path = lambda t, x=x, long=long: (x*(1 + 1.1*t), 8.55 - abs(x)*.35 + long*t, .34 - 1.30*t*t)
        m.put(h, leaf(path, prof((0, .10), (.45, .24), (1, .02)), prof((0, .09), (1, .03)), (1, 0, 0), ('jade', 'red', 'frame', 'frame'), stations=8, seam=.03, light='ember', bevel=.012))
    m.put(h, stack([(.30, 0), (.34, .12), (.22, .26)], 8, 'gold', edge='gold', bevel=.02), move(0, 8.55, .42))
    m.put(h, stack([(.17, .22), (.08, .34)], 8, 'ink', bevel=0), move(0, 8.55, .42))
    # ---- the ring behind the head and one blade of the fan; the game sets nine
    r = m.node('Halo', (0, 5.9, -1.75), True, turn=180)
    f = move(0, 5.9, -1.75)
    m.put(r, ring(2.55, .42, .26, 32, 'jade', 'gold'), f)
    m.put(r, revolve((0, 0, 0), [(2.24, -.02), (2.28, .10), (2.33, -.02)], 'ink', 32, bevel=0), f)
    for i in range(16):
        a = tau*(i + .5)/16
        m.put(r, bolt(.07, 'gold'), f @ move(2.55*cos(a), 2.55*sin(a), .13))
    b = m.node('Blade', (0, 5.9, -1.95), True, copies=9, turn=180)
    f = move(0, 5.9, -1.95)
    m.put(b, leaf(lambda t: (0, 2.0 + 3.2*t, 0), prof((0, .16), (.55, .34), (.78, .46), (1, .02)), prof((0, .08), (.7, .10), (1, .02)), (1, 0, 0), ('jade', 'obsidian', 'frame', 'frame'),
                  stations=10, ridge=0, seam=.045, light='ink', fuller=(.05, .62), bevel=.016), f)
    m.put(b, ring(.25, .10, .08, 14, 'obsidian', 'gold'), f @ move(0, 4.50, .10))
    m.put(b, stack([(.20, .06), (.12, .16)], 12, 'lamp1', bevel=0), f @ move(0, 4.50, .02))
    # ---- the spotlight on its crane, turned at its owner
    s = m.node('Spot', (-1.6, 6.5, -1.5), True, turn=180)
    rod(m, s, [(-1.6, 6.4, -1.5), (-2.6, 8.6, -1.6), (-2.3, 9.9, -.4)], .10, 'obsidian', 'edge', 8)
    piston(m, s, (-1.9, 6.7, -1.35), (-2.55, 8.9, -1.25), .06)
    m.put(s, drum(.20, .42, 'gold', 10), move(-2.6, 8.6, -1.6))
    aim = kit_along((-2.2, 9.85, .10), unit(np.subtract((0, 6.4, .9), (-2.2, 9.85, .10))))
    m.put(s, stack([(.22, -.55), (.40, -.30), (.46, .16), (.40, .22)], 14, 'obsidian', edge='gold', bevel=.02), aim)
    m.put(s, stack([(.37, .20), (.34, .25)], 14, 'arc', bevel=0), aim)
    for name, e in (('FootL', -1), ('FootR', 1)):
        g = m.node(name, (e*1.35, 1.75, -.95), turn=100)
        heavy_leg(m, g, e*1.35, 1.72, -.95, 'jade', .82)
        for k in range(5):                  # spurs
            m.put(g, plate([(-.03, .10), (.03, .10), (0, .24)], -.02, .02, 'gold', bevel=0), move(e*1.35, .42, -2.15) @ spin(90, 'y') @ spin(72*k))
    return m


HOLLOW = [([(878, -96), (634, -96)], None, None), ([(646, -84), (646, -325), (886, -325)], None, None),
          ([(690, -138), (775, -208), (856, -292)], None, 34), ([(834, -120), (786, -205), (736, -254), (674, -290)], None, 40)]
STRIPPED = dict(
    pale=('B4EE2C', .25, .34, .34), shade=('5E9A12', .45, .40, .12), gold=('9CC83A', .9, .30, .14), jade=('4C7A12', .6, .34, .03),
    obsidian=('10140C', .55, .32), edge=('5E6E44', .90, .34, .05), frame=('2B3024', .85, .42), rubber=('0E100C', .0, .80), red=('C8184E', .4, .28),
    steel=('B6BAA8', 1., .22), ink=('ECFF9A', 0., .4, 1.), arc=('FFF0E0', 0., .4, 1.), ember=('A8FF3A', 0., .4, .9), sun=('FFA24A', 0., .4, .8))


def bird_leg(m, side, e, hip, knee, ankle, k=1., toe=1.1, claws='jade', armour='jade'):
    """Two bones that fold the other way, on three claws. The lower one is a piece of its own."""
    hip, knee, ankle = (np.array((e*x, y, z)) for x, y, z in (hip, knee, ankle))
    g = m.node('Foot' + side, hip, turn=100)
    m.put(g, drum(.27*k, .60*k), move(*hip))
    n = dist(hip, knee)
    m.put(g, hull(((.05, .16*k, .16*k, -.18*k, .02), (n*.4, .27*k, .26*k, -.26*k, .06), (n - .06, .14*k, .15*k, -.16*k, .02)), armour, 'obsidian', bevel=.02), bone(hip, knee))
    piston(m, g, hip + (0, -.1, -.24*k), knee + (0, .1, -.20*k), .045*k)
    s = m.node('Shin' + side, knee, on='Foot' + side, turn=100)
    n = dist(knee, ankle)
    f = bone(knee, ankle)
    m.put(s, drum(.20*k, .52*k), move(*knee))
    m.put(s, hull(((.02, .12*k, .12*k, -.12*k, .0), (n, .09*k, .10*k, -.10*k, .0)), 'frame', 'frame', trim=None), f)
    m.put(s, hull(((-.10*k, .10*k, .20*k, .02, .03), (n*.35, .22*k, .25*k, .04, .06), (n*.88, .10*k, .14*k, .02, .02)), armour, 'obsidian', bevel=.02), f)
    piston(m, s, knee + (0, -.05, -.18*k), ankle + (0, .12, -.16*k), .035*k)
    m.put(s, drum(.15*k, .40*k), move(*ankle))
    for a in (-32, 0, 32):
        way = spin(a, 'y')[:3, :3] @ (0, 0, 1.)
        path = lambda t, way=way: ankle + way*toe*k*t + (0, -ankle[1]*max(t, 0)**.8 + .117*k*sin(t*pi) + .05*k*(1 - t), 0)
        m.put(s, leaf(path, prof((0, .09*k), (.5, .13*k), (1, .015)), prof((0, .10*k), (.6, .10*k), (1, .02)), spin(a, 'y')[:3, :3] @ (1., 0, 0), (claws, claws, 'frame', 'frame'), stations=7, ridge=0, seam=0, bevel=.012))
    back = lambda t: ankle + np.array((0, -ankle[1]*t + .02, -.55*k*t))
    m.put(s, leaf(back, prof((0, .08*k), (1, .015)), prof((0, .09*k), (1, .02)), (1., 0, 0), (claws, claws, 'frame', 'frame'), stations=4, ridge=0, seam=0, bevel=.01))


def imp():
    """区: what was inside the armour: a frame without plates, all cables and thin struts, that only wants to get away."""
    m = Form('区', 'Imp', 4.6, .30, STRIPPED)
    c = m.node('Frame', (0, 4.6, 0), True)
    rod(m, c, [(-.3, 2.4, -.75), (-.3, 4.4, -.95), (-.3, 7.1, -.75)], .20, 'frame', 'edge', 8)
    for y in (3.1, 3.7, 4.3, 4.9, 5.5, 6.1, 6.7):       # vertebrae
        m.put(c, ring(.24, .16, .20, 10, 'obsidian', 'gold'), move(-.3, y, -.92) @ spin(-90, 'x'))
    for y, w in ((3.3, 1.9), (4.6, 2.15), (5.9, 2.1)):  # ribs that carry the character
        for e in (-1, 1):
            rod(m, c, [(-.3, y, -.95), (-.3 + e*w*.7, y + .10, -.85), (-.3 + e*w, y + .05, -.15)], .075, 'steel', 'edge', 6)
    m.put(c, stack([(.62, -.35), (.70, -.15), (.70, .10), (.56, .22)], 14, 'obsidian', edge='gold', bevel=.03), move(.05, 4.65, -.62))
    m.put(c, ring(.46, .16, .08, 14, 'jade', 'gold'), move(.05, 4.65, -.36))
    m.put(c, stack([(.34, 0), (.20, .08)], 12, 'ember', bevel=0), move(.05, 4.65, -.36))
    hose(m, c, (.5, 5.1, -.7), (1.9, 6.6, -.5), (.35, -.1, 0), .075)
    hose(m, c, (-.6, 4.2, -.7), (-1.9, 3.0, -.5), (-.1, -.45, 0), .075)
    hose(m, c, (.4, 4.0, -.8), (.8, 2.5, -.6), (.6, 0, .1), .075)
    m.put(c, hull(((0, 2.2, .14, -.14, .03), (.34, 2.0, .14, -.14, .03)), 'frame', 'frame', trim='edge', bevel=.03), move(-.05, 7.15, -.55))
    m.put(c, hull(((0, .95, .30, -.30, .05), (.55, .60, .26, -.26, .05)), 'obsidian', 'obsidian', bevel=.03), move(0, 2.65, -.45))
    for row in written(HOLLOW, 4.55, 0, 4.72, .27, slot=.08, deep=.26):
        m.put(c, row)
    h = m.node('Head', (-.1, 7.15, -.45), True, turn=80)
    rod(m, h, [(-.1, 7.0, -.5), (-.1, 7.45, -.35)], .13, 'steel', 'edge', 8)
    visor(m, h, (-.1, 7.35, -.25), .92, False)
    rod(m, h, [(.0, 8.7, -.3), (.15, 9.25, -.45), (.55, 9.45, -.4)], [.04, .035, .02], 'gold', 'gold', 6)      # the stump of the crest
    for side, e in (('L', -1), ('R', 1)):               # arms thrown up
        a = m.node('Arm' + side, (e*2.2, 7.0, -.5), True, turn=100)
        shoulder, elbow, wrist = (np.array(v) for v in ((e*2.2, 7.0, -.5), (e*3.15, 7.05, -.30), (e*3.45, 8.35, .15)))
        m.put(a, drum(.26, .56), move(*shoulder))
        rod(m, a, [shoulder, elbow], .095, 'frame', 'edge', 8)
        piston(m, a, shoulder + (0, .22, 0), elbow + (0, .16, 0), .045)
        m.put(a, drum(.20, .46), move(*elbow))
        m.put(a, hull(((.05, .13, .13, -.14, .02), (.45, .22, .20, -.20, .04), (1.40, .14, .14, -.14, .02)), 'jade', 'obsidian', bevel=.02), bone(elbow, wrist))
        hand(m, a, wrist, unit((e*.1, 1, .15)), .95)
        bird_leg(m, side, e, (.72, 2.35, -.45), (.95, 1.45, .35), (.95, .52, -.55), 1.0, 1.15, 'gold', 'jade')
    return m


# ------------------------------------------------------------ 雨 and 鸡

RAIN = [([(912, -96), (1188, -96)], None, None), ([(941, -352), (941, -143)], 26, None),
        ([(929, -153), (1158, -153), (1158, -326), (1142, -340), (1100, -338)], None, 26), ([(1050, -96), (1050, -350)], None, 26)]
DROPS = ((972, -192, 1026, -233), (1078, -192, 1132, -233), (972, -255, 1026, -296), (1078, -255, 1132, -296))
AZURE = dict(
    pale=('5CB4FF', .30, .30, .34), shade=('1C62C8', .50, .36, .12), gold=('C4D6F4', .90, .24, .12), jade=('173F92', .60, .26, .05),
    obsidian=('0A101E', .55, .26), edge=('5A78B0', .90, .28, .06), frame=('1E2838', .82, .42), rubber=('0C0F14', .0, .80), red=('B884E0', .5, .30, .05),
    steel=('A8BCD0', 1., .20), pearl=('DCE2F6', .35, .26, .10), silk=('8FB4EE', .25, .34, .10), plum=('B0559C', .40, .30, .12), paper=('3F6FD0', .10, .55, .22), petal=('B86AB4', .10, .55, .26), veil=('E07CB8', .10, .50, .30),
    ink=('BDF0FF', 0., .4, 1.), arc=('E8FCFF', 0., .4, 1.), ember=('46C8FF', 0., .4, .9), sun=('9AF0FF', 0., .4, 1., 1), blush=('F08CD0', 0., .4, .8),
    lamp1=('52E4FF', 0., .3, 1., 1), lamp2=('52E4FF', 0., .3, 1., 2), lamp3=('52E4FF', 0., .3, 1., 3), lamp4=('52E4FF', 0., .3, 1., 4),
    crack1=('FFE27A', 0., .4, 1., 14), crack2=('FFE27A', 0., .4, 1., 13), crack3=('FFE27A', 0., .4, 1., 12), cold=('CBB4FF', 0., .4, 1., 1), fang=('EEF2FF', .3, .3, .55))
JAG = (0., .16, -.14, .18, -.15, .14, -.16, .12, 0.)
POLE = (-.36, .44, -.82)                     # which way the umbrella leans over the shoulder, also in rare_rig.gd


def petal(long, wide, thick=.12, lift=.0):
    """Cross-sections of an armour plate shaped like a petal, for hull()."""
    return ((0, wide*.55, thick*.8, -.06, .03), (long*.38, wide*.92, thick*1.2, -.07, .12 + lift), (long*.74, wide, thick, -.06, .12 + lift), (long, wide*.12, thick*.4, -.04, .01))


def ribbon(rows, face, finish, up):
    """A painted patch on a face. Rows from the inner to the outer end: x, then y of its lower and upper edge."""
    s = Soup()
    for (xa, la, ha), (xb, lb, hb) in zip(rows, rows[1:]):
        for k in range(3):
            y = lambda low, high, t: low + (high - low)*t
            quad = [face(xa, y(la, ha, k/3), up), face(xb, y(lb, hb, k/3), up), face(xb, y(lb, hb, (k + 1)/3), up), face(xa, y(la, ha, (k + 1)/3), up)]
            quad = quad if (xb - xa) > 0 else quad[::-1]
            s.add(quad, [(0, .05, 1)]*4, [(0, 0)]*4, [(0, 0)]*4, finish)
    return s


def painted(m, stage, put, o, f):
    """The mask of 雨 by the lamps that are lit. 4: perfect. 3: the paint of one eye runs. 2: both run, lipstick on the
    cheek, a crack, angry brows. 1: the mask gapes along its seams, with teeth of steel and the machine behind it."""
    q = m.node('Face%d' % stage, o(0, 8.0, .1), True, on='Head', turn=80, when=str(stage))
    rows = [(1.43, .13, .30), (1.37, .27, .39), (1.24, .41, .46), (1.04, .53, .52), (.80, .60, .55), (.56, .62, .555), (.30, .60, .54), (.06, .56, .50), (-.06, .52, .46)]
    ys, ws, zs = np.array(rows[::-1]).T
    face = lambda x, y, up=0.: (x, -y, np.interp(y, ys, zs)*np.sqrt(max(0., 1 - (x/(1.02*np.interp(y, ys, ws)))**2)**.8) + up)
    turn = np.linspace(-pi*.5, pi*.5, 11)
    shell = lambda rows: FINE(Soup(), [[(w*sin(a), -y, z*cos(a)**.8 if abs(a) < 1.57 else 0.) for a in turn] + [(w*.9, -y, -.30), (-w*.9, -y, -.30)] for y, w, z in rows], ['pearl']*10 + ['obsidian']*3, 0, cap_fin='obsidian' if stage == 1 else 'pearl', crease=60)
    line = lambda pts, thick, finish, up=.012: put(q, wire([face(x, y, up) for x, y in pts], thick, finish), f)
    patch = lambda pts, finish, up: put(q, ribbon(pts, face, finish, up), f)
    run = lambda x, top, end, wide, tint, up: patch([(x - wide, end - .12, top), (x - wide*.4, end, top), (x + wide*.4, end - .02, top), (x + wide, end - .16, top)], tint, up)
    lids = {4: (.705, .668, .645, .628, .590), 3: (.705, .655, .625, .612, .585), 2: (.690, .600, .560, .560, .570), 1: (.735, .700, .655, .605, .545)}[stage]
    lows = {4: (.725, .762, .764, .722, .625), 3: (.725, .762, .764, .722, .625), 2: (.730, .785, .790, .745, .630), 1: (.750, .752, .735, .690, .610)}[stage]
    brow = {2: [(.09, .565), (.22, .485), (.38, .385), (.54, .335)], 1: [(.06, .640), (.22, .535), (.40, .375), (.56, .215)]}.get(stage, [(.13, .455), (.24, .375), (.36, .355), (.51, .425)])
    put(q, shell(rows if stage > 1 else [(1.00, .545, .522)] + rows[4:]), f)
    put(q, hull(((.44, .030, .02, -.06, .01), (.84, .060, .09, -.06, .03), (.93, .045, .02, -.06, .01)), 'pearl', 'pearl', trim=None, bevel=.01), f @ move(0, 0, .53))
    for e in (-1, 1):
        gone = stage == 1 and e < 0
        if not gone:
            # Paint of the opera: a veil of plum around the eye, up to the temple, then the eye and a willow brow.
            patch([(e*.10, .76, .66), (e*.20, .87, .52), (e*.32, .90, .45), (e*.44, .85, .37), (e*.55, .71, .33)], 'veil', .006)
            patch([(e*x, y + .022, lid - .035) for x, y, lid in zip((.12, .19, .28, .38, .50), lows, lids)], 'obsidian', .014)
            patch([(e*x, y, lid) for x, y, lid in zip((.15, .20, .28, .36, .46), lows, lids)], 'sun' if stage > 1 else 'cold', .024)
            lid = lambda x: np.interp(abs(x), (.15, .20, .28, .36, .46), lids)
            for size, tint, up in ((.082, 'shade', .032), (.042, 'ink', .040)) if stage > 1 else ():       # the lens
                patch([(e*(.285 + size*x), .690 + size*.9*h, max(lid(.285 + size*x), .690 - size*.9*h)) for x, h in ((-1, .02), (-.7, .71), (0, 1), (.7, .71), (1, .02))], tint, up)
            line([(e*x, y - .012) for x, y in zip((.11, .20, .28, .38, .56), (*lids[:4], .50))], .046, 'obsidian', .030)
            line([(e*.17, .610), (e*.29, .565), (e*.42, .535)], .014, 'plum', .012)
            line([(e*x, y) for x, y in brow], (.024, .024, .040, .052)[4 - stage], 'obsidian', .016)
            line([(e*.50, .66), (e*.44, .95)] + ([(e*.27, 1.20), (e*.13, 1.28)] if stage > 1 else []), .014, 'obsidian', .004)      # seams of the mask
        put(q, bolt(.05, 'gold'), f @ move(e*.50, -.98, .20) @ spin(e*62, 'y'))
        if stage < 3 or stage == 3 and e > 0:           # the paint runs like colours in the rain
            low = .98 if stage == 1 else 1.40
            for x, top, end, wide, tint, up in ((.38, .74, 1.13, .060, 'veil', .008), (.19, .76, 1.06, .042, 'shade', .010), (.29, .76, 1.24, .034, 'obsidian', .012), (.46, .64, .94, .026, 'obsidian', .012)) + (((.10, .72, 1.00, .030, 'shade', .013),) if stage < 3 else ()):
                if not gone:
                    run(e*x, top, min(end + (.05 if stage < 3 and x < .3 else 0), low), wide*(1.25 if stage < 3 else 1), tint, up)
    if stage > 1:
        line([(0, 1.17), (0, 1.40)], .014, 'obsidian', .004)
        ends, dip = {4: (1.046, 0), 3: (1.092, 0), 2: (1.150, -.02)}[stage]
        for tint, low, high in (('plum', 1.105 + dip, 1.060 + dip), ('blush', 1.165 + dip, 1.112 + dip)):   # two small plates as a mouth
            patch([(-.155, ends + .006, ends - .006), (-.06, low - .012, high - .010), (0, low, high), (.06, low - .012, high - .010), (.155, ends + .006, ends - .006)], tint, .022)
        put(q, stack([(.055, 0), (.03, .05)], 8, 'blush', bevel=0), f @ move(0, -.26, .52))
    if stage == 2:
        patch([(-.50, .86, .80), (-.40, .97, .84), (-.26, 1.07, .92), (-.10, 1.14, 1.05)], 'plum', .018)     # lipstick on the cheek
        line([(-.33, -.02), (-.24, .13), (-.32, .25), (-.20, .38), (-.24, .47)], .030, 'obsidian', .010)
        line([(-.24, .13), (-.10, .20), (-.05, .32)], .020, 'obsidian', .010)
    if stage < 4:                           # the lashes that are left; one hangs down
        for e, i in {3: ((-1, 0), (-1, 1), (-1, 2), (1, 0), (1, 1)), 2: ((-1, 0), (-1, 2), (1, 1)), 1: ((1, 2),)}[stage]:
            root = np.array(face(e*(.41 + .065*i), .592 - .040*i, .03))
            path = lambda t, root=root, e=e, i=i: root + np.array((e*(.20 + .05*i)*t, ((.02 + .06*i)*t + .10*t*t)*(1 if (e, i) != (1, 1) else -2.2), .16*t*(1 - .5*t)))
            put(q, leaf(path, prof((0, .032), (1, .005)), flat(.020), (0, 1, .2), ('obsidian', 'plum', 'obsidian', 'obsidian'), stations=4, ridge=0, seam=0, bevel=0), f)
    if stage == 1:
        # Porcelain is gone around one eye: ribs of steel and a bare lens. Below, the jaw hangs open.
        hole = [(-.57, .60, .16), (-.49, .84, .02), (-.36, .78, -.03), (-.26, .92, .06), (-.14, .66, .12), (-.05, .52, .30)]
        patch(hole, 'obsidian', .010)
        line([(x, y) for x, y, _ in hole], .022, 'edge', .012)
        line([(x, y) for x, _, y in hole], .022, 'edge', .012)
        for y in (.16, .30, .44):
            line([(-.50, y + .05), (-.30, y), (-.14, y + .06)], .030, 'steel', .02)
        lens = f @ move(-.31, -.66, .46) @ spin(-24, 'y')
        put(q, stack([(.19, -.04), (.20, .05), (.14, .10)], 14, 'steel', edge='edge', bevel=.015), lens)
        put(q, stack([(.115, .06), (.07, .14)], 12, 'cold', bevel=0), lens)
        line([(.05, .02), (.14, .18), (.05, .30), (.16, .46)], .026, 'obsidian', .010)
        put(q, hull(((.90, .44, .10, -.30, .02), (1.62, .30, .02, -.30, .02)), 'obsidian', 'obsidian', trim=None, bevel=.02), f)
        tooth = lambda x, y, tip, z: plate([(x - .062, y), (x + .062, y), (x*.96, tip)][::1 if tip > y else -1], z - .05, z + .015, 'fang', edge='fang', bevel=0)
        for i in range(7):
            x = -.42 + .14*i
            put(q, tooth(x, -1.00, -1.17 - .05*(i % 2), face(x, 1.0)[2] - .03), f)
        jaw = m.node('Jaw', o(0, 7.75, -.10), True, on='Head', turn=80, when='1')
        drop = f @ move(0, -.30, -.02)
        put(jaw, shell(rows[:3] + [(1.06, .525, .518)]), drop)
        for i in range(6):
            x = -.35 + .14*i
            put(jaw, tooth(x, -1.06, -.90 + .04*(i % 2), face(x, 1.06)[2] - .03), drop)
        for e in (-1, 1):
            put(jaw, wire([(e*.49, -.80, .16), (e*.47, -1.16, .20)], .045, 'steel'), drop)
        put(jaw, ribbon([(.05, 1.30, 1.07), (.12, 1.36, 1.07), (.20, 1.22, 1.07), (.30, 1.18, 1.07)], face, 'plum', .012), drop)
        put(jaw, ribbon([(-.30, 1.16, 1.07), (-.22, 1.27, 1.07), (-.12, 1.20, 1.07)], face, 'shade', .012), drop)


def corset(m, node):
    """Pulls the corset in at the waist, together with the character on it."""
    def slim(p):
        x, y, z = p
        return np.array((x*np.interp(y, (2.2, 2.8, 3.3, 3.9, 4.6, 5.4, 6.3, 7.), (.90, .80, .745, .775, .87, .98, 1.05, 1.06)), y, z + .16*np.interp(y, (2.4, 3.5, 5.4, 6.4), (0, 0, 1, .4))))
    reshape(m.nodes[node], slim)


def reshape(pieces, bend):
    """Moves every point through bend and turns the normals with it."""
    e = 1e-3
    for piece in pieces:
        turned = [[None]*len(f) for f in piece.soup.faces]
        for i, f in enumerate(piece.soup.faces):
            for j, v in enumerate(f):
                q = piece.verts[v]
                jac = np.array([(bend(q + d) - bend(q - d))/(2*e) for d in np.eye(3)*e]).T
                turned[i][j] = unit(np.linalg.inv(jac).T @ np.array(piece.normals[i][j]))
        piece.normals = turned
        piece.verts = np.array([bend(q) for q in piece.verts])


def pendant(m, node, at, long, k=1., light='ember'):
    """A string with drops on it, as on the headdress of an opera singer."""
    x, y, z = at
    m.put(node, wire([(x, y, z), (x, y - long, z)], .035*k, 'gold'))
    for i, t in enumerate((.42, .72, 1.)):
        r = (.055, .070, .10)[i]*k
        m.put(node, stack([(.01, -r*1.9), (r*.8, -r*.5), (r, .3*r), (r*.4, r)], 8, ('pearl', 'pearl', light)[i], bevel=0), move(x, y - long*t, z) @ spin(90, 'x'))


def cloud():
    """雨: a dancer in armour, with an umbrella of steel ribs, long sleeves of light plates and a skirt of petals.
    The four drops are its lamps; when they are out, light shows through the cracks of the corset."""
    m = Form('雨', 'Cloud', 4.45, .41, AZURE)
    cy = 4.62
    k = (4.4 - .43)/256.                    # pixels of the character to units
    y0, y1 = 2.42, 6.80
    seam = [(x, y0 + (y1 - y0)*i/(len(JAG) - 1)) for i, x in enumerate(JAG)]
    dark = {f: 'obsidian' for f in ('pale', 'shade', 'gold', 'ink')}
    for e, name, own in ((-1, 'HalfL', (0, 1, 3)), (1, 'HalfR', (2,))):
        c = m.node(name, (e*1.2, 4.5, -.5), True)
        # The corset: wide shoulders, a narrow waist. Starts at the waist, from where a cap can see every corner.
        o = [(e*1.42, 4.02), (e*2.26, 5.60), (e*2.40, 6.25), (e*1.95, 6.70)] + seam[::-1] + [(e*1.80, 2.42), (e*2.02, 2.80)]
        o = o if e > 0 else o[:1] + o[:0:-1]
        m.put(c, slab(o, 0, -.56, 'obsidian', 'obsidian', 'gold', .035, back=[(-1.9, .50), (-1.5, .74), (-.9, .95)]))
        curve = [(e*2.02, 2.80, .05), (e*1.55, 3.55, .10), (e*1.44, 4.02, .12), (e*1.62, 4.50, .12), (e*2.26, 5.60, .08), (e*2.38, 6.22, .04)]
        m.put(c, wire(curve, .10, 'pearl'))
        for i, y in enumerate((3.35, 3.72, 4.08, 4.44)):    # stays of the waist
            w = (1.62, 1.46, 1.40, 1.52)[i]
            m.put(c, wire([(e*.12, y - .16, .03), (e*w*.6, y - .06, .04), (e*w*.96, y + .10, .02)], .06, 'jade' if i % 2 else 'plum'))
        bolts(m, c, [(e*1.96, 2.92), (e*2.14, 5.70), (e*2.24, 6.18), (e*1.88, 6.55)], .03, .075, 'pearl')
        if e > 0:
            for name_, (i, j) in (('crack1', (5, 8)), ('crack2', (0, 3)), ('crack3', (3, 5))):
                m.put(c, wire([(x*1.05, y, .04) for x, y in seam[i:j + 1]], .10, name_))
                for x, y in seam[i + 1:j + 1]:
                    m.put(c, wire([(x*1.05, y, .03), (x + .50, y + .20, .03)], .05, name_))
        # Each stroke on a dark plate of its own: those at the sides hang free beside the waist, like a robe.
        for row in written(RAIN, 4.62, 0, cy, .335, own, slot=.05, deep=.14):
            row.finish = [dark.get(f, f) for f in row.finish]
            m.put(c, row, move(0, 0, -.02))
        for row in written(RAIN, 4.40, 0, cy, .215, own, slot=.055, deep=.26):
            m.put(c, row, move(0, 0, .05))
        for y in (5.05, 3.25):              # struts to the free strokes
            rod(m, c, [(e*1.1, y, -.30), (e*1.95, y + .08, -.12)], .07, 'frame', 'edge', 6)
        for n, (xa, ya, xb, yb) in enumerate(DROPS):
            if (n % 2 == 1) == (e > 0):
                a, b = (np.array(((x - 1050)*k, (y + 224)*k + cy)) for x, y in ((xa, ya), (xb, yb)))
                d = unit(b - a)
                w = np.array((-d[1], d[0]))
                shape = lambda g: [tuple(p) for p in (a - d*g, a + (b - a)*.45 - w*(.16 + g), a + (b - a)*.80 - w*(.23 + g), b + d*(.10 + g) - w*.11, b + d*(.10 + g) + w*.11, a + (b - a)*.80 + w*(.23 + g), a + (b - a)*.45 + w*(.16 + g))]
                m.put(c, slab(shape(.09), -.30, .18, 'pearl', 'obsidian', 'gold', .03))
                m.put(c, slab(shape(-.01), .08, .28, *['lamp%d' % (n + 1)]*3, .05))
        for i in range(4):                  # a collar of petals
            f = move(e*(.36 + .62*i), 7.02 - .10*i*i, .22 - .20*i) @ spin(e*(6 + 15*i), 'y') @ spin(-e*(4 + 13*i)) @ spin(-24, 'x')
            m.put(c, hull(petal(.88, .42), 'pearl' if i % 2 else 'jade', 'obsidian', trim='plum' if i % 2 else 'gold', bevel=.03), f)
            m.put(c, bolt(.06, 'plum' if i % 2 == 0 else 'gold'), f @ move(0, -.42, .16))
        corset(m, c)
    # ---- arms: one holds the umbrella over the shoulder, one is stretched out with the hand turned up
    for side, e, elbow, wrist, way in (('L', -1, (-3.35, 5.25, -.10), (-4.10, 6.10, .55), (-.55, .8, .35)), ('R', 1, (3.35, 4.95, .10), (2.62, 6.00, 1.02), (-.35, .85, -.2))):
        a = m.node('Arm' + side, (e*2.45, 6.25, -.55), True, turn=100)
        shoulder = np.array((e*2.45, 6.25, -.55))
        elbow, wrist = np.array(elbow), np.array(wrist)
        m.put(a, drum(.30, .50), move(*shoulder))
        for i in range(2):
            m.put(a, hull(petal(1.05 - .15*i, .52 - .06*i, .16), 'jade' if i else 'pearl', 'obsidian', trim='gold' if i else 'plum', bevel=.03), bone(shoulder + (e*(.02 + .16*i), .34 - .30*i, .10 + .05*i), elbow + (e*.35, .1, .2), (e*.5, .3, 1)))
        n = dist(shoulder, elbow)
        m.put(a, hull(((.1, .15, .16, -.16, .02), (n*.5, .19, .19, -.19, .04), (n - .1, .12, .13, -.13, .02)), 'obsidian', 'obsidian', trim='edge', bevel=.02), bone(shoulder, elbow))
        m.put(a, drum(.17, .36), move(*elbow))
        n = dist(elbow, wrist)
        m.put(a, hull(((.05, .15, .16, -.15, .02), (n*.55, .24, .24, -.22, .05), (n, .30, .28, -.26, .05)), 'silk', 'obsidian', trim='gold', bevel=.025), bone(elbow, wrist))
        if e > 0:
            hand(m, a, wrist, unit(way), .92)
        else:                               # an open hand, the fingers spread like the leaves of an orchid
            up = unit(way)
            m.put(a, hull(((0, .13, .10, -.10, .02), (.24, .20, .10, -.08, .03), (.40, .17, .07, -.05, .02)), 'pearl', 'obsidian', trim='gold', bevel=.02), bone(wrist, wrist + up*.40))
            for i, (turn_, long, curl) in enumerate(((-.62, .62, .10), (-.22, .74, .02), (.16, .60, .46), (.55, .40, .60))):
                root, d = wrist + up*.36 + np.array((.11*(i - 1.5), .0, .0)), unit(up + np.array((turn_, 0, 0)))
                path = lambda t, root=root, d=d, long=long, curl=curl: root + d*long*t + np.array((0, -.10, curl))*long*t*t
                m.put(a, leaf(path, prof((0, .055), (.6, .045), (1, .010)), flat(.05), (1, 0, 0), ('pearl', 'pearl', 'jade', 'jade'), stations=6, ridge=0, seam=0, bevel=0))
        # The sleeve: four plates that hang from the wrist, each on the one before.
        on, at = 'Arm' + side, wrist + (e*.10, -.05, -.02)
        for i in range(4):
            s = m.node('Slv%s%d' % (side, i), at, True, on=on, turn=120)
            w, long = .36 + .07*i, .92
            m.put(s, hull(((-.04, w*.90, .06, -.05, .02), (long*.5, w*1.02, .09, -.05, .04), (long - .05, w*1.10, .06, -.05, .02)), ('pearl', 'silk', 'silk', 'pearl')[i], 'jade', back='silk', trim='gold' if i < 3 else 'plum', bevel=.025), move(*at))
            m.put(s, wire([(-w*.55, -.08, .10), (-w*.62, -long*.88, .10)], .035, 'plum'), move(*at))
            m.put(s, wire([(w*.55, -.08, .10), (w*.62, -long*.88, .10)], .035, 'plum'), move(*at))
            on, at = s, at + (e*.03, -long, 0)
    # ---- the skirt: two rows of petals from the hips
    s = m.node('Skirt', (0, 2.9, -.75), True, turn=70)
    m.put(s, stack([(1.40, -.2), (1.56, .1), (1.34, .3)], 16, 'frame', edge='gold', stretch=(1.15, .70)), move(0, 2.65, -.95) @ spin(-90, 'x'))
    for row, (count, span, long, wide, tilt, y) in enumerate(((9, 104, 2.45, .70, -40, 2.62), (8, 92, 1.65, .60, -50, 2.76))):
        for i in range(count):
            a = -span + 2*span*i/(count - 1)
            f = move(sin(radians(a))*1.58, y, cos(radians(a))*.90 - 1.18 + .10*row) @ spin(a, 'y') @ spin(tilt, 'x')
            odd = i % 2 == row
            m.put(s, hull(petal(long, wide, .11), ('jade' if odd else 'obsidian') if row == 0 else ('silk' if odd else 'jade'), 'obsidian', trim='gold' if row == 0 else 'pearl', bevel=.03), f)
            m.put(s, wire([(0, -.25, .15), (0, -long*.80, .16)], .04, 'blush' if row and odd else 'ember'), f)
            m.put(s, stack([(.02, -.12), (.08, 0), (.02, .08)], 6, 'pearl', bevel=0), f @ move(0, -long - .02, .02) @ spin(90, 'x'))
    # ---- the head: a mask with two long eyes, a headdress with pendants
    h = m.node('Head', (0, 6.95, -.35), True, turn=80)
    big = move(0, 6.95, -.35) @ np.diag((1.24, 1.24, 1.16, 1.)) @ move(0, -6.95, .35)
    put = lambda node, soup, at=np.eye(4): m.put(node, soup, big @ at)
    o = lambda x, y, z: tuple((big @ np.array((x, y, z, 1.)))[:3])
    put(h, stack([(.22, -.2), (.17, .15), (.24, .32)], 10, 'frame', edge='gold'), move(0, 6.95, -.35) @ spin(-90, 'x'))
    f = move(0, 8.62, -.22) @ spin(-4, 'x')
    put(h, hull(((0, .56, .10, -.74, .02), (.55, .62, .06, -.80, .02), (1.05, .40, .02, -.56, .02)), 'obsidian', 'obsidian', trim=None, bevel=.03), f @ move(0, 0, -.10))
    for e in (-1, 1):
        put(h, hull(((0, .17, .15, -.40, .05), (.80, .22, .17, -.42, .06), (1.35, .08, .10, -.20, .03)), 'obsidian', 'obsidian', trim=None, bevel=.02), f @ move(e*.68, -.10, .02) @ spin(e*7))
        put(h, wire([(e*.66, -.16, .24), (e*.70, -.80, .26), (e*.62, -1.34, .16)], .03, 'plum'), f)
        for i in range(2):                  # the hair: loops at the back
            put(h, ring(.40 - .06*i, .20, .16, 14, 'obsidian', 'gold'), f @ move(e*(.56 + .10*i), .02 + .42*i, -.62) @ spin(e*34, 'y'))
        t = m.node('Tass' + 'LxR'[e + 1], o(e*.80, 8.52, .10), True, on='Head', turn=100, when='43' if e < 0 else '432')
        pendant(m, t, o(e*.80, 8.52, .10), 1.55, 1.3, 'ember')
        pendant(m, t, o(e*.98, 8.52, -.04), 1.15, 1.1, 'blush')
    l = m.node('Lids', o(0, 8.02, .20), True, on='Head', turn=80, when='4')
    for e in (-1, 1):                       # lashes, three at the outer end of each eye
        for i in range(3):
            x, y = .41 + .065*i, .592 - .040*i
            root = (f @ np.array((e*x, -y, .555*(1 - (x/.63)**2)**.4 + .03, 1.)))[:3]
            path = lambda t, root=root, e=e, i=i: root + np.array((e*(.20 + .05*i)*t, (.02 + .06*i)*t + .10*t*t, .16*t*(1 - .5*t)))
            put(l, leaf(path, prof((0, .032), (1, .005)), flat(.020), (0, 1, .2), ('obsidian', 'plum', 'obsidian', 'obsidian'), stations=4, ridge=0, seam=0, bevel=0))
    for stage in (4, 3, 2, 1):
        painted(m, stage, put, o, f)
    c = m.node('Crown', o(0, 8.60, -.20), True, on='Head', turn=80)
    put(c, stack([(.78, -.10), (.84, .02), (.76, .14)], 20, 'jade', edge='pearl', stretch=(1, .92), bevel=.03), f @ move(0, -.04, -.10) @ spin(-90, 'x'))
    fan = m.node('Fan', o(0, 8.60, -.20), True, on='Crown', turn=80, when='432')
    for i in range(9):                      # a fan of plates with a pearl on each; half of it is lost at the end
        a = radians(18 + 144*i/8)
        long = .58 + .42*sin(a)**3
        root, way = np.array((.66*cos(a), 8.62 + .10*sin(a), .16 - .30*abs(cos(a)))), np.array((cos(a)*.9, sin(a), .10))
        path = lambda t, root=root, way=way, long=long: root + way*long*t
        n = fan if i in (0, 2, 3, 4, 7) else c
        put(n, leaf(path, prof((0, .09), (.55, .17), (1, .03)), flat(.05), (-sin(a), cos(a), 0), ('plum', 'plum', 'frame', 'frame') if i % 2 else ('jade', 'silk', 'frame', 'frame'), stations=5, ridge=0, seam=0, bevel=.012))
        put(n, stack([(.004, -.10), (.07, -.07), (.10, 0), (.07, .07), (.004, .10)], 8, 'ink' if i % 2 == 0 else 'pearl', bevel=0), move(*(root + way*(long + .06))))
    put(c, stack([(.17, 0), (.20, .06), (.10, .14)], 10, 'gold', edge='pearl', bevel=.02), f @ move(0, .08, .70))
    put(c, stack([(.09, .12), (.05, .20)], 8, 'blush', bevel=0), f @ move(0, .08, .70))
    for side in 'LR':                       # what is left of a sleeve
        at = np.array(m.joints['Slv%s3' % side][0])
        g = m.node('Rag' + side, at, True, on='Slv%s2' % side, turn=120, when='1')
        for x, long, w in ((-.42, .95, .13), (-.10, .40, .15), (.20, .72, .10), (.45, .28, .12)):
            m.put(g, hull(((-.04, w, .05, -.04, .02), (long*.6, w*.8, .06, -.04, .02), (long, w*.15, .03, -.03, .01)), 'pearl' if x < 0 else 'silk', 'jade', back='silk', trim='plum', bevel=.015), move(*(at + (x, 0, 0))) @ spin(x*22))
    # ---- the umbrella: twelve panels on ribs, held at the right wrist
    grip, axis = np.array((2.58, 6.24, 1.02)), unit(POLE)
    for torn in (False, True):
        u = m.node('Torn' if torn else 'Umbrella', grip, True, turn=360, when='1' if torn else '432')
        rod(m, u, [grip - axis*1.2, grip + axis*4.7], .07, 'obsidian', 'gold', 8)
        m.put(u, stack([(.10, 0), (.14, .10), (.03, .46)], 8, 'pearl', bevel=0), kit_along(grip + axis*4.65, axis))
        m.put(u, stack([(.12, 0), (.12, .30)], 8, 'plum', edge='gold'), kit_along(grip - axis*1.25, axis))
        f = kit_along(grip + axis*4.15, axis)
        curve = [(3.05, -.62), (2.55, -.26), (1.70, .10), (.75, .38), (.16, .50)]
        for i in range(12):
            lost, bent = torn and i in (1, 2, 5, 8, 9, 11), torn and i % 3 == 0
            a0, a1 = tau*(i + .02)/12, tau*(i + .98)/12
            tile = lambda r, z: [(r*cos(a), r*sin(a), z - t) for a, t in ((a0, 0), (a1, 0), (a1, .06), (a0, .06))]
            if not torn or i in (0, 4, 7):
                m.put(u, loft(Soup(), [tile(r, z) for r, z in curve[:2]], ['pearl', 'gold', 'silk', 'gold'], 0, edge='gold', crease=30, cap_fin='plum'), f)
            if not lost:
                m.put(u, loft(Soup(), [tile(r, z) for r, z in curve[1:]], ['plum' if i % 3 == 0 else 'jade', 'gold', 'petal' if i % 3 == 0 else 'paper', 'gold'], 0, edge='gold', crease=30), f)
            rib = [(r*cos(tau*i/12), r*sin(tau*i/12), z - .10) for r, z in ([(2.05, 1.25), (2.35, .55)] + curve[2:] if bent else curve)]
            rod(m, u, [f[:3, :3] @ p + f[:3, 3] for p in rib], .045, 'obsidian', 'gold', 5)
            stay = [(.12*cos(tau*i/12), .12*sin(tau*i/12), -1.15), (1.70*cos(tau*i/12), 1.70*sin(tau*i/12), -.02)]
            rod(m, u, [f[:3, :3] @ p + f[:3, 3] for p in stay], .035, 'steel', 'edge', 5)
            if not bent:
                m.put(u, stack([(.01, -.24), (.08, -.05), (.09, .03), (.03, .11)], 7, 'ember', bevel=0), f @ move(3.06*cos(tau*i/12), 3.06*sin(tau*i/12), -.72))
        m.put(u, stack([(.20, -.10), (.20, .10)], 10, 'gold', edge='pearl', bevel=.02), f @ move(0, 0, -1.18))
    d = m.node('Drop', grip + axis*4.4, True, turn=180)
    m.put(d, stack([(.10, -.34), (.30, -.10), (.26, .14), (.02, .70)], 10, 'ink', bevel=0), move(*(grip + axis*4.4)) @ spin(-90, 'x'))
    # ---- two slender feet, of which only the tips show under the petals
    for side, e in (('L', -1), ('R', 1)):
        g = m.node('Foot' + side, (e*.62, 2.3, -.85), turn=100)
        rod(m, g, [(e*.62, 2.3, -.85), (e*.62, 1.2, -.70), (e*.62, .30, -.85)], [.17, .15, .10], 'obsidian', 'edge', 8)
        m.put(g, hull(petal(1.35, .30, .30), 'pearl', 'obsidian', trim='plum', bevel=.03), move(e*.62, .06, -.95) @ spin(-90, 'x'))
        m.put(g, stack([(.03, -.10), (.11, 0), (.03, .12)], 8, 'blush', bevel=0), move(e*.62, .20, .42))
    return m


CLUCK = [([(1218, -109), (1308, -109), (1291, -200), (1262, -270), (1218, -340)], None, 60), ([(1226, -154), (1275, -225), (1326, -312)], None, None),
         ([(1395, -66), (1384, -108)], None, None), ([(1346, -109), (1453, -109), (1449, -180), (1436, -195), (1396, -195)], None, 24),
         ([(1382, -135), (1416, -170)], None, None), ([(1355, -100), (1355, -230), (1471, -230), (1466, -318), (1450, -337), (1396, -337)], None, 26), ([(1330, -281), (1436, -281)], None, None)]
LEMON = dict(
    fur=('F28C02', 0., 1., .17), root=('BE6002', 0., 1.), tip=('FFB31A', 0., 1.), under=('E08604', 0., 1., .12),
    felt=('3A1C0C', 0., .95), thread=('F6DFA8', 0., .9, .16), cream=('FFF3D0', 0., .95, .24), eye=('080605', 0., .92), dot=('FFFFFF', 0., .4, 1.),
    beak=('FF7A12', 0., .55, .16), foot=('FF8416', 0., .60, .48), strap=('EED45A', 0., .80, .14), brass=('FFC24A', .75, .28, .22),
    pale=('3A1C0C', 0., .95), shade=('2A1208', 0., .95), gold=('54290F', 0., .9), ink=('F6DFA8', 0., .9, .16), jade=('3A1C0C', 0., .95),
    obsidian=('2A1208', 0., .95), edge=('54290F', 0., .9), frame=('2A1208', 0., .95), steel=('BAB8A8', 1., .20))


def ball(y):
    """Half width and half depth of the plush ball at a height: broad at the bottom, a little flat."""
    u = np.clip((y - .30)/5.60, 0., 1.)**.64
    k = (1 - abs(2*u - 1)**2.5)**(1/2.0) if 0 < u < 1 else 0.
    return 2.92*k, 2.02*k


def plush(x, y):
    """How far the ball bulges to the front at a point of its picture."""
    w, d = ball(y)
    return d*max(0., 1 - abs(x/max(w, .01))**2.4)**(1/2.4)


def yarn(strands, closed=False):
    """Strands of thick wool with round ends. A strand: (root, way, bend, length, half width, normal of the ball, how
    loose it is). `soft` keeps the place along the strand and how far the shader may move it. The light falls on them
    as on the ball, with only a little of their own shape, or they look like straw. Unless closed, the side towards the
    ball is left open."""
    s = Soup()
    s.soft = []
    angles = (pi/4, 3*pi/4, 5*pi/4, 7*pi/4) if closed else (-.25, pi/3, 2*pi/3, pi + .25)
    sides = range(4 if closed else 3)
    for root, way, bend, long, wide, up, loose in strands:
        side = unit(np.cross(way, up) + 1e-6)
        over = np.cross(side, way)
        rings = []
        for t, k in ((0., .90), (.62, 1.08), (.90, .68)):
            c = root + way*long*t + bend*long*t*t
            rings.append([(c + (side*cos(a) + over*sin(a))*wide*k, unit(up*1.25 + (side*cos(a) + over*sin(a))*.55 + way*.5*max(0., t - .8)), t) for a in angles])
        tip = (root + way*long*1.02 + bend*long, unit(up + way*.4), 1.)
        faces = [[a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]] for a, b in zip(rings, rings[1:]) for j in sides]
        for f in faces + [[rings[-1][j], rings[-1][(j + 1) % 4], tip] for j in sides]:
            f = f[::-1]
            s.add([q[0] for q in f], [q[1] for q in f], [(0, 0)]*len(f), [(0, 0)]*len(f), 'fur')
            s.soft.append([(q[2], q[2]*loose) for q in f])
    return s


def chick():
    """鸡: what the terrible lady was hiding: a round ball of wool that looks cross, with the strap of a bag."""
    m = Form('鸡', 'Chick', 3.10, .335, LEMON)
    m.cloth = True
    c = m.node('Body', (0, 3.10, 0), True, turn=360)
    ys = np.linspace(.42, 5.82, 15)
    around = np.linspace(0, tau, 21)[:-1]
    bow = lambda v: np.sign(v)*abs(v)**(1/1.2)
    m.put(c, FINE(Soup(), [[(ball(y)[0]*.90*bow(sin(-a)), y, ball(y)[1]*.90*bow(cos(a))) for a in around] for y in ys], 'under', 0, cap_fin='under', crease=60))
    rng = np.random.default_rng(12)
    def place(a, h):
        w, d = ball(h)
        return np.array((w*bow(sin(a)), h, d*bow(cos(a))))
    eyes = [np.array((e*.90, 3.95)) for e in (-1, 1)]
    beak = np.array((0, 3.78))
    fur = []
    for n, y in enumerate(np.arange(5.70, .40, -.25)):         # layers that hang over each other
        w, d = ball(y)
        count = int(4.36*(w + d)/2/.262) + 1
        for i in range(count):
            a = radians(-125 + 250*(i + (n % 2)*.5 + rng.uniform(-.2, .2))/count)
            h = y + rng.uniform(-.06, .06)
            p = place(a, h)
            up = unit(np.cross(place(a, h + .01) - place(a, h - .01), place(a + .02, h) - place(a - .02, h)))
            up = up*(1 if up @ (p - (0, 2.75, 0)) > 0 else -1)
            near = min([np.hypot(*(p[:2] - q)) - .36 for q in eyes] + [np.hypot(*(p[:2] - beak)) - .30]) if p[2] > 0 else 9
            if near < .02:
                continue
            comb = np.array((p[0]*.30, -1.5, .3*p[2]*max(0., h - 4.8)))
            face_ = np.clip(1 - near/.50, 0., 1.)                       # round the face it is short and lies away from it
            if face_:
                hub = min(eyes + [beak], key=lambda q: np.hypot(*(p[:2] - q)))
                comb = comb*(1 - face_) + np.array((*unit(p[:2] - hub), 0.))*1.5*face_
            comb = unit(comb - up*(comb @ up) + rng.normal(0, .13, 3))
            sign = p[2] > 0 and abs(p[0]) < 1.45 and .60 < h < 3.45     # and short under the character
            long = (.40 if sign else .74 - .30*face_)*rng.uniform(.85, 1.15)
            if p[2] > 0:                                        # nothing hangs over the eyes and the beak
                for q, r in ((eyes[0], .40), (eyes[1], .40), (beak, .42)):
                    if p[1] > q[1] and abs(p[0] - q[0]) < r + .12:
                        long = min(long, max(.20, 1.05*(np.hypot(*(p[:2] - q)) - r)))
            fur.append((p*(.95, 1, .95), unit(up*(.50 - .15*face_) + comb*.85), comb*.25 - up*.16 + np.array((0, -.12, 0))*(1 - face_), long, .152*rng.uniform(.88, 1.12), up, 1. - .8*max(face_, .6*sign)))
    for i in range(26):                     # the crown
        a, k = i*2.39996, .95*np.sqrt((i + .5)/26)
        p = np.array((sin(a)*k*1.45, 5.74 - .34*k*k, cos(a)*k*1.0))
        fur.append((p, unit((p[0]*.8, .42, p[2]*.9 + .1)), np.array((p[0]*.25, -.40, p[2]*.35)), rng.uniform(.40, .55), .165, unit((p[0]*.5, 1, .5)), .8))
    for e in (-1, 1):                       # the wool over the eyes is drawn down towards the middle: a cross look
        for i in range(5):
            x, y = .44 + .21*i, 4.27 + .085*i
            root = np.array((e*(x + .10), y + .30, plush(x, y) + .26))
            fur.append((root, unit((-e*.55, -.62, .30)), np.array((-e*.10, -.10, .02)), .31, .140, unit((0, .45, 1)), .05))
    m.put(c, yarn(fur))
    # The character: thick felt, sewn on a lighter patch of the same shape, following the belly.
    def belly(p):
        return np.array((p[0], p[1], p[2] + plush(p[0]*.94, max(p[1], .75)) + .30))
    before = len(m.nodes[c])
    patch = {f: 'cream' for f in ('pale', 'shade', 'gold', 'ink', 'jade', 'obsidian', 'frame', 'edge')}
    for row in written(CLUCK, 2.80, 0, 1.98, .235, slot=.045, deep=.12):
        row.finish = [patch.get(f, f) for f in row.finish]
        m.put(c, row, move(0, 0, -.02))
    for row in written(CLUCK, 2.66, 0, 1.98, .158, slot=.040, deep=.14):
        m.put(c, row, move(0, 0, .08))
    reshape(m.nodes[c][before:], belly)
    # ---- the face
    h = m.node('Head', (0, 3.9, 1.2), True, turn=80)
    for e in (-1, 1):
        f = move(e*.90, 3.95, plush(.90, 3.95) + .27) @ spin(e*10, 'y') @ spin(-8, 'x')
        m.put(h, stack([(.43, -.20), (.43, .04), (.38, .11), (.21, .15), (.004, .16)], 24, 'eye', bevel=0), f)
        m.put(h, stack([(.125, .08), (.108, .165), (.004, .175)], 12, 'dot', bevel=0), f @ move(.15, .13, .0))
    f = move(0, 3.66, plush(0, 3.66) + .16) @ np.diag((1.45, 1.05, 1.15, 1.))
    m.put(h, hull(((0, .20, .08, -.25, .05), (.16, .36, .34, -.25, .14), (.34, .33, .46, -.25, .16), (.62, .12, .34, -.20, .06), (.72, .03, .22, -.1, .01)), 'beak', 'beak', trim='beak', bevel=.05), f @ move(0, .34, 0))
    # ---- the tuft
    t = m.node('Tuft', (0, 5.80, .10), True, turn=80)
    rows = []
    for i in range(30):
        a, k = i*2.39996, np.sqrt((i + .5)/30)
        way = unit(np.array((sin(a)*k*.62, 1.0, cos(a)*k*.40)))
        rows.append((np.array((sin(a)*k*.26, 5.72, .10 + cos(a)*k*.22)), way, np.array((way[0]*.75, -.20*k, way[2]*.6)), rng.uniform(1.60, 2.15)*(1 - .25*k), .155, unit(way*(1, .4, 1) + np.array((0, .1, .7))), .9))
    m.put(t, yarn(rows, True))
    # A flake of the same wool, for effects; it is never shown on the body.
    k = m.node('Fluff', (0, 3, 0), True, turn=360, when='0')
    rows = []
    for i in range(14):
        y = 1 - 2*(i + .5)/14
        way = np.array((np.sqrt(1 - y*y)*cos(i*2.39996), y, np.sqrt(1 - y*y)*sin(i*2.39996)))
        rows.append((np.array((0, 3., 0)) + way*.10, way, rng.normal(0, .15, 3), rng.uniform(.40, .62), .165, way, 1.))
    m.put(k, yarn(rows, True))
    # ---- the strap with its buckles, and two feet that show only in a jump
    b = m.node('Strap', (0, 4.15, .15), True, turn=100)
    def band(path, wide):
        rings = []
        for i, q in enumerate(path):
            d = unit(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)])
            out = unit(np.array((q[0]*.8, q[1] - 3.4, 1.5*max(0., q[2]))))
            out = unit(out - d*(out @ d))
            across = np.cross(d, out)
            rings.append([q + across*x*wide + out*z*.05 for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        m.put(b, FINE(Soup(), rings, 'strap', 0, edge='strap', crease=30))
    path = []                               # from the buckles down and along the ground, well before the wool
    for a in np.linspace(0, pi, 31):
        x, down = np.sign(cos(a))*abs(cos(a))**.62, sin(a)**.62
        path.append(np.array(((3.18 + .22*sin(2*a if a < pi/2 else 2*pi - 2*a))*x, 3.05 - 2.88*down, .60 + 2.75*down**2.4)))
    band(path, .20)
    for e in (-1, 1):                       # a tab holds each buckle
        band([np.array(q)*(e, 1, 1) for q in ((2.35, 4.42, .35), (2.80, 4.38, .45), (3.10, 4.12, .55), (3.22, 3.68, .60))], .20)
    for e in (-1, 1):
        m.put(b, ring(.36, .13, .13, 14, 'brass', 'brass'), move(e*3.22, 3.36, .62) @ spin(e*24, 'y') @ np.diag((.95, 1.35, 1, 1)))
        m.put(b, wire([(e*3.54, 3.36, .48), (e*2.90, 3.36, .76)], .08, 'brass'))
    for side, e in (('L', -1), ('R', 1)):
        g = m.node('Foot' + side, (e*.80, 1.0, .20), True, turn=100)
        rod(m, g, [(e*.80, 1.5, .2), (e*.80, .52, .25)], .14, 'foot', 'foot', 8)
        for a in (-34, 0, 34):
            way = spin(a, 'y')[:3, :3] @ (0, 0, 1.)
            m.put(g, leaf(lambda t, way=way, e=e: np.array((e*.80, .50, .22)) + way*.80*t + np.array((0, -.06*t, 0)), prof((0, .14), (.6, .17), (1, .07)), flat(.11), spin(a, 'y')[:3, :3] @ (1., 0, 0), ('foot',)*4, edge='foot', stations=5, ridge=0, seam=0, bevel=.02))
    return m


FORMS = [granny, herald, imp, cloud, chick]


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
