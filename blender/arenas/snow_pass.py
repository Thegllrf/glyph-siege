"""困难: 雪夜关城. The rim of the board as the top of a fortress, and the pass behind it.

Blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python blender/arenas/snow_pass.py
"""
import math
import os
import sys

from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from cast import Cast, UP, move, turn  # noqa: E402

OUT = os.path.join(HERE, "../../game/scene/snow")
SPAN = 2.4

NEAR = {
    "ink": ("10171c", .1, 0), "brick": ("29343a", .02, 0), "brick2": ("333f45", .02, 0), "iron": ("1b2327", .2, 0),
    "bronze": ("7a5526", .7, 0), "gold": ("c79d47", .75, 0), "jade": ("3df5d8", 0, 1), "lamp": ("ffb055", 0, .9),
    "wood": ("3a2a22", .02, 0), "tile": ("22363a", .08, 0), "snow": ("a9b9c5", 0, 0), "ice": ("5f93a2", .25, 0), "pine": ("1a2a22", 0, 0),
}
FAR = {
    "brick": ("5a6a70", 0, 0), "brick2": ("66777d", 0, 0), "dark": ("2a3438", 0, 0), "tile": ("35484a", 0, 0),
    "beam": ("6a4639", 0, 0), "gilt": ("b99a68", 0, 0), "lamp": ("ffb45a", 0, 1), "snow": ("dfe9ef", 1, 0),
    "rock": ("4a5559", 0, 0), "pine": ("26392f", 0, 0), "stone": ("6d7d80", 0, 0),
}


def hip_roof(c, at, wide, deep, small, rise, height, coat="tile", under="wood", edge="gold", steps=8, lift=.34):
    """Four curved faces with lifted corners under a blanket of snow that slides over the eaves.
    `wide` and `deep` are half the eaves, `small` the share that is left at the ridge."""
    home = c.frame

    def corner(face, u, v, out=1.0):
        half, reach = (wide, deep) if face % 2 == 0 else (deep, wide)
        top_half, top_reach = half * small[face % 2], reach * small[1 - face % 2]
        bow = v ** .72  # Steep above, flat at the eaves.
        w = half + (top_half - half) * v
        d = reach * out + (top_reach - reach * out) * v
        return Vector((w * u, rise * (v * .55 + bow * .45 * v) + lift * abs(u) ** 3 * (1 - v) ** 2, d))
    for face in range(4):
        c.frame = home @ move(*at) @ turn(face * math.pi / 2)
        us = [i / steps * 2 - 1 for i in range(steps + 1)]
        vs = (0, .28, .62, 1)
        c.sheet(coat, [[corner(face, u, v) for u in us] for v in vs])
        eave = [corner(face, u, 0) for u in us]
        c.sheet(edge, [[p - UP * .09 for p in eave], eave])
        c.sheet(under, [[Vector((p.x * .74, -.02, p.z * .74)) for p in eave], [p - UP * .09 for p in eave]])
        # The blanket.
        rows = []
        for v, up, out in ((.03, -.3, 1.03), (.0, .45, 1.05), (.07, 1.0, 1.0), (.34, 1.05, 1.0), (.66, .9, 1.0), (1, .7, 1.0)):
            row = []
            for k, u in enumerate(us):
                p = corner(face, u, v, out)
                ragged = noise.noise(home @ p * 1.3) if 0 < k < steps else 0
                row.append(p + UP * height * up * (1 + .5 * ragged) + Vector((0, 0, .12 * height * ragged)))
            rows.append(row)
        c.sheet("snow", rows)
    c.frame = home @ move(*at)
    w, d = wide * small[0], deep * small[1]
    c.box("snow", (0, rise + height * .4, 0), (w * 2 + .1, height * .9, d * 2 + .1), min(height * .4, d * .5))
    c.frame = home


# ---------------------------------------------------------------- near

