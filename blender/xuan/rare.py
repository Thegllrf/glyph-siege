"""鸡, the plush toy inside 雨. (雨, 熙, 奶奶 and 区 are made in blender/bone/rare.py.)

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


def rod(m, node, points, r, fin='obsidian', edge='edge', sides=8):
    """A tube through 3D points."""
    p, rings = np.array(points, float), []
    for i in range(len(p)):
        t = unit(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)])
        n = unit(np.cross(t, (0, 0, 1) if abs(t[2]) < .9 else (1, 0, 0)))
        b, w = np.cross(n, t), r[i] if isinstance(r, (list, tuple)) else r
        rings.append([p[i] + (n*cos(a) + b*sin(a))*w for a in (tau*j/sides for j in range(sides))])
    m.put(node, loft(Soup(), rings, fin, .008, edge=edge, crease=50))


# ------------------------------------------------------------ 鸡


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


FORMS = [chick]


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
