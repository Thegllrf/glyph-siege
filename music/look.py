"""Eyes instead of ears: numbers and one picture for a finished demo.

uv run --with numpy --with scipy --with pillow python music/look.py FOLDER/A.wav [FOLDER/other.wav ...]
With the stems next to it (A_low.wav ...) it also tells how far each stem stands out of the rest.
A file named A_loop_calm.wav is checked at its seam.
"""
import sys
sys.dont_write_bytecode = True
import json
import pathlib
import numpy as np
from scipy import signal
from PIL import Image, ImageDraw
import kit
from kit import SR

BANDS = [(20, 60), (60, 120), (120, 250), (250, 500), (500, 1000), (1000, 2000), (2000, 4000), (4000, 8000), (8000, 16000)]


def spectrum(x):
    f, p = signal.welch(x.T, SR, nperseg=8192)
    p = p.sum(axis=0)
    return [10 * np.log10(p[(f >= a) & (f < b)].sum() + 1e-15) for a, b in BANDS]


def onsets(x):
    """Rise of the spectrum, 200 values a second."""
    hop = SR // 200
    f, t, z = signal.stft(x.mean(axis=1), SR, nperseg=1024, noverlap=1024 - hop)
    mag = np.log1p(300 * np.abs(z))
    return np.maximum(0, np.diff(mag, axis=1)).sum(axis=0)


def tempo(x):
    o = onsets(x)
    o = o - o.mean()
    auto = signal.fftconvolve(o, o[::-1])[len(o) - 1:]
    lags = np.arange(len(auto))
    bpm = 60 * 200 / np.maximum(lags, 1)
    ok = (bpm > 60) & (bpm < 180)
    return float(bpm[ok][auto[ok].argmax()]), float(auto[ok].max() / auto[0])


def report(path):
    path = pathlib.Path(path)
    x = kit.load(path)
    short = kit.loudness(x, 3.0, 0.5)
    mid, side = x.mean(axis=1), (x[:, 0] - x[:, 1]) / 2
    print(f"== {path.name}: {len(x) / SR:.1f} s, {kit.lufs(x):.1f} LUFS, true peak {kit.true_peak(x):.1f} dBTP, "
          f"crest {20 * np.log10(np.abs(x).max() / np.sqrt((x ** 2).mean())):.1f} dB, clipped samples {(np.abs(x) > 0.999).sum()}, "
          f"loudness range (10-95 %) {np.percentile(short, 95) - np.percentile(short, 10):.1f} LU")
    print(f"   sides to middle {10 * np.log10((side ** 2).mean() / (mid ** 2).mean() + 1e-12):.1f} dB, left-right correlation "
          f"{np.corrcoef(x.T)[0, 1]:.2f}, left minus right {10 * np.log10((x[:, 0] ** 2).mean() / (x[:, 1] ** 2).mean()):.1f} dB, "
          f"lost in mono {kit.lufs(np.column_stack([mid, mid])) - kit.lufs(x):.1f} LU, tempo found {tempo(x)[0]:.1f}")
    s = spectrum(x)
    print("   bands dB re whole:", "  ".join(f"{a}-{b}: {v - 10 * np.log10(sum(10 ** (q / 10) for q in s)):.0f}" for (a, b), v in zip(BANDS, s)))
    info = path.with_suffix(".json")
    marks = []
    if info.exists():
        data = json.loads(info.read_text())
        marks = data["marks"]
        ends = [m[0] for m in marks[1:]] + [len(x) / SR]
        for (start, name), end in zip(marks, ends):
            part = x[int(start * SR):int(end * SR)]
            hits = signal.find_peaks(onsets(part), prominence=np.percentile(onsets(x), 90), distance=8)[0]
            print(f"   {name:8s} {start:5.1f}-{end:5.1f} s  {kit.lufs(part):6.1f} LUFS  {len(hits) / (end - start):.1f} onsets/s")
        stems = {n: path.with_name(f"{path.stem}_{n}.wav") for n in data["stems"]}
        if all(p.exists() for p in stems.values()):
            tracks = {n: kit.load(p) for n, p in stems.items()}
            whole = sum(tracks.values())
            print("   how far a stem stands above everything else, dB, best third-octave per part (audible from about -6 up):")
            for n, y in tracks.items():
                row = []
                for (start, name), end in zip(marks, ends):
                    a, b = int(start * SR), int(end * SR)
                    f, p = signal.welch(y[a:b].mean(axis=1), SR, nperseg=4096)
                    _, r = signal.welch((whole - y)[a:b].mean(axis=1), SR, nperseg=4096)
                    edges = 50 * 2 ** (np.arange(0, 26) / 3)
                    best = max((10 * np.log10(p[(f >= lo) & (f < hi)].sum() / (r[(f >= lo) & (f < hi)].sum() + 1e-18) + 1e-9), lo) for lo, hi in zip(edges, edges[1:]) if ((f >= lo) & (f < hi)).any())
                    row.append(f"{name} {best[0]:+.0f}@{best[1]:.0f}" if best[0] > -40 else f"{name} -")
                print(f"     {n:7s}", "  ".join(row))
    draw(path, x, short, marks)