def parapet(c, side):
    c.frame = turn(side * math.pi / 2)
    south = side == 0
    c.box("gold", (0, -.03, 14.46), (28.9, .10, .07), .012)
    for i in range(12):
        x = (i - 5.5) * SPAN
        c.box("brick" if i % 2 else "brick2", (x, -.22, 15.03), (2.37, .46, 1.02), .05, tint=c.vary())
        c.box("ink", (x, .02, 14.82), (2.29, .07, .46), .02)
        c.box("bronze", (x, .058, 14.70), (2.02, .012, .028))
        c.box("jade", (x, .058, 14.92), (.62, .010, .024))
        # The walk: trodden in the middle, snow along the foot of the wall.
        c.drift([(x - 1.18, .05, 15.13), (x + 1.18, .05, 15.13)], .36 * c.vary(.3), .10 * c.vary(.4), .4)
        if c.dice.random() < .5:
            c.drift([(x + c.dice.uniform(-1, -.2), .045, 14.64), (x + c.dice.uniform(.1, 1), .045, 14.62)], .16, .035, .3)
    if south:
        for i in range(13):
            x = (i - 6) * SPAN
            c.box("brick", (x, .09, 15.40), (.42, .24, .42), .04, snow=.07)
        for i in range(12):
            x = (i - 5.5) * SPAN
            c.box("brick2", (x, .02, 15.40), (1.9, .12, .30), .03, tint=c.vary(), snow=.06)
        return
    for i in range(12):
        x = (i - 5.5) * SPAN
        for course in range(2):
            c.box("brick" if (i + course) % 2 else "brick2", (x, .10 + course * .17, 15.38), (SPAN - .03, .165, .46), .018, tint=c.vary())
        for k in (-1, 1):  # Two merlons with a slit between the lantern posts.
            m = x + k * .47
            for course in range(3):
                c.box("brick2" if (i + course) % 2 else "brick", (m, .455 + course * .165, 15.38), (.74, .16, .44), .018, tint=c.vary())
            c.box("ink", (m, .60, 15.15), (.07, .24, .04))
            c.box("brick", (m, .885, 15.38), (.82, .06, .54), .02, snow=.11)
        c.drift([(x - .06, .37, 15.38), (x + .06, .37, 15.38)], .40, .09, .1)
    for i in range(13):
        x = (i - 6) * SPAN
        if i % 2:
            c.box("brick", (x, .36, 15.38), (.40, .72, .52), .03, snow=.10)
            continue
        c.box("brick2", (x, .34, 15.34), (.42, .68, .56), .04)
        c.box("ink", (x, .71, 15.34), (.36, .06, .36), .02)
        c.box("lamp", (x, .87, 15.34), (.21, .25, .21), .02)
        for a in (-1, 1):
            for b in (-1, 1):
                c.box("wood", (x + a * .115, .87, 15.34 + b * .115), (.035, .27, .035))
        c.box("wood", (x, 1.02, 15.34), (.44, .06, .44), .02, .02, snow=.13)
    # The body of the fortress goes down into the valley.
    foot = 9.5
    for i in range(12):
        x = (i - 5.5) * SPAN
        for course in range(5):
            y, z = -.45 - course * 1.8, 15.54 + course * .22
            tint = c.vary(.10) * (1 - .05 * course)
            c.face("brick" if (i + course) % 2 else "brick2", (x - 1.2, y - 1.8, z + .22), (x + 1.2, y - 1.8, z + .22), (x + 1.2, y, z), (x - 1.2, y, z), tint=tint)
        c.box("brick", (x, -2.3, 15.86), (2.4, .16, .34), .03, snow=.10)
    for i in range(0, 13, 3):
        x = (i - 6) * SPAN
        if abs(x) < 1:
            continue
        for y, z in ((-.7, 16.1), (-3.2, 16.5), (-5.8, 16.9)):
            c.box("brick2", (x, y - 1.2, z), (1.5, 2.4, 1.3), .05, tint=c.vary(), snow=.14)
    if side in (1, 3):
        frozen_fall(c)


