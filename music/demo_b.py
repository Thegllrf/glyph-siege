"""B 赛博国风: cyber bass, shimmering synth arps, pumping pads, punchy drums with pipa, zheng and dizi. E minor pentatonic, 128 BPM.

uv run --with numpy --with scipy python music/demo_b.py OUT_FOLDER [--stems]
"""
import sys
sys.dont_write_bytecode = True
import numpy as np
import kit
import drums as D
import strings as S
import winds as W
import synth as Y
from song import Song

INTRO_FLUTE = """b4:2.5~ d5:.5 e5:1 | g5:1.5 e5:.5 d5:1 b4:1 | a4:1.5 b4:1.5 -:1"""

THEME_A = """e5:.75^ g5:.75 b5:.5 a5:.5 g5:.5 e5:1 | d5:.75^ e5:.75 g5:.5 e5:1.5 -:.5 |
             g5:.75^ a5:.75 b5:.5 d6:1^ b5:1 | a5:1.5^ g5:.5 a5:1.5 -:.5 |
             e5:.75^ g5:.75 b5:.5 d6:.5^ b5:.5 a5:1 | g5:.75^ a5:.75 b5:.5 g5:1.5 -:.5 |
             a5:.75^ b5:.75 d6:.5 e6:1^ d6:1 | b5:2^ a5:1 g5:.5 e5:.5"""

THEME_B = """g5:1.5~ a5:.5 b5:1 d6:1 | e6:1.5^ d6:.5 b5:1 a5:1 |
             b5:1.5~ d6:.5 e6:1 g6:1^ | e6:1.5^ d6:.5 b5:1.25 -:.75"""

PEAK = """e6:1.5^~ g6:.5 e6:.5 d6:.5 b5:1 | g5:.75^ a5:.75 b5:.5 d6:1.5^ b5:.5 |
          d6:1.5^~ e6:.5 g6:1^ e6:.5 d6:.5 | b5:1.5^ a5:.5 a5:1.5 -:.5 |
          e6:1.5^~ g6:.5 e6:.5 d6:.5 b5:1 | g5:.75^ a5:.75 b5:.5 e6:1.5^ d6:.5 |
          e6:1^ g6:.5 e6:.5 d6:1^ b5:1 | b5:1^ d6:1^ e6:2^~"""

BREAK_FLUTE = """b5:2~ a5:1 g5:1 | a5:2.5~ g5:.5 e5:1 | g5:1.5~ a5:.5 b5:2 | d6:1.5^ b5:1.5 -:1"""

RETURN_HOOK = """e5:.75^ g5:.75 b5:.5 d6:.5^ b5:.5 a5:1 | g5:.75^ a5:.75 b5:.5 d6:1^ e6:1^ |
                 d6:.75^ b5:.75 a5:.5 b5:1^ d6:1^ | e6:.75^ -:.25 b5:.75^ -:.25 e6:1.5^~ -:.5"""

FIVE = [0, 3, 5, 7, 10]

# Bar-level chord voicings (all diatonic to E natural minor / E minor pentatonic).
CHORDS = {
    "Em": ("e3", "b3", "d4", "g4"),
    "C":  ("c3", "g3", "b3", "e4"),
    "D":  ("d3", "a3", "d4", "e4"),
    "G":  ("g3", "b3", "d4", "g4"),
    "Am": ("a3", "e4", "g4", "a4"),
    "Bm": ("b2", "f#3", "b3", "d4"),
}
ROOT_BASS = {"Em": "e1", "C": "c2", "D": "d2", "G": "g1", "Am": "a1", "Bm": "b1"}

ARP_A = ["Em", "Em", "C", "D", "Em", "G", "Am", "Bm"]
ARP_B = ["C", "D", "Em", "Bm"]
ARP_PEAK = ["Em", "C", "G", "D", "Em", "C", "Am", "Bm"]
ARP_BREAK = ["C", "D", "Em", "Bm"]
ARP_RETURN = ["Em", "C", "D", "Em"]


def scale(low, count):
    """E minor pentatonic steps upward from a note."""
    low = kit.midi(low)
    notes = [i for i in range(low, low + 64) if (i - 64) % 12 in FIVE]
    return notes[:count]


