"""Block-out of the new 炮: a heavy siege gun on tracks. Shapes only, no detail, no bake.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/cannon_block.py -- <output folder>

Writes block.png: above the present 炮, below the new one; from the front, in the high view of the game, both as silhouettes.
The game leans a machine back by 32 degrees in the high view. A deep body would sink into the board, so here only
the character leans: it is the front plate (Armor), hinged at HINGE. Bed, tracks, turntable and trails stay level.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import *

# The strokes and the furnace of the present model, without running it.
old = {'__file__': str(Path(__file__).resolve().parent / 'cannon.py'), '__name__': 'old'}
exec(Path(old['__file__']).read_text().split("\nrun('cannon'")[0], old)

FLOOR = -3.10
HINGE = np.array((0, -2.35, .05))
TURN = np.array((.10, 1.55, -3.55))      # the axis of the turntable, at its foot
GUN = TURN + (0, 1.40, 0)                # the trunnion
AIM = unit((.80, .40, .45))
LEVEL = ('Bed', 'ShinL', 'ShinR', 'Head', 'RailR', 'RailL', 'FinL', 'FinR')
BACK, UP = (0, 0, -1), (0, 1, 0)


def back(x, y, z):
    """A frame whose sections run to the rear: (distance, half width, up, down, ridge)."""
    return bone((x, y, z), (x, y, z - 1), UP)


def box(poly, x0, x1, fin='obsidian', edge='edge', bevel=.03):
    """A side view, points of (forward, up), as a solid between x0 and x1."""
    return plate([(-z, y) for z, y in poly], x0, x1, fin, edge=edge, bevel=bevel), spin(90, 'y')


def shield(m):
    """The front plate: the furnace on the left, a calm dark wall behind 包 on the right."""
    old['character'](m, 0.)
    old['furnace'](m, 0.)
    del m.nodes['Armor'][-4:]            # the exhausts stood where the gun turns
    m.put('Armor', plate([(-2.05, -2.25), (2.15, -2.25), (2.35, -1.7), (2.35, 1.5), (1.95, 1.98), (.35, 1.98), (-.05, 1.35), (-2.05, 1.0), (-2.35, .5), (-2.35, -1.6)], -.95, -.42, 'obsidian', edge='gold', bevel=.05))
    for y in (1.14, .43, -.28, -1.07):
        m.put('Armor', wire([(.62, y, -.36), (2.0, y, -.36)], .06, 'ink'))


def bed(m):
    m.joint('Bed', HINGE)
    # A wedge below the leaning plate, the engine deck, the socket of the turntable.
    m.put('Bed', *box([(.15, -2.75), (.15, -2.25), (-2.55, .10), (-5.10, .10), (-5.75, -.75), (-5.75, -2.0), (-5.1, -2.75)], -1.95, 1.95))
    m.put('Bed', stack([(1.75, 0), (1.62, .75), (1.45, 1.45)], 8, 'obsidian', edge='edge', turn=pi/8, bevel=.04), move(TURN[0], .10, TURN[2]) @ spin(-90, 'x'))
    for x in (-1.15, 1.35):
        m.put('Bed', vents(5, .8, .22, light='ember'), move(x, .12, -4.75) @ spin(-90, 'x'))
    for x in (-1.5, 1.5):
        m.put('Bed', stack([(.26, 0), (.26, .7), (.20, .78)], 10, 'frame', edge='gold'), move(x, -.9, -5.55) @ spin(180, 'y'))
        m.put('Bed', stack([(.19, .79), (.19, .80)], 10, 'ember', bevel=0), move(x, -.9, -5.55) @ spin(180, 'y'))


def tracks(m):
    for e, side in ((-1, 'L'), (1, 'R')):
        node, x0, x1 = 'Shin' + side, 2.45, 3.40
        m.joint(node, (e*2.9, -2.2, -2.6))
        span = lambda a, b: (min(e*a, e*b), max(e*a, e*b))
        m.put(node, *box([(.55, -1.75), (.20, -1.40), (-5.45, -1.40), (-5.95, -1.85), (-5.95, -2.35), (-5.2, FLOOR), (-.25, FLOOR), (.60, -2.35)], *span(x0, x1), 'frame'))
        # Skirt armour above the wheels and a jade bow on each track.
        m.put(node, *box([(.75, -1.70), (.35, -1.22), (-5.55, -1.22), (-6.1, -1.75), (-6.05, -2.05), (.72, -2.05)], *span(x0 - .06, x1 + .14), 'obsidian', 'gold'))
        m.put(node, *box([(.95, -2.0), (.40, -1.12), (-.65, -1.12), (-.65, -2.05), (.6, -2.40)], *span(x0 - .10, x1 + .20), 'jade', 'gold'))
        for i in range(5):
            m.put(node, hub_(.47, .30), move(e*(x1 + .02), FLOOR + .52, -.55 - 1.08*i))
        for i in range(14):
            m.put(node, plate([(e*2.92 - .50, -.07), (e*2.92 + .50, -.07), (e*2.92 + .50, .07), (e*2.92 - .50, .07)], 0, .09, 'edge', bevel=0), move(0, FLOOR - .02, -.35 - .36*i) @ spin(90, 'x'))


def hub_(r, n):
    return old['hub'](r, n)


def turret(m):
    m.joint('Head', TURN)
    f = move(*TURN) @ spin(-90, 'x')
    m.put('Head', stack([(1.52, 0), (1.60, .06), (1.60, .26), (1.40, .36)], 20, 'obsidian', edge='gold', bevel=.03), f)
    m.put('Head', stack([(1.55, -.05), (1.55, .0)], 20, 'ember', bevel=0), f)
    # Two cheeks carry the trunnion. They stand along the gun.
    flat = unit((AIM[0], 0, AIM[2]))
    yaw = move(*TURN) @ spin(np.degrees(np.arctan2(flat[0], flat[2])), 'y')
    for e in (-1, 1):
        side = plate([(-1.15, .30), (1.0, .30), (.42, 1.72), (-.42, 1.72)], e*.86 - .14, e*.86 + .14, 'jade', edge='gold', bevel=.04)
        m.put('Head', side, yaw @ spin(-90, 'y'))
        m.put('Head', hub_(.34, .30), yaw @ move(e*1.05, 1.40, 0))
    m.put('Head', stack([(.62, 0), (.62, .55), (.42, .75)], 8, 'obsidian', edge='gold', bevel=.03), yaw @ move(0, .1, -1.05) @ spin(-90, 'x'))


def gun(m):
    m.joint('RailR', GUN, 'Head')
    f = bone(GUN, GUN + AIM, UP)
    along = lambda d: f @ move(0, -d, 0)
    z_way = lambda d: along(d) @ spin(90, 'x')
    # Breech with a heavy block, the cradle, a recoil cylinder above and two below.
    m.put('RailR', hull(((-2.05, .42, .40, -.42, .02), (-1.80, .66, .60, -.62, .05), (-.70, .70, .62, -.64, .05), (.55, .60, .56, -.58, .05), (.95, .46, .46, -.46, .02)), bevel=.04), f)
    m.put('RailR', plate([(-.80, -.50), (.80, -.50), (.80, .50), (-.80, .50)], -.22, .22, 'jade', edge='gold', bevel=.05), z_way(-1.45))
    m.put('RailR', stack([(.44, 0), (.44, .10), (.30, .16)], 12, 'ember', edge='gold'), along(-2.04) @ spin(-90, 'x'))
    for x, z, n in ((0, .74, 2.3), (-.50, -.46, 2.6), (.50, -.46, 2.6)):
        m.put('RailR', stack([(.17, 0), (.17, n), (.10, n + .06)], 10, 'frame', edge='gold', bevel=.01), f @ move(x, .5, z) @ spin(90, 'x'))
    m.put('RailR', stack([(.50, .8), (.50, 2.5), (.42, 2.7)], 10, 'obsidian', edge='edge', bevel=.03), z_way(0))
    for d in (1.25, 1.65, 2.05):
        m.put('RailR', stack([(.515, 0), (.515, .10)], 10, 'ember', bevel=0), z_way(d))
    m.put('RailR', stack([(.375, 2.6), (.35, 4.4), (.31, 5.35)], 12, 'obsidian', edge='edge', bevel=.02), z_way(0))
    for d in (2.72, 4.35):
        m.put('RailR', stack([(.40, 0), (.44, .04), (.44, .14), (.40, .18)], 12, 'gold', bevel=0), z_way(d))
    # Muzzle brake: two baffles with an open slot between them.
    for d in (5.25, 5.78):
        m.put('RailR', hull(((0, .34, .33, -.33, .0), (.08, .66, .46, -.46, .0), (.34, .66, .46, -.46, .0), (.40, .50, .40, -.40, .0)), bevel=.03), along(d))
    m.put('RailR', stack([(.30, 5.6), (.30, 6.26)], 12, 'ember', bevel=0), z_way(0))


def feed(m):
    """The furnace feeds the gun: glowing shells wait on the left deck."""
    m.joint('RailL', (-1.55, .10, -2.6))
    m.put('RailL', *box([(-1.75, -.55), (-1.75, .30), (-3.9, .55), (-3.9, -.55)], -2.35, -1.80, 'jade', 'gold'))
    for i in range(4):
        f = move(-2.08, .42 + .06*i, -2.05 - .52*i) @ spin(-90, 'x')
        m.put('RailL', stack([(.21, 0), (.21, .60)], 10, 'obsidian', edge='gold'), f)
        m.put('RailL', stack([(.20, .60), (.15, .90), (.03, 1.12)], 10, 'ember', bevel=0), f)


def spades(m):
    """Two trails behind and out to the side, each with a blade that bites into the board."""
    for e, side in ((-1, 'L'), (1, 'R')):
        node = 'Fin' + side
        root, tip = np.array((e*1.75, -1.35, -5.35)), np.array((e*3.95, FLOOR + .25, -7.15))
        m.joint(node, root)
        m.put(node, hub_(.36, .6), move(*root))
        n = dist(root, tip)
        m.put(node, hull(((0, .24, .24, -.22, .03), (n*.5, .32, .28, -.24, .04), (n, .20, .16, -.16, .02)), bevel=.03), bone(root, tip, UP))
        turn = move(*tip) @ spin(np.degrees(np.arctan2(tip[0] - root[0], tip[2] - root[2])), 'y')
        m.put(node, plate([(-.75, -.42), (.75, -.42), (.60, .55), (-.60, .55)], -.08, .08, 'jade', edge='gold', bevel=.03), turn @ spin(-12, 'x'))


def make(_o):
    m = Machine()
    shield(m), bed(m), tracks(m), turret(m), gun(m), feed(m), spades(m)
    return m


def build(machine):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    mats = [solid_material(f)[0] for f in SOLID] + [lamp_material(f) for f in LIGHTS]
    top, objects = assemble(machine, machine, lambda _, mesh: [mesh.materials.append(x) for x in mats])
    points = np.vstack([p.verts for q in machine.nodes.values() for p in q])
    print('size', np.ptp(points, 0).round(2), 'from', points.min(0).round(2))
    return top, objects


def lean(top, objects, degrees):
    """The mount of the game, and the level parts turned back about the hinge."""
    from mathutils import Matrix
    tilt = Matrix.Rotation(radians(-degrees), 4, 'X')
    stand = Matrix.Rotation(radians(90), 4, 'X')
    about = Matrix.Translation(Vector(HINGE)) @ tilt.inverted() @ Matrix.Translation(-Vector(HINGE))
    top.matrix_world = stand @ tilt
    for name in LEVEL:
        o = objects.get(name)
        if o and 'Bed' in objects and (o.parent is top):
            o.matrix_local = about @ Matrix.Translation(o.location)
    bpy.context.view_layer.update()


def views(machine, folder):
    top, objects = build(machine)
    sky = bpy.data.worlds.new('Dusk')
    bpy.context.scene.world = sky
    sky.use_nodes = True
    sky.node_tree.nodes['Background'].inputs[0].default_value = (.16, .19, .20, 1)
    for at, power, tint, size in (((-6, -9, 9), 2200, 'FFF4E4', 5), ((9, -8, 3), 900, 'CDEBEE', 5), ((4, 9, 8), 1800, 'E2FFF8', 5), ((0, -2, 13), 1200, 'FFFFFF', 6)):
        lamp('AREA', at, power, tint, size)
    out = []
    lean(top, objects, 0)
    out.append(shoot(folder, (0, -40, .7), (0, 0, .7), 50, SIZE, 14, True, 13.5))
    lean(top, objects, 32)
    d, at = 40, np.array((0, 1.6, .3))
    out.append(shoot(folder, at + d*np.array((0, -cos(radians(44)), sin(radians(44)))), at, 50, SIZE, 14, True, 13.5))
    return out


SIZE = (800, 680)
folder = Path(sys.argv[sys.argv.index('--') + 1])
folder.mkdir(parents=True, exist_ok=True)
bpy.context.scene.render.threads_mode, bpy.context.scene.render.threads = 'FIXED', 6
rows, ground = [], srgb('313F3B')
for machine in (old['gunner'](0.), make(0.)):
    shots = views(machine, folder)
    flat_ = [develop(v[..., :3] + ground*(1 - v[..., 3:]), False) for v in shots]
    dark = [1 - np.repeat(v[..., 3:], 3, 2)*.97 for v in shots]
    rows.append(np.hstack([flat_[0], flat_[1], dark[0], dark[1]]))
save(folder / 'block.png', np.vstack(rows[::-1]))     # the first row of an image is the bottom one
