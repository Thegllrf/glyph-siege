"""The effects of the game, made with the instruments of the music:

uv run --with numpy --with scipy python music/effects.py OUT_FOLDER [NAME ...]

Writes OUT_FOLDER/NAME_1.wav and so on, and OUT_FOLDER/effects.json. effects_ogg.py packs them for the game.
Every sound is a transient, a body and a tail. What a crowd repeats is short, has no weight under 80 Hz and a dip around
3 kHz, because thirty of them come at once. Each variant is struck anew, not a copy at another pitch.
"""
import json
import pathlib
import sys
import zlib
import numpy as np
import drums as D
import kit
import strings as S
import synth as Y
import winds as W
from kit import SR, eq, seconds

YARD = kit.hall(0.75, 0.40, 0.010, 0.55, 0.8, seed=51) # Where all of them stand: stone and open air.
COURT = kit.hall(1.7, 0.34, 0.022, 0.40, 1.3, seed=52) # For what is larger than the machines.


# --- parts ---------------------------------------------------------------------------------------

def some(low, high):
    return kit.rng.uniform(low, high)


def time(n):
    return np.arange(n) / SR


def mix(*parts):
    """(sound, second, gain) -> one sound. Stereo as soon as one part is."""
    parts = [(x, seconds(at), g) for x, at, g in parts]
    n = max(at + len(x) for x, at, _ in parts)
    wide = any(x.ndim == 2 for x, _, _ in parts)
    out = np.zeros((n, 2) if wide else n)
    for x, at, g in parts:
        out[at:at + len(x)] += (x[:, None] if wide and x.ndim == 1 else x) * g
    return out


def one(x):
    return x / (np.abs(x).max() + 1e-9)


def weight(f, fall, drop=1.0, glide=0.03, dirt=1.8):
    """The push of a mass: a tone that sinks at once. The saturation makes it audible on small speakers."""
    n = seconds(fall * 6)
    t = time(n)
    out = np.sin(2 * np.pi * np.cumsum(f * (1 + drop * np.exp(-t / glide))) / SR) * np.exp(-t / fall) * np.minimum(1, t / 0.0015)
    return one(kit.drive(out, dirt)) * np.minimum(1, (n - np.arange(n)) / 400)


def crack(fall, low, high, rise=0.0004):
    """A short burst of noise between two frequencies."""
    n = seconds(rise + fall * 8)
    t = time(n)
    out = eq(eq(kit.noise(n + 400), "low", high, order=2), "high", low)[400:]
    return one(out * np.minimum(1, t / rise) * np.exp(-np.maximum(0, t - rise) / fall))


def blast(fall, high, low, sink=0.05, floor=90):
    """Burning gas: noise whose highs die first."""
    n = seconds(fall * 7)
    t = time(n)
    out = kit.sweep(kit.noise(n), low + (high - low) * np.exp(-t / sink), 0.7, "low", 32, 2)
    return one(eq(kit.drive(one(eq(out, "high", floor) * np.exp(-t / fall) * np.minimum(1, t / 0.001)), 2.2), "high", floor * 0.7))


def plate(f, t60, hard=0.6, loss=0.7, top=9000, count=26, slide=0.0):
    """A free slab of metal. `hard`: soft blow 0 to steel on steel 1, `loss`: how much sooner the highs are gone."""
    n = seconds(t60 * 1.15)
    t = time(n)
    aspect = some(0.58, 0.86)
    modes = np.sort([m * m + (aspect * k) ** 2 * 1.9 for m in range(1, 9) for k in range(1, 9)])
    modes = (modes / modes[0])[:count]
    bend = 2 * np.pi * np.cumsum(1 + slide * np.exp(-t / 0.03)) / SR
    out = np.zeros(n)
    for ratio in modes * kit.rng.normal(1, 0.012, len(modes)):
        own = f * ratio
        if own > top:
            break
        level = some(0.35, 1.0) * np.exp(-own / (500 + 5500 * hard)) * ratio ** -0.15
        fall = t60 / ratio ** loss
        # Each mode of a real plate is a pair that beats slowly.
        out += level * 10 ** (-3 * t / fall) * (np.sin(own * bend + some(0, 6.28)) + 0.6 * np.sin(own * some(1.002, 1.006) * bend + some(0, 6.28)))
    out *= np.minimum(1, t / 0.0007) * np.minimum(1, (n - np.arange(n)) / 300)
    return one(out)


def air(length, points, q=1.4, peak=0.3, power=1.6):
    """Something large moves through the air. `points`: frequencies over its length, `peak`: where it is loudest."""
    n = seconds(length)
    f = np.linspace(0, 1, n)
    path = np.exp(np.interp(f, np.linspace(0, 1, len(points)), np.log(points)))
    out = kit.sweep(kit.noise(n), path, q, "band", 32, 2)
    env = np.where(f < peak, (f / peak) ** power, ((1 - f) / (1 - peak)) ** power)
    return one(out * env)


def pieces(count, first, last, low, high, t60=0.07, hard=0.8, fade=0.75, crowd=1.5):
    """Loose parts that fall and settle, each one quieter. Stereo."""
    spots = first + (last - first) * np.sort(kit.rng.random(count)) ** crowd
    out = np.zeros((seconds(last + t60 * 3 + 0.05), 2))
    for i, at in enumerate(spots):
        bit = plate(np.exp(some(np.log(low), np.log(high))), t60 * some(0.6, 1.5), hard, 0.6, 7500, 9)
        bit[:200] += 0.4 * crack(0.0015, 900, 6000)[:200]
        k, side = seconds(at), some(0.25, 0.75)
        level = some(0.45, 1.0) * (1 - fade * i / count)
        bit = bit[:len(out) - k, None] * [1 - side, side] * level
        out[k:k + len(bit)] += bit
    return one(out)


def dust(length, density, low=350, high=2200):
    """Stone that crumbles: many tiny grains, fewer and fewer."""
    n = seconds(length)
    grains = np.zeros(n)
    for at in length * kit.rng.random(int(length * density)) ** 1.9:
        grains[min(n - 1, seconds(at))] += some(-1, 1) * (1 - at / length)
    ring = kit.noise(seconds(0.012)) * np.exp(-time(seconds(0.012)) / some(0.002, 0.004))
    return one(eq(eq(np.convolve(grains, ring)[:n], "low", high, order=2), "high", low))


