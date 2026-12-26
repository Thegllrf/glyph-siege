"""Electronic voices: saws without aliases, bass, pads, distorted low strings, drum machine, risers."""
import numpy as np
import kit
from kit import SR, seconds, eq


def saw(f, start=None):
    """Sawtooth whose jump is rounded off over two samples (polyBLEP). `f`: Hz for every sample."""
    f = np.asarray(f, dtype=float)
    step = f / SR
    phase = (np.cumsum(step) + (kit.rng.random() if start is None else start)) % 1.0
    out = 2 * phase - 1
    a = phase < step
    x = phase[a] / step[a]
    out[a] -= x + x - x * x - 1
    b = phase > 1 - step
    x = (phase[b] - 1) / step[b]
    out[b] -= x * x + x + x + 1
    return out


def square(f, start=None):
    """Half a period between two saws."""
    start = kit.rng.random() if start is None else start
    return 0.5 * (saw(f, start) - saw(f, (start + 0.5) % 1.0))


def stack(f, voices=7, cents=14.0, spread=0.85):
    """Many detuned saws in stereo."""
    out = np.zeros((len(f), 2))
    for i in range(voices):
        place = 2 * i / (voices - 1) - 1
        tone = saw(f * 2 ** (cents * place * (1 + 0.1 * kit.rng.standard_normal()) / 1200))
        pan = spread * (place if i % 2 else -place)
        out[:, 0] += tone * np.cos((pan + 1) * np.pi / 4)
        out[:, 1] += tone * np.sin((pan + 1) * np.pi / 4)
    return out / np.sqrt(voices)


def pad(chord, length, cutoff, attack=0.4, release=0.6, cents=16.0):
    """`cutoff`: Hz, or a list over the length."""
    n = seconds(length + release * 2.5)
    t = np.arange(n) / SR
    out = sum(stack(np.full(n, kit.hz(note)), 7, cents) for note in chord)
    cut = np.interp(t, np.linspace(0, length, len(cutoff)), cutoff) if isinstance(cutoff, (list, tuple)) else np.full(n, cutoff)
    out = kit.sweep(out, cut, 0.8, "low", 128, 2)
    env = np.clip(t / attack, 0, 1) * np.where(t < length, 1.0, np.exp(-(t - length) / release))
    out = eq(out, "high", 120) * env[:, None]
    return out / (np.abs(out).max() + 1e-9)


def bass(note, length, force=1.0, cutoff=900.0, snap=2200.0, dirt=2.2, slide=0.0):
    """A round sub under a dirty saw whose filter snaps shut."""
    n = seconds(length + 0.03)
    t = np.arange(n) / SR
    f = kit.hz(note) * 2 ** (-slide * np.exp(-t / 0.03) / 1200)
    top = 0.6 * saw(f, 0.0) + 0.5 * saw(f * 1.004, 0.3) + 0.4 * square(f * 0.998, 0.1)
    top = kit.sweep(top, cutoff + snap * force * np.exp(-t / 0.07), 1.6, "low", 64, 2)
    top = eq(kit.drive(top * 0.6, dirt), "high", 95)
    sub = np.sin(2 * np.pi * np.cumsum(f) / SR)
    env = np.clip(t / 0.003, 0, 1) * np.clip((length + 0.03 - t) / 0.03, 0, 1)
    return (0.62 * top + 0.75 * sub) * env * force


