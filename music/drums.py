"""Skins, wood and bronze. Every stroke is made anew, so no two are the same."""
import numpy as np
import kit
from kit import SR, seconds, eq

# Partials of a round skin with air behind it.
SKIN = np.array([1.0, 1.50, 1.98, 2.24, 2.44, 2.92, 3.16, 3.50, 3.89, 4.15, 4.61, 5.08])


def skin(f, force=1.0, t60=0.9, drop=0.5, glide=0.045, hard=0.5, knock=0.5, length=None):
    """`f`: where the pitch settles, `drop`: how much higher it starts, `hard`: felt 0 to stick 1."""
    length = length or t60 * 1.3
    n = seconds(length)
    t = np.arange(n) / SR
    f = f * kit.rng.uniform(0.992, 1.008)
    phase = 2 * np.pi * np.cumsum(f * (1 + drop * force * np.exp(-t / glide))) / SR
    out = np.zeros(n)
    place = kit.rng.uniform(0.75, 1.25, len(SKIN))
    for i, ratio in enumerate(SKIN):
        level = place[i] * (1.0 if i == 0 else 0.62 * np.exp(-i * (0.42 - 0.26 * hard * force)))
        fall = t60 / (1 + 0.55 * i) * (1.0 if i else 0.9)
        out += level * np.sin(ratio * phase + kit.rng.random() * 0.4) * 10 ** (-3 * t / fall)
    # The beater: a slap of the skin and a click.
    m = seconds(0.09)
    slap = kit.noise(m) * np.exp(-np.arange(m) / SR / (0.006 + 0.012 * (1 - hard)))
    slap = eq(eq(slap, "low", 900 + 6500 * hard * force), "high", 120)
    out[:m] += knock * force * slap / (np.abs(slap).max() + 1e-9)
    out[:32] *= np.linspace(0, 1, 32)
    out[-256:] *= np.linspace(1, 0, 256)
    return out / (np.abs(out).max() + 1e-9) * force


def big(force=1.0, f=60.0):
    """大鼓: a skin of 1.5 m, felt more than heard, with weight on the beat."""
    out = skin(f, force, t60=1.15, drop=0.65, glide=0.05, hard=0.5, knock=0.9)
    t = np.arange(len(out)) / SR
    out += 0.3 * force * np.sin(2 * np.pi * np.cumsum(f * (1 + 0.4 * np.exp(-t / 0.03))) / SR) * np.exp(-t / 0.22)
    return eq(eq(kit.drive(out, 1.5), "bell", 170, 0.8, 4), "bell", 2400, 0.7, 4)


def tang(force=1.0, f=104.0):
    """堂鼓: the war drum of the middle."""
    return skin(f, force, t60=0.75, drop=0.45, glide=0.03, hard=0.55, knock=0.7)


def pai(note, force=1.0):
    """排鼓: a tuned set for runs."""
    return skin(kit.hz(note), force, t60=0.5, drop=0.3, glide=0.02, hard=0.7, knock=0.6)


def ban(force=1.0):
    """板鼓: a small dry crack above everything."""
    return skin(410, force, t60=0.12, drop=0.25, glide=0.008, hard=1.0, knock=1.2, length=0.2)


def rim(force=1.0):
    n = seconds(0.12)
    t = np.arange(n) / SR
    out = sum(g * np.sin(2 * np.pi * f * kit.rng.uniform(0.99, 1.01) * t) * np.exp(-t / d) for f, g, d in
              ((455, 0.6, 0.02), (730, 0.7, 0.018), (1310, 0.6, 0.012), (2150, 0.4, 0.008), (3400, 0.25, 0.005)))
    out += 0.6 * eq(kit.noise(n), "high", 1500) * np.exp(-t / 0.003)
    return out / np.abs(out).max() * force