def gliss(song, notes, at, step, forces, db, send=0.28, spread=0.55, length=2.0):
    for i, note in enumerate(notes):
        force = np.interp(i / max(1, len(notes) - 1), np.linspace(0, 1, len(forces)), forces)
        pan = np.interp(i, (0, max(1, len(notes) - 1)), (-spread, spread))
        song.desk.put("zheng", S.zheng(note, length, force), at + i * step + song.human(0.002), db + 12 * np.log10(force), pan, send)


def pipa_line(song, notes, db, pan, octave_low=True, roll_rate=16.0):
    """Crisp cyber-pipa: staccato syncopated plucks with rapid 轮指 on held notes."""
    for note in notes:
        at, length, pitch, force = note[:4]
        long_ = length > 0.65
        x = S.pipa(pitch, length + 0.25, force, hold=length * 0.94, roll=roll_rate if long_ else 0,
                   swell=[0.6, 0.85, 1.0, 0.8] if long_ else None)
        song.desk.put("pipa", x, at, db, pan, 0.16)
        if octave_low:
            song.desk.put("pipa", S.pipa(pitch - 12, min(length, 0.55) + 0.2, force * 0.72, hold=min(length, 0.55)),
                          at + 0.004, db - 6, pan - 0.12, 0.12)


def add_arp(song, start_bar, prog, db, cutoff=4600.0, density=16, octave=1, grow=(1.0, 1.0)):
    """Shimmering 16th- or 8th-note stereo pentatonic synth arpeggios."""
    step_beats = 4.0 / density
    total = len(prog) * density
    for bar_i, cname in enumerate(prog):
        root = kit.midi(ROOT_BASS[cname]) + 12 * (octave + 1)
        pool = scale(root, 6)
        pattern = [0, 2, 1, 3, 2, 4, 3, 5, 4, 2, 3, 1, 2, 4, 3, 1] if density == 16 else [0, 2, 3, 4, 2, 3, 1, 2]
        for s in range(density):
            idx = bar_i * density + s
            force = (0.95 if s % 4 == 0 else (0.72 if s % 2 == 0 else 0.55)) * np.interp(idx / max(1, total - 1), (0, 1), grow)
            note = pool[pattern[s % len(pattern)]]
            when = song.at(start_bar + bar_i, s * step_beats) + song.human(0.002)
            x = Y.pluck(note, length=0.22 if density == 16 else 0.34, force=force, cutoff=cutoff, decay=0.075)
            song.desk.put("arp", x, when, db + 8 * np.log10(force), 0.0, 0.24)


def add_bass(song, start_bar, prog, pattern, db, cutoff=950.0, snap=2200.0, dirt=2.4):
    """Tight pulsing cyber bassline locked to the kick groove."""
    for bar_i, cname in enumerate(prog):
        root = kit.midi(ROOT_BASS[cname])
        for s, ch in enumerate(pattern):
            if ch == ".":
                continue
            pitch = root + (12 if ch == "H" else (7 if ch == "5" else 0))
            force = 1.0 if ch in ("X", "H") else 0.78
            length = 0.24 if ch == "x" else 0.36
            when = song.at(start_bar + bar_i, s / 4)
            x = Y.bass(pitch, length * song.beat * 1.4, force=force, cutoff=cutoff, snap=snap, dirt=dirt)
            song.desk.put("bass", x, when, db, 0.0, 0.04)


