"""Tools that all demos share: filters, saturation, the room, the mixing desk and the master.

Everything is synthesised here. Signals are float arrays at 44.1 kHz, mono (n,) or stereo (n, 2).
"""
import wave
import numpy as np
from scipy import signal
from scipy.ndimage import map_coordinates

SR = 44100
rng = np.random.default_rng(1)
STEPS = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}


def reseed(number):
    global rng
    rng = np.random.default_rng(number)


def midi(name):
    """d5, f#4, eb3 -> MIDI number."""
    if not isinstance(name, str):
        return name
    pitch = STEPS[name[0]] + name.count("#") - name[1:].count("b")
    return pitch + 12 * (int(name[-1]) + 1)


def hz(name):
    return 440.0 * 2 ** ((midi(name) - 69) / 12)


def gain(db):
    return 10 ** (db / 20)


def seconds(t):
    return int(round(t * SR))


def curve(n, points, power=1.0):
    """Straight lines through (second, value) pairs. A power above 1 bends the falls like a decay."""
    t = np.arange(n) / SR
    xs, ys = zip(*points)
    return np.interp(t, xs, ys) ** power


# --- filters -------------------------------------------------------------------------------------

def _rbj(kind, f, q=0.707, db=0.0):
    f = min(f, SR * 0.47)
    w = 2 * np.pi * f / SR
    c, alpha, a = np.cos(w), np.sin(w) / (2 * q), 10 ** (db / 40)
    if kind == "low":
        b0, b1, b2, a0, a1, a2 = (1 - c) / 2, 1 - c, (1 - c) / 2, 1 + alpha, -2 * c, 1 - alpha
    elif kind == "high":
        b0, b1, b2, a0, a1, a2 = (1 + c) / 2, -1 - c, (1 + c) / 2, 1 + alpha, -2 * c, 1 - alpha
    elif kind == "band":
        b0, b1, b2, a0, a1, a2 = alpha, 0, -alpha, 1 + alpha, -2 * c, 1 - alpha
    elif kind == "bell":
        b0, b1, b2, a0, a1, a2 = 1 + alpha * a, -2 * c, 1 - alpha * a, 1 + alpha / a, -2 * c, 1 - alpha / a
    else:
        s = 2 * np.sqrt(a) * alpha
        k = 1 if kind == "highshelf" else -1
        b0 = a * ((a + 1) + k * (a - 1) * c + s)
        b1 = -2 * k * a * ((a - 1) + k * (a + 1) * c)
        b2 = a * ((a + 1) + k * (a - 1) * c - s)
        a0 = (a + 1) - k * (a - 1) * c + s
        a1 = 2 * k * ((a - 1) - k * (a + 1) * c)
        a2 = (a + 1) - k * (a - 1) * c - s
    return np.array([[b0 / a0, b1 / a0, b2 / a0, 1.0, a1 / a0, a2 / a0]])


def eq(x, kind, f, q=0.707, db=0.0, order=1):
    """kind: low, high, band, bell, lowshelf, highshelf."""
    for _ in range(order):
        x = signal.sosfilt(_rbj(kind, f, q, db), x, axis=0)
    return x


def sweep(x, cutoff, q=0.9, kind="low", block=64, order=2):
    """A filter whose cutoff moves. `cutoff` is one value per sample."""
    out = np.array(x, dtype=float)
    for _ in range(order):
        state = np.zeros((1, 2) + out.shape[1:])
        for i in range(0, len(out), block):
            sos = _rbj(kind, float(np.clip(cutoff[min(i, len(cutoff) - 1)], 25, 19000)), q)
            out[i:i + block], state = signal.sosfilt(sos, out[i:i + block], axis=0, zi=state)
    return out


def drive(x, amount, bias=0.0):
    """Soft clipping at four times the rate, so that it adds no aliases. Keeps the peak near 1."""
    up = signal.resample_poly(x, 4, 1, axis=0)
    up = np.tanh(up * amount + bias) - np.tanh(bias)
    return signal.resample_poly(up, 1, 4, axis=0)[:len(x)] / np.tanh(max(amount, 0.5))


