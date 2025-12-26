"""炼狱: 熔炉. The board as an iron platform over the metal, and the hall of the foundry behind it.

Blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python blender/arenas/foundry.py
"""
import math
import os
import sys

from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from cast import Cast, move, turn  # noqa: E402

OUT = os.path.join(HERE, "../../game/scene/foundry")
SPAN = 2.4

NEAR = {
    "ink": ("0f1113", .2, 0), "iron": ("24282b", .35, 0), "iron2": ("31363a", .35, 0), "steel": ("596167", .6, 0),
    "bronze": ("7a5526", .7, 0), "gold": ("b98d44", .75, 0), "rust": ("4a2f22", .2, 0), "lamp": ("ffd59a", 0, .85),
    "fire": ("ff9a3c", 0, .9), "jade": ("3df5d8", 0, 1),
}
FAR = {
    "iron": ("3d4044", .75, 0), "iron2": ("4c4f53", .75, 0), "dark": ("222427", .75, 0), "rust": ("5c4034", .75, 0),
    "bronze": ("7d6238", .75, 0), "gilt": ("a98850", .75, 0), "lamp": ("ffc070", 0, .8), "melt": ("ffd08a", 0, 1),
    "hot": ("ff8a3a", 0, .42), "warm": ("8a4030", 0, .10),
}


def ring(c, coat, x, y, z, r, tall, n=10, out=.04):
    """A band around a pipe or a tower."""
    c.lathe(coat, [(r, y - tall / 2), (r + out, y - tall / 2), (r + out, y + tall / 2), (r, y + tall / 2)], n, (x, 0, z))


def bar(c, coat, a, b, wide, deep=None):
    """A straight beam of square section between two points."""
    a, b = Vector(a), Vector(b)
    along = (b - a).normalized()
    side = along.cross(Vector((0, 1, 0)) if abs(along.y) < .98 else Vector((1, 0, 0))).normalized()
    up = side.cross(along)
    home = c.frame
    c.frame = home @ Matrix.Translation((a + b) / 2) @ Matrix((side, up, -along)).transposed().to_4x4()
    c.box(coat, (0, 0, 0), (wide, deep or wide, (b - a).length), floor=True, tint=c.vary(.1))
    c.frame = home


# ---------------------------------------------------------------- near

def pipe(c, coat, a, b, y, z, r):
    c.tube(coat, [(a, y, z), (b, y, z)], r, 8, tint=c.vary(.08), caps=False)