def frozen_fall(c):
    """The river leaves the board under the wall and hangs there as ice."""
    c.box("brick2", (0, .16, 15.40), (3.5, .46, .62), .05)
    for k in range(-1, 2):
        c.box("ink", (k * .95, .06, 15.70), (.7, .34, .06), .0)
    for i in range(16):
        x = -1.55 + i * 3.1 / 15
        r = c.dice.uniform(.13, .27)
        long = c.dice.uniform(4.5, 9)
        bulge = c.dice.uniform(0, .25)
        c.lathe("ice", [(.02, -long), (r * .55, -long * .66), (r * .9, -long * .3), (r, -.25), (r * .7, .02)], 6, (x, 0, 15.74 + bulge), tint=c.vary(.2), lid=True)
    c.drift([(-1.6, -.02, 15.80), (1.6, -.02, 15.80)], .5, .12, .3)


def corner_tower(c, side):
    c.frame = turn(side * math.pi / 2)
    c.frame = c.frame @ move(15.7, 0, 15.7)
    if side in (1, 2):
        c.frame = c.frame @ move(1.0, 0, 1.0)
        c.prism("brick", [(-2.2, 2.2), (2.2, 2.2), (2.2, -2.2), (-2.2, -2.2)], -9, .02, .06, .22)
        c.box("brick2", (0, .08, 0), (4.1, .16, 4.1), .04)
        for face in range(4):
            home = c.frame
            c.frame = home @ turn(face * math.pi / 2)
            for k in range(-2, 3):
                c.box("brick" if k % 2 else "brick2", (k * .82, .42, 1.92), (.52, .56, .30), .03, tint=c.vary(), snow=.12)
            c.box("brick", (0, .20, 1.92), (3.8, .14, .26), .02)
            c.frame = home
        for level in range(2):
            y = .16 + level * 1.86
            w = 2.0 - level * .52
            c.box("brick2" if level == 0 else "wood", (0, y + .12, 0), (w + .30, .24, w + .30), .04)
            c.box("ink", (0, y + .72, 0), (w, 1.1, w))
            for face in range(4):
                home = c.frame
                c.frame = home @ turn(face * math.pi / 2)
                for k in (-1, 0, 1):
                    c.box("lamp", (k * w * .28, y + .74, w * .5), (w * .19, .52, .05))
                    c.box("wood", (k * w * .28, y + .74, w * .5 + .03), (.026, .54, .03))
                    c.box("wood", (k * w * .28, y + .80, w * .5 + .03), (w * .19, .026, .03))
                for k in (-1.5, -.5, .5, 1.5):
                    c.box("wood", (k * w * .30, y + .72, w * .5 + .01), (.075, 1.1, .09))
                c.box("gold", (0, y + 1.20, w * .5 + .02), (w, .06, .06))
                c.frame = home
            hip_roof(c, (0, y + 1.28, 0), w * .5 + .66, w * .5 + .66, (.42, .42) if level == 0 else (.12, .12), .64 + .22 * level, .15, steps=6)
        c.box("gold", (0, 5.08, 0), (.16, .3, .16), .04, .03)
        c.box("gold", (0, 5.42, 0), (.06, .44, .06), .01, .02)
    else:
        c.lathe("brick", [(1.2, -9), (1.05, -1.4), (1.05, .04), (.98, .08)], 8, start=math.pi / 8, lid=True)
        c.box("brick2", (0, .20, 0), (.62, .26, .62), .05)
        c.box("ink", (0, .40, 0), (.34, .16, .34), .03)
        c.box("lamp", (0, .60, 0), (.30, .28, .30), .03)
        for a in (-1, 1):
            for b in (-1, 1):
                c.box("wood", (a * .16, .60, b * .16), (.05, .30, .05))
        c.box("wood", (0, .78, 0), (.70, .08, .70), .03, .03, snow=.16)
        for k in range(5):
            a = k * 1.3 + .4
            c.drift([(math.sin(a) * .8, .07, math.cos(a) * .8), (math.sin(a + .9) * .8, .07, math.cos(a + .9) * .8)], .34, .09, .3)