def chug(notes, open_=False, dirt=16.0, tone=3400.0):
    """Distorted low strings, played twice and set left and right. `notes`: (second, length, [notes], force, muted)."""
    import strings
    end = max(x[0] + x[1] for x in notes) + 0.3
    n = seconds(end)
    out = np.zeros((n, 2))
    for side in (0, 1):
        dry = np.zeros(n)
        for at, length, chord, force, muted in notes:
            begin = max(0, seconds(at + abs(kit.rng.normal(0, 0.004))))
            for note in chord:
                own = kit.hz(note) * 2 ** (kit.rng.normal(0, 3) / 1200)
                x = strings.string(own, length + 0.12, [(0.0, strings.pick(own, force, 0.9, 0.12, 7.0))],
                                   t60=0.5 if muted else 6.0, bright=0.10 if muted else 0.9, damp=(length, 0.05))
                x = x / (np.abs(x).max() + 1e-9) * force
                m = min(len(x), n - begin)
                dry[begin:begin + m] += x[:m]
        dry = eq(eq(dry, "high", 75), "bell", 750, 0.7, 5)
        hot = kit.drive(dry * 1.2, dirt, 0.08)
        hot = kit.drive(eq(hot, "bell", 500, 0.8, -3), 2.0)
        # The loudspeaker box: nothing above 5 kHz, a bump at the bottom and one of presence.
        box = eq(eq(hot, "low", tone, 0.9, order=2), "high", 70, 0.8, order=2)
        box = eq(eq(box, "bell", 110, 1.1, 4), "bell", 2300, 1.0, 4)
        out[:, side] = eq(box, "bell", 420 + 90 * side, 1.4, -4)
    return out / (np.abs(out).max() + 1e-9)


def kick(force=1.0, f=47.0, length=0.42):
    n = seconds(length)
    t = np.arange(n) / SR
    sweep_ = f * (1 + 4.2 * np.exp(-t / 0.018) + 1.0 * np.exp(-t / 0.06))
    out = np.sin(2 * np.pi * np.cumsum(sweep_) / SR) * np.exp(-t / 0.17) * np.clip((length - t) / 0.04, 0, 1)
    click = eq(kit.noise(n), "band", 3600, 0.8) * np.exp(-t / 0.004)
    return kit.drive(out * 1.1 + 0.35 * click, 1.8) * force


def snare(force=1.0, tail=0.16, f=188.0):
    n = seconds(0.45)
    t = np.arange(n) / SR
    tone = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.5 * np.exp(-t / 0.012))) / SR) * np.exp(-t / 0.07)
    tone += 0.5 * np.sin(2 * np.pi * f * 1.78 * t) * np.exp(-t / 0.045)
    wires = eq(eq(kit.rng.standard_normal((n, 2)), "high", 1500), "bell", 5200, 0.7, 4)
    wires *= (np.exp(-t / tail * 1.6) * 0.8 + 0.7 * np.exp(-t / 0.01))[:, None]
    out = 0.75 * tone[:, None] + 0.42 * wires
    return kit.drive(out, 1.9) * force


def clap(force=1.0):
    n = seconds(0.4)
    t = np.arange(n) / SR
    env = sum(np.where(t > d, np.exp(-(t - d) / 0.006), 0) for d in (0, 0.011, 0.021)) + np.where(t > 0.03, 0.8 * np.exp(-(t - 0.03) / 0.085), 0)
    out = eq(eq(kit.rng.standard_normal((n, 2)), "band", 1500, 0.8), "high", 700) * env[:, None]
    return out / np.abs(out).max() * force


def hat(force=1.0, open_=False):
    n = seconds(0.34 if open_ else 0.07)
    t = np.arange(n) / SR
    metal = sum(np.sign(np.sin(2 * np.pi * f * t + kit.rng.random() * 6)) for f in (3263, 4051, 5229, 5871, 7331, 8123))
    out = eq(0.25 * metal + 0.8 * kit.noise(n), "high", 7200, order=2) * np.exp(-t / (0.11 if open_ else 0.017))
    return out / (np.abs(out).max() + 1e-9) * force


def riser(length, low=300, high=9000):
    """Noise and a tone that climb together and stop dead."""
    n = seconds(length)
    f = np.linspace(0, 1, n)
    out = kit.sweep(kit.rng.standard_normal((n, 2)), low * (high / low) ** f, 1.6, "band", 128, 1)
    tone = stack(110 * 2 ** (3 * f ** 1.5), 5, 20)
    out = out + 0.35 * eq(tone, "high", 200)
    return out / np.abs(out).max() * (f ** 2.2)[:, None]