def warp(x, cents):
    """Bends the pitch: `cents` holds one value per output sample."""
    at = np.cumsum(2 ** (np.asarray(cents) / 1200))
    return map_coordinates(x, [at - at[0]], order=3, mode="constant")


def noise(n):
    return rng.standard_normal(n)


def echo(x, gap, times=4, keep=0.5, spread=0.7, dark=2600):
    """Repeats that jump from side to side and lose their highs. Stereo."""
    x = np.column_stack([x, x]) if x.ndim == 1 else x
    late = seconds(gap)
    out = np.zeros((len(x) + late * times, 2))
    out[:len(x)] += x
    for i in range(1, times + 1):
        x = eq(eq(x, "low", dark), "high", 200) * keep
        side = spread * (1 if i % 2 else -1)
        out[late * i:late * i + len(x)] += x * [1 - max(side, 0), 1 + min(side, 0)]
    return out


def gate(x, step, pattern, floor=0.15, shift=1):
    """Chops a held sound in steps of `step` seconds; the right ear runs `shift` steps behind, so the sound wanders."""
    level = np.array([{"X": 1.0, "x": 0.7, "o": 0.4}.get(c, floor) for c in pattern])
    at = (np.arange(len(x)) / SR / step).astype(int)
    k = max(1, seconds(min(0.008, step / 6)))
    sides = [np.convolve(level[(at - s) % len(level)], np.ones(k) / k, "same") for s in (0, shift)]
    return x * np.column_stack(sides)


# --- room ----------------------------------------------------------------------------------------

def hall(t60=1.8, dark=0.45, predelay=0.018, first=0.35, size=1.0, seed=7):
    """Impulse response of a hall in stereo: early reflections, then a diffuse tail whose highs die sooner.
    t60 holds for the middle, `dark` is the share of it that is left at 8 kHz."""
    own = np.random.default_rng(seed)
    n = seconds(predelay + t60 * 1.25)
    t = np.arange(n) / SR
    tail = np.zeros((n, 2))
    edges = [30, 180, 500, 1400, 3600, 8000, 16000]
    for i, (low, high) in enumerate(zip(edges, edges[1:])):
        share = [1.12, 1.08, 1.0, 0.86, 0.5 + 0.5 * dark, dark][i]
        band = signal.butter(2, [low, high], "band", fs=SR, output="sos")
        part = signal.sosfilt(band, own.standard_normal((n, 2)), axis=0)
        tail += part * (10 ** (-3 * t / (t60 * share)))[:, None]
    # The tail grows out of the reflections instead of starting with them.
    tail *= np.clip((t - predelay) / (0.035 * size), 0, 1)[:, None] ** 0.7
    tail /= np.sqrt((tail ** 2).sum(axis=0))
    early = np.zeros((n, 2))
    for i in range(18):
        when = predelay * 0.5 + 0.006 + 0.075 * size * own.random() ** 1.3
        for side in (0, 1):
            at = seconds(when + own.uniform(-0.004, 0.004))
            early[max(at, 1), side] += own.choice([-1, 1]) * np.exp(-when * 22)
    early = eq(eq(early, "low", 7000), "high", 150)
    early /= np.sqrt((early ** 2).sum(axis=0))
    return early * first + tail * (1 - first)


def wet(x, room):
    x = np.column_stack([x, x]) if x.ndim == 1 else x
    return signal.fftconvolve(x, room, axes=0)


# --- desk ----------------------------------------------------------------------------------------