def poles(c):
    """Where rim.gd hangs its banners."""
    c.frame = Matrix.Identity(4)
    spots = [(x, 0, -16.1) for x in (-12.0, -7.2, 7.2, 12.0)] + [(x, 0, z) for z in (-8.4, 0.0, 8.4) for x in (-17.3, 17.3)]
    for x, _, z in spots:
        inner = x - math.copysign(.85, x) if abs(x) > 16.5 else x
        back = z - math.copysign(.3, z) if abs(z) > 16 else z
        c.box("iron", ((x + inner) / 2, -.25, (z + back) / 2), (abs(x - inner) + .36, .24, abs(z - back) + .36), .04)
        c.box("ink", (x, 1.6, z), (.08, 4.3, .08))
        c.box("bronze", (x + .40, 3.52, z + .06), (1.0, .06, .06))
        c.cap([(x - .1, z + .11), (x + .9, z + .11), (x + .9, z + .01), (x - .1, z + .01)], 3.55, .05, .01)
        c.box("gold", (x, 3.84, z), (.12, .20, .12), .04)


def pine(c, x, y, z, tall, coat="pine", tiers=5, n=7):
    c.tube("beam" if "beam" in c.coats else "wood", [(x, y - 1, z), (x, y + tall * .5, z)], .05 * tall ** .7, 5, caps=False)
    spin = c.dice.uniform(0, 6)
    for k in range(tiers):
        share = 1 - k / tiers
        low = y + tall * (.16 + .84 * k / tiers)
        r = tall * .25 * share ** .85 * c.vary(.1)
        rise = tall * .30 * (.55 + .45 * share)
        spikes = []
        for i in range(n * 2):
            a = spin + k * 1.1 + i * math.pi / n
            q = r * (1.0 if i % 2 == 0 else .60) * c.vary(.10)
            spikes.append((x + math.sin(a) * q, low - (.10 * tall * share * (1 if i % 2 == 0 else -.4)), z + math.cos(a) * q))
        top = (x, low + rise, z)
        for i in range(n * 2):
            a, b = Vector(spikes[i]), Vector(spikes[(i + 1) % (n * 2)])
            t = Vector(top)
            ma, mb = a.lerp(t, .30), b.lerp(t, .30)
            c.face(coat, a, b, mb, ma, tint=c.vary(.2))
            up = UP * .02 * tall
            c.face("snow", ma + up * .3, mb + up * .3, t + up, tint=c.vary(.06) * (1.0 if i % 3 else .8))
        c.face(coat, *reversed(spikes), tint=.6)


def near():
    c = Cast(NEAR, 32)
    for side in range(4):
        parapet(c, side)
    for side in range(4):
        corner_tower(c, side)
    poles(c)
    c.frame = Matrix.Identity(4)
    for x, z, tall in ((-21.5, -11, 6.2), (-24, -7.5, 5.0), (-20.8, -4.2, 4.2), (-23, 5.2, 5.6), (-20.6, 8.8, 4.6), (-26, 9.5, 6.4), (-27, -13, 6.8), (-22.6, 13.5, 5.2),
            (21, -9.5, 5.4), (24.4, -12.5, 6.6), (22.2, -5.2, 4.4), (25.6, 4.6, 6.0), (21.4, 7.4, 4.6), (23.8, 11.8, 5.8), (-10.5, -21.5, 5.6), (-5.5, -23.5, 6.2), (11.5, -22.5, 6.0), (6.0, -24.5, 5.0)):
        pine(c, x, -8.6, z, tall)
    c.save(os.path.join(OUT, "rim.glb"), False, 1.3, 2.5)


# ---------------------------------------------------------------- far