def gantry(c, side):
    c.frame = turn(side * math.pi / 2)
    south = side == 0
    c.box("bronze", (0, -.03, 14.46), (28.9, .10, .07), .012)
    for i in range(12):
        x = (i - 5.5) * SPAN
        c.box("iron" if i % 2 else "iron2", (x, -.22, 15.03), (2.36, .46, 1.02), .05, tint=c.vary())
        c.box("ink", (x, .02, 14.90), (2.20, .07, .58), .02)
        for k in range(5):  # Slots of the grating, and rivets along the edge.
            c.box("steel", (x + (k - 2) * .43, .06, 14.90), (.07, .02, .50))
            c.box("steel", (x + (k - 2) * .47, .035, 14.58), (.07, .05, .07), .02)
    if south:
        for i in range(13):
            x = (i - 6) * SPAN
            c.box("iron2", (x, .10, 15.40), (.34, .26, .40), .05)
            c.box("fire" if i % 3 == 0 else "ink", (x, .10, 15.18), (.14, .10, .06))
        pipe(c, "rust", -14.4, 14.4, .06, 15.40, .10)
        return
    for i in range(13):
        x = (i - 6) * SPAN
        if abs(x) < 1 and side in (1, 3):
            continue
        # A post of rolled steel with a caged lamp on every second.
        c.box("iron2", (x, .46, 15.40), (.36, .92, .12), .02)
        c.box("iron", (x, .46, 15.27), (.10, .92, .20))
        c.box("iron2", (x, .46, 15.16), (.36, .92, .07), .02)
        c.box("ink", (x, .95, 15.32), (.46, .08, .46), .02)
        if i % 2 == 0:
            c.lathe("lamp", [(.11, .99), (.13, 1.08), (.13, 1.24), (.08, 1.32)], 8, (x, 0, 15.32), lid=True)
            for k in range(4):
                a = math.pi / 4 + k * math.pi / 2
                c.box("ink", (x + math.sin(a) * .17, 1.15, 15.32 + math.cos(a) * .17), (.035, .34, .035))
            c.lathe("ink", [(.24, 1.31), (.20, 1.36), (.05, 1.44)], 8, (x, 0, 15.32), lid=True)
    # Two pipes and a plate rail between the posts, with flanges and valves.
    for part in (-1, 1):
        a, b = (part * 14.4, part * (1.9 if side in (1, 3) else 0))[::part]
        pipe(c, "rust", a, b, .30, 15.40, .15)
        pipe(c, "steel", a, b, .66, 15.40, .085)
    for i in range(12):
        x = (i - 5.5) * SPAN
        if abs(x) < 2.5 and side in (1, 3):
            continue
        for y, r in ((.30, .15), (.66, .085)):
            home = c.frame
            c.frame = home @ move(x + .5, y, 15.40) @ Matrix.Rotation(math.pi / 2, 4, "Z")
            c.lathe("iron2", [(r, -.10), (r + .07, -.10), (r + .07, -.02), (r + .05, 0), (r + .07, .02), (r + .07, .10), (r, .10)], 8)
            c.frame = home
        if i % 4 == 1:
            c.box("iron2", (x - .3, .50, 15.18), (.12, .30, .12), .02)
            c.lathe("bronze", [(.15, .66), (.20, .68), (.20, .72), (.15, .74)], 8, (x - .3, 0, 15.18), lid=True)
    under(c, side)


def under(c, side):
    """The platform stands on trusses that go down into the glow."""
    c.box("iron", (0, -.72, 15.62), (30.2, .54, .34), .05)
    c.box("iron2", (0, -.42, 15.70), (30.6, .10, .56), .02)
    c.box("iron2", (0, -1.02, 15.70), (30.6, .10, .56), .02)
    for i in range(0, 13, 2):
        x = (i - 6) * SPAN
        for k in (-1, 1):
            bar(c, "iron", (x + k * .42, -1.0, 15.7), (x + k * .62, -10, 16.6), .22)
        for k in range(4):
            y0, y1 = -1.2 - k * 2.1, -3.3 - k * 2.1
            z0, z1 = 15.74 + k * .21, 15.95 + k * .21
            bar(c, "iron2", (x - .45, y0, z0), (x + .50, y1, z1), .10)
            bar(c, "iron2", (x + .45, y0, z0), (x - .50, y1, z1), .10)
    for i in range(6):
        x = (i - 2.5) * SPAN * 2
        bar(c, "iron", (x - 2.0, -1.1, 15.7), (x, -4.6, 15.9), .16)
        bar(c, "iron", (x + 2.0, -1.1, 15.7), (x, -4.6, 15.9), .16)
        bar(c, "iron2", (x - 1.9, -4.6, 15.9), (x + 1.9, -4.6, 15.9), .18)
        c.box("iron", (x, -4.6, 15.98), (.5, .5, .2), .05)
    if side in (1, 3):
        sluice(c)


def sluice(c):
    """The end of the quench: a gate with a wheel, and the water runs off below."""
    for k in (-1, 1):
        c.box("iron2", (k * 1.72, .62, 15.40), (.34, 1.30, .56), .05)
        c.box("bronze", (k * 1.72, 1.29, 15.40), (.42, .08, .64), .02)
    c.box("iron", (0, 1.06, 15.40), (3.3, .26, .34), .04)
    c.box("ink", (0, .34, 15.40), (3.1, .56, .14))
    for k in range(-2, 3):
        c.box("steel", (k * .6, .34, 15.31), (.08, .54, .06))
    c.tube("steel", [(0, .5, 15.40), (0, 1.56, 15.40)], .05, 6)
    c.lathe("bronze", [(.36, 1.52), (.44, 1.54), (.44, 1.60), (.36, 1.62)], 12, (0, 0, 15.40))
    c.lathe("bronze", [(.36, 1.62), (.35, 1.52)], 12, (0, 0, 15.40))
    for k in range(3):
        a = k * math.pi / 3
        bar(c, "bronze", (math.sin(a) * .38, 1.57, 15.40 + math.cos(a) * .38), (-math.sin(a) * .38, 1.57, 15.40 - math.cos(a) * .38), .05)
    for k in (-1, 0, 1):
        c.tube("iron2", [(k * .95, -.25, 15.5), (k * .95, -.30, 15.95), (k * .95, -.62, 16.18), (k * .95, -1.0, 16.2)], .24, 8, caps=False)