def crowd(stroke, players=5, late=0.012, room=0.75):
    """Several players strike together, almost. Returns stereo."""
    hits = [stroke() for _ in range(players)]
    delays = np.abs(kit.rng.normal(0, late, players))
    delays -= delays.min()
    n = max(len(h) for h in hits) + seconds(delays.max()) + 1
    out = np.zeros((n, 2))
    for i, (hit, delay) in enumerate(zip(hits, delays)):
        pan = np.linspace(-room, room, players)[i] if players > 1 else 0.0
        at = seconds(delay)
        level = kit.rng.uniform(0.75, 1.0)
        out[at:at + len(hit), 0] += hit * level * np.cos((pan + 1) * np.pi / 4)
        out[at:at + len(hit), 1] += hit * level * np.sin((pan + 1) * np.pi / 4)
    return out / (np.abs(out).max() + 1e-9)


def _bronze(f, count, spread, t60, high_loss, bloom, length, tilt, slide=0.0):
    """Hundreds of partials that are no multiples of each other. `bloom`: the highs arrive later."""
    n = seconds(length)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    freqs = f * (1 + (spread - 1) * np.sort(kit.rng.random(count)) ** 1.6)
    bend = 1 + slide * np.exp(-t / 0.09)
    turn = 2 * np.pi * np.cumsum(bend) / SR
    for own in freqs:
        if own > 17000:
            continue
        part = own / f
        fall = t60 / part ** high_loss
        level = part ** -tilt * kit.rng.uniform(0.3, 1.0)
        rise = bloom * (part - 1) / spread + 0.0008
        env = 10 ** (-3 * t / fall) * (1 - np.exp(-t / rise))
        tone = np.sin(own * turn + kit.rng.random() * 6.283) * env * level
        pan = kit.rng.uniform(0.2, 0.8)
        out[:, 0] += tone * pan
        out[:, 1] += tone * (1 - pan)
    return out / (np.abs(out).max() + 1e-9)


def great_gong(force=1.0, length=5.0):
    """大锣: a dark stroke that opens up into a roar."""
    out = _bronze(72, 170, 75, 4.5, 0.42, 0.45, length, 0.30)
    n = len(out)
    t = np.arange(n) / SR
    low = np.sin(2 * np.pi * 73.4 * t) * np.exp(-t / 1.3) + 0.6 * np.sin(2 * np.pi * 110.3 * t) * np.exp(-t / 1.0)
    out += 0.25 * low[:, None]
    out[-4410:] *= np.linspace(1, 0, 4410)[:, None]
    return out / np.abs(out).max() * force


def small_gong(force=1.0, f=520.0):
    """小锣: its pitch slides up after the stroke, the call of the opera stage."""
    out = _bronze(f, 46, 14, 1.3, 0.55, 0.01, 1.5, 0.9, slide=-0.13)
    return out * force


def cymbal(force=1.0, t60=1.5, f=390.0, length=None):
    """钹: a pair of plates. Noise fills the gaps between the partials."""
    length = length or t60 * 1.4
    out = _bronze(f, 170, 38, t60, 0.28, 0.012, length, -0.05)
    n = len(out)
    t = np.arange(n) / SR
    hiss = eq(kit.rng.standard_normal((n, 2)), "high", 4200) * (0.35 * np.exp(-t / (t60 * 0.16)) + 0.8 * np.exp(-t / 0.012))[:, None]
    out = out + 0.4 * hiss / np.abs(hiss).max()
    out = eq(out, "high", 500)
    out[-2205:] *= np.linspace(1, 0, 2205)[:, None]
    return out / np.abs(out).max() * force


def swell(length, f=390.0):
    """A cymbal roll that grows and stops."""
    n = seconds(length)
    t = np.arange(n) / SR
    out = np.zeros((n + seconds(2.0), 2))
    at = 0.0
    while at < length:
        hit = cymbal(1.0, 0.9, f, 1.0)
        i = seconds(at)
        out[i:i + len(hit)] += hit[:len(out) - i] * (0.05 + 0.95 * (at / length) ** 2.2)
        at += kit.rng.uniform(0.055, 0.075)
    return out / np.abs(out).max()
