"""Lines that breathe: dizi, suona, brass and a choir. A phrase is one voice, so notes run into each other."""
import numpy as np
import kit
from kit import SR, seconds, eq


def phrase(notes, glide=0.035, shake=(5.4, 24, 0.22), attack=0.03, release=0.08, tongue=0.55, scoop=0.0, tail=0.3):
    """`notes`: (second, length, note, force) or with a fifth value, the cents below from which it slides up.
    `shake`: vibrato as (per second, cents, delay). Returns frequency and loudness for every sample."""
    n = seconds(max(x[0] + x[1] for x in notes) + tail)
    t = np.arange(n) / SR
    pitch = np.full(n, float(kit.midi(notes[0][2])))
    loud = np.zeros(n)
    cents = np.zeros(n)
    wobble = 0.0
    last = -9.0
    for i, item in enumerate(notes):
        at, length, note, force = item[:4]
        slide = item[4] if len(item) > 4 else scoop
        a = seconds(at)
        pitch[a:] = kit.midi(note)
        joined = at - last < 0.03
        following = i + 1 < len(notes) and notes[i + 1][0] - (at + length) < 0.03
        own = t[a:] - at
        body = 0.90 + 0.10 * np.exp(-own / 0.12) + 0.06 * np.sin(np.pi * np.clip(own / max(length, 0.4), 0, 1))
        env = body * (1.0 if joined else np.clip(own / attack, 0, 1) ** 0.8)
        if joined:
            env = env * (1 - tongue * np.exp(-((own - 0.004) / 0.011) ** 2))
        end = length if following else length + release * 6
        fade = np.ones(len(own)) if following else np.where(own < length, 1.0, np.exp(-(own - length) / release))
        stop = min(n, a + seconds(end))
        loud[a:stop] = (env * fade * force)[:stop - a]
        cents[a:stop] = 0
        if slide:
            cents[a:stop] -= (slide * np.exp(-own / 0.045))[:stop - a]
        rate, depth, delay = shake
        cents[a:stop] += (depth * np.clip((own - delay) / 0.3, 0, 1) * np.sin(2 * np.pi * rate * (1 + 0.03 * np.sin(own * 2.1)) * own))[:stop - a]
        last = at + length
    m = max(3, seconds(glide))
    window = np.hanning(m) / np.hanning(m).sum()
    pitch = np.convolve(np.pad(pitch, (m, m), "edge"), window, "same")[m:-m]
    smooth = np.hanning(120) / np.hanning(120).sum()
    loud = np.convolve(loud, smooth, "same")
    drift = np.convolve(kit.noise(n // 2000 + 8), np.ones(3) / 3, "same")
    cents += 3 * np.interp(np.arange(n), np.arange(len(drift)) * 2000, drift)
    return 440 * 2 ** ((pitch + cents / 100 - 69) / 12), loud


def dizi(notes, breath=0.12, buzz=0.30, **shape):
    """Bamboo flute with the reed membrane that makes it bright."""
    f, loud = phrase(notes, **shape)
    n = len(f)
    turn = 2 * np.pi * np.cumsum(f) / SR
    out = np.zeros(n)
    for k, level in enumerate([1.0, 0.62, 0.42, 0.20, 0.16, 0.08, 0.06, 0.035, 0.025], 1):
        out += np.where(f * k < 15000, level, 0) * loud ** (1 + 0.28 * (k - 1)) * np.sin(k * turn + k * 0.7)
    air = kit.noise(n)
    wind = kit.sweep(air, f * 2, 3.0, "band", 256, 1) + 0.5 * eq(air, "band", 5200, 0.7)
    onset = np.maximum(0, np.gradient(loud) * SR / 40)
    out += breath * wind * (loud ** 0.8 + np.convolve(onset, np.ones(1500) / 1500, "same")[:n])
    reed = eq(kit.drive(out * 0.6, 4.0), "band", 3900, 0.7) * loud
    ripple = 1 + 0.35 * eq(kit.noise(n), "low", 70) / 0.05 * 0.05
    out = out + buzz * reed * ripple
    return eq(out, "high", 280) / (np.abs(out).max() + 1e-9)


def _formants(f, peaks, floor=0.05):
    level = np.full(np.shape(f), floor)
    for center, height, wide in peaks:
        level = level + height / (1 + ((f - center) / wide) ** 2)
    return level


def suona(notes, **shape):
    """Double reed with a brass bell: many strong partials, a nasal edge, wide shakes and slides."""
    shape.setdefault("shake", (5.9, 38, 0.16))
    shape.setdefault("scoop", 70)
    f, loud = phrase(notes, **shape)
    n = len(f)
    turn = 2 * np.pi * np.cumsum(f) / SR
    out = np.zeros(n)
    peaks = [(950, 1.0, 330), (1650, 0.75, 380), (2950, 0.55, 420), (4300, 0.18, 700)]
    for k in range(1, 27):
        level = _formants(f * k, peaks) * np.clip((13000 - f * k) / 3000, 0, 1)
        out += level * loud ** (1 + 0.05 * k) * np.sin(k * turn + 0.5 * k * k)
    out += 0.05 * eq(kit.noise(n), "band", 2600, 0.8) * loud
    return eq(eq(out, "high", 240), "highshelf", 5000, 0.7, -5) / (np.abs(out).max() + 1e-9)


def brass(notes, players=4, edge=1.0, spread=0.5, dark=1.0, **shape):
    """Horns and trombones in stereo. The louder, the brighter; `edge` drives the metal."""
    shape.setdefault("attack", 0.045)
    shape.setdefault("scoop", 45)
    shape.setdefault("shake", (4.8, 9, 0.4))
    shape.setdefault("tongue", 0.7)
    total = None
    for p in range(players):
        moved = [(max(0, x[0] + kit.rng.normal(0, 0.006)),) + tuple(x[1:]) for x in notes]
        f, loud = phrase(moved, **shape)
        f = f * 2 ** (kit.rng.normal(0, 4.5) / 1200)
        n = len(f)
        turn = 2 * np.pi * np.cumsum(f) / SR + kit.rng.random() * 6
        # The highs follow the loudness a moment later, which is the sound of a brass attack.
        late = np.convolve(loud, np.ones(700) / 700, "full")[:n]
        cut = (330 + 2600 * edge * late ** 1.7) / dark
        out = np.zeros(n)
        for k in range(1, int(min(40, 12000 / f.min())) + 1):
            out += np.exp(-np.maximum(0, f * k - 260) / cut) / k ** 0.35 * np.sin(k * turn) * loud
        out += 0.012 * eq(kit.noise(n), "band", 1800, 0.7) * loud
        pan = np.linspace(-spread, spread, players)[p] if players > 1 else 0.0
        wide = np.column_stack([out * np.cos((pan + 1) * np.pi / 4), out * np.sin((pan + 1) * np.pi / 4)])
        if total is None:
            total = wide
        else:
            m = min(len(total), n)
            total = total[:m] + wide[:m]
    return eq(total, "high", 45) / (np.abs(total).max() + 1e-9)


VOWELS = {"ah": [(700, 1.0, 9), (1150, 0.6, 10), (2700, 0.22, 14), (3400, 0.12, 14)],
          "oh": [(480, 1.0, 8), (850, 0.5, 9), (2500, 0.10, 14), (3300, 0.06, 14)],
          "oo": [(330, 1.0, 6), (680, 0.25, 8), (2400, 0.04, 14)]}


def choir(chord, length, vowel="ah", singers=5, attack=0.5, release=0.7, force=1.0):
    """A held chord of voices in stereo."""
    from synth import saw
    n = seconds(length + release * 3)
    t = np.arange(n) / SR
    env = np.clip(t / attack, 0, 1) ** 1.3 * np.where(t < length, 1.0, np.exp(-(t - length) / release))
    out = np.zeros((n, 2))
    for note in chord:
        for _ in range(singers):
            rate, depth = kit.rng.uniform(4.6, 5.9), kit.rng.uniform(10, 26)
            slow = np.interp(t, np.linspace(0, t[-1], 12), kit.rng.normal(0, 7, 12))
            cents = depth * np.sin(2 * np.pi * rate * t + kit.rng.random() * 6) * np.clip(t / 0.6, 0, 1) + slow + kit.rng.normal(0, 5)
            voice = saw(kit.hz(note) * 2 ** (cents / 1200)) * (1 + 0.15 * np.sin(2 * np.pi * rate * t))
            pan = kit.rng.uniform(0.12, 0.88)
            out[:, 0] += voice * np.sqrt(1 - pan)
            out[:, 1] += voice * np.sqrt(pan)
    air = kit.rng.standard_normal((n, 2)) * 0.10 * np.sqrt(len(chord) * singers)
    source = eq(out + air, "low", 3800)
    voiced = sum(eq(source, "band", f, q) * g for f, g, q in VOWELS[vowel]) + 0.10 * eq(source, "low", 900)
    voiced = eq(voiced, "high", 110) * env[:, None]
    return voiced / (np.abs(voiced).max() + 1e-9) * force
