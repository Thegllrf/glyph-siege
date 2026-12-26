"""The five that come once a game: 奶奶, 熙 with 区 inside it, 雨 with 鸡 inside it.

    Blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
        --python blender/xuan/rare.py -- [output.glb]

Built with the parts of ranks.py, but light enamel in colours of their own: they must not pass for soldiers.
Every form is a node with one mesh per piece that moves. game/specials/rare_rig.gd moves them by name.
Metres, y is the height above the board, +Z looks at the camera. The origin of a piece is its joint.
A piece with the extra `lean` hangs on the plate with the character, which tilts towards the camera.
Vertex data, read by game/specials/rare.gdshader: colour = paint with baked shadow, UV = (metallic, glow),
UV2.x = number of the lamp from 1, 0 for what always shines.
"""
import sys
from math import cos, pi, sin
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lords import *  # noqa: E402,F403

SILVER = 'E4E7EC', '8C929C'
SCARLET = 'D8281C', '7A0F0A'
LEEK, ROOT = ('58C23A', '1F6B1C'), ('F6F0E0', 'A9A08C')


class Form(Machine):
    """A machine of named pieces that stands upright on the board."""

    def __init__(self, name, node, pivot, enamel, light, bed, shade=.45):
        super().__init__(name, 0., light)
        self.node, self.pivot, self.enamel, self.bed, self.shade = node, pivot, enamel, bed, shade
        self.names = []

    def part(self, name, at, lean=False, **notes):
        super().part(at, lean=int(lean), **notes)
        self.names.append(name)

    def lamp(self, number):
        self.phase = float(number)

    def stroke(self, line, wide, breaks=(), base=0., scale=1.):
        """A dark bed, a bright enamel rail on each side and a wide channel of light between them."""
        p, h = np.array(line, float)*scale, np.array(wide, float)*scale/2
        self.bar(p, h + .035, base - .04, base + .05, .02, self.bed[0], self.bed, self.bed[1], .5)
        self.bar(p, h, base + .02, base + .13, .035, self.enamel[0], self.enamel[1:], self.enamel[2], .15, .30)
        q, w = piece(p, h, .035, .965)
        self.bar(q, np.maximum(w*.42, .012), base + .10, base + .145, .008, self.light, self.light, self.light, 0., 1.)

    def write(self):
        parts, names = self.parts, self.names
        root = bpy.data.objects.new(self.node, None)
        root['pivot'], root['character'] = self.pivot, self.size
        bpy.context.scene.collection.objects.link(root)
        verts, polys = [], []
        for p, *_ in self.faces:
            polys.append(range(len(verts), len(verts) + len(p)))
            verts += [Vector(q) for q in p]
        polys.append(range(len(verts), len(verts) + 4))
        verts += [Vector(q) for q in ((-4, 0, -4), (-4, 0, 4), (4, 0, 4), (4, 0, -4))]
        tree = BVHTree.FromPolygons(verts, [list(q) for q in polys])
        rng = np.random.default_rng(7)
        z, a = rng.random(40), rng.random(40)*2*pi
        local = np.stack([np.sqrt(z)*np.cos(a), np.sqrt(z)*np.sin(a), np.sqrt(1 - z)], 1)
        self.parts = []                     # so that cast() writes them upright
        for k, (at, notes) in enumerate(parts):
            self.cast(self.node + '_' + names[k], [f for f in self.faces if f[7] == k + 1], at, notes, tree, local)
            made = bpy.data.objects[self.node + '_' + names[k]]
            made.location, made.parent = (at[0], -at[2], at[1]), root


# ------------------------------------------------------------ parts

def ball(m, at, size, paint, rows=5, sides=10, metal=.3, glow=0.):
    (x, y, z), (a, b, c) = at, size
    rings = []
    for i in range(rows + 1):
        t = -pi/2 + pi*(i*.94 + .03*rows)/rows
        rings.append([(x + a*cos(t)*cos(u), y + b*sin(t), z - c*cos(t)*sin(u)) for u in (2*pi*(k + .5)/sides for k in range(sides))])
    m.loft(rings, paint, (True, True), metal, glow)


def disc(m, at, r, back, front, face, rim, side, sides=12, metal=.3, glow=0., bevel=.02):
    x, y, z = at
    o = [(cos(a)*r + x, sin(a)*r + y) for a in (2*pi*(k + .5)/sides for k in range(sides))]
    m.plate(o, z + back, z + front, bevel, face, rim, side, metal, glow)