def servo(points, length, teeth=0.35):
    """The gear of a joint: a whine that follows its speed."""
    n = seconds(length)
    f = np.linspace(0, 1, n)
    path = np.interp(f, np.linspace(0, 1, len(points)), points)
    turn = 2 * np.pi * np.cumsum(path) / SR
    out = np.sin(turn) + 0.5 * np.sin(2.01 * turn) + teeth * np.sign(np.sin(turn / 6)) * np.sin(3.98 * turn)
    out = eq(out + 0.25 * eq(kit.noise(n), "band", 2200, 0.8), "low", 3600)
    return one(out * np.minimum(1, np.minimum(f, 1 - f) * 12))


def ratchet(count, start, gap, quicken=0.85, f=900):
    parts = []
    at = start
    for i in range(count):
        parts += [(plate(f * some(0.93, 1.07), 0.05, 0.8, 0.7, 7000, 10), at, 0.6 + 0.4 * i / count), (crack(0.002, 700, 6000), at, 0.4)]
        at += gap
        gap *= quicken
    return one(mix(*parts))


def dull(x, depth=4.0, high=9500):
    """For what a crowd repeats: takes the edge off between 2 and 5 kHz."""
    return eq(eq(x, "bell", 3200, 0.75, -depth), "low", high)


def place(x, room, send, length):
    """Puts it into the shared space and lets go in time."""
    n = seconds(length)
    x = np.concatenate([x, np.zeros((max(0, n - len(x)),) + x.shape[1:])])[:n]
    wet = kit.wet(x, room)[:n]
    # The room answers in the middle and the highs: its lows would only cover the music.
    x = (np.column_stack([x, x]) if x.ndim == 1 else x) + eq(wet, "high", 220) * send
    fade = min(n, seconds(length * 0.45))
    x[-fade:] *= (np.linspace(1, 0, fade) ** 1.6)[:, None]
    return x


# --- the machines of the player ------------------------------------------------------------------

def slash():
    """車: a blade as long as a house cuts the air and throws the cut away."""
    f = some(0.93, 1.07)
    x = mix((air(0.30, [700 * f, 3000 * f, 1500 * f, 480 * f], 1.3, 0.22, 1.3), 0, 1.0),
            (air(0.34, [380 * f, 900 * f, 260 * f], 1.1, 0.3, 1.4), 0, 0.9),
            (eq(plate(1080 * f, 0.55, 0.9, 0.45, 8000, 22, slide=-0.05), "high", 900), 0.012, 0.62),
            (weight(104 * f, 0.040, 0.9, 0.02), 0.008, 0.34),
            (plate(430 * f, 0.08, 0.7, 0.8), 0, 0.28))
    return place(dull(eq(x, "high", 85), 6.5, 8500), YARD, 0.16, 0.44)


def bolt(force):
    """One of the four bolts of 馬: a hard catch, a push, a thin whistle of air."""
    f = some(0.94, 1.07)
    return mix((crack(0.0025, 500, 6500), 0, 0.75 * force), (plate(640 * f, 0.09, 0.85, 0.6, 6500, 16), 0, 1.0 * force),
               (weight(150 * f, 0.014, 0.7, 0.01), 0, 0.36 * force), (air(0.075, [3400 * f, 1900 * f, 1100 * f], 1.6, 0.12), 0.002, 0.42 * force))


BEATS = [0.0, 0.04, 0.115, 0.155] # As the picture draws them, two and two like hooves.


def volley():
    left = [mix((bolt(force)[:, None] * [1 + s, 1 - s], 0, 1.0)) for force, s in zip((1.0, 0.78, 0.92, 0.72), (0.35, -0.35, 0.25, -0.25))]
    return mix(*[(x, at, 1.0) for x, at in zip(left, BEATS)])


def thrust():
    return place(dull(eq(volley(), "high", 95), 4.0), YARD, 0.12, 0.34)


def pierce():
    """Every third time the lance goes with them, through everything."""
    f = some(0.95, 1.06)
    x = mix((volley(), 0, 0.75), (eq(plate(820 * f, 0.62, 0.9, 0.45, 8000, 22, slide=0.04), "high", 600), 0.015, 0.60),
            (air(0.30, [420 * f, 2300 * f, 700 * f], 1.2, 0.25), 0, 0.85), (weight(112 * f, 0.038, 1.0, 0.02), 0, 0.42))
    return place(dull(eq(x, "high", 85), 3.0), YARD, 0.18, 0.46)


def cannon():
    """炮: the shell leaves the bronze barrel, the barrel rings, the breech closes."""
    f = some(0.95, 1.06)
    x = mix((crack(0.006, 250, 7000), 0, 0.85), (blast(0.055, 4200, 420, 0.03, 110), 0, 0.9), (weight(92 * f, 0.050, 1.5, 0.022, 2.6), 0, 0.72),
            (plate(265 * f, 0.42, 0.7, 0.5, 5000, 20), 0.002, 0.55),
            (plate(470 * f, 0.10, 0.8, 0.7), 0.150, 0.20), (crack(0.003, 600, 5000), 0.150, 0.12), (plate(610 * f, 0.07, 0.8, 0.7), 0.196, 0.14))
    return place(dull(eq(x, "high", 70), 2.5), YARD, 0.16, 0.50)


FUSE = 0.12 # The picture shows the explosion this long after the shot.


def burst():
    """The shell of 炮 lands in the crowd."""
    f = some(0.93, 1.08)
    x = mix((crack(0.004, 300, 6000), 0, 0.5), (blast(0.105, 5200, 300, 0.055, 95), 0, 1.0), (weight(78 * f, 0.055, 1.3, 0.03, 2.4), 0, 0.50),
            (dust(0.42, 900), 0.05, 0.36), (pieces(7, 0.06, 0.42, 480, 1700, 0.06), 0, 0.34))
    x = place(dull(eq(x, "high", 65), 2.5), YARD, 0.20, 0.72)
    return np.concatenate([np.zeros((seconds(FUSE), 2)), x])


def stamp():
    """象: a foot of iron on the stone board."""
    f = some(0.94, 1.06)
    x = mix((crack(0.004, 200, 3500), 0, 0.55), (weight(70 * f, 0.048, 1.1, 0.025, 2.8), 0, 0.80), (blast(0.045, 2200, 320, 0.03, 110), 0, 0.75),
            (plate(205 * f, 0.24, 0.6, 0.55, 3500, 16), 0, 0.75), (pieces(4, 0.05, 0.17, 380, 1100, 0.07), 0, 0.34), (dust(0.20, 900, 300, 1800), 0.02, 0.34))
    return place(dull(eq(x, "high", 60), 2.5), YARD, 0.14, 0.42)