def wall(c, a, b, tall, wide=3.4):
    """A length of the long wall from a to b, stepped where it climbs."""
    a, b = Vector(a), Vector(b)
    flat = Vector((b.x - a.x, 0, b.z - a.z))
    count = max(1, round(flat.length / 4.4))
    angle = math.atan2(-flat.z, flat.x)
    home = c.frame
    for i in range(count):
        p, q = a.lerp(b, i / count), a.lerp(b, (i + 1) / count)
        m = (p + q) / 2
        long = flat.length / count
        c.frame = home @ move(m.x, max(p.y, q.y), m.z) @ turn(angle)
        c.prism("brick" if i % 2 else "brick2", [(-long / 2, wide / 2 + .5), (long / 2, wide / 2 + .5), (long / 2, -wide / 2 - .5), (-long / 2, -wide / 2 - .5)], -tall - 8, 0, 0, .5, tint=c.vary(.08))
        c.box("brick2", (0, .1, wide / 2 - .1), (long, .2, .5), snow=.12)
        for k in range(4):
            c.box("brick", ((k - 1.5) * long / 4, .55, wide / 2 - .1), (long / 4 * .62, .9, .42), snow=.20)
        c.drift([(-long / 2, 0, 0), (long / 2, 0, 0)], wide * .9, .22, 1.5)
    c.frame = home


def beacon(c, at, size, fire):
    c.frame = move(*at)
    s = size
    c.prism("brick2", [(-s, s), (s, s), (s, -s), (-s, -s)], -14, s * 1.7, 0, s * .16)
    t = s * .84
    c.box("brick", (0, s * 1.76, 0), (t * 2.24, s * .16, t * 2.24), .05)
    for face in range(4):
        home = c.frame
        c.frame = home @ turn(face * math.pi / 2)
        for k in range(4):
            c.box("brick", ((k - 1.5) * t * .56, s * 2.05, t), (t * .34, s * .42, t * .20), snow=.18)
        for k in (-1, 1):
            c.box("lamp" if fire else "dark", (k * t * .5, s * 1.05, t * 1.05), (s * .20, s * .34, .2))
        c.frame = home
    if fire:
        c.lathe("dark", [(s * .30, s * 1.8), (s * .46, s * 2.3)], 7)
        foot = at[1] + s * 2.2
        c.mark = lambda p: (max(0, (p.y - foot) / s), 2)
        for k in range(4):
            a = k * 2.4
            r = s * .20
            tall = s * (1.0 + .28 * k)
            c.tube("lamp", [(math.sin(a + t) * r * (1 - t), s * 2.15 + tall * t, math.cos(a + t) * r * (1 - t)) for t in (0, .2, .45, .75, 1)], [s * .20, s * .27, s * .21, s * .11, .01], 6)
        c.mark = (0, 0)
    c.frame = Matrix.Identity(4)