def main(folder, stems):
    rooms = {
        "hall": kit.hall(1.6, 0.58, 0.016, 0.38, 0.9, seed=21),
        "plate": kit.hall(1.1, 0.68, 0.010, 0.45, 0.7, seed=29),
    }
    song = Song("B", 128.0, 32, 2.0, rooms, seed=23)
    put, hits, at = song.desk.put, song.hits, song.at

    kick_hit = lambda f: Y.kick(f, f=46.0, length=0.38)
    snare_hit = lambda f: Y.snare(f, tail=0.14, f=198.0)
    clap_hit = lambda f: Y.clap(f)
    hat_c = lambda f: Y.hat(f, open_=False)
    hat_o = lambda f: Y.hat(f, open_=True)
    tang_hit = lambda f: D.tang(f, 118.0)

    # 0-3 Intro: neon pulse wakes up, filtered arp & bamboo flute call.
    song.mark(0, "intro")
    put("fx", Y.boom(2.6, 41.2), at(0), -4, 0, 0.18)
    put("pad", Y.pad(CHORDS["Em"], at(4), [450, 1200, 2200], attack=0.6, release=0.5), at(0), -2, 0, 0.28)
    add_arp(song, 0, ["Em", "Em", "C", "D"], db=-3, cutoff=2800, density=8, octave=1, grow=(0.45, 1.0))
    add_bass(song, 2, ["C", "D"], "X..x..x. X..x..x.", db=-4, cutoff=600, snap=1200, dirt=1.8)
    hits("kick", kick_hit, 0, "X...X...X...X... | X...X...X...X... | X...X...X...X... | X...X...X..xX.X.", -4, 0, 0.06, grow=(0.55, 0.95))
    hits("hat", hat_c, 2, "..o...o...o...o. | ..x.o.x.o.x.x.xx", -6, 0.15, 0.12, grow=(0.6, 1.0))
    hits("perc", D.ban, 2, "....o.......o... | ....x...o..x..xx", -6, -0.35, 0.18)
    put("dizi", W.dizi(song.line(INTRO_FLUTE, 1, force=0.72), breath=0.18, shake=(5.2, 24, 0.25)), 0.0, -2, -0.15, 0.36)
    gliss(song, scale("e3", 16), at(3, 2.2), 0.036, (0.4, 0.95), -3, 0.32)
    put("fx", Y.riser(at(1, 3.6), 350, 7500), at(2, 0.4), -6, 0, 0.15)

    # 4-11 Theme A: tight 128 BPM cyber-guofeng groove + signature pipa hook.
    song.mark(4, "theme_a")
    put("cymbal", D.cymbal(0.8, 1.5), at(4), -5, 0, 0.25)
    pipa_line(song, song.line(THEME_A, 4, force=0.88), db=0, pan=0.22, octave_low=True)
    add_bass(song, 4, ARP_A, "X..x.xH. X..x.x5.", db=0, cutoff=1050, snap=2400, dirt=2.4)
    add_arp(song, 8, ARP_A[4:], db=-4, cutoff=4200, density=16, octave=1, grow=(0.8, 1.0))
    for bar_i, cname in enumerate(ARP_A):
        root = kit.midi(ROOT_BASS[cname]) + 12
        pool = scale(root + 12, 5)
        steps = (0, 2, 4, 2) if bar_i < 4 else (0, 2, 3, 4, 2, 3, 1, 2)
        for j, p in enumerate(steps):
            beat = j * (4.0 / len(steps))
            put("zheng", S.zheng(pool[p], 1.5, 0.72 if j == 0 else 0.5), at(4 + bar_i, beat) + song.human(0.005),
                -3, -0.45 + 0.12 * (j % 4), 0.22)
    put("pad", Y.pad(CHORDS["Em"], at(4), [900, 1500], attack=0.3, release=0.4), at(4), -5, 0, 0.24)
    put("pad", Y.pad(CHORDS["Em"], at(2), 1400, attack=0.2, release=0.3), at(8), -4, 0, 0.24)
    put("pad", Y.pad(CHORDS["Am"], at(2), [1400, 2200], attack=0.2, release=0.3), at(10), -4, 0, 0.24)

    k_bar = "X...X...X...X..."
    s_bar = "....X.......X..."
    h_bar = "x.o.x.o.x.o.x.ox"
    hits("kick", kick_hit, 4, (k_bar + "|") * 3 + "X...X...X..xX.x.|" + (k_bar + "|") * 3 + "X...X...X.x.X.x.", 0, 0, 0.05)
    hits("snare", snare_hit, 4, (s_bar + "|") * 3 + "....X.......X.xx|" + (s_bar + "|") * 3 + "....X.....x.Xxxx", 0, 0, 0.16, room="plate")
    hits("snare", clap_hit, 4, (s_bar + "|") * 8, -4, 0, 0.22, room="plate")
    hits("hat", hat_c, 4, (h_bar + "|") * 8, -3, 0.18, 0.10)
    hits("hat", hat_o, 4, "..o.......o.....|" * 8, -7, -0.22, 0.14)
    hits("perc", D.ban, 4, "......o.......o.|" * 4 + "..o...x...o...x.|" * 4, -5, -0.38, 0.16)
    hits("perc", tang_hit, 8, "X..x..x...x..x..|" * 3 + "X..x..x.XxxxXXXX", -4, 0.32, 0.22)

    # 12-15 Theme B: harmonic lift, soaring flute melody & build into drop.
    song.mark(12, "theme_b")
    put("dizi", W.dizi(song.line(THEME_B, 12, force=0.86), breath=0.12, buzz=0.34, shake=(5.5, 28, 0.20)), 0.0, 0, -0.10, 0.34)
    for bar_i, cname in enumerate(ARP_B):
        put("pad", Y.pad(CHORDS[cname], at(1), [1600 + 400 * bar_i, 2400 + 600 * bar_i], attack=0.12, release=0.25),
            at(12 + bar_i), -1, 0, 0.28)
    add_arp(song, 12, ARP_B, db=-1, cutoff=6200, density=16, octave=2, grow=(0.8, 1.0))
    add_bass(song, 12, ARP_B[:3], "X..x.xH. X..x.x5.", db=0, cutoff=1300, snap=2600, dirt=2.6)
    add_bass(song, 15, ["Bm"], "X..x.xH. X.X.....", db=0, cutoff=1600, snap=2800, dirt=2.8)
    for bar_i, cname in enumerate(ARP_B[:3]):
        root = kit.midi(ROOT_BASS[cname]) + 24
        pool = scale(root, 4)
        for j in range(4):
            put("pipa", S.pipa(pool[j % 4], 0.35, 0.72, hold=0.14), at(12 + bar_i, j + 0.5), -4, 0.30, 0.14)
    hits("kick", kick_hit, 12, "X...X...X...X... | X...X...X...X... | X.x.X.x.X.x.X.x. | X.X.X.X. X.......", 0, 0, 0.05)
    hits("snare", snare_hit, 12, "....X.......X... | ....X.......X... | ....X...X...X... | x.x.x.x. xxxxxxxx", -1, 0, 0.18, grow=(0.75, 1.0), room="plate")
    hits("hat", hat_c, 12, "x.x.x.x.x.x.x.x.|" * 3 + "xxxxxxxx xxxx....", -3, 0.2, 0.10)
    hits("perc", tang_hit, 14, "x.x.x.x. x.x.x.x. | xxxxxxxx XXXX....", -3, -0.25, 0.22, grow=(0.7, 1.0))
    put("fx", Y.riser(at(1, 3.2), 300, 10000), at(14, 0.5), -2, 0, 0.16)
    gliss(song, scale("e3", 18), at(15, 2.25), 0.024, (0.45, 1.0), -2, 0.30)

    # 16-23 Peak: full cyber-guofeng drop — pumping supersaws, 16th arps, pipa + dizi anthem!
    song.mark(16, "peak")
    put("fx", Y.boom(2.8, 41.2), at(16), 0, 0, 0.15)
    put("fx", Y.boom(2.4, 41.2), at(20), -3, 0, 0.15)
    put("cymbal", D.cymbal(1.0, 2.0), at(16), -2, 0, 0.24)
    put("cymbal", D.cymbal(0.85, 1.6), at(20), -4, 0, 0.24)
    peak_notes = song.line(PEAK, 16, force=0.92)
    pipa_line(song, [(a, b, c - 12, f) + tuple(r) for a, b, c, f, *r in peak_notes], db=1, pan=0.30, octave_low=True, roll_rate=17.0)
    put("dizi", W.dizi(peak_notes, breath=0.10, buzz=0.38, shake=(5.7, 30, 0.18)), 0.0, 1, -0.18, 0.30)
    for bar_i, cname in enumerate(ARP_PEAK):
        put("pad", Y.pad(CHORDS[cname], at(1), [3200, 4400, 3400], attack=0.06, release=0.22, cents=20.0),
            at(16 + bar_i), 1, 0, 0.26)
    add_arp(song, 16, ARP_PEAK, db=0, cutoff=7400, density=16, octave=2)
    add_bass(song, 16, ARP_PEAK, "X..x.xH. X.x5.xH.", db=1, cutoff=1500, snap=3200, dirt=3.0)
    for bar_i, cname in enumerate(ARP_PEAK):
        root = kit.midi(ROOT_BASS[cname]) + 24
        pool = scale(root, 5)
        for s in range(8):
            put("zheng", S.zheng(pool[[0, 2, 4, 2, 1, 3, 4, 3][s]], 1.1, 0.72 if s % 4 == 0 else 0.52),
                at(16 + bar_i, s * 0.5) + song.human(0.004), -3, -0.48 + 0.14 * (s % 4), 0.20)
    hits("kick", kick_hit, 16, (k_bar + "|") * 3 + "X...X...X..xX.x.|" + (k_bar + "|") * 3 + "X...X...X.x.X.X.", 1, 0, 0.05)
    hits("snare", snare_hit, 16, (s_bar + "|") * 3 + "....X.....x.X.xx|" + (s_bar + "|") * 3 + "....X...X.x.XXXX", 1, 0, 0.18, room="plate")
    hits("snare", clap_hit, 16, (s_bar + "|") * 8, -2, 0, 0.24, room="plate")
    hits("hat", hat_c, 16, "xoxoxoxoxoxoxoxo|" * 8, -2, 0.22, 0.10)
    hits("hat", hat_o, 16, "..x...x...x...x.|" * 8, -5, -0.25, 0.14)
    hits("perc", tang_hit, 16, "X..x..x.X..x.xx.|" * 7 + "X..x..x.XxxxXXXX", -2, 0.35, 0.22)
    hits("perc", D.ban, 16, "....x..o....x.ox|" * 8, -5, -0.35, 0.16)
    for bar in (17, 19, 21, 23):
        put("perc", D.small_gong(0.75, 560.0), at(bar, 2.0), -6, -0.3, 0.26)
    gliss(song, scale("e3", 17), at(19, 3.2), 0.025, (0.5, 1.0), -2, 0.28)

    # 24-27 Break: dramatic cyber strip-down — floating pad, glassy zheng & breathy dizi.
    song.mark(24, "break")
    put("cymbal", D.cymbal(0.7, 1.8), at(24), -6, 0, 0.28)
    for bar_i, cname in enumerate(ARP_BREAK):
        put("pad", Y.pad(CHORDS[cname], at(1), [1200, 1700] if bar_i < 3 else [1700, 3200], attack=0.25, release=0.4),
            at(24 + bar_i), -3, 0, 0.34)
    put("dizi", W.dizi(song.line(BREAK_FLUTE, 24, force=0.76), breath=0.22, buzz=0.24, shake=(5.1, 26, 0.24)), 0.0, -1, 0.10, 0.40)
    for bar_i, cname in enumerate(ARP_BREAK):
        root = kit.midi(ROOT_BASS[cname]) + 12
        pool = scale(root, 6)
        for j, p in enumerate((0, 2, 4, 5)):
            put("zheng", S.zheng(pool[p], 2.8, 0.72 if j == 0 else 0.55, shake=18 if j == 3 else 0),
                at(24 + bar_i, j * 1.0) + song.human(0.006), -2, -0.4 + 0.25 * j, 0.34)
    hits("kick", kick_hit, 24, "X............... | X............... | X.......X....... | X...X...X.X.....", -4, 0, 0.08, grow=(0.6, 0.95))
    hits("perc", D.rim, 24, "....o.......o... | ....o.......o... | ....x...o...x... | ....x...x.x.x...", -5, 0.38, 0.22)
    put("fx", Y.riser(at(1, 2.5), 400, 9500), at(26, 1.4), -3, 0, 0.18)
    gliss(song, scale("e3", 16), at(27, 2.4), 0.028, (0.4, 0.95), -2, 0.30)

    # 28-31 Return: sleek neon reprise of the hook + crisp syncopated ending.
    song.mark(28, "return")
    put("cymbal", D.cymbal(0.9, 1.8), at(28), -3, 0, 0.24)
    put("fx", Y.boom(2.4, 41.2), at(28), -2, 0, 0.14)
    pipa_line(song, song.line(RETURN_HOOK, 28, force=0.92), db=1, pan=0.20, octave_low=True)
    for bar_i, cname in enumerate(ARP_RETURN):
        length = at(1) if bar_i < 3 else at(0, 2.5)
        put("pad", Y.pad(CHORDS[cname], length, [2600, 3400], attack=0.06, release=0.35), at(28 + bar_i), -1, 0, 0.26)
    add_arp(song, 28, ARP_RETURN[:3], db=0, cutoff=7000, density=16, octave=2)
    add_bass(song, 28, ARP_RETURN[:3], "X..x.xH. X..x.x5.", db=1, cutoff=1450, snap=3000, dirt=2.8)
    add_bass(song, 31, ["Em"], "X...X...X.......", db=1, cutoff=1500, snap=3000, dirt=2.8)
    hits("kick", kick_hit, 28, (k_bar + "|") * 3 + "X...X...X.......", 1, 0, 0.05)
    hits("snare", snare_hit, 28, (s_bar + "|") * 3 + "....X...X.......", 1, 0, 0.18, room="plate")
    hits("snare", clap_hit, 28, (s_bar + "|") * 3 + "....X...X.......", -2, 0, 0.24, room="plate")
    hits("hat", hat_c, 28, "xoxoxoxoxoxoxoxo|" * 3 + "x.x.x.x.x.......", -2, 0.2, 0.10)
    hits("perc", tang_hit, 28, "X..x..x.X..x..x.|" * 3 + "X...X...X.......", -3, 0.3, 0.22)
    put("cymbal", D.cymbal(1.0, 2.2), at(31, 2.0), -2, 0, 0.28)
    put("fx", Y.boom(2.6, 41.2), at(31, 2.0), -1, 0, 0.20)
    for note in ("e2", "b2", "e3", "b3", "e4"):
        put("zheng", S.zheng(note, 3.2, 0.85), at(31, 2.0), -2, -0.25, 0.34)
    put("dizi", W.dizi([(at(31, 2.0), 1.4, "e6", 0.82, 120)], breath=0.14), 0.0, -2, -0.12, 0.36)

    def after(s):
        # Classic electronic sidechain pump keyed off the kick drum.
        key = kit.follow(s["kick"], 0.002, 0.13)
        pump = np.clip(key / (np.percentile(key, 99) + 1e-9), 0, 1)
        s["pad"] = s["pad"] * (1.0 - 0.62 * pump)[:, None]
        s["bass"] = s["bass"] * (1.0 - 0.42 * pump)[:, None]
        s["arp"] = s["arp"] * (1.0 - 0.30 * pump)[:, None]
        return s

    tight = lambda x: kit.squeeze(x, -15, 2.6, 0.015, 0.12)
    song.mix(
        {"kick": -21.0, "snare": -21.0, "hat": -26.0, "perc": -23.5, "cymbal": -24.5, "fx": -24.5,
         "bass": -20.0, "pad": -22.5, "arp": -20.0, "pipa": -19.5, "zheng": -22.5, "dizi": -20.5},
        {"kick": lambda x: kit.eq(tight(x), "bell", 58, 0.9, 1.5),
         "snare": lambda x: kit.eq(tight(x), "bell", 210, 0.9, 1.5),
         "bass": lambda x: kit.eq(kit.eq(x, "high", 36, order=2), "bell", 280, 0.8, -2.5),
         "pad": lambda x: kit.eq(kit.eq(x, "high", 150), "bell", 400, 0.8, -2.5),
         "arp": lambda x: kit.eq(kit.eq(x, "high", 280), "bell", 2800, 0.8, 3.0),
         "pipa": lambda x: kit.squeeze(x, -19, 2.2, 0.008, 0.10),
         "zheng": lambda x: kit.eq(x, "high", 120),
         "dizi": lambda x: kit.squeeze(x, -20, 2.0, 0.012, 0.12)},
        after,
        arc=((0, -2.0), (3.8, -0.5), (4, -1.5), (11.8, -0.5), (12, -1.0), (15.8, 0.5),
             (16, 1.5), (23.8, 1.5), (24, -3.0), (27.6, -1.0), (28, 0.5), (31.5, 0.5)),
    )
    song.export(
        folder, stems=stems, wide=1.24,
        tone=(("lowshelf", 65, 0.7, -2.5), ("bell", 320, 0.8, -1.8), ("highshelf", 5500, 0.7, 2.5)),
        layers={
            "calm": ["zheng", "dizi", "pad"],
            "battle": ["kick", "snare", "hat", "bass", "pipa"],
            "storm": ["arp", "perc", "cymbal", "fx"],
            "boss": ["dizi", "pipa", "arp"],
        },
    )


if __name__ == "__main__":
    main(sys.argv[1], "--stems" in sys.argv)