def cupola(c, side):
    """The corner towers: small furnaces behind, winches in front."""
    c.frame = turn(side * math.pi / 2) @ move(15.7, 0, 15.7)
    if side in (1, 2):
        c.frame = c.frame @ move(1.0, 0, 1.0)
        c.lathe("iron", [(2.5, -9), (2.3, -.9), (2.3, -.1), (2.2, 0)], 12, lid=True)
        c.lathe("rust", [(1.62, 0), (1.66, .5), (1.60, 1.9), (1.20, 2.9), (.78, 3.5), (.74, 5.2)], 14)
        for y, r in ((.30, 1.65), (1.05, 1.64), (1.85, 1.60)):
            ring(c, "iron2", 0, y, 0, r, .16, 14, .07)
        ring(c, "bronze", 0, 2.90, 0, 1.18, .14, 14, .08)
        ring(c, "iron2", 0, 3.55, 0, .78, .18, 14, .08)
        ring(c, "iron2", 0, 5.1, 0, .74, .22, 14, .10)
        c.lathe("fire", [(.72, 5.18), (.30, 5.24)], 14, lid=True)
        for k in range(12):
            a = k * math.pi / 6
            home = c.frame
            c.frame = home @ turn(a)
            c.box("iron", (0, 1.02, 1.68), (.12, 2.0, .12), .02)
            if k % 3 != 1:
                c.box("ink", (0, .68, 1.58), (.46, .44, .20))
                c.box("fire", (0, .68, 1.66), (.30, .26, .10))
                c.box("ink", (0, .68, 1.70), (.05, .30, .05))
            c.frame = home @ turn(a + math.pi / 12)
            c.box("fire", (0, 2.40, 1.36), (.12, .34, .10))
            c.frame = home
        c.tube("steel", [(-1.5, .6, .9), (-2.0, .6, 1.2), (-2.1, 1.6, 1.3), (-2.0, 3.0, 1.2), (-1.0, 3.7, .6), (-.6, 3.9, .4)], .16, 8)
    else:
        c.lathe("iron", [(1.25, -9), (1.1, -1.4), (1.1, .02), (1.02, .08)], 10, lid=True)
        for k in (-1, 1):
            c.box("iron2", (k * .52, .40, 0), (.12, .66, .70), .03)
        c.tube("rust", [(-.46, .44, 0), (.46, .44, 0)], .26, 10)
        for k in range(5):
            home = c.frame
            c.frame = home @ move((k - 2) * .17, .44, 0) @ Matrix.Rotation(math.pi / 2, 4, "Z")
            c.lathe("steel", [(.27, -.05), (.33, 0), (.27, .05)], 10)
            c.frame = home
        c.box("lamp", (0, .86, 0), (.22, .14, .22), .03)
        c.box("ink", (0, .76, 0), (1.2, .06, .34), .02)


def near():
    c = Cast(NEAR, 41)
    for side in range(4):
        gantry(c, side)
    for side in range(4):
        cupola(c, side)
    c.frame = Matrix.Identity(4)
    # Chains that hold the platform, down to the sea and up into the dark.
    for x, z, to in ((-17.6, -17.6, (-31, 15, -33)), (17.6, -17.6, (31, 15, -33)), (-16.6, -6.0, (-29, -9.5, -11)), (16.6, -6.0, (29, -9.5, -11)),
            (-16.6, 7.2, (-28, -9.5, 11)), (16.6, 7.2, (28, -9.5, 11)), (-7.2, -16.4, (-10, -9.5, -28)), (7.2, -16.4, (10, -9.5, -28))):
        big = to[1] > 0
        c.box("iron2", (x, -.5 if not big else 0, z), (.9, .6, .9), .08, floor=True)
        c.chain(("steel", "iron2"), (x, -.5 if not big else .3, z), to, 1.6 if not big else 2.6, 1.35 if big else 1.05, .20 if big else .15, .34 if big else .25)
    c.save(os.path.join(OUT, "rim.glb"), False, 1.3, 2.6)