def hoop(m, at, r, thick, paint, sides=14, metal=.6, glow=0., start=0., end=2*pi):
    x, y, z = at
    full = end - start > 6.2
    spots = [(x + cos(a)*r, y + sin(a)*r, z) for a in np.linspace(start, end, sides + 1)]
    tube(m, spots, [thick]*(sides + 1), paint, 5, (0, 0, 1), caps=(not full, not full), metal=metal, glow=glow)


# ------------------------------------------------------------ 奶奶

MILK = [([(68, -70), (31, -238), (108, -298)], [27, 29, 17]),
        ([(108, -141), (95, -215), (62, -288), (20, -340)], [25, 27, 25, 13]),
        ([(12, -141), (120, -141)], [26, 27]),
        ([(122, -99), (252, -99), (222, -191), (268, -191), (263, -304), (240, -336), (196, -335)], [26, 28, 27, 28, 28, 25, 15]),
        ([(166, -99), (163, -190), (141, -268), (98, -340)], [26, 28, 26, 13])]
HONEY, HONEY_LIT, HONEY_DEEP, CREAM = 'E89A14', 'FFD468', '8A4708', 'FFC850'
PLUM = '4A1E14', '241008'


def granny():
    """奶奶: a brisk old lady. Her coat is the two characters, she runs on little cloth shoes."""
    m = Form('奶奶', 'Granny', 1.16, (HONEY, HONEY_LIT, HONEY_DEEP), CREAM, PLUM)
    amber, edge = ('DE8416', '8C4708'), ('FFD064', 'B8690E')
    # ---- the coat with both characters
    m.part('Coat', (0, 1.16, 0), True)
    half = [(1.42, .44), (1.58, .80), (1.58, 1.60), (1.40, 2.00), (.70, 2.24), (.34, 2.30)]
    o = half + [(-x, y) for x, y in half[::-1]]
    ring = lambda k, z, y0=1.25: [(x*k, y0 + (y - y0)*k, z) for x, y in o]
    m.loft([ring(.55, -.86), ring(.86, -.66), ring(1., -.24), ring(1., -.08)], PLUM, (True, True), .3)
    for e in (-1, 1):                       # a lighter panel under each character, so that it reads on it
        m.plate([(e*.77 + x, y) for x, y in ((-.72, .47), (.62*1, .47), (.72, .80), (.72, 1.72), (.60, 1.92), (-.60, 1.95), (-.72, 1.80))],
                -.10, -.03, .03, '2A110B', (edge[1], PLUM[0]), PLUM[1], .3)
    m.bar([(-1.46, .47), (-.72, .41), (0, .45), (.72, .41), (1.46, .47)], [.06]*5, -.16, .05, .03, amber[0], edge, amber[1], .4)
    for i, x in enumerate(np.linspace(-1.38, 1.38, 13)):        # hem
        m.spike((x, .42, -.02), (x, .28 + .02*(i % 2), 0), .05, edge, .3)
    for y in (.72, 1.12, 1.52):             # knotted buttons down the middle
        m.bar([(-.10, y), (.10, y)], [.028, .028], -.04, .07, .012, SCARLET[0], SCARLET, SCARLET[1], .2)
        disc(m, (0, y, .06), .05, -.03, .05, HONEY_LIT, edge, amber[1], 8, .5)
    # ---- the shawl of plates
    scale_ = [(-.21, .20), (-.21, -.10), (-.12, -.25), (0, -.31), (.12, -.25), (.21, -.10), (.21, .20)]
    kept = m.frame
    for row, (n, far, drop, z) in enumerate(((8, 1.36, 0., .10), (7, 1.16, .14, .20))):
        for i in range(n):
            x = -far + 2*far*i/(n - 1)
            y = 2.20 - .17*abs(x)**1.7 + drop
            m.frame = kept @ move(x, y, z - .10*abs(x)) @ turn('y', x*26) @ turn('z', -x*13) @ turn('x', -14)
            tone = 'F2A81C' if (i + row) % 2 else 'B4560C'
            m.plate(scale_, -.05, .04, .03, tone, edge, amber[1], .2, .06)
            m.face([(-.045, -.10, .046), (0, -.17, .046), (.045, -.10, .046), (0, -.03, .046)], m.light, 0., 1.)
    for e in (-1, 1):                       # it hangs down over both arms
        for i, (x, y, long, z) in enumerate(((1.62, 1.90, .80, .02), (1.76, 1.78, .86, -.16), (1.72, 1.80, .92, -.38))):
            m.frame = kept @ move(e*x, y, z) @ turn('y', e*(30 + 24*i)) @ turn('z', e*7)
            tone = ('B4560C', 'F2A81C', 'B4560C')[i]
            m.plate(mirror([(-.20, -long), (.14, -long + .06), (.24, .0), (.06, .24), (-.20, .20)], e), -.06, .04, .035, tone, edge, amber[1], .2, .06)
            for k in range(4):
                a = -.15 + .10*k
                m.spike((e*a, -long + .02, 0), (e*a, -long - .15, .0), .034, (HONEY_LIT, amber[0]), .2)
    m.frame = kept
    disc(m, (0, 2.10, .30), .13, -.12, .05, SCARLET[0], edge, amber[1], 10, .2, .35)      # brooch
    m.frame = move(-.775, 1.17, 0)
    lines = [(p, w, ()) for p, w in MILK]
    m.carry(lines, 1.44, 1.)
    m.frame = move(.775, 1.17, 0)
    m.carry(lines, 1.44, 1.)
    m.frame = kept
    # ---- the head: silver bun with a pin, round glasses, a smile
    m.part('Head', (0, 2.30, .06), True)
    skin = 'FFCF8E', 'C97F3C'
    tube(m, [(0, 2.20, .0), (0, 2.42, .04)], [.13, .12], skin, 8)
    ball(m, (0, 2.62, .06), (.33, .31, .28), skin, 6, 12, .1, .10)
    ball(m, (0, 2.72, -.06), (.37, .30, .30), SILVER, 6, 12, .5)
    for e in (-1, 1):                       # hair parted in the middle
        m.limb((0, 2.92, .20), (e*.33, 2.66, .16), (.05, .11, .06), (.05, .08, .05), SILVER, (0, .4, 1), .5)
        m.limb((e*.33, 2.70, .14), (e*.35, 2.50, .10), (.07, .08, .03), (.06, .07, .03), SILVER, (e, 0, .6), .5)
        disc(m, (e*.135, 2.61, .33), .105, -.03, .02, 'FFE9B0', edge, amber[1], 12, 0., .45, .004)
        m.bar([(e*.135 + a, 2.61 + b) for a, b in ((-.062, -.022), (-.036, .024), (0, .040), (.036, .024), (.062, -.022))],
              [.010, .016, .018, .016, .010], .345, .362, .003, '4A1A08', ('4A1A08',)*2, '4A1A08', .1)
        hoop(m, (e*.135, 2.61, .345), .118, .021, ('FFE9A8', 'C98A1C'), 12, .7)
        disc(m, (e*.215, 2.475, .285), .05, -.02, .012, 'FF7A5A', ('FF7A5A',)*2, 'C24A30', 8, 0., .35, .006)
        tube(m, [(e*.36, 2.52, .06), (e*.37, 2.42, .07)], [.02, .045], ('46C890', '1C6B4C'), 6, metal=.2)
    m.bar([(-.03, 2.62), (.03, 2.62)], [.014]*2, .32, .355, .004, 'FFE9A8', ('FFE9A8',)*2, 'C98A1C', .6)
    m.bar([(-.095, 2.455), (-.05, 2.425), (0, 2.415), (.05, 2.425), (.095, 2.455)], [.008, .016, .019, .016, .008], .24, .345, .004, 'B3261A', ('D8402C',)*2, '7A0F0A', 0., .25)
    ball(m, (0, 3.02, -.10), (.20, .18, .19), SILVER, 5, 10, .5)
    hoop(m, (0, 2.90, -.08), .15, .03, SCARLET, 10, .2)
    tube(m, [(-.36, 3.12, -.02), (.32, 2.94, -.02)], [.016, .022], ('FFE08A', 'B8690E'), 6, metal=.7)
    ball(m, (.35, 2.93, -.02), (.055, .055, .055), SCARLET, 4, 8, .1, .5)
    # ---- the purse on her elbow, with the bill sticking out of it
    m.part('Purse', (1.86, 1.10, .20), True)
    x, y, z = 1.90, .70, .26
    for e in (-1, 1):
        tube(m, [(x + e*.17, y + .17, z), (x + e*.13, y + .34, z - .03), (1.86, 1.12, .18)], [.020]*3, edge, 5, metal=.7)
    m.frame = kept @ move(x + .02, y + .30, z - .02) @ turn('z', -9)
    m.plate([(-.15, -.20), (.15, -.20), (.15, .16), (.10, .13), (.05, .17), (0, .13), (-.05, .17), (-.10, .13), (-.15, .16)], -.012, .012, .006, 'FFF6DE', ('FFF6DE',)*2, 'C9B88E', 0., .45)
    for q in (.08, .03, -.02):
        m.bar([(-.11, q), (.02, q)], [.007]*2, .0, .017, .002, '8A4708', ('8A4708',)*2, '8A4708', 0.)
    m.plate([(.03, -.04), (.13, -.04), (.13, .06), (.03, .06)], .0, .020, .004, 'E0261A', ('E0261A',)*2, 'E0261A', 0., .45)
    m.frame = kept
    o = [(-.20, .16), (-.30, -.02), (-.29, -.20), (-.16, -.31), (.16, -.31), (.29, -.20), (.30, -.02), (.20, .16)]
    flat = lambda k, d: [(x + a*k, y + b*k, z + d) for a, b in o]
    m.loft([flat(.7, -.17), flat(1., -.08), flat(1., .08), flat(.7, .17)], ('F7B52A', '9C560A'), (True, True), .5)
    disc(m, (x, y - .09, z + .17), .135, -.03, .02, HONEY_LIT, edge, amber[1], 12, .5, .25)
    m.plate([(x - .045, y - .135), (x + .045, y - .135), (x + .045, y - .045), (x - .045, y - .045)], z + .17, z + .195, .003, '3A1408', ('3A1408',)*2, '3A1408', .2)
    m.bar([(x - .24, y + .17), (x + .24, y + .17)], [.035]*2, z - .10, z + .10, .02, HONEY_LIT, edge, amber[1], .6)
    for e in (-1, 1):
        ball(m, (x + e*.035, y + .225, z + .06), (.042, .042, .042), SCARLET, 4, 8, .1, .3)
    # ---- the arm with the stick
    m.part('Cane', (1.66, 1.62, -.10), True)
    m.limb((1.66, 1.66, -.12), (1.90, 1.12, .06), (.10, .12, .08), (.10, .11, .08), (amber[0], PLUM[0]), metal=.3)
    m.limb((1.90, 1.12, .06), (2.10, 1.05, .42), (.08, .09, .06), (.08, .08, .06), (amber[0], PLUM[0]), (0, 1, 0), .3)
    ball(m, (2.12, 1.06, .46), (.085, .08, .085), skin, 4, 8, .1, .05)
    wood_ = 'A8361A', '4E130A'
    tube(m, [(1.92, 1.02, .50), (1.93, 1.13, .50), (2.02, 1.19, .50), (2.13, 1.16, .50), (2.17, 1.04, .50), (2.19, .06, .56)], [.030, .036, .038, .038, .036, .028], wood_, 7, metal=.2)
    for h in (.90, .30):
        t = (1.04 - h)/.98
        tube(m, [(2.17 + .02*t, h + .03, .50 + .06*t), (2.17 + .02*t, h - .03, .50 + .06*t)], [.045]*2, edge, 7, metal=.7)
    tube(m, [(2.19, .08, .56), (2.19, .0, .56)], [.05, .062], ('4A4C54', '1C1D22'), 8, metal=.2)
    tube(m, [(2.03, 1.15, .53), (2.04, .98, .56), (2.04, .80, .55)], [.012, .035, .052], SCARLET, 6, metal=.1, glow=.12)
    # ---- the arm that pulls the shopping trolley
    m.part('Pull', (-1.66, 1.62, -.10), True)
    m.limb((-1.66, 1.66, -.12), (-1.88, 1.18, -.04), (.10, .12, .08), (.10, .11, .08), (amber[0], PLUM[0]), metal=.3)
    m.limb((-1.88, 1.18, -.04), (-2.02, 1.06, .24), (.08, .09, .06), (.08, .08, .06), (amber[0], PLUM[0]), (0, 1, 0), .3)
    ball(m, (-2.03, 1.06, .28), (.085, .08, .085), skin, 4, 8, .1, .05)
    # ---- the trolley itself, on two wheels
    m.part('Trolley', (-2.20, .15, -.02))
    x, z = -2.20, .06
    cloth, dark, line_ = 'C22A1E', '6E120C', 'FFC94A'
    m.frame = kept @ move(x, .15, z) @ turn('x', -10)
    box = lambda w, d, h: [(-w, h, d), (w, h, d), (w, h, -d), (-w, h, -d)]
    m.loft([box(.24, .15, .06), box(.29, .19, .14), box(.30, .20, .70), box(.27, .17, .76)], (cloth, dark), (True, True), .1)
    for u in (-.16, .0, .16):               # checks
        m.bar([(u, .15), (u, .70)], [.022]*2, .19, .212, .003, line_, (line_,)*2, line_, .1, .10)
    for v in (.26, .42, .58):
        m.bar([(-.295, v), (.295, v)], [.022]*2, .19, .214, .003, line_, (line_,)*2, line_, .1, .10)
        for e in (-1, 1):
            m.face([(e*.302, v - .022, .19*e), (e*.302, v - .022, -.19*e), (e*.302, v + .022, -.19*e), (e*.302, v + .022, .19*e)], line_, .1, .1)
    for e in (-1, 1):                       # frame and handle
        tube(m, [(e*.20, .0, -.20), (e*.20, .86, -.21), (e*.12, 1.0, .10)], [.020]*3, SILVER, 5, metal=.8)
    tube(m, [(-.14, 1.0, .10), (.14, 1.0, .10)], [.032]*2, ('3A1408', '1C0804'), 6, metal=.2)
    for a, b, c, s in ((-.17, .02, -.10, 1.), (-.08, -.05, .02, 1.15), (-.13, .06, .07, .9)):       # leeks
        root, tip = np.array((a, .70, b)), np.array((a + c*.5, 1.02*s, b))
        tube(m, [root, tip], [.036, .040], ROOT, 7, metal=.05, glow=.08)
        for k in (-1, 0, 1):
            m.spike(tip - (0, .03, 0), tip + (c + k*.13, .36*s - .06*abs(k), .05*k), .040, LEEK, .05, .10)
    ball(m, (.13, .82, .02), (.095, .17, .095), ('F77A2A', 'A33A08'), 5, 8, .05, .08)       # a carrot
    for k in (-1, 0, 1):
        m.spike((.13, .96, .02), (.13 + k*.09, 1.18 - .04*abs(k), .02), .03, LEEK, .05, .10)
    m.frame = kept
    # ---- wheels and shoes
    for name, e in (('WheelL', -1), ('WheelR', 1)):
        m.part(name, (x + e*.30, .15, z - .10), on='Trolley')
        kept = m.frame
        m.frame = move(x + e*.30, .15, z - .10) @ turn('y', 90)
        disc(m, (0, 0, 0), .15, -.035, .035, '2A2B31', ('55585F', '1C1D22'), '1C1D22', 14, .3)
        disc(m, (0, 0, 0), .095, -.045, .045, HONEY_LIT, edge, amber[1], 12, .5)
        for k in range(3):
            a = k*pi/3
            m.bar([(-cos(a)*.09, -sin(a)*.09), (cos(a)*.09, sin(a)*.09)], [.012]*2, -.055, .055, .003, SCARLET[0], SCARLET, SCARLET[1], .2)
        m.frame = kept
    for name, e in (('FootL', -1), ('FootR', 1)):
        m.part(name, (e*.40, .58, -.12))
        tube(m, [(e*.40, .60, -.12), (e*.41, .17, -.02)], [.15, .095], ('FFF4DC', 'B59C78'), 8, metal=.05, glow=.05)
        shoe = lambda k, h, back=-.18, front=.40: [(e*.41 + a*k, h, b) for a, b in
                                                   ((-.10, back), (-.145, .10), (-.13, front - .10), (-.06, front), (.06, front), (.13, front - .10), (.145, .10), (.10, back))]
        m.loft([shoe(1.08, .0), shoe(1.08, .05)], ('FFF4DC', 'C9B88E'), (True, True), .05)
        m.loft([shoe(1., .05), shoe(1.02, .12), shoe(.72, .22, -.15, .30)], SCARLET, (True, True), .1)
        for k in range(5):                  # a flower on the toe
            a = 2*pi*k/5
            ball(m, (e*.41 + cos(a)*.05, .205, .22 + sin(a)*.05), (.030, .022, .030), ('FFD86A', 'B8690E'), 3, 6, .1, .4)
    return m


FORMS = [granny]

if __name__ == '__main__':
    forge(FORMS, 'game/specials/rare.glb')