def gate(c, at, angle):
    """The gate of the pass: a battered base with an arch, and a tower of two storeys on it."""
    c.frame = move(*at) @ turn(angle)
    w, d, h = 17.0, 6.0, 11.0
    arch, spring = 2.7, 3.4
    # Front of the base around the arch.
    steps = 10
    curve = [(math.cos(math.pi * i / steps) * -arch, spring + math.sin(math.pi * i / steps) * arch) for i in range(steps + 1)]

    def front(x, y):
        lean = 1.3 * (1 - y / h) if y < h else 0
        return Vector((x * (1 + .06 * (1 - y / h)), y, d + lean))
    for side in (-1, 1):
        for k in range(5):
            y0, y1 = h * k / 5, h * (k + 1) / 5
            for m in range(5):
                x0, x1 = arch + (w - arch) * m / 5, arch + (w - arch) * (m + 1) / 5
                p = [front(side * x0, y0), front(side * x1, y0), front(side * x1, y1), front(side * x0, y1)]
                c.face("brick" if (k + m) % 2 else "brick2", *(p if side > 0 else p[::-1]), tint=c.vary(.08) * (.82 + .18 * k / 4))
    pts = [(-arch, 0)] + curve + [(arch, 0)]
    for (x0, y0), (x1, y1) in zip(curve, curve[1:]):
        c.face("brick2", front(x0, y0), front(x1, y1), front(x1, h), front(x0, h), tint=c.vary(.06))
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        c.face("dark", front(x0, y0), front(x0, y0) - Vector((0, 0, 7)), front(x1, y1) - Vector((0, 0, 7)), front(x1, y1))
    for (x0, y0), (x1, y1) in zip(curve, curve[1:]):
        c.box("stone", (x0 * .5 + x1 * .5, y0 * .5 + y1 * .5 + .2, d + 1.3), (.8, .8, .5), .06)
    c.face("lamp", (-arch * .92, 0, d - 4), (arch * .92, 0, d - 4), (arch * .92, spring + 1.7, d - 4), (-arch * .92, spring + 1.7, d - 4))
    for k in range(-3, 4):  # The portcullis.
        c.box("dark", (k * .74, 3, d - 2.4), (.18, 6.4, .2))
    for k in range(4):
        c.box("dark", (0, 1.1 + k * 1.5, d - 2.4), (5.4, .18, .2))
    for side in (-1, 1):
        c.face("brick", *((side * w * 1.06, 0, d + 1.3), (side * w * 1.06, 0, -d), (side * w, h, -d), (side * w, h, d))[::side], tint=.8)
    c.face("brick", (-w, h, d), (w, h, d), (w, h, -d), (-w, h, -d))
    c.box("brick2", (0, h + .1, d), (w * 2 + .5, .4, .8), .08, snow=.16)
    for k in range(-9, 10):
        if abs(k) > 1:
            c.box("brick", (k * 1.78, h + .95, d), (1.12, 1.4, .6), .05, tint=c.vary(), snow=.26)
    c.box("stone", (0, h - 1.3, d + .35), (6.4, 1.9, .4), .1)  # The plate over the arch.
    c.box("dark", (0, h - 1.3, d + .56), (5.9, 1.45, .06))
    # 天山, the name of the pass.
    for x, strokes in ((-1.35, (((-.42, .42), (.42, .42)), ((-.55, .10), (.55, .10)), ((0, .42), (-.05, .02), (-.50, -.52)), ((.03, .06), (.52, -.52)))),
            (1.35, (((0, .52), (0, -.44)), ((-.46, .12), (-.46, -.46), (.46, -.46), (.46, .12))))):
        for stroke in strokes:
            for (ax, ay), (bx, by) in zip(stroke, stroke[1:]):
                long = math.hypot(bx - ax, by - ay)
                home = c.frame
                c.frame = home @ move(x + (ax + bx) / 2, h - 1.3 + (ay + by) / 2, d + .62) @ Matrix.Rotation(math.atan2(by - ay, bx - ax), 4, "Z")
                c.box("gilt", (0, 0, 0), (long + .14, .15, .06))
                c.frame = home
    c.drift([(-w * .95, h, d - 1.3), (w * .95, h, d - 1.3)], 1.8, .5, 1.2)
    y = h + .1
    for level, (tw, td, th) in enumerate(((11.5, 4.0, 3.6), (9.2, 3.1, 3.2))):
        c.box("brick2" if level == 0 else "beam", (0, y + .25, 0), (tw * 2 + .8, .5, td * 2 + .8), .08)
        c.box("dark", (0, y + th / 2, 0), (tw * 2 - .5, th, td * 2 - .5))
        for face in range(4):
            home = c.frame
            c.frame = home @ turn(face * math.pi / 2)
            half, out = (tw, td) if face % 2 == 0 else (td, tw)
            bays = 9 if face % 2 == 0 else 3
            for k in range(bays + 1):
                c.box("beam", ((k / bays * 2 - 1) * half, y + th / 2, out), (.34, th, .34))
            for k in range(bays):
                x = ((k + .5) / bays * 2 - 1) * half
                c.box("lamp" if (k * 7 + level) % 5 else "beam", (x, y + th * .52, out - .18), (half / bays * 1.2, th * .52, .1))
                c.box("beam", (x, y + th * .52, out - .10), (.10, th * .54, .1))
                c.box("beam", (x, y + th * .60, out - .10), (half / bays * 1.2, .10, .1))
            c.box("gilt", (0, y + th - .2, out + .06), (half * 2 + .4, .22, .2))
            c.box("beam", (0, y + th - .52, out + .04), (half * 2 + .3, .34, .16))
            c.frame = home
        hip_roof(c, (0, y + th, 0), tw + 2.0, td + 2.0, ((tw * .84) / (tw + 2), .62) if level == 0 else (.62, .05), 1.7 + .9 * level, .42, under="beam", edge="gilt", steps=12, lift=.9)
        y += th + 1.5
    ridge = y + 1.35
    c.box("tile", (0, ridge, 0), (14.6, .7, .7), .1, snow=.25)
    for side in (-1, 1):
        c.tube("gilt", [(side * 7.0, ridge, 0), (side * 7.7, ridge + .8, 0), (side * 7.4, ridge + 1.6, 0), (side * 6.8, ridge + 1.7, 0)], [.42, .34, .22, .06], 6)
    c.frame = Matrix.Identity(4)