# ---------------------------------------------------------------- far

def column(c, x, z, tall, wide=3.0):
    """A riveted pillar of the hall: four posts, lattice between them."""
    c.frame = move(x, 0, z)
    h = wide / 2
    c.box("iron", (0, -13, 0), (wide * 1.7, 6, wide * 1.7), .4, .3)
    for a in (-1, 1):
        for b in (-1, 1):
            c.box("iron2", (a * h, (tall - 14) / 2, b * h), (.62, tall + 14, .62))
    n = round((tall + 10) / 4.2)
    for k in range(n):
        y0, y1 = -10 + k * 4.2, -10 + (k + 1) * 4.2
        c.box("iron", (0, y0, 0), (wide + .7, .5, wide + .7), floor=True)
        for face in range(4):
            home = c.frame
            c.frame = home @ turn(face * math.pi / 2)
            bar(c, "iron", (-h, y0, h), (h, y1, h), .30, .16)
            bar(c, "iron", (h, y0, h), (-h, y1, h), .30, .16)
            c.frame = home
    c.frame = Matrix.Identity(4)


def girder(c, a, b, deep):
    """A lattice girder from a to b."""
    a, b = Vector(a), Vector(b)
    down = Vector((0, -deep, 0))
    bar(c, "iron2", a, b, .9, .6)
    bar(c, "iron2", a + down, b + down, .9, .6)
    n = max(2, round((b - a).length / (deep * 1.3)))
    for i in range(n):
        p, q = a.lerp(b, i / n), a.lerp(b, (i + 1) / n)
        m = (p + q) / 2
        bar(c, "iron", p, m + down, .36)
        bar(c, "iron", m + down, q, .36)


def hang(c, x, z, top, y):
    c.chain(("iron2", "iron"), (x, top, z), (x + .01, y, z), 0, 1.5, .26, .42)


def ladle(c, x, y, z, r, top, phase, pour=0.0):
    """A bucket of molten metal on two chains."""
    c.mark = (phase, 0 if pour else 1)
    for k in (-1, 1):
        hang(c, x + k * r * 1.18, z, top, y + r * 1.3)
        c.frame = move(x + k * r * 1.18, y, z)
        c.box("iron2", (0, r * .62, 0), (r * .22, r * 1.5, r * .34), .05, floor=True)
        c.frame = Matrix.Identity(4)
    bar(c, "iron2", (x - r * 1.5, y + r * 1.42, z), (x + r * 1.5, y + r * 1.42, z), r * .26, r * .34)
    c.frame = move(x, y, z) @ Matrix.Rotation(pour, 4, "Z")
    c.lathe("rust", [(r * .30, -r * 1.05), (r * .74, -r * .95), (r * .84, -r * .3), (r * .98, r * .78), (r * 1.06, r * .86), (r * 1.06, r * .96)], 14)
    c.lathe("iron", [(r * .30, -r * 1.05), (0, -r * 1.05)], 14)
    c.lathe("iron2", [(r * .83, -r * .34), (r * .93, -r * .34), (r * .97, -r * .08), (r * .87, -r * .08)], 14)
    c.lathe("iron2", [(r * .95, r * .42), (r * 1.04, r * .42), (r * 1.07, r * .62), (r * .96, r * .62)], 14)
    c.lathe("hot", [(r * 1.06, r * .96), (r * .90, r * .97)], 14)
    c.lathe("melt", [(r * .90, r * .97), (r * .86, r * .80), (0, r * .80)], 14)
    c.mark = (0, 0)
    for k in range(5):  # Drips have dried on the outside.
        a = c.dice.uniform(0, math.tau)
        c.box("warm", (math.sin(a) * r * 1.02, r * .3, math.cos(a) * r * 1.02), (r * .12, r * c.dice.uniform(.6, 1.1), r * .12))
    c.frame = Matrix.Identity(4)