def stamp_hard():
    """Every third one, once empowered: it rears up and both front feet come down."""
    f = some(0.95, 1.05)
    blow = lambda g: mix((crack(0.006, 180, 4500), 0, 0.6), (weight(56 * g * f, 0.080, 1.5, 0.035, 3.2), 0, 0.80), (blast(0.11, 3000, 300, 0.05, 110), 0, 0.90))
    x = mix((blow(1.12), 0, 0.75), (blow(1.0), 0.024, 1.0), (plate(148 * f, 0.95, 0.65, 0.5, 4000, 26), 0.02, 0.85),
            (pieces(9, 0.08, 0.62, 260, 1000, 0.10), 0, 0.44), (dust(0.75, 800, 260, 1700), 0.04, 0.44))
    return place(dull(eq(x, "high", 52), 2.0), COURT, 0.20, 1.15)


def swap():
    """The mech folds into its strokes and the next one unfolds: 0.13 and 0.19 seconds."""
    f = some(0.97, 1.03)
    x = mix((ratchet(5, 0.0, 0.034, 0.86, 820 * f), 0, 0.42), (servo([760 * f, 300 * f], 0.14), 0, 0.16), (servo([260 * f, 640 * f, 720 * f], 0.19), 0.13, 0.20),
            (air(0.20, [500, 1800, 700], 1.2, 0.6), 0.10, 0.22),
            (crack(0.004, 300, 5500), 0.315, 0.5), (weight(98 * f, 0.045, 0.9, 0.025, 2.2), 0.315, 0.55), (plate(330 * f, 0.60, 0.8, 0.45, 6500, 22), 0.315, 0.75),
            (plate(610 * f, 0.18, 0.8, 0.6), 0.352, 0.24), (crack(0.05, 2500, 7000, 0.02), 0.38, 0.05))
    return place(eq(x, "high", 70), YARD, 0.22, 0.85)


def hit():
    """The own hull is struck, heard from inside: a deep push that stays, and two plates that scrape against each other.
    The crowd fills everything from 300 to 2500 Hz, so it leaves that alone."""
    f = some(0.97, 1.03)
    n = seconds(0.55)
    t = time(n)
    push = np.sin(2 * np.pi * np.cumsum(132 * f * (1 + 0.8 * np.exp(-t / 0.025))) / SR) * np.exp(-t / 0.15) * np.minimum(1, t / 0.0015)
    rub = (0.35 + 0.65 * np.abs(np.sin(2 * np.pi * np.cumsum(31 - 22 * t) / SR))) * np.exp(-t / 0.17) * np.minimum(1, t / 0.004)
    scrape = one(eq(eq(kit.noise(n), "band", 3050 * f, 2.2), "band", 3050 * f, 1.4)) + 0.55 * np.sin(2 * np.pi * 2790 * f * t) + 0.55 * np.sin(2 * np.pi * 2965 * f * t)
    x = mix((one(kit.drive(push, 1.6)), 0, 1.0), (one(scrape * rub), 0.004, 0.60), (crack(0.006, 200, 6000), 0, 0.45), (plate(236 * f, 0.40, 0.6, 0.6, 3000, 16), 0, 0.22), (plate(251 * f, 0.36, 0.6, 0.6, 3000, 16), 0.006, 0.20))
    return place(eq(x, "high", 80), YARD, 0.10, 0.70)


def guard():
    """A shield takes the blow: bronze, round, nothing breaks."""
    f = some(0.97, 1.04)
    x = mix((crack(0.003, 400, 4500), 0, 0.4), (weight(130 * f, 0.040, 0.6, 0.02), 0, 0.38), (plate(392 * f, 0.95, 0.55, 0.5, 5500, 18), 0, 0.75), (plate(588 * f, 0.7, 0.6, 0.5, 5500, 12), 0, 0.3))
    return place(eq(x, "high", 100), YARD, 0.25, 0.75)


def wing_shot():
    f = some(0.92, 1.09)
    x = mix((crack(0.002, 700, 5500), 0, 0.6), (plate(700 * f, 0.05, 0.7, 0.8, 5000, 8), 0, 0.6), (weight(210 * f, 0.008, 0.6, 0.008), 0, 0.30))
    return place(dull(eq(x, "high", 160)), YARD, 0.10, 0.13)


# The second weapons fire by themselves for minutes: soft, low and short, well below the first one.

def arm_thunder():
    """Lightning strikes a group, far away: a dull blow and a short dark rumble."""
    f = some(0.92, 1.08)
    x = mix((weight(82 * f, 0.055, 0.8, 0.03, 2.2), 0, 0.8), (blast(0.05, 900, 200, 0.03, 90), 0, 0.7), (dust(0.36, 700, 140, 520), 0.03, 0.8))
    return place(eq(eq(x, "high", 70), "low", 900, order=2), YARD, 0.16, 0.50)


def arm_moon():
    """A circling blade cuts: a breath of air."""
    f = some(0.90, 1.12)
    return place(eq(air(0.11, [420 * f, 1100 * f, 520 * f], 1.2, 0.4, 1.4), "low", 1800), YARD, 0.06, 0.12)


def arm_arrow():
    """A volley leaves an arrow box: strings and wood."""
    f = some(0.93, 1.07)
    x = mix((weight(150 * f, 0.022, 0.6, 0.012), 0, 0.6), (plate(310 * f, 0.06, 0.5, 0.9, 1800, 8), 0, 0.7), (plate(255 * f, 0.07, 0.5, 0.9, 1600, 8), 0.018, 0.5))
    return place(eq(eq(x, "high", 110), "low", 1500), YARD, 0.10, 0.20)


# --- the enemies ---------------------------------------------------------------------------------

def iron():
    """A hit that black iron survives."""
    f = some(0.80, 1.25)
    x = mix((crack(0.002, 500, 5000), 0, 0.6), (plate(470 * f, 0.15, 0.8, 0.55, 5000, 14), 0, 1.0), (weight(165 * f, 0.012, 0.5, 0.01), 0, 0.22))
    return place(dull(eq(x, "high", 150), 8, 7000), YARD, 0.12, 0.19)