def cliff(c, at, size, seed, cells=(26, 18)):
    """A mountain side: terraces of rock with snow on every ledge."""
    sx, sy, sz = size
    nx, nz = cells

    def height(u, v):
        far = max(0, 1 - ((abs(u) ** 2.4) + (abs(v) ** 2.4)))
        q = Vector((u * 2.1 + seed, v * 2.1, seed * .7))
        h = far ** .75 * (.70 + .55 * noise.noise(q) + .30 * abs(noise.noise(q * 2.3)))
        step = 7.0
        t = h * step
        rest = t - math.floor(t)
        return (math.floor(t) + min(1, rest * 2.6) ** 2 * .92 + rest * .08) / step + .035 * noise.noise(q * 7)
    grid = []
    for k in range(nz + 1):
        row = []
        for i in range(nx + 1):
            u, v = i / nx * 2 - 1, 1 - k / nz * 2
            jx = noise.noise(Vector((i * 1.7, k * 2.3, seed))) * .5 / nx
            jz = noise.noise(Vector((i * 2.9, k * 1.3, seed + 9))) * .5 / nz
            row.append(Vector((at[0] + (u + jx) * sx, at[1] + height(u, v) * sy, at[2] + (v + jz) * sz)))
        grid.append(row)
    for a, b in zip(grid, grid[1:]):
        for i in range(nx):
            for tri in ((a[i], a[i + 1], b[i + 1]), (a[i], b[i + 1], b[i])):
                n = (tri[1] - tri[0]).cross(tri[2] - tri[0])
                if n.length < 1e-6 or max(p.y for p in tri) < -13:
                    continue
                n.normalize()
                snowy = n.y > .60 + .22 * noise.noise(tri[0] * .12)
                c.face("snow" if snowy else "rock", *tri, tint=c.vary(.05 if snowy else .22))