def stream(c, path, radius, coat="melt"):
    c.mark = (0, 2)
    c.tube(coat, path, radius, 7, caps=False)
    c.mark = (0, 0)


def channel(c, path, wide):
    """An aqueduct with metal in it, on legs."""
    for a, b in zip(path, path[1:]):
        a, b = Vector(a), Vector(b)
        side = (b - a).cross(Vector((0, 1, 0))).normalized()
        up = Vector((0, 1, 0))
        for k in (-1, 1):
            s = side * k * wide / 2
            bar(c, "iron2", a + s + up * .3, b + s + up * .3, .5, 1.5)
        for lift, coat in ((0, "melt"),):
            p = [a - side * wide / 2 + up * lift, a + side * wide / 2 + up * lift, b + side * wide / 2 + up * lift, b - side * wide / 2 + up * lift]
            c.face(coat, *p)
        bar(c, "iron", a - up * 1.0, b - up * 1.0, wide, .8)
        n = max(1, round((b - a).length / 9))
        for i in range(n):
            p = a.lerp(b, (i + .5) / n)
            for k in (-1, 1):
                bar(c, "iron", p + side * k * wide * .4 - up * 1.2, p + side * k * wide * .7 + Vector((0, -15 - p.y, 0)), .55)


def ding(c, at, size, tilt):
    """The great crucible: a tripod cauldron of old bronze in a frame that tips it."""
    x, y, z = at
    c.frame = move(x, y, z) @ Matrix.Rotation(tilt, 4, "Z") @ Matrix.Scale(size, 4)
    c.lathe("bronze", [(0, -.62), (.42, -.58), (.78, -.38), (.95, -.02), (.98, .42), (.94, .66)], 20)
    c.lathe("gilt", [(.94, .66), (1.12, .68), (1.12, .82), (1.06, .84)], 20)
    c.lathe("hot", [(1.06, .84), (.92, .84)], 20)
    c.lathe("melt", [(.92, .84), (.90, .70), (0, .72)], 20)
    c.lathe("gilt", [(.96, .02), (1.02, .02), (1.02, .08), (.98, .10)], 20)
    c.lathe("gilt", [(.98, .48), (1.04, .50), (1.02, .56), (.97, .58)], 20)
    # A band of squared spirals with the fire behind it.
    for k in range(12):
        home = c.frame
        c.frame = home @ turn(k * math.pi / 6 + math.pi / 12)
        c.box("bronze", (0, .29, .98), (.40, .34, .05), .015)
        s = -1 if k % 2 else 1
        for ax, ay, bx, by in ((-.15, .13, .15, .13), (.15, .13, .15, -.12), (.15, -.12, -.10, -.12), (-.10, -.12, -.10, .04), (-.10, .04, .05, .04)):
            c.box("hot", (s * (ax + bx) / 2, .29 + (ay + by) / 2, 1.012), (abs(bx - ax) + .035, abs(by - ay) + .035, .02))
        c.frame = home @ turn(k * math.pi / 6)
        c.box("gilt", (0, .28, 1.0), (.05, .44, .10), .02)
        c.frame = home
    for k in range(3):
        home = c.frame
        c.frame = home @ turn(k * math.tau / 3 + math.pi)
        c.tube("bronze", [(0, -.28, .62), (0, -.62, .80), (0, -1.02, .78), (0, -1.34, .84)], [.22, .17, .13, .17], 8)
        c.box("gilt", (0, -.52, .92), (.20, .24, .10), .04)
        c.frame = home
    for k in (-1, 1):  # Ears.
        c.box("bronze", (k * 1.03, 1.02, -.22), (.11, .52, .13), .02)
        c.box("bronze", (k * 1.03, 1.02, .22), (.11, .52, .13), .02)
        c.box("gilt", (k * 1.03, 1.30, 0), (.13, .14, .60), .03, floor=True)
    c.frame = move(x, y, z)
    s = size
    for k in (-1, 1):  # Trunnions and the frame.
        c.box("iron2", (k * s * 1.45, .2 * s, 0), (s * .24, s * .5, s * .5), .2, floor=True)
        bar(c, "iron2", (k * s * .95, .25 * s, 0), (k * s * 1.5, .25 * s, 0), s * .20)
        for b in (-1, 1):
            bar(c, "iron2", (k * s * 1.45, s * .3, 0), (k * s * 1.62, -s * 2.2, b * s * .85), s * .16)
        c.box("iron", (k * s * 1.45, s * 1.1, 0), (s * .16, s * 1.8, s * .22), .1)
    bar(c, "iron2", (-s * 1.6, s * 2.02, 0), (s * 1.6, s * 2.02, 0), s * .26)
    c.frame = Matrix.Identity(4)