def shatter():
    """A small war machine breaks into the strokes of its character."""
    f = some(0.88, 1.14)
    x = mix((crack(0.005, 450, 6000), 0, 0.75), (weight(118 * f, 0.024, 0.8, 0.015, 2.2), 0, 0.34), (plate(330 * f, 0.20, 0.8, 0.5, 5000, 18), 0, 0.85),
            (blast(0.035, 3200, 700, 0.02, 220), 0, 0.60), (pieces(7, 0.02, 0.26, 620, 1900, 0.065, 0.75, 0.6), 0, 0.85))
    return place(dull(eq(x, "high", 90), 5), YARD, 0.16, 0.42)


def ram_clang():
    """The shield of 冲 does not care: bright, and nothing behind it."""
    f = some(0.94, 1.07)
    x = mix((crack(0.0018, 1200, 8000), 0, 0.4), (plate(690 * f, 0.85, 0.85, 0.42, 7500, 18, slide=0.015), 0, 0.9), (plate(1130 * f, 0.4, 0.85, 0.5, 7500, 10), 0, 0.3))
    return place(dull(eq(x, "high", 380), 4), YARD, 0.18, 0.50)


def bow_draw():
    """弩 winds up for 0.8 s: iron teeth, a string under load that climbs, the catch. A warning, so it lives where little else is."""
    f = some(0.97, 1.04)
    n = seconds(0.52)
    ramp = np.linspace(0, 1, n)
    turn = 2 * np.pi * np.cumsum(1180 * f * 2 ** (0.75 * ramp ** 1.2)) / SR
    load = (np.sin(turn) + 0.45 * np.sin(2 * turn) + 0.2 * np.sin(3 * turn)) * (0.45 + 0.55 * np.sin(2 * np.pi * np.cumsum(24 + 30 * ramp) / SR) ** 2) * (0.25 + 0.75 * ramp) * (1 - ramp ** 14) * np.minimum(1, ramp * 25)
    x = mix((ratchet(7, 0.0, 0.098, 0.87, 1050 * f), 0, 0.85), (one(load), 0, 0.42), (plate(820 * f, 0.14, 0.8, 0.6), 0.50, 0.85), (crack(0.003, 600, 6000), 0.50, 0.5))
    return place(eq(x, "high", 220), YARD, 0.12, 0.68)


def bow_shot():
    f = some(0.95, 1.06)
    n = seconds(0.40)
    t = time(n)
    cord = sum(np.sin(2 * np.pi * 98 * f * k * (1 + 0.0004 * k * k) * t + k) * np.exp(-t * (9 + 5 * k)) / k ** 0.6 * abs(np.sin(k * 0.55)) for k in range(1, 17))
    x = mix((crack(0.004, 350, 5500), 0, 0.7), (one(cord), 0.003, 0.9), (weight(120 * f, 0.026, 0.9, 0.015), 0, 0.42), (plate(480 * f, 0.12, 0.8, 0.6), 0, 0.55),
            (air(0.26, [2600 * f, 1700 * f, 800 * f], 1.8, 0.10), 0.01, 0.55))
    return place(dull(eq(x, "high", 85), 3), YARD, 0.18, 0.50)


def gun_shot():
    """砲: a hollow iron tube, drier and higher than the bronze of the player."""
    f = some(0.95, 1.06)
    n = seconds(0.40)
    t = time(n)
    tube = sum(g * np.sin(2 * np.pi * 162 * f * k * (1 + 0.25 * np.exp(-t / 0.03)) * t) * np.exp(-t / d) for k, g, d in ((1, 1.0, 0.085), (3, 0.55, 0.05), (5, 0.35, 0.03), (7, 0.2, 0.02)))
    x = mix((crack(0.005, 300, 5000), 0, 0.7), (one(tube), 0, 0.95), (blast(0.045, 2400, 380, 0.03, 140), 0, 0.6), (plate(385 * f, 0.30, 0.7, 0.6, 5000, 16), 0.004, 0.36), (plate(560 * f, 0.08, 0.8, 0.7), 0.13, 0.2))
    return place(dull(eq(x, "high", 95), 3), YARD, 0.22, 0.60)


def gun_whistle():
    """The second half of the flight. Whoever hears it can still step aside, so it is a clear tone and it comes closer."""
    f = some(0.98, 1.03)
    n = seconds(0.60)
    ramp = np.linspace(0, 1, n)
    path = 1560 * f * 0.42 ** (ramp ** 1.15) * (1 + 0.008 * np.sin(2 * np.pi * 17 * ramp))
    turn = 2 * np.pi * np.cumsum(path) / SR
    tone = np.sin(turn) + 0.32 * np.sin(2 * turn) + 0.14 * np.sin(3 * turn)
    breath = kit.sweep(kit.noise(n), path * 1.5, 3.0, "band", 32, 1)
    x = (one(tone) + 0.35 * one(breath)) * (0.12 + 0.88 * ramp ** 1.6) * np.minimum(1, ramp * 20) * np.minimum(1, (1 - ramp) * 40)
    return place(x, YARD, 0.12, 0.62)


def shell_lands(size=1.0, length=0.95):
    f = some(0.94, 1.07) / size ** 0.5
    x = mix((crack(0.006, 250, 5500), 0, 0.6), (blast(0.115 * size, 4400, 340, 0.05, 105), 0, 1.0), (weight(68 * f, 0.066 * size, 1.4, 0.03, 2.8), 0, 0.62),
            (plate(180 * f, 0.4, 0.6, 0.55, 3500, 18), 0, 0.42), (dust(0.60 * size, 1000), 0.05, 0.50), (pieces(8, 0.12, 0.55 * size, 320, 1300, 0.07), 0, 0.36))
    return place(dull(eq(x, "high", 58), 2), YARD, 0.24, length)


def gun_impact():
    return shell_lands()


def mortar():
    return shell_lands(1.35, 1.2)


