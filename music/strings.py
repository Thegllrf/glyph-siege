"""Plucked and bowed strings: a string is a delay line whose wave loses energy at every turn."""
import functools
import numpy as np
from scipy import signal
import kit
from kit import SR, seconds, eq

# Resonances of the bodies: Hz, gain, seconds to fall by 60 dB.
PIPA = [(238, 0.5, 0.09), (412, 1.0, 0.10), (590, 0.9, 0.08), (873, 0.9, 0.07), (1240, 0.8, 0.05), (1730, 0.9, 0.045),
        (2380, 0.8, 0.035), (3150, 0.7, 0.03), (4300, 0.45, 0.02)]
ZHENG = [(92, 0.5, 0.25), (184, 0.9, 0.22), (287, 0.9, 0.20), (421, 0.8, 0.17), (603, 0.7, 0.14), (811, 0.6, 0.12),
         (1190, 0.55, 0.09), (1820, 0.5, 0.07), (2900, 0.4, 0.04)]
CELLO = [(98, 0.35, 0.10), (187, 0.8, 0.12), (228, 0.9, 0.10), (420, 0.7, 0.08), (640, 0.7, 0.06), (1050, 0.5, 0.05),
         (1900, 0.5, 0.03), (2600, 0.5, 0.025), (3400, 0.3, 0.02)]


@functools.lru_cache(maxsize=None)
def _body(name):
    modes = {"pipa": PIPA, "zheng": ZHENG, "cello": CELLO}[name]
    n = seconds(0.3)
    t = np.arange(n) / SR
    ir = sum(g * np.sin(2 * np.pi * f * t) * 10 ** (-3 * t / d) * (f / 800) ** 0.3 for f, g, d in modes)
    return ir / np.sqrt((ir ** 2).sum())