def boom(length=3.0, f=38.0):
    """A low impact that sinks."""
    n = seconds(length)
    t = np.arange(n) / SR
    out = np.sin(2 * np.pi * np.cumsum(f * (1 + 1.6 * np.exp(-t / 0.09))) / SR) * np.exp(-t / (length * 0.28))
    hit = eq(kit.noise(n), "low", 1800) * np.exp(-t / 0.05)
    out = kit.drive(out + 0.5 * hit, 2.2)
    return out * np.clip((length - t) / 0.1, 0, 1)


def anvil(force=1.0, f=640.0):
    """Struck iron plates, for the machine."""
    n = seconds(1.1)
    t = np.arange(n) / SR
    out = sum(g * np.sin(2 * np.pi * f * r * kit.rng.uniform(0.995, 1.005) * t + kit.rng.random()) * np.exp(-t / d) for r, g, d in
              ((1, 0.8, 0.22), (1.47, 0.7, 0.17), (2.09, 0.8, 0.2), (2.56, 0.5, 0.12), (3.39, 0.5, 0.1), (4.72, 0.35, 0.07), (6.1, 0.25, 0.05)))
    out += 0.8 * eq(kit.noise(n), "high", 2500) * np.exp(-t / 0.005)
    return kit.drive(out / np.abs(out).max(), 1.6) * force


def pluck(note, length=0.34, force=1.0, cutoff=5200.0, decay=0.09, detune=11.0):
    """Bright glassy synth pluck in stereo for arpeggios and cyber hooks."""
    n = seconds(length)
    t = np.arange(n) / SR
    f = kit.hz(note)
    left = 0.6 * saw(np.full(n, f * 2 ** (-detune / 1200)), 0.0) + 0.4 * square(np.full(n, f * 2), 0.25)
    right = 0.6 * saw(np.full(n, f * 2 ** (detune / 1200)), 0.35) + 0.4 * square(np.full(n, f * 2), 0.75)
    out = np.column_stack([left, right])
    cut = 350 + cutoff * (0.35 + 0.65 * force) * np.exp(-t / decay)
    out = kit.sweep(out, cut, 1.1, "low", 64, 2)
    env = np.clip(t / 0.0025, 0, 1) * np.exp(-t / max(0.05, length * 0.38)) * np.clip((length - t) / 0.02, 0, 1)
    out = eq(out * env[:, None], "high", 180)
    return out / (np.abs(out).max() + 1e-9) * force


def braam(note, length=2.4, force=1.0, dirt=2.6):
    """Towering mecha horn blast in stereo: detuned low saws, sub weight and metallic grit."""
    n = seconds(length + 0.4)
    t = np.arange(n) / SR
    f = kit.hz(note)
    glide = f * 2 ** (-45 * np.exp(-t / 0.10) / 1200)
    body = stack(glide, voices=7, cents=18.0, spread=0.8) + 0.55 * stack(glide * 2, voices=5, cents=14.0, spread=0.6)
    cut = 220 + 2100 * np.clip(t / 0.22, 0, 1) ** 0.7 * np.exp(-np.maximum(0, t - 0.35) / (length * 0.9))
    body = kit.sweep(body, cut, 1.1, "low", 128, 2)
    body = kit.drive(body * 0.9, dirt, 0.06)
    sub = np.sin(2 * np.pi * np.cumsum(glide) / SR)[:, None]
    env = np.clip(t / 0.055, 0, 1) * np.where(t < length, 1.0, np.exp(-(t - length) / 0.14))
    out = eq(0.75 * body + 0.45 * sub, "high", 32) * env[:, None]
    return out / (np.abs(out).max() + 1e-9) * force


def lead(notes, voices=7, cents=13.0, cutoff=5200.0, under=0.5, **shape):
    """Many saws that sing one line in stereo, with the octave below. `notes` as in winds.phrase."""
    import winds
    shape.setdefault("glide", 0.03)
    shape.setdefault("shake", (5.5, 14, 0.3))
    f, loud = winds.phrase(notes, **shape)
    out = stack(f, voices, cents, 0.8) + under * stack(f / 2, 3, 8, 0.3)
    out = kit.sweep(out, 500 + cutoff * loud, 0.9, "low", 128, 2) * loud[:, None]
    return eq(out, "high", 220) / (np.abs(out).max() + 1e-9)