def ram_charge():
    """冲 lowers its shield: an ox horn for the 0.8 s in which it can still be stopped, wheels, then it breaks loose."""
    f = some(0.99, 1.02)
    notes = lambda note, force: [(0.0, 0.80, note, force, 420)]
    horn = W.brass(notes("g2", 1.0), 4, 1.5, 0.5, attack=0.05, glide=0.05) + 0.75 * one(W.brass(notes("d3", 0.95), 3, 1.4, 0.4, attack=0.05))[:len(W.brass(notes("g2", 1.0), 1))]
    horn = one(eq(eq(horn, "bell", 750, 0.8, 5), "high", 110))[:seconds(1.0)]
    n = len(horn)
    horn *= (0.55 + 0.45 * np.minimum(1, time(n) / 0.7))[:, None] * (0.86 + 0.14 * np.sin(2 * np.pi * 21 * time(n)))[:, None]
    x = mix((horn, 0, 1.0), (ratchet(13, 0.05, 0.095, 0.93, 470 * f), 0, 0.30), (weight(82 * f, 0.07, 1.1, 0.03, 2.4), 0.80, 0.9), (crack(0.006, 300, 4500), 0.80, 0.45), (plate(240 * f, 0.3, 0.6), 0.80, 0.4))
    return place(x, YARD, 0.18, 1.15)


# --- 死 and 將 ------------------------------------------------------------------------------------

def giant_step():
    """Dead weight, then the plates of the leg settle."""
    f = some(0.94, 1.06)
    x = mix((crack(0.006, 150, 2400), 0, 0.45), (weight(54 * f, 0.070, 1.2, 0.035, 3.6), 0, 0.62), (blast(0.075, 1700, 260, 0.04, 100), 0, 0.85),
            (plate(132 * f, 0.55, 0.6, 0.5, 3000, 22), 0.01, 0.85), (plate(214 * f, 0.35, 0.7, 0.5, 3600, 16), 0.135, 0.55), (pieces(4, 0.12, 0.36, 260, 800, 0.10), 0, 0.40),
            (dust(0.35, 700, 260, 1400), 0.03, 0.30))
    return place(eq(x, "high", 48), COURT, 0.22, 0.90)


def giant_strike():
    """An iron stroke as long as a bridge comes down on the stone."""
    f = some(0.95, 1.05)
    x = mix((air(0.10, [300, 900], 1.0, 0.95), 0, 0.35), (crack(0.009, 200, 6000), 0.02, 0.9), (weight(50 * f, 0.095, 1.9, 0.035, 3.6), 0.02, 0.62),
            (blast(0.15, 4600, 330, 0.06, 100), 0.02, 1.0), (plate(112 * f, 1.4, 0.75, 0.42, 5000, 36), 0.02, 0.95), (plate(233 * f, 0.7, 0.8, 0.45, 6000, 20), 0.024, 0.55),
            (dust(0.85, 900, 280, 1800), 0.07, 0.46), (pieces(8, 0.15, 0.80, 240, 1100, 0.10), 0, 0.42))
    return place(eq(x, "high", 45), COURT, 0.26, 1.60)


def giant_fall():
    """The iron groans, gives way, and comes down in parts. The last one is the heaviest."""
    n = seconds(0.62)
    ramp = np.linspace(0, 1, n)
    stress = Y.saw(74 * (1 + 0.5 * np.sin(2 * np.pi * 1.7 * ramp) - 0.35 * ramp) * (1 + 0.05 * np.interp(np.arange(n), np.arange(0, n, 400), kit.noise(len(range(0, n, 400))))))
    groan = one(eq(eq(stress, "bell", 520, 2.5, 14), "bell", 1240, 3.0, 11) * np.sin(np.pi * ramp) ** 0.7)
    parts = [(eq(groan, "high", 130), 0, 0.80), (dust(2.0, 700, 260, 1700), 0.35, 0.34), (pieces(18, 0.35, 1.75, 230, 1200, 0.11), 0, 0.70)]
    for at, size in ((0.34, 0.55), (0.58, 0.45), (0.74, 0.65), (0.93, 0.5), (1.12, 1.0)):
        g = some(0.9, 1.12) / (0.6 + 0.4 * size)
        parts += [(crack(0.007, 220, 5000), at, 0.55 * size), (weight(53 * g, 0.06 + 0.035 * size, 1.5, 0.035, 3.4), at, 0.62 * size),
                  (blast(0.09 + 0.07 * size, 3400, 300, 0.05, 100), at, 0.85 * size), (plate(120 * g, 0.6 + 0.8 * size, 0.7, 0.45, 4200, 30), at, 0.85 * size)]
    return place(eq(mix(*parts), "high", 45), COURT, 0.28, 2.6)


# --- 滅 and the core ------------------------------------------------------------------------------

def edict_charge():
    """Five strokes of the brush in 0.42 s, then the seal drops until 0.66. The same warning goes out before a blow of 將."""
    n = seconds(0.66)
    ramp = np.linspace(0, 1, n)
    turn = 2 * np.pi * np.cumsum(196 * 2 ** (ramp ** 1.7)) / SR
    tone = sum(np.sin(turn * k) / k ** 1.1 for k in (1, 1.5, 2, 3, 4, 6)) * (0.15 + 0.85 * ramp ** 1.5)
    strokes = [(air(0.105, [900 + 260 * i, 2600 + 420 * i, 1500 + 200 * i], 1.1, 0.35, 1.2), 0.084 * i, 0.55 + 0.09 * i) for i in range(5)]
    rush = one(kit.sweep(kit.noise(n), 260 * 14 ** ramp ** 1.3, 1.3, "band", 32, 2) * ramp ** 2.6)
    x = mix(*strokes, (one(tone), 0, 0.62), (rush, 0, 0.6))
    out = place(x, COURT, 0.16, 0.70)
    k = seconds(0.66)
    out[k:] *= np.linspace(1, 0, len(out) - k)[:, None] ** 2
    return out


def edict_strike():
    """The seal of heaven hits the board."""
    gong = D.great_gong(1.0, 3.0)
    x = mix((crack(0.012, 180, 8000), 0, 1.0), (weight(46, 0.12, 2.4, 0.045, 3.8), 0, 0.62), (blast(0.20, 6500, 330, 0.08, 100), 0, 1.0), (plate(104, 1.7, 0.75, 0.42, 5500, 38), 0, 0.80),
            (eq(gong, "high", 130, order=2), 0.0, 0.85), (D.cymbal(0.9, 1.6), 0.0, 0.24), (dust(1.2, 1000, 280, 2000), 0.08, 0.42), (pieces(12, 0.15, 1.1, 260, 1300, 0.10), 0, 0.22))
    return place(eq(x, "high", 42), COURT, 0.30, 2.5)