@functools.lru_cache(maxsize=None)
def _wood(name, amount):
    """String and body as one filter. Between two resonances the body would cancel the string and swallow single notes,
    so its colour is kept between -3 and +4 dB and the phase is the smallest one that goes with it."""
    n = 1 << 15
    level = np.abs(1 + amount * np.fft.fft(_body(name), n))
    f = np.abs(np.fft.fftfreq(n, 1 / SR))
    middle = np.exp(np.log(level[(f > 80) & (f < 5000)]).mean())
    level = np.clip(level / middle, 10 ** (-3 / 20), 10 ** (4 / 20))
    fold = np.zeros(n)
    fold[0], fold[1:n // 2], fold[n // 2] = 1, 2, 1
    return np.fft.ifft(np.exp(np.fft.fft(np.fft.ifft(np.log(level)) * fold))).real[:seconds(0.25)]


def body(x, name, amount):
    """Direct string plus the wood it is mounted on."""
    return signal.fftconvolve(x, _wood(name, amount))[:len(x)]


def _loop(f, t60, bright):
    """Delay and filter taps of one turn. `bright`: how many seconds a partial at 5 kHz needs to fall by 60 dB."""
    at_low = 10 ** (-3 / (f * t60))
    at_high = 10 ** (-3 / (f * bright))
    # One-zero lowpass (1 - s) + s z^-1 with the wanted loss at 5 kHz.
    c = 1 - np.cos(2 * np.pi * 5000 / SR)
    ratio = min(0.9999, (at_high / at_low) ** 2)
    s = 0.5 * (1 - np.sqrt(max(0.0, 1 - 2 * (1 - ratio) / c)))
    whole = SR / f - s
    d = int(whole) - 1
    x = whole - d
    # Lagrange interpolation for the fraction of a sample.
    lag = np.array([-(x - 1) * (x - 2) * (x - 3) / 6, x * (x - 2) * (x - 3) / 2, -x * (x - 1) * (x - 3) / 2, x * (x - 1) * (x - 2) / 6])
    return d, at_low * np.convolve(lag, [1 - s, s])


def string(f, length, strokes, t60=3.0, bright=0.6, damp=None):
    """`strokes`: list of (second, excitation). `damp`: (second, t60 after it), the hand on the string."""
    n = seconds(length)
    drive_ = np.zeros(n + 4096)
    for at, burst in strokes:
        i = seconds(at)
        burst = burst[:max(0, n - i)]
        drive_[i:i + len(burst)] += burst
    d, taps = _loop(f, t60, bright)
    stop = n + 1
    after = 1.0
    if damp:
        stop, after = seconds(damp[0]), 10 ** (-3 / (f * damp[1]))
    pad = d + len(taps) + 1
    y = np.zeros(pad + n + d)
    for i in range(0, n, d):
        m = min(d, n - i)
        start = pad + i - d - (len(taps) - 1)
        turn = np.convolve(y[start:start + m + len(taps) - 1], taps, "valid")
        if i > stop:
            turn *= after
        y[pad + i:pad + i + m] = drive_[i:i + m] + turn
    return y[pad:pad + n]


def pick(f, force, hard, place, warm=3.0):
    """What a nail or plectrum gives to the string: a short push, brighter when it is harder.
    Partials above `warm` times the note grow weaker."""
    period = SR / f
    n = max(32, int(period))
    # The nail lets go: a narrow hump, the same for every stroke, so that the notes of a tune are equally full. A little
    # noise on top, new every time. Noise alone gives every note other partials, some without their fundamental.
    hump = np.zeros(n)
    wide = max(4, int(period * 0.16))
    hump[:wide] = np.hanning(wide + 2)[1:-1]
    rough = kit.noise(n) * np.hanning(n) ** 0.3
    push = hump / np.sqrt((hump ** 2).sum()) + 0.45 * rough / np.sqrt((rough ** 2).sum())
    push = (push - push.mean()) * np.sqrt(n) * 0.6
    # The point of the pluck takes out the partials that have a node there.
    gap = max(1, int(period * place))
    comb = np.zeros(n + gap)
    comb[:n] += push
    comb[gap:] -= push
    cut = 900 + 9500 * hard * (0.35 + 0.65 * force)
    k = np.exp(-2 * np.pi * f * warm / SR)
    comb = signal.lfilter([1 - k], [1, -k], comb)
    return eq(comb, "low", cut) * force


def _finish(x, peak=1.0):
    return x / (np.abs(x).max() + 1e-9) * peak


def pipa(note, length=1.0, force=0.8, hold=None, roll=0.0, swell=None):
    """Short bright lute. `roll`: strokes per second of 轮指, `swell`: loudness of the roll over its length."""
    f = kit.hz(note)
    hold = length if hold is None else hold
    out = 0
    for part, detune in ((0.62, -1.1), (0.38, 1.3)):
        own = f * 2 ** (detune / 1200)
        strokes = [(0.0, pick(own, force, 0.95, 0.09, 4.0))]
        if roll:
            t = 0.0
            i = 0
            while t < hold - 0.03:
                t += (1 + 0.10 * kit.rng.standard_normal() * 0.5) / roll
                i += 1
                level = np.interp(t / hold, np.linspace(0, 1, len(swell)), swell) if swell else 1.0
                finger = [0.62, 0.72, 0.66, 0.78, 1.0][i % 5]
                strokes.append((t, pick(own, force * level * finger * kit.rng.uniform(0.88, 1.1), 0.8, 0.09 + 0.02 * kit.rng.random(), 4.0)))
        out = out + part * string(own, length, strokes, t60=min(2.6, 520 / f + 0.9), bright=0.30, damp=(hold, 0.12))
    # The nail on the wood.
    tick = kit.noise(seconds(0.012)) * np.exp(-np.arange(seconds(0.012)) / 60)
    out[:len(tick)] += eq(tick, "band", 3400, 1.2) * 0.5 * np.abs(out).max()
    out = body(out, "pipa", 0.9)
    out = eq(eq(out, "high", 170), "bell", 2600, 0.8, 4)
    return _finish(out, force)


def zheng(note, length=2.5, force=0.8, slide=0.0, shake=0.0, hold=None, bend_time=0.13):
    """Long zither string. `slide`: cents below the note where it starts, the left hand presses it up.
    `shake`: depth of the left hand's vibrato in cents."""
    f = kit.hz(note)
    n = seconds(length)
    out = 0
    for part, detune in ((0.6, -0.7), (0.4, 0.9)):
        own = f * 2 ** (detune / 1200)
        damp = (hold, 0.2) if hold else None
        out = out + part * string(own, length * 1.08 + 0.02, [(0.0, pick(own, force, 0.75, 0.13, 2.4))], t60=min(5.5, 900 / f + 1.6), bright=0.75, damp=damp)
    if slide or shake:
        t = np.arange(n) / SR
        cents = -slide * np.clip(1 - t / bend_time, 0, 1) ** 1.6
        cents = cents + shake * np.clip((t - 0.16) / 0.25, 0, 1) * np.sin(2 * np.pi * 5.6 * (t - 0.16))
        out = kit.warp(out, cents)
    out = body(out[:n], "zheng", 0.8)
    out = eq(eq(out, "high", 70), "bell", 3200, 0.7, 2.5)
    fade = min(n, seconds(0.05))
    out[-fade:] *= np.linspace(1, 0, fade)
    return _finish(out, force)


def bowed(notes, players=5, spread=9.0, bright=2600, attack=0.012, release=0.05, grit=0.25):
    """A section of low strings in stereo. `notes`: list of (second, length, note, force), short notes are bounced."""
    end = max(at + length for at, length, _, _ in notes) + 0.4
    n = seconds(end)
    out = np.zeros((n, 2))
    for p in range(players):
        detune = kit.rng.normal(0, spread / 2)
        line = np.zeros(n)
        for at, length, note, force in notes:
            begin = max(0.0, at + kit.rng.normal(0, 0.007))
            m = seconds(length + release * 3)
            t = np.arange(m) / SR
            f = kit.hz(note) * 2 ** ((detune + kit.rng.normal(0, 2)) / 1200)
            wobble = 1 + 0.0028 * np.sin(2 * np.pi * (5.1 + 0.3 * p) * t + p) * np.clip(t / 0.35 - 0.4, 0, 1)
            phase = np.cumsum(f * wobble) / SR + kit.rng.random()
            tone = np.zeros(m)
            top = int(min(48, 11000 / f))
            for k in range(1, top + 1):
                tone += np.sin(2 * np.pi * k * phase) * (0.45 if k == 1 else 1.0) / k ** 0.75
            rasp = eq(kit.noise(m), "band", min(6000, f * 9), 0.6) * grit * (0.35 + np.exp(-t / 0.03))
            env = np.clip(t / attack, 0, 1) * np.where(t < length, 1.0, np.exp(-(t - length) / release))
            env *= 0.72 + 0.28 * np.exp(-t / 0.09)
            i = seconds(begin)
            m = min(m, n - i)
            line[i:i + m] += (tone + rasp)[:m] * env[:m] * force
        line = body(line, "cello", 0.9)
        line = eq(eq(eq(line, "low", bright, 0.7), "high", 60), "bell", 1400, 0.8, 4)
        place = np.linspace(-0.7, 0.7, players)[p] if players > 1 else 0.0
        out[:, 0] += line * np.cos((place + 1) * np.pi / 4)
        out[:, 1] += line * np.sin((place + 1) * np.pi / 4)
    return out / (np.abs(out).max() + 1e-9)