class Desk:
    """Stems with a dry and a send track each. All stems share the rooms."""

    def __init__(self, length, rooms):
        self.n = seconds(length)
        self.rooms = rooms
        self.dry = {}
        self.sends = {}
        self.windows = {}

    def stem(self, name):
        if name not in self.dry:
            self.dry[name] = np.zeros((self.n, 2))
            self.sends[name] = {room: np.zeros((self.n, 2)) for room in self.rooms}
        return self.dry[name]

    def put(self, name, x, at, db=0.0, pan=0.0, send=0.2, room=None):
        """Adds a sound at a time in seconds. A mono sound gets level and a tiny delay between the ears."""
        track = self.stem(name)
        x = x * gain(db)
        if x.ndim == 1:
            angle = (pan + 1) * np.pi / 4
            late = int(abs(pan) * 0.00035 * SR)
            wide = np.zeros((len(x) + late, 2))
            wide[(late if pan > 0 else 0):(late if pan > 0 else 0) + len(x), 0] = x * np.cos(angle) * 1.4142
            wide[(late if pan < 0 else 0):(late if pan < 0 else 0) + len(x), 1] = x * np.sin(angle) * 1.4142
            x = wide
        start = seconds(at)
        for (first, last), other in self.windows.items():
            # A sound belongs to the part in which it is first heard; a player may be a little early.
            loud = np.abs(x).max(axis=1)
            onset = start + int(np.argmax(loud > 0.02 * loud.max()))
            if first - seconds(0.05) <= onset < last - seconds(0.05):
                other.put(name, x, (start - first) / SR + other.early, 0.0, 0.0, send, room)
        if start < 0:
            x, start = x[-start:], 0
        x = x[:max(0, self.n - start)]
        track[start:start + len(x)] += x
        if send:
            self.sends[name][room or next(iter(self.rooms))][start:start + len(x)] += x * send

    def window(self, first, last, tail=9.0, early=0.1):
        """Collects the sounds of one part a second time, for a loop."""
        other = Desk((last - first) / SR + tail + early, self.rooms)
        other.early = early
        self.windows[first, last] = other

    def ring(self, key, name):
        """One part of one stem as a circle: what rings on after its end sounds at its start."""
        first, last = key
        other = self.windows[key]
        x = other.render(name)
        n = last - first
        out = np.zeros((n, 2))
        np.add.at(out, (np.arange(len(x)) - seconds(other.early)) % n, x)
        return out

    def render(self, name):
        out = self.stem(name).copy()
        for room, send in self.sends[name].items():
            if send.any():
                out += wet(send, self.rooms[room])[:self.n]
        return out


def follow(x, attack, release):
    """Envelope follower on blocks of 32 samples, back at full rate."""
    level = np.abs(x).max(axis=1) if x.ndim == 2 else np.abs(x)
    n = len(level) // 32 + 1
    level = np.pad(level, (0, n * 32 - len(level))).reshape(n, 32).max(axis=1)
    up, down = np.exp(-32 / (attack * SR)), np.exp(-32 / (release * SR))
    out = np.empty(n)
    held = 0.0
    for i, value in enumerate(level):
        k = up if value > held else down
        held = value + (held - value) * k
        out[i] = held
    return np.interp(np.arange(len(x)), np.arange(n) * 32 + 16, out)


def squeeze(x, threshold, ratio, attack=0.012, release=0.16, makeup=0.0, key=None):
    """Compressor, threshold in dB."""
    level = 20 * np.log10(follow(x if key is None else key, attack, release) + 1e-9)
    cut = np.minimum(0.0, (threshold - level) * (1 - 1 / ratio)) + makeup
    return x * (gain(cut)[:, None] if x.ndim == 2 else gain(cut))


def width(x, amount, below=140.0):
    """Scales the sides; under `below` Hz everything stays in the middle."""
    mid, side = x.mean(axis=1), (x[:, 0] - x[:, 1]) / 2
    side = eq(side, "high", below, order=2) * amount
    return np.column_stack([mid + side, mid - side])


# --- loudness ------------------------------------------------------------------------------------

def _weighted(x):
    # The two filters of the standard, moved to 44.1 kHz.
    k, q = np.tan(np.pi * 1681.974450955533 / SR), 0.7071752369554196
    high, mid = 10 ** (3.999843853973347 / 20), 10 ** (3.999843853973347 / 20 * 0.4996667741545416)
    a0 = 1 + k / q + k * k
    shelf = np.array([[(high + mid * k / q + k * k) / a0, 2 * (k * k - high) / a0, (high - mid * k / q + k * k) / a0,
                       1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]])
    k, q = np.tan(np.pi * 38.13547087602444 / SR), 0.5003270373238773
    a0 = 1 + k / q + k * k
    rumble = np.array([[1.0, -2.0, 1.0, 1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]])
    return signal.sosfilt(np.vstack([shelf, rumble]), x, axis=0)