def bell(f, t60, hard=0.6):
    """Thick bronze: strike tone, minor third, fifth, octave."""
    n = seconds(t60 * 1.1)
    t = time(n)
    return one(sum(g * np.sin(2 * np.pi * f * r * some(0.998, 1.002) * t + some(0, 6.28)) * 10 ** (-3 * t / (t60 * d)) * np.exp(-f * r / (1500 + 7000 * hard)) for r, g, d in
                   ((0.5, 0.7, 1.0), (1, 1.0, 0.8), (1.19, 0.75, 0.7), (1.5, 0.5, 0.6), (2.0, 0.8, 0.5), (2.62, 0.45, 0.33), (3.0, 0.4, 0.28), (4.1, 0.3, 0.2), (5.4, 0.2, 0.13)))
               * np.minimum(1, t / 0.0008))


def core_hit():
    """The core rings under the blow, shorter than it would like to."""
    f = some(0.97, 1.03)
    x = mix((crack(0.005, 300, 4500), 0, 0.6), (weight(108 * f, 0.040, 0.9, 0.025, 2.4), 0, 0.42), (bell(784 * f, 1.0, 0.8), 0, 1.0), (bell(1175 * f, 0.6, 0.8), 0, 0.35), (plate(300 * f, 0.16, 0.7, 0.5), 0, 0.35), (pieces(3, 0.05, 0.16, 900, 1700, 0.05), 0, 0.16))
    return place(eq(x, "high", 80), YARD, 0.22, 0.62)


def core_low():
    """The alarm: two and two strokes on the small gongs, a semitone apart, and horns behind them."""
    parts = []
    for at, f, force in ((0.0, 784, 0.8), (0.13, 740, 1.0), (0.42, 784, 0.85), (0.55, 740, 1.0)):
        parts += [(D.small_gong(force, f)[:seconds(0.75)], at, 0.9), (D.tang(force, 118), at, 0.55), (crack(0.004, 600, 5000), at, 0.3)]
    horn = one(W.brass([(0.0, 0.30, "g3", 0.9), (0.42, 0.42, "ab3", 1.0)], 4, 1.4, 0.6))
    parts.append((eq(horn, "high", 180), 0, 0.62))
    return place(mix(*parts), COURT, 0.18, 1.35)


def core_lost():
    """The great gong cracks and everything above it comes down."""
    gong = D.great_gong(1.0, 4.0)
    n = len(gong)
    down = np.column_stack([kit.warp(gong[:, i], -260 * np.minimum(1, time(n) / 2.2)) for i in (0, 1)])
    horn = one(W.brass([(0.0, 0.8, "g3", 1.0), (0.8, 1.6, "f#3", 0.8)], 5, 1.2, 0.7))
    x = mix((crack(0.012, 180, 7000), 0, 0.9), (weight(48, 0.11, 2.0, 0.04, 3.4), 0, 0.62), (blast(0.22, 4500, 300, 0.08, 100), 0, 0.85), (eq(down, "high", 125, order=2), 0, 1.0), (eq(horn, "high", 170), 0.04, 0.60),
            (blast(0.10, 2200, 260, 0.05, 90), 0.55, 0.6), (weight(56, 0.07, 1.4, 0.035, 3.4), 0.55, 0.4), (blast(0.14, 2200, 240, 0.05, 90), 0.95, 0.7), (weight(52, 0.08, 1.4, 0.035, 3.4), 0.95, 0.45),
            (pieces(16, 0.4, 2.2, 230, 1300, 0.12), 0, 0.60), (dust(2.4, 800, 260, 1700), 0.3, 0.55))
    return place(eq(x, "high", 42), COURT, 0.30, 3.4)


# --- rounds, levels, money -------------------------------------------------------------------------
# Notes are G, D and A only: they are at home in all three pieces of music.

def run(notes, gap, length, force=(0.55, 0.95)):
    return mix(*[(S.zheng(note, length, np.interp(i, [0, max(1, len(notes) - 1)], force)), gap * i, 1.0) for i, note in enumerate(notes)])


def level_up():
    x = mix((run(["d4", "g4", "a4", "d5", "g5", "a5"], 0.046, 1.1), 0, 0.9), (bell(1568, 0.9, 0.8), 0.25, 0.16), (D.pai("g3", 0.9), 0.0, 0.35), (D.pai("d4", 1.0), 0.23, 0.42))
    return place(eq(x, "high", 150), COURT, 0.20, 1.25)


def round_start():
    drums = lambda f, force: D.crowd(lambda: D.tang(force, f * some(0.97, 1.03)), 5, 0.007)
    x = mix((drums(112, 0.8), 0, 0.7), (D.rim(0.8), 0.10, 0.4), (drums(112, 0.9), 0.20, 0.8), (D.rim(0.9), 0.30, 0.45), (drums(92, 1.0), 0.40, 1.0), (weight(66, 0.06, 1.0, 0.03, 2.6), 0.40, 0.28),
            (D.small_gong(0.9, 588), 0.40, 0.62), (D.cymbal(0.7, 1.0), 0.40, 0.26))
    return place(eq(x, "high", 60), COURT, 0.22, 1.6)


def round_won():
    drums = lambda f, force: D.crowd(lambda: D.tang(force, f * some(0.97, 1.03)), 5, 0.007)
    x = mix((drums(108, 0.9), 0, 0.75), (drums(108, 0.8), 0.14, 0.6), (drums(90, 1.0), 0.28, 1.0), (D.small_gong(0.8, 392), 0.28, 0.35), (run(["g3", "d4", "g4", "d5"], 0.05, 2.2), 0.28, 0.75),
            (S.zheng("g5", 1.6, 0.8), 0.56, 0.5))
    return place(eq(x, "high", 60), COURT, 0.24, 2.4)


def end():
    """The mech gives up: the gears run down and the hull sinks to its knees."""
    x = mix((servo([520, 330, 70], 1.1), 0, 0.30), (blast(0.10, 2400, 300, 0.05, 110), 0, 0.5), (weight(60, 0.075, 1.2, 0.035, 3.2), 0.72, 0.62), (plate(150, 0.9, 0.65, 0.5, 4000, 24), 0.72, 0.85),
            (pieces(9, 0.75, 1.5, 260, 1000, 0.11), 0, 0.50), (eq(D.great_gong(0.7, 2.4), "high", 110), 0.10, 0.40), (crack(0.25, 2200, 6000, 0.1), 0.9, 0.05))
    return place(eq(x, "high", 48), COURT, 0.26, 2.3)