def draw(path, x, short, marks):
    w, h = 1500, 420
    img = Image.new("RGB", (w, h + 330), (14, 14, 18))
    f, t, z = signal.stft(x.mean(axis=1), SR, nperseg=4096, noverlap=4096 - 1024)
    db = 20 * np.log10(np.abs(z) + 1e-7)
    rows = np.geomspace(18000, 40, h)
    cols = np.linspace(0, len(t) - 1, w)
    pic = db[np.clip(np.searchsorted(f, rows), 0, len(f) - 1)][:, cols.astype(int)]
    v = np.clip((pic + 100) / 75, 0, 1)
    rgb = np.stack([np.clip(v * 2.2 - 0.5, 0, 1), np.clip(v * 2 - 1, 0, 1) ** 1.2, np.clip(np.sin(v * 3.1) * 0.8, 0, 1)], axis=2)
    img.paste(Image.fromarray((rgb * 255).astype("u1")), (0, 0))
    d = ImageDraw.Draw(img)
    for hz_ in (50, 100, 200, 500, 1000, 2000, 5000, 10000):
        y = int(np.interp(np.log(hz_), (np.log(40), np.log(18000)), (h, 0)))
        d.line((0, y, 6, y), fill=(200, 200, 200))
        d.text((9, y - 6), str(hz_), fill=(200, 200, 200))
    blocks = x[:len(x) // w * w].reshape(w, -1, 2)
    for side in (0, 1):
        mid = h + 55 + side * 100
        top = np.abs(blocks[:, :, side]).max(axis=1) * 48
        rms = np.sqrt((blocks[:, :, side] ** 2).mean(axis=1)) * 48
        for i in range(w):
            d.line((i, mid - top[i], i, mid + top[i]), fill=(70, 110, 150))
            d.line((i, mid - rms[i], i, mid + rms[i]), fill=(170, 210, 240))
    base = h + 210
    points = [(int((i * 0.5 + 1.5) * SR / len(x) * w), base + 110 - np.clip((v + 40) / 32, 0, 1) * 105) for i, v in enumerate(short)]
    d.line(points, fill=(240, 180, 70), width=2)
    for level in (-30, -20, -14):
        y = base + 110 - (level + 40) / 32 * 105
        d.line((0, y, w, y), fill=(60, 60, 60))
        d.text((4, y - 12), f"{level} LUFS", fill=(150, 150, 150))
    for start, name in marks:
        px = int(start * SR / len(x) * w)
        d.line((px, 0, px, h + 330), fill=(120, 120, 120))
        d.text((px + 4, 4), name, fill=(255, 255, 255))
    img.save(path.with_suffix(".png"))


def seam(path):
    """Is the end of a loop as smooth as its other bar lines? Compares step, level and change of the spectrum there."""
    path = pathlib.Path(path)
    name, state = path.stem.split("_loop_")
    note = json.loads(path.with_name(f"{name}_loops.json").read_text())[state]
    x = kit.load(path)
    n = len(x)
    twice = np.concatenate([x, x, x])
    bar = n / note["bars"]
    lines = [n + int(round(i * bar)) for i in range(note["bars"])]
    f, t, z = signal.stft(twice.mean(axis=1), SR, nperseg=1024, noverlap=1024 - 64)
    mag = np.log1p(300 * np.abs(z))
    flux = np.abs(np.diff(mag, axis=1)).mean(axis=0)

    def at(i, half=0.012):
        a, b = np.searchsorted(t, [(i / SR) - half, (i / SR) + half])
        return flux[a:b].max()

    step = np.abs(np.diff(twice, axis=0)).max(axis=1)
    level = lambda i: 10 * np.log10((twice[i - 2205:i] ** 2).mean() + 1e-12)
    grid = [at(i) for i in lines[1:]]
    hush = [level(i) for i in lines[1:]]
    near = step[n - 4410:n + 4410]
    print(f"   {path.stem:16s} {n / SR:6.2f} s ({n} samples, {note['bars']} bars)  {kit.lufs(x):6.1f} LUFS  step at the seam {step[n - 1]:.4f}, "
          f"largest within 0.1 s {near.max():.4f}  spectral change {at(n):.2f}, other bar lines {min(grid):.2f}-{max(grid):.2f}  "
          f"level before it {level(n):.0f} dB, other bar lines {min(hush):.0f} to {max(hush):.0f}  turn-to-turn error {note['seam_error']}")


if __name__ == "__main__":
    for item in sys.argv[1:]:
        (seam if "_loop_" in item else report)(item)
