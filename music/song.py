"""The sheet: beats to seconds, drum patterns, human timing, stem levels, layers and export."""
import json
import pathlib
import subprocess
import numpy as np
import kit
from kit import SR, seconds

FORCE = {"X": 1.0, "x": 0.72, "o": 0.42, "-": 0.22}


class Song:
    def __init__(self, name, bpm, bars, tail, rooms, seed, parts=()):
        """`parts`: (first bar, bars) of the parts that loops are cut from."""
        kit.reseed(seed)
        self.name, self.bpm, self.bars = name, bpm, bars
        self.beat = 60 / bpm
        self.desk = kit.Desk(bars * 4 * self.beat + tail, rooms)
        self.marks = []
        self.parts = {part: (seconds(self.at(part[0])), seconds(self.at(part[0])) + seconds(self.at(part[1]))) for part in parts}
        for first, last in self.parts.values():
            self.desk.window(first, last)

    def at(self, bar, beat=0.0):
        return (bar * 4 + beat) * self.beat

    def mark(self, bar, name):
        """Names a part, for the analysis and for cutting."""
        self.marks.append((self.at(bar), name))

    def human(self, spread=0.004):
        return float(np.clip(kit.rng.normal(0, spread), -2.5 * spread, 2.5 * spread))

    def hits(self, stem, maker, bar, pattern, db=0.0, pan=0.0, send=0.2, late=0.0, spread=0.004, grow=(1.0, 1.0), room=None, swing=0.0, grid=4):
        """One character is a sixteenth, or 1/`grid` of a beat; spaces are for the eye. `grow`: force from the first to the last stroke."""
        pattern = pattern.replace(" ", "").replace("|", "")
        for i, sign in enumerate(pattern):
            if sign == ".":
                continue
            force = FORCE[sign] * np.interp(i / max(1, len(pattern) - 1), (0, 1), grow)
            force *= kit.rng.uniform(0.93, 1.04)
            when = self.at(bar, i / grid) + late + self.human(spread) + (swing * self.beat / grid if i % 2 else 0)
            level = 20 * np.log10(force + 1e-6) * 0.5
            self.desk.put(stem, maker(min(1.0, force)), when, db + level, pan, send, room)

    def line(self, text, bar, octave=0, force=0.85, spread=0.006, legato=1.0, unit=1.0):
        """`unit`: beats per 1 of length. `d5:1.5 a5:.5 -:1` -> (second, length, note, force). A mark after the length: `^` accent, `~` slides up into it."""
        notes, beat = [], 0.0
        for word in text.replace("|", " ").split():
            note, length = word.split(":")
            accent, slide = "^" in length, "~" in length
            length = float(length.strip("^~")) * unit
            if note != "-":
                item = [self.at(bar, beat) + self.human(spread), length * self.beat * legato, kit.midi(note) + 12 * octave,
                        min(1.0, force * (1.15 if accent else kit.rng.uniform(0.94, 1.03)))]
                if slide:
                    item.append(140)
                notes.append(tuple(item))
            beat += length
        # A joined line has no gaps from the human timing.
        for i in range(len(notes) - 1):
            a, b = notes[i], notes[i + 1]
            if legato == 1.0 and abs(b[0] - a[0] - a[1]) < 0.05:
                notes[i] = (a[0], b[0] - a[0]) + a[2:]
        return notes

    def mix(self, levels, shape=None, after=None, arc=((0, 0),)):
        """`levels`: loudness in LUFS that each stem has where it plays. `shape`: stem -> function on the rendered stem.
        `after`: function on the dictionary of stems, for side-chains. `arc`: (bar, dB) pairs, the loudness of the whole over time."""
        stems, self.gains = {}, {}
        self.shape, self.after, self.arc = shape or {}, after, arc
        for name in self.desk.dry:
            x = self.desk.render(name)
            if name in self.shape:
                x = self.shape[name](x)
            self.gains[name] = kit.gain(levels[name] - kit.lufs(x))
            stems[name] = x * self.gains[name]
        if after:
            after(stems)
        ride = np.interp(np.arange(self.desk.n) / SR, [self.at(b) for b, _ in arc], [v for _, v in arc])
        self.stems = stems = {name: x * kit.gain(ride)[:, None] for name, x in stems.items()}
        self.sum = sum(stems.values())
        return self.sum

    def export(self, folder, target=-14.0, fade=1.5, stems=False, tone=(), wide=1.0):
        """`tone`: equaliser steps for the whole, as arguments of kit.eq."""
        folder = pathlib.Path(folder)
        folder.mkdir(parents=True, exist_ok=True)
        out = self.sum
        for step in tone:
            out = kit.eq(out, *step)
        out, self.final = kit.master(kit.width(out, wide), target)
        self.tone, self.wide = tone, wide
        n = seconds(fade)
        out[-n:] *= (np.linspace(1, 0, n) ** 1.5)[:, None]
        out[:64] *= np.linspace(0, 1, 64)[:, None]
        wav = folder / f"{self.name}.wav"
        kit.save(wav, out)
        subprocess.run(["lame", "--quiet", "-b", "256", "--tt", f"Glyph Siege demo {self.name}", str(wav), str(folder / f"{self.name}.mp3")], check=True)
        info = {"bpm": self.bpm, "bars": self.bars, "bar_seconds": self.beat * 4, "marks": self.marks, "stems": list(self.stems)}
        (folder / f"{self.name}.json").write_text(json.dumps(info, indent=1))
        if stems:
            level = kit.gain(target - kit.lufs(self.sum) - 3)
            for name, x in self.stems.items():
                kit.save(folder / f"{self.name}_{name}.wav", x * level)
        return out

    def loops(self, folder, states):
        """Cuts the piece for the game. `states`: name -> (part, stems, dB on top). Every loop is a circle: tails run over the seam, and
        everything that has a memory (compressors, filters, limiter) has already been round before the turn that is kept.
        Then a walk through all states, each twice, that changes on the bar line."""
        folder = pathlib.Path(folder)
        out, notes = {}, {}
        for state, (part, names, lift) in states.items():
            stems = {}
            for name in names:
                if name in self.desk.windows[self.parts[part]].dry:
                    x = np.tile(self.desk.ring(self.parts[part], name), (3, 1))
                    stems[name] = (self.shape[name](x) if name in self.shape else x) * self.gains[name]
            if self.after:
                self.after(stems)
            ride = np.interp(np.linspace(part[0], sum(part), 50), [b for b, _ in self.arc], [v for _, v in self.arc]).mean() + lift
            x = sum(stems.values()) * kit.gain(ride)
            for step in self.tone:
                x = kit.eq(x, *step)
            x, _ = kit.master(kit.width(x, self.wide), gains=self.final)
            n = len(x) // 3
            # The first 10 ms are those that follow the end in the next turn, faded into this turn.
            k = seconds(0.01)
            fade = np.linspace(0, 1, k)[:, None]
            out[state] = x[n:2 * n].copy()
            out[state][:k] = x[2 * n:2 * n + k] * (1 - fade) + x[n:n + k] * fade
            notes[state] = {"bar": part[0], "bars": part[1], "samples": n, "stems": list(stems), "lufs": round(float(kit.lufs(out[state])), 1),
                            "seam_error": round(float(np.abs(x[n:n + k] - x[2 * n:2 * n + k]).max()), 4)}
            kit.save(folder / f"{self.name}_loop_{state}.wav", out[state])
        walk(folder, self.name, list(out.values()))
        (folder / f"{self.name}_loops.json").write_text(json.dumps(notes, indent=1))
        return notes


def walk(folder, name, loops):
    """All loops one after the other, each twice, changing on the bar line. The new loop fades in during the last 20 ms before
    the line, with its own end, so that its first stroke keeps its edge."""
    k = seconds(0.02)
    out = np.zeros((sum(2 * len(x) for x in loops) + k, 2))
    at = 0
    for x in loops:
        long = np.concatenate([x[-k:], x, x])
        long[:k] *= np.linspace(0, 1, k)[:, None]
        long[-k:] *= np.linspace(1, 0, k)[:, None]
        out[at:at + len(long)] += long
        at += 2 * len(x)
    wav = folder / f"{name}_loops.wav"
    kit.save(wav, out)
    subprocess.run(["lame", "--quiet", "-b", "256", "--tt", f"Glyph Siege loops {name}", str(wav), str(folder / f"{name}_loops.mp3")], check=True)