def evolve():
    """The mech is empowered: armour opens, locks, and rings."""
    x = mix((servo([240, 520, 780], 0.36), 0, 0.22), (air(0.42, [260, 900, 3000], 1.0, 0.85), 0, 0.55), (ratchet(5, 0.10, 0.06, 0.85, 700), 0, 0.30),
            (crack(0.005, 300, 6500), 0.40, 0.7), (weight(80, 0.055, 1.2, 0.03, 2.6), 0.40, 0.55), (plate(294, 1.2, 0.8, 0.42, 6500, 24), 0.40, 0.65), (bell(587.33, 1.7, 0.7), 0.40, 0.50), (bell(880, 1.4, 0.7), 0.44, 0.26),
            (run(["g4", "d5", "g5"], 0.04, 1.4), 0.40, 0.34))
    return place(eq(x, "high", 62), COURT, 0.24, 1.75)


def buy():
    """The part goes onto the mech and locks."""
    x = mix((ratchet(4, 0.0, 0.055, 0.85, 880), 0, 0.45), (weight(120, 0.035, 0.8, 0.02), 0.20, 0.42), (plate(420, 0.55, 0.8, 0.45, 6500, 18), 0.20, 0.75), (crack(0.003, 500, 5000), 0.20, 0.4), (bell(784, 0.9, 0.6), 0.215, 0.26))
    return place(eq(x, "high", 95), YARD, 0.22, 0.80)


def refuse():
    """Two dull knocks: no."""
    knock = lambda f: mix((weight(f, 0.030, 0.25, 0.01, 1.4), 0, 0.9), (plate(f * 2.6, 0.07, 0.35, 0.8, 2500, 8), 0, 0.5))
    return place(eq(mix((knock(190), 0, 0.8), (knock(150), 0.105, 1.0)), "high", 90), YARD, 0.12, 0.34)


def cash(f, t60=0.32):
    """A copper coin with a square hole."""
    return mix((plate(f, t60, 0.9, 0.35, 9500, 7), 0, 1.0), (crack(0.0012, 2000, 9000), 0, 0.25))


def coin():
    x = mix(*[(cash(some(1750, 2500)), at + some(0, 0.012), g) for at, g in ((0.0, 0.8), (0.065, 1.0), (0.12, 0.55), (0.20, 0.35))])
    return place(eq(dull(eq(x, "high", 700), 3.0), "low", 9000), YARD, 0.18, 0.55)


def token(note):
    """A seal of the five elements comes to the mech: a small stone, not a jingle."""
    f = kit.hz(note)
    x = mix((bell(f, 0.55, 0.45), 0, 0.8), (plate(f * 1.5, 0.10, 0.6, 0.7, 6000, 6), 0, 0.35), (weight(210, 0.014, 0.4, 0.01, 1.2), 0, 0.35))
    return place(eq(x, "high", 170), YARD, 0.16, 0.42)


def start():
    """A seal is pressed onto paper."""
    f = some(0.95, 1.06)
    x = mix((crack(0.0025, 500, 4500), 0, 0.45), (weight(172 * f, 0.018, 0.4, 0.012, 1.4), 0, 0.55), (plate(640 * f, 0.10, 0.7, 0.6, 4500, 9), 0, 0.75), (bell(784, 0.40, 0.5), 0.004, 0.30))
    return place(eq(x, "high", 110), YARD, 0.12, 0.26)


# --- the rare ones ---------------------------------------------------------------------------------

def boom():
    return shell_lands(1.15, 1.0)


def spark():
    n = seconds(0.24)
    t = time(n)
    arc = eq(eq(np.sign(np.sin(2 * np.pi * np.cumsum(120 + 900 * np.exp(-t / 0.05)) / SR)) * kit.noise(n), "band", 1900, 0.7), "low", 5500)
    x = mix((one(arc * np.exp(-t / 0.06)), 0, 0.8), (crack(0.003, 900, 6000), 0, 0.6), (weight(180, 0.02, 0.8, 0.01), 0, 0.5))
    return place(dull(x), YARD, 0.16, 0.34)


def rain():
    """Ink comes down in heavy drops."""
    drops = np.zeros((seconds(0.62), 2))
    for at in np.sort(kit.rng.random(34)) * 0.5:
        f, m = some(420, 1300), seconds(0.05)
        t = time(m)
        drop = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.9 * t / 0.05)) / SR) * np.exp(-t / 0.011) * np.minimum(1, t / 0.001)
        k, side = seconds(at), some(0.2, 0.8)
        drops[k:k + m] += drop[:, None] * [1 - side, side] * some(0.3, 1.0) * (1 - at)
    return place(mix((one(drops), 0, 1.0), (air(0.6, [1400, 2200, 900], 0.8, 0.25), 0, 0.35)), YARD, 0.25, 0.75)


def jump():
    """A coil of steel lets go."""
    n = seconds(0.26)
    t = time(n)
    coil = sum(np.sin(2 * np.pi * np.cumsum(190 * k * (1 + 0.8 * t / 0.26 + 0.05 * np.sin(2 * np.pi * 34 * t))) / SR) / k for k in (1, 2.7, 4.3)) * np.exp(-t / 0.075)
    x = mix((one(coil), 0, 0.8), (weight(120, 0.025, 0.8, 0.015), 0, 0.42), (air(0.24, [500, 1800, 1100], 1.2, 0.3), 0, 0.5))
    return place(dull(eq(x, "high", 100)), YARD, 0.15, 0.38)


def shell():
    """The outer armour bursts."""
    x = mix((crack(0.007, 400, 7500), 0, 0.9), (plate(330, 0.55, 0.85, 0.5, 7000, 26), 0, 0.7), (weight(95, 0.045, 1.0, 0.025, 2.4), 0, 0.42), (blast(0.05, 3800, 500, 0.03, 150), 0, 0.5), (pieces(10, 0.04, 0.45, 520, 1900, 0.08), 0, 0.5))
    return place(eq(x, "high", 80), YARD, 0.22, 0.80)