def furnace(c, x, z, r, tall):
    """A blast furnace, wide in the belly, with a crown of pipes."""
    c.frame = move(x, 0, z)
    c.lathe("iron", [(r * 1.1, -14), (r * 1.1, -4), (r * .92, -3), (r * 1.18, tall * .28), (r * .82, tall * .72), (r * .60, tall * .86), (r * .60, tall)], 16, lid=True)
    for y, q in ((-3.6, 1.10), (tall * .28, 1.19), (tall * .50, 1.02), (tall * .72, .83), (tall * .94, .61)):
        ring(c, "iron2", 0, y, 0, r * q, .7, 16, .35)
    for k in range(9):
        a = k * math.tau / 9
        home = c.frame
        c.frame = home @ turn(a)
        c.box("melt", (0, -.4, r * 1.0), (r * .16, r * .22, .5))
        c.tube("rust", [(0, tall * .10, r * 1.65), (0, 1.2, r * 1.55), (0, .3, r * 1.12)], .42, 6)
        c.frame = home
    c.lathe("rust", [(r * 1.50, tall * .10 - .7), (r * 1.80, tall * .10), (r * 1.50, tall * .10 + .7), (r * 1.30, tall * .10), (r * 1.50, tall * .10 - .7)], 16)
    for k in (-1, 1):
        c.tube("iron2", [(k * r * .5, tall * .9, 0), (k * r * 1.1, tall * 1.12, 0), (k * r * 1.6, tall * .9, 0), (k * r * 1.7, 0, 0), (k * r * 1.7, -12, 0)], .8, 7, caps=False)
    c.frame = Matrix.Identity(4)


def sign(c, strokes, at, size, spin, phase, top, hot):
    """A cast character on chains, still glowing where it left the mould. Strokes in a box of 10 by 10."""
    x, y, z = at
    c.mark = (phase, 1)
    for k in (-1, 1):
        hang(c, x + k * size * 2.6, z, top, y + size * 4.6)
    c.frame = move(x, y, z) @ Matrix.Rotation(spin, 4, "Y") @ Matrix.Scale(size, 4)
    for a, b in strokes:
        a, b = Vector((a[0] - 5, a[1] - 5, 0)), Vector((b[0] - 5, b[1] - 5, 0))
        n = max(2, int((b - a).length / 1.6))
        along = (b - a).normalized()
        side = Vector((-along.y, along.x, 0))
        rows = []
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            w = .60 * (1.15 if i in (0, n) else .92)
            rows.append([p + side * w * u + Vector((0, 0, .7 * v)) for u, v in ((-1, .55), (-.66, 1), (.66, 1), (1, .55), (1, -.55), (.66, -1), (-.66, -1), (-1, -.55))][::-1])
        for low, high in zip(rows, rows[1:]):
            m = (low[0].y + high[0].y) / 2
            coat = "hot" if m < hot - 1.6 else "warm" if m < hot else "iron2"
            for i in range(8):
                j = (i + 1) % 8
                c.face(coat, low[i], low[j], high[j], high[i], tint=c.vary(.1))
        ends = ["hot" if r[0].y < hot - 1.6 else "warm" if r[0].y < hot else "iron2" for r in (rows[0], rows[-1])]
        c.face(ends[0], *reversed(rows[0]))
        c.face(ends[1], *rows[-1])
    c.frame = Matrix.Identity(4)
    c.mark = (0, 0)