def loudness(x, window=0.4, hop=0.1):
    """Loudness of every window in LUFS (ITU-R BS.1770)."""
    power = np.cumsum(np.vstack([np.zeros(2), _weighted(x) ** 2]), axis=0)
    w, h = seconds(window), seconds(hop)
    starts = np.arange(0, len(x) - w, h)
    mean = (power[starts + w] - power[starts]) / w
    return -0.691 + 10 * np.log10(mean.sum(axis=1) + 1e-12)


def lufs(x):
    """Integrated loudness with both gates."""
    parts = loudness(x)
    parts = parts[parts > -70]
    power = 10 ** (parts / 10)
    return 10 * np.log10(power[parts > 10 * np.log10(power.mean()) - 10].mean())


def true_peak(x):
    return 20 * np.log10(np.abs(signal.resample_poly(x, 4, 1, axis=0)).max() + 1e-12)


def limit(x, ceiling=-1.3, ahead=0.004, release=0.09):
    """Peak limiter that looks ahead, measured at four times the rate."""
    top = gain(ceiling)
    fine = np.abs(signal.resample_poly(x, 4, 1, axis=0)).max(axis=1)
    peak = fine[:len(x) * 4].reshape(-1, 4).max(axis=1)
    need = np.minimum(1.0, top / np.maximum(peak, 1e-9))
    a = seconds(ahead)
    # Lowest gain in the next `ahead` seconds, held, then released slowly.
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    need = minimum_filter1d(need, 2 * a + 1)
    k = np.exp(-1 / (release * SR))
    log = np.log(need)
    smooth = np.empty_like(log)
    held = 0.0
    for i, value in enumerate(log.tolist()):
        held = value if value < held else value + (held - value) * k
        smooth[i] = held
    smooth = uniform_filter1d(np.exp(smooth), a)
    return x * smooth[:, None]


def duck(stems, key, names, depth, release=0.13):
    """Stems step back while `key` sounds. Does nothing where one of them is missing."""
    if key not in stems:
        return
    level = follow(stems[key], 0.002, release)
    level = np.clip(level / (np.percentile(level, 99) + 1e-9), 0, 1)
    for name in names:
        if name in stems:
            stems[name] = stems[name] * (1 - depth * level)[:, None]


def master(x, target=-14.0, ceiling=-1.3, gains=None):
    """Rumble out, light glue, then loudness and peaks. Returns the master and its two gains.
    With `gains` of an earlier master the target is ignored."""
    x = eq(x, "high", 27, order=2)
    x = width(x, 1.0, 110)
    if gains:
        return limit(squeeze(x * gains[0], -9, 1.6, 0.03, 0.2) * gains[1], ceiling), gains
    first, second = gain(-18 - lufs(x)), 1.0
    x = squeeze(x * first, -9, 1.6, 0.03, 0.2)
    for _ in range(4):
        second *= gain(target - lufs(limit(x * second, ceiling)))
    return limit(x * second, ceiling), (first, second)


def save(path, x):
    """24-bit WAV."""
    data = np.clip(x, -1, 1)
    ints = np.ascontiguousarray(data * 8388607).astype("<i4", order="C")
    raw = ints.astype("<i4").view("u1").reshape(-1, 4)[:, :3].tobytes()
    with wave.open(str(path), "wb") as f:
        f.setnchannels(2)
        f.setsampwidth(3)
        f.setframerate(SR)
        f.writeframes(raw)


def load(path):
    with wave.open(str(path)) as f:
        width_, channels = f.getsampwidth(), f.getnchannels()
        raw = np.frombuffer(f.readframes(f.getnframes()), "u1").reshape(-1, width_)
        rate = f.getframerate()
    ints = np.zeros((len(raw), 4), "u1")
    ints[:, 4 - width_:] = raw
    x = ints.view("<i4").reshape(-1, channels) / 2147483648
    if channels == 1:
        x = np.column_stack([x[:, 0], x[:, 0]])
    return x if rate == SR else signal.resample_poly(x, SR, rate, axis=0)