# Name -> variants, and how loud its loudest 0.2 s is in the game (as LUFS). From this follows the volume in game/audio/effects/table.gd.
SOUNDS = {
    # What must be understood at once.
    core_low: (1, -16.0), gun_whistle: (2, -20.5), ram_charge: (2, -19.0), edict_charge: (1, -20.0), bow_draw: (3, -22.0), core_hit: (3, -20.5), hit: (3, -18.0), core_lost: (1, -15.0),
    # The largest things on the board.
    edict_strike: (1, -16.5), giant_strike: (3, -17.0), giant_fall: (2, -16.5), giant_step: (3, -23.0), mortar: (2, -19.0),
    # The own weapons, heard three to five times a second.
    slash: (5, -29.0), thrust: (5, -32.0), pierce: (3, -27.5), cannon: (5, -27.0), burst: (4, -27.5), stamp: (5, -26.5), stamp_hard: (3, -23.5), wing_shot: (4, -42.0),
    arm_thunder: (3, -32.5), arm_moon: (4, -43.0), arm_arrow: (3, -35.0),
    # The crowd.
    iron: (6, -39.0), shatter: (6, -34.0), ram_clang: (3, -33.0), bow_shot: (3, -29.0), gun_shot: (3, -28.0), gun_impact: (3, -26.0),
    # Changes, rounds and money.
    swap: (2, -23.0), guard: (2, -23.0), evolve: (1, -20.0), level_up: (1, -21.0), round_start: (1, -18.0), round_won: (1, -18.0), end: (1, -18.0),
    buy: (1, -22.5), refuse: (1, -24.0), coin: (3, -28.0), token: (5, -32.0), start: (2, -27.0),
    # The rare ones.
    boom: (2, -21.5), spark: (2, -26.0), rain: (1, -24.0), jump: (2, -26.0), shell: (2, -22.0),
}
CREST = 10.5 # So many dB above its loudness the blow is rounded off: many of them add up without clipping.
TOKENS = ["g5", "d5", "a5", "d6", "g5"]
PEAK = 0.8


def loud(x):
    """The loudest 0.2 s."""
    w = seconds(0.2)
    power = np.cumsum(np.vstack([np.zeros(2), kit._weighted(np.vstack([x, np.zeros((w, 2))])) ** 2]), axis=0)
    return -0.691 + 10 * np.log10(((power[w:] - power[:-w]) / w).sum(axis=1).max() + 1e-12)


# What strikes or is struck, again and again: how much of the highs goes, where they end, how much body comes in, and how many
# seconds the blow takes to rise. The own weapons sound for ten minutes, so none of them may be sharp.
MELLOW = {
    slash: (9, 3600, 4, 0.010), thrust: (9, 3200, 4, 0.004), pierce: (8, 3600, 4, 0.006), cannon: (8, 3200, 3, 0.004), burst: (8, 3000, 3, 0.005),
    stamp: (8, 2800, 3, 0.004), stamp_hard: (7, 3000, 2, 0.005), wing_shot: (9, 3000, 3, 0.003),
    iron: (9, 3000, 4, 0.003), shatter: (9, 3000, 4, 0.004), ram_clang: (8, 3400, 5, 0.003), bow_shot: (7, 3400, 3, 0.004), hit: (6, 4200, 2, 0.002), giant_strike: (5, 4000, 1, 0.003), gun_shot: (7, 3200, 3, 0.004), gun_impact: (7, 3000, 3, 0.004),
    # A warning is clear because the rest gives way to it, not because it is shrill.
    edict_charge: (7, 4600, 3, 0.003), bow_draw: (5, 4600, 2, 0.003), core_low: (4, 5000, 1, 0.003), core_hit: (4, 4200, 1, 0.003),
    edict_strike: (5, 4600, 2, 0.003), spark: (6, 4200, 2, 0.003), shell: (6, 4200, 2, 0.003), guard: (5, 4600, 2, 0.003), coin: (4, 6500, 0, 0.002),
}


def mellow(x, depth, top, body, rise):
    """Round instead of sharp: less above 2 kHz, more between 150 and 800 Hz, and no blow that starts at full height."""
    x = eq(eq(eq(x, "highshelf", 1900, 0.7, -depth), "low", top, order=2), "bell", 340, 0.5, body)
    start = int(np.argmax(np.abs(x).max(axis=1) > 0.02 * np.abs(x).max()))
    t = np.maximum(0, np.arange(len(x)) - start) / SR
    return x * ((0.5 - 0.5 * np.cos(np.pi * np.minimum(1, t / rise))) * (1 - 0.35 * np.exp(-t / 0.012)))[:, None]


def soft(x, top):
    """Straight up to 0.6 of `top`, then round. Both sides move together."""
    high = np.abs(x).max(axis=1)
    over = np.maximum(0, high / top - 0.6)
    return x * (np.where(over > 0, 0.6 + 0.4 * np.tanh(over / 0.4), high / top) * top / (high + 1e-12))[:, None]


def main(folder, only):
    folder = pathlib.Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    sheet = folder / "effects.json"
    notes = json.loads(sheet.read_text()) if sheet.exists() else {}
    for make, (count, target) in SOUNDS.items():
        name = make.__name__
        if only and name not in only:
            continue
        takes = []
        for i in range(count):
            kit.reseed(zlib.crc32(f"{name}{i}".encode()))
            x = make(TOKENS[i]) if make is token else make()
            if make in MELLOW:
                x = mellow(x, *MELLOW[make])
            x = kit.width(x, 1.0, 180)
            x[:8] *= np.linspace(0, 1, 8)[:, None]
            takes.append(x)
        # All takes of a sound are equally loud, and the one with the highest peak sets the scale.
        for _ in range(3):
            takes = [x * kit.gain(-20 - loud(x)) for x in takes]
            takes = [soft(x, kit.gain(-20 + CREST)) for x in takes]
        scale = PEAK / max(np.abs(x).max() for x in takes)
        for i, x in enumerate(takes):
            kit.save(folder / f"{name}_{i + 1}.wav", x * scale)
        db = target + 20 - 20 * np.log10(scale)
        notes[name] = {"takes": count, "db": round(float(db), 1), "loud": target, "seconds": round(len(takes[0]) / SR, 2)}
        print(f"{name:13s} {count} takes  {len(takes[0]) / SR:5.2f} s  volume {db:6.1f} dB  peak in the game {db + 20 * np.log10(PEAK):6.1f} dB", flush=True)
    sheet.write_text(json.dumps(notes, indent=1))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