HUO = [((2.0, 7.6), (2.9, 5.0)), ((8.4, 8.0), (7.0, 5.4)), ((5.0, 10.0), (4.7, 5.6)), ((4.7, 5.6), (1.0, .6)), ((5.0, 5.2), (9.2, .6))]  # 火
BING = [((6.6, 10.2), (3.2, 9.0)), ((3.2, 9.4), (3.2, 4.2)), ((3.4, 7.0), (8.0, 7.0)), ((6.4, 6.8), (6.4, 4.2)), ((.6, 3.9), (9.4, 3.9)), ((3.4, 3.0), (1.6, .4)), ((6.4, 3.0), (8.4, .4))]  # 兵


def far():
    c = Cast(FAR, 9)
    for z, tall in ((-26, 32), (-46, 32), (-66, 32), (-88, 32)):
        for k in (-1, 1):
            column(c, k * (30 + (abs(z) - 26) * .10), z, tall)
    for z in (-46, -66, -88):
        girder(c, (-46, 21 + (abs(z) - 46) * .05, z), (46, 21 + (abs(z) - 46) * .05, z), 3.4)
    for k in (-1, 1):
        girder(c, (k * 30, 19, -24), (k * 36, 19, -90), 3.0)
    ding(c, (17.5, 4.2, -55), 7.4, .34)
    # It pours to the left into the channel that runs across the hall.
    stream(c, [(10.0, 7.6, -54.6), (8.6, 7.4, -54.4), (7.6, 5.4, -54.2), (7.1, 1.0, -54), (6.9, -3.6, -54)], [.9, 1.0, .85, .75, .95])
    channel(c, [(12, -4.4, -54), (-12, -5.0, -52), (-27, -5.6, -44), (-40, -6.4, -30)], 3.4)
    channel(c, [(40, -4.8, -40), (27, -5.4, -50), (24, -5.8, -58)], 3.0)
    ladle(c, -8.5, 7.4, -50, 2.5, 24, .3)
    ladle(c, 1.5, 11.2, -66, 2.8, 24, .7)
    ladle(c, -31, 6.6, -58, 3.0, 24, .0, -.62)
    stream(c, [(-28.3, 7.6, -58), (-27.6, 7.0, -58), (-27.2, 2.4, -58), (-27.1, -13, -58)], [.35, .5, .42, .6])
    sign(c, HUO, (-17.5, 9.6, -42), .80, .24, .15, 21, 2.6)
    sign(c, BING, (30.5, 11.0, -52), .95, -.34, .55, 21, 2.9)
    furnace(c, -46, -76, 8.0, 25)
    furnace(c, 2, -104, 9.5, 30)
    furnace(c, 50, -80, 8.0, 25)
    # Metal falls from the taps high up in the walls.
    for x, z, y, r in ((-47, -52, 13, 1.5), (48, -54, 11, 1.4), (-60, -30, 12, 1.7), (60, -32, 14, 1.7), (31, -96, 12, 1.5), (-24, -100, 13, 1.6)):
        back = -1 if x < 0 else 1
        c.frame = move(x, y, z)
        c.box("iron2", (back * 3.0, 0, -1.5), (7, 3.4, 4.6), .3, floor=True)
        c.box("iron", (back * 9.0, -6, -5), (12, 44, 9), .3)
        c.frame = Matrix.Identity(4)
        stream(c, [(x + back * 2, y + .9, z), (x - back * .8, y + .6, z), (x - back * 1.6, y - 2.5, z), (x - back * 1.9, y - 9, z), (x - back * 2, -14, z)], [r, r, r * .85, r * .9, r * 1.2])
    c.save(os.path.join(OUT, "hall.glb"), True, 5.0, 8.0)


os.makedirs(OUT, exist_ok=True)
what = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["near", "far"]
if "near" in what:
    near()
if "far" in what:
    far()