def fallen(c, strokes, at, size, spin, broken=-1):
    """An old character of stone, frozen in. Strokes in a box of 10 by 10, as in relics.gd."""
    home = c.frame
    c.frame = home @ move(*at) @ Matrix.Rotation(spin[1], 4, "Y") @ Matrix.Rotation(spin[0], 4, "X") @ Matrix.Rotation(spin[2], 4, "Z") @ Matrix.Scale(size, 4)

    def stroke(a, b):
        a, b = Vector((a[0], a[1], 0)), Vector((b[0], b[1], 0))
        along = (b - a).normalized()
        side = Vector((-along.y, along.x, 0))
        n = max(3, int((b - a).length / 1.1))
        rows = []
        for i in range(n + 1):
            p = a.lerp(b, i / n) + side * c.dice.uniform(-.07, .07)
            w = .62 * (1.12 if i in (0, n) else .9) * c.vary(.10)
            rows.append([p + side * w * u + Vector((0, 0, .8 * v)) for u, v in ((-1, .5), (-.62, 1), (.62, 1), (1, .5), (1, -.5), (.62, -1), (-.62, -1), (-1, -.5))][::-1])
        for low, high in zip(rows, rows[1:]):
            for i in range(8):
                j = (i + 1) % 8
                p = (low[i], low[j], high[j], high[i])
                n3 = (c.frame.to_3x3() @ (p[1] - p[0]).cross(p[2] - p[0])).normalized()
                c.face("snow" if n3.y > .55 else "stone", *p, tint=c.vary(.12))
        c.face("stone", *reversed(rows[0]))
        c.face("stone", *rows[-1])
    for i, (a, b) in enumerate(strokes):
        a, b = (a[0] - 5, a[1]), (b[0] - 5, b[1])
        if i == broken:
            m = (a[0] + (b[0] - a[0]) * .4, a[1] + (b[1] - a[1]) * .4)
            stroke(a, m)
        else:
            stroke(a, b)
    c.frame = home


SHI = [((.4, 6.4), (9.6, 6.4)), ((5, 10.4), (5, .6)), ((1.8, .6), (8.2, .6))]  # 士
ZU = [((5, 10.4), (5, 9.0)), ((.8, 8.6), (9.2, 8.6)), ((3.4, 8.3), (1.6, 4.7)), ((3.2, 6.6), (4.4, 5.0)), ((6.8, 8.3), (5.4, 4.9)), ((6.8, 6.8), (8.8, 4.7)), ((.4, 3.6), (9.6, 3.6)), ((5, 4.6), (5, -1.6))]  # 卒


def far():
    c = Cast(FAR, 5)
    gate(c, (-7.5, -9.0, -52), .10)
    wall(c, (-25, 1.6, -53), (-43, 7.5, -58), 9)
    wall(c, (-43, 7.5, -58), (-62, 15, -70), 9)
    wall(c, (10, 1.4, -50), (29, 6.0, -54), 9)
    wall(c, (29, 6.0, -54), (50, 13.5, -66), 9)
    wall(c, (50, 13.5, -66), (72, 19, -82), 9)
    beacon(c, (-43, 7.5, -57.5), 3.2, True)
    beacon(c, (-64, 15, -71), 3.4, True)
    beacon(c, (29, 6.0, -53.5), 3.2, True)
    beacon(c, (51, 13.5, -66), 3.4, True)
    cliff(c, (-50, -13, -58), (27, 27, 24), 3.1)
    cliff(c, (-46, -13, -30), (17, 19, 15), 8.4, (22, 16))
    cliff(c, (48, -13, -56), (27, 25, 22), 14.7)
    cliff(c, (45, -13, -28), (16, 17, 14), 21.3, (22, 16))
    fallen(c, SHI, (-27, -9.5, -40), 1.55, (-.08, .34, .13))
    fallen(c, ZU, (24, -9.0, -41), 1.45, (.06, -.30, -.10), 6)
    dice = c.dice
    for k in range(46):
        x = dice.uniform(-46, 46)
        z = dice.uniform(-46, -25)
        if -20 < x < 6 and z < -36 or abs(x + 27) < 8 and z < -33 or abs(x - 24) < 8 and z < -33:
            continue
        pine(c, x, -10.4 + max(0, abs(x) - 26) * .16, z, dice.uniform(5, 9.5), tiers=4, n=5)
    c.save(os.path.join(OUT, "pass.glb"), True, 5.0, 6.0)


os.makedirs(OUT, exist_ok=True)
what = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["near", "far"]
if "near" in what:
    near()
if "far" in what:
    far()
