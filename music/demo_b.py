"""B 赛博国风: a zheng riff over a machine. Straight drums, bass between the kicks, gated pads, saws. E minor pentatonic, 128 beats a minute.

uv run --with numpy --with scipy python music/demo_b.py OUT_FOLDER [--stems] [--game]
"""
import sys
sys.dont_write_bytecode = True
import numpy as np
import kit
import drums as D
import strings as S
import synth as Y
import winds as W
from song import Song, pack

# The riff falls a fourth, comes back and stops: 3 + 3 + 2 sixteenths, then air.
HOOK = """e5:.75^ b4:.75 d5:.5 e5:.5^ -:.5 g5:.5 a5:.5 | b5:1.5^~ a5:.25 g5:.25 e5:1^ -:1
          e5:.75^ b4:.75 d5:.5 e5:.5^ -:.5 g5:.5 e5:.5 | d5:1.5^~ b4:.25 d5:.25 a4:1^ -:1
          e5:.75^ b4:.75 d5:.5 e5:.5^ -:.5 g5:.5 a5:.5 | b5:1.5^~ a5:.5 d6:.75^ b5:.75 g5:.5
          a5:.75^ g5:.75 e5:.5 d5:.75^ e5:.75 g5:.5 | e5:2^~ -:2"""
CHORDS = {"Em": ("e3", "b3", "d4", "g4"), "C": ("c3", "g3", "d4", "e4"), "G": ("d3", "g3", "b3", "d4"), "D": ("d3", "a3", "d4", "e4"),
          "Am": ("c3", "a3", "e4", "g4"), "Bm": ("d3", "b3", "d4", "f#4")}
# The bass stays above the kick: its lowest note is C2, 65 Hz.
ROOT = {"Em": "e2", "C": "c2", "G": "g2", "D": "d2", "Am": "a2", "Bm": "b2"}
TUNE = "Em Em C C G G D D Em Em G G Am Am C D".split()
FIVE = [0, 3, 5, 7, 10]


def scale(low, count):
    low = kit.midi(low)
    return [i for i in range(low, low + 64) if (i - 64) % 12 in FIVE][:count]


def zheng_line(song, notes, db, pan, send, echo=0, low=True):
    """The left hand bends the accents up and shakes what is held."""
    for note in notes:
        at, length, pitch, force = note[:4]
        x = S.zheng(pitch, length + 0.6, force, slide=200 if len(note) > 4 else 0, shake=30 if length > 0.5 else 0, bend_time=0.10)
        if low:
            deep = S.zheng(pitch - 12, length + 0.4, force * 0.8)
            x[:len(deep)] += 0.45 * deep
        song.desk.put("zheng", kit.echo(x, song.beat * 0.75, echo) if echo else x, at, db, 0.0 if echo else pan, send)


def arp(song, bar, chords, db, low, high, turns, octave=2, grow=(1.0, 1.0)):
    """Sixteenths through the chord while the filter opens and closes `turns` times."""
    order = [0, 2, 4, 1, 3, 5, 2, 4, 1, 3, 5, 2, 4, 3, 1, 2]
    total = len(chords) * 8
    for i in range(total):
        pool = scale(kit.midi(ROOT[chords[i // 8]]) + 12 * octave - 12, 6)
        cut = low * (high / low) ** (0.5 - 0.5 * np.cos(2 * np.pi * turns * i / total))
        force = [1.0, 0.5, 0.65, 0.85, 0.5, 0.65, 0.9, 0.55][i % 8] * np.interp(i / total, (0, 1), grow) * kit.rng.uniform(0.92, 1.05)
        x = Y.pluck(pool[order[i % 16]], 0.2, min(1, force), cut, 0.06)
        side = 0.5 * np.sin(2 * np.pi * i / 24)
        song.desk.put("arp", x * [1 - max(side, 0), 1 + min(side, 0)], song.at(bar, i / 4), db + 6 * np.log10(force), 0, 0.2)


def bass(song, bar, chords, pattern, db, cutoff, snap, dirt):
    """`pattern`: two bars at most, a character per sixteenth; H is an octave up. The places of the kick stay empty."""
    pattern = pattern.replace(" ", "").replace("|", "")
    for i in range(len(chords) * 8):
        sign = pattern[i % len(pattern)]
        if sign == ".":
            continue
        note = kit.midi(ROOT[chords[i // 8]]) + (12 if sign == "H" else 0)
        long_ = pattern[(i + 1) % len(pattern)] == "."
        song.desk.put("bass", Y.bass(note, song.beat * (0.42 if long_ else 0.22), 1.0 if sign != "x" else 0.8, cutoff, snap, dirt), song.at(bar, i / 4), db, 0, 0.03)


def pads(song, bar, chords, db, cutoff, pattern=None, floor=0.2, attack=0.05, send=0.26):
    """One held sound per chord. The filter breathes; with `pattern` the sound is chopped in sixteenths and wanders."""
    i = 0
    while i < len(chords):
        n = 1
        while i + n < len(chords) and chords[i + n] == chords[i] and n < 2:
            n += 1
        length = n * 2 * song.beat
        low, high = cutoff
        x = Y.pad(CHORDS[chords[i]], length, [low, high, low * 1.3, high * 1.2] if n > 1 else [low, high], attack, 0.18)
        if pattern:
            x = kit.gate(x, song.beat / 4, pattern, floor)
        song.desk.put("pad", x, song.at(bar, i * 2), db, 0, send)
        i += n


def main(folder, stems, game):
    rooms = {"hall": kit.hall(1.7, 0.58, 0.016, 0.36, 0.9, seed=21), "plate": kit.hall(0.8, 0.7, 0.006, 0.45, 0.6, seed=29)}
    song = Song("B", 128.0, 28, 3.0, parts=((4, 8), (16, 8), (26, 2)), seed=23, rooms=rooms)
    put, at = song.desk.put, song.at
    # The machine keeps exact time; only strings, flute and skins breathe.
    machine = lambda *a, **k: song.hits(*a, spread=0.0, **k)
    kick = lambda f: Y.kick(f, f=50.0, length=0.30)
    snare = lambda f: Y.snare(f, tail=0.13, f=205.0)
    shut, open_ = (lambda f: Y.hat(f)), (lambda f: Y.hat(f, open_=True))
    tang = lambda f: D.tang(f, 124.0)

    # 0-3 A light goes on: the first words of the riff, alone, with their echoes.
    song.mark(0, "intro")
    put("fx", Y.boom(2.4, 41.2), 0.0, -4, 0, 0.18)
    zheng_line(song, song.line("e5:.75^ b4:.75 d5:.5 e5:.5^ -:1.5 | -:4 | b5:1.5^~ a5:.25 g5:.25 e5:1^ -:1", 0, force=0.8), 0, 0, 0.34, echo=5)
    pads(song, 0, "Em Em Em Em C C D D".split(), -2, (350, 1300), "XoxoXoxxoXoxXoxo", 0.35, 0.5)
    arp(song, 2, "C C D D".split(), -4, 500, 3800, 0.5, grow=(0.3, 1.0))
    machine("hat", shut, 1, "..o...o...o...o. | ..o.-.o.-.o.-.oo | -.o.-.oo-.o.xoxx", -4, 0.15, 0.10, grow=(0.6, 1.0))
    machine("kick", kick, 2, "X...X...X...X... | X...X...X.X.....", -3, 0, 0.03, grow=(0.7, 1.0))
    song.hits("perc", tang, 3, "......o. ..x.xxXX", -4, 0.3, 0.24)
    put("fx", Y.riser(at(1, 3.8), 350, 7500), at(2), -6, 0, 0.12)
    put("cymbal", D.swell(at(0, 3)), at(3, 1), -6, 0, 0.2)

    # 4-11 The riff.
    song.mark(4, "theme")
    put("cymbal", D.cymbal(0.8, 1.5), at(4), -5, 0, 0.25)
    put("cymbal", D.cymbal(0.6, 1.2), at(8), -8, 0, 0.25)
    riff = song.line(HOOK, 4, force=0.88, spread=0.007)
    zheng_line(song, riff, 0, 0.12, 0.2)
    pads(song, 4, TUNE, -3, (600, 1700), "XoxXoxXoXoxXoxxo", 0.2)
    arp(song, 8, TUNE[8:], -4, 900, 5200, 1)
    # In the holes of the riff the pipa answers.
    reply = song.line("""-:4 | -:3 e5:.25 g5:.25 e5:.25 d5:.25 | -:4 | -:3 a4:.25 b4:.25 d5:.25 e5:.25
                         -:4 | -:4 | -:4 | -:2 b5:.25 a5:.25 g5:.25 a5:.25 g5:.25 e5:.25 d5:.25 b4:.25""", 4, force=0.8)
    for when, length, note, force, *_ in reply:
        put("pipa", S.pipa(note, 0.45, force, hold=0.13), when, -2, -0.45, 0.2)
    bass(song, 4, TUNE, "..X...X...X...X. ..X...X...X..xH.", 0, 700, 1900, 2.2)
    four = "X...X...X...X...|"
    machine("kick", kick, 4, four * 3 + "X...X...X..X....|" + four * 3 + "X...X...X.X.....", 0, 0, 0.03)
    machine("snare", Y.clap, 4, "....X.......X...|" * 8, -3, 0, 0.22, room="plate")
    machine("snare", snare, 8, "....X.......X...|" * 3 + "....X.......X.xx", -1, 0, 0.14, room="plate")
    machine("hat", shut, 4, "-.o-..o--.o-..oo|-.o-..o--.o-.ox-|" * 2 + "xoooxoooxoooxoox|xoooxoooxooxoxox|" * 2, -3, 0.2, 0.08, swing=0.10)
    machine("hat", open_, 4, "..x...x...x...x.|" * 8, -6, -0.2, 0.12)
    song.hits("perc", D.rim, 4, "...o..o....o.o..|" * 8, -4, -0.4, 0.2)
    song.hits("perc", tang, 7, "........ ..o.x.xx", -3, 0.32, 0.22)
    song.hits("perc", tang, 8, "X..x..x. ..x..x..|" * 3 + "X..x..x. xxxxXXXX", -4, 0.32, 0.22)

    # 12-15 The floor falls away.
    song.mark(12, "build")
    rise = "Am Am C C D D Bm Bm".split()
    call = song.line("a5:2.5^~ g5:.5 a5:1 | b5:2.5^~ a5:.5 b5:1 | d6:2.5^~ b5:.5 d6:1 | d6:.5 e6:.5 f#6:1.1^~ -:1.9", 12, force=0.85)
    put("dizi", W.dizi(call, breath=0.12, buzz=0.34, shake=(5.5, 28, 0.20)), 0.0, 0, -0.1, 0.36)
    for i, chord in enumerate(rise[::2]):
        x = Y.pad(CHORDS[chord], at(1) if i < 3 else at(0, 2), [700 * 1.5 ** i, 1300 * 1.6 ** i], 0.03, 0.1)
        put("pad", kit.gate(x, song.beat / 4, ["XoxoXoxo", "XoxXoxXo", "XxXxXxXx", "XXXXXXXX"][i], 0.15), at(12 + i), -1, 0, 0.26)
    arp(song, 12, rise[:7], -2, 1200, 8500, 0.5, grow=(0.7, 1.0))
    bass(song, 12, rise[:4], "..X...X...X...X.", -1, 900, 2200, 2.4)
    machine("kick", kick, 12, "X...X...X...X... | X...X...X...X... | X.......X....... | X.......", -1, 0, 0.03)
    machine("snare", snare, 12, "....x.......x... | ....x...x...x.x. | x.x.x.x.x.x.x.x. | xxxxxxxx", -2, 0, 0.16, grow=(0.6, 1.0), room="plate")
    machine("snare", snare, 15, "xxxx xxxx", -4, 0, 0.16, grow=(0.8, 1.0), room="plate", grid=8)
    machine("hat", shut, 12, "xoooxoooxoooxooo|" * 2 + "xoxoxoxoxoxoxoxo", -4, 0.2, 0.08)
    put("fx", Y.riser(at(1, 2), 300, 10500), at(14), -2, 0, 0.14)
    for i, note in enumerate(scale("e3", 18)):
        put("zheng", S.zheng(note, 1.8, 0.45 + 0.03 * i), at(15, 2.6) + i * 0.034, -4 + 0.3 * i, -0.5 + i / 18, 0.3)

    # 16-23 The drop: the same riff, sung by the saws. New: chords in threes, a rolling bass, a flute line of its own.
    song.mark(16, "drop")
    for bar, db in ((16, 0), (20, -4)):
        put("fx", Y.boom(2.6, 41.2), at(bar), db, 0, 0.12)
        put("cymbal", D.cymbal(1.0, 2.0), at(bar), -2 + db / 2, 0, 0.24)
    riff = song.line(HOOK, 16, force=0.95, spread=0.0)
    put("lead", Y.lead(riff, cutoff=5600), 0.0, 0, 0, 0.22)
    zheng_line(song, song.line(HOOK, 16, force=0.95, spread=0.005), 0, -0.15, 0.18, low=False)
    for when, length, note, force, *_ in song.line(HOOK, 16, force=0.9):
        put("pipa", S.pipa(note, length + 0.2, force, hold=length * 0.9, roll=17 if length > 0.8 else 0), when, 0, 0.4, 0.16)
    pads(song, 16, TUNE, 0, (2200, 5200), "X..X..X...X..X..", 0.12)
    arp(song, 16, TUNE, -2, 2500, 8500, 2)
    bass(song, 16, TUNE, ".xXx.xXx.xXx.xHx .xXx.xXx.xXx.HXH", 0, 1000, 3000, 2.8)
    flight = song.line("g6:3^~ e6:1 | d6:3^~ b5:1 | e6:1.5^~ d6:.5 e6:1 g6:1 | e6:4^~", 20, force=0.85)
    put("dizi", W.dizi(flight, breath=0.10, buzz=0.36, shake=(5.8, 32, 0.18)), 0.0, 0, -0.25, 0.34)
    machine("kick", kick, 16, four * 3 + "X...X...X..X..X.|" + four * 3 + "X...X...X.......", 1, 0, 0.03)
    machine("snare", snare, 16, "....X.......X...|....X.......X..o|" * 3 + "....X.......X.xx|....X...x.x.XXXX", 0, 0, 0.16, room="plate")
    machine("snare", Y.clap, 16, "....X.......X...|" * 8, -2, 0, 0.24, room="plate")
    machine("hat", shut, 16, "xoxoxoxoxoxoxoxo|xoxoxoxoxoxoxoxx|" * 4, -3, 0.24, 0.08, swing=0.08)
    machine("hat", shut, 19, "xxxxXXXX", -5, -0.3, 0.1, grid=8)
    machine("hat", open_, 16, "..X...X...X...X.|" * 8, -4, -0.2, 0.12)
    song.hits("perc", tang, 16, "X..x..x...x..x..|" * 3 + "X..x..x. xxXxXXXX|" + "X..x..x...x..x..|" * 3 + "X..x..x. xxxxXXXX", -2, 0.35, 0.22)
    song.hits("perc", D.rim, 16, "...o..o....o.o..|" * 8, -5, -0.4, 0.18)
    for bar in (17, 19, 21, 23):
        put("perc", D.small_gong(0.75, 560.0), at(bar, 3), -7, -0.3, 0.26)

    # 24-27 The light goes out again: the riff alone, then one last answer by all.
    song.mark(24, "outro")
    put("cymbal", D.cymbal(0.7, 1.8), at(24), -6, 0, 0.28)
    zheng_line(song, song.line("e5:.75^ b4:.75 d5:.5 e5:.5^ -:.5 g5:.5 a5:.5 | b5:1.5^~ a5:.25 g5:.25 e5:1^ -:1", 24, force=0.85), 0, 0, 0.36, echo=4)
    pads(song, 24, "Em Em C C".split(), -4, (500, 1100), None, 0.2, 0.3, 0.34)
    machine("hat", shut, 25, "..o...o...o.o.xx", -5, 0.2, 0.1)
    song.hits("perc", tang, 25, "........ x.xxXXXX", -3, 0.3, 0.24)
    put("fx", Y.riser(at(0, 3.5), 400, 9500), at(25), -4, 0, 0.14)
    end = song.line("a5:.75^ g5:.75 e5:.5 d5:.75^ e5:.75 g5:.5 | e5:2.2^~", 26, force=0.95, spread=0.0)
    put("lead", Y.lead(end, cutoff=5600), 0.0, 0, 0, 0.26)
    zheng_line(song, end, 0, -0.15, 0.24)
    pads(song, 26, "Am Am".split(), 0, (2200, 5200), "X..X..X.X..X..X.", 0.12)
    bass(song, 26, "Am Am".split(), ".xXx.xXx.xXx.xHx", 0, 1000, 3000, 2.8)
    machine("kick", kick, 26, "X...X...X...X... X", 1, 0, 0.04)
    machine("snare", snare, 26, "....X...x.x.XXXX X", 0, 0, 0.2, room="plate")
    machine("hat", shut, 26, "xoxoxoxoxoxoxoxo", -3, 0.24, 0.08)
    put("pad", Y.pad(CHORDS["Em"], 1.6, [5200, 500], 0.01, 0.5), at(27), 0, 0, 0.3)
    put("bass", Y.bass("e2", 1.4, 1.0, 900, 3000, 2.8), at(27), 0, 0, 0.04)
    put("fx", Y.boom(2.6, 41.2), at(27), -1, 0, 0.2)
    put("cymbal", D.cymbal(1.0, 2.2), at(27), -2, 0, 0.28)
    for note in ("e2", "b2", "e3", "b3", "e4"):
        put("zheng", S.zheng(note, 3.4, 0.85), at(27), -3, -0.25, 0.34)

    def after(s):
        kit.duck(s, "kick", ("bass",), 0.80, 0.09)
        kit.duck(s, "kick", ("pad",), 0.60, 0.16)
        kit.duck(s, "kick", ("arp", "lead"), 0.28, 0.12)

    tight = lambda x: kit.squeeze(x, -15, 2.6, 0.015, 0.12)
    song.mix({"kick": -19.0, "snare": -21.0, "hat": -28.0, "perc": -24.5, "cymbal": -27.0, "fx": -27.0, "bass": -20.0, "pad": -21.5,
              "arp": -23.5, "lead": -19.5, "pipa": -21.5, "zheng": -19.0, "dizi": -21.0},
             {"kick": tight, "snare": tight,
              "bass": lambda x: kit.eq(kit.eq(x, "high", 58, order=2), "bell", 280, 0.8, -2.5),
              "pad": lambda x: kit.eq(kit.eq(x, "high", 170, order=2), "bell", 400, 0.8, -2.5),
              "arp": lambda x: kit.eq(x, "high", 320), "lead": lambda x: kit.eq(x, "high", 260),
              "perc": lambda x: kit.eq(x, "high", 85), "zheng": lambda x: kit.squeeze(kit.eq(x, "high", 140), -20, 2.0, 0.008, 0.12),
              "pipa": lambda x: kit.squeeze(x, -20, 2.0, 0.008, 0.10), "dizi": lambda x: kit.squeeze(x, -20, 2.0, 0.012, 0.12)},
             after, arc=((0, 0), (3.9, 0), (4, -2.5), (11.9, -2), (12, -2.5), (15.5, 0.5), (16, 0.5), (23.9, 0.5), (24, 0)))
    song.export(folder, stems=stems, wide=1.2, tone=(("bell", 320, 0.8, -1.5), ("highshelf", 6000, 0.7, 1.5)))
    theme, drop = (4, 8), (16, 8)
    states = {"calm": (theme, ["pad", "zheng"], 0), "battle": (theme, ["kick", "snare", "hat", "perc", "bass", "pad", "arp", "zheng", "pipa", "cymbal"], 0),
                        "storm": (drop, ["kick", "snare", "hat", "perc", "bass", "pad", "arp", "zheng", "pipa", "cymbal"], 0), "boss": (drop, list(song.stems), 0)}
    song.loops(folder, states)
    if game:
        for_game(folder, song, rooms, states)


def for_game(folder, song, rooms, states):
    """What the demo does not have: a title without drums, a defeat, and strokes that lead from one state into the next."""
    more = Song("B", 128.0, 9, 3.0, parts=((0, 3), (4.5, 0.75), (7, 1)), seed=24, rooms=rooms)
    more.follow(song, 0)
    put, at = more.desk.put, more.at
    machine = lambda *a, **k: more.hits(*a, spread=0.0, **k)
    # The defeat: the riff sinks and its echoes go on without it.
    put("fx", Y.boom(3.0, 41.2), 0.0, 4, 0, 0.2)
    zheng_line(more, more.line("e5:.75^ d5:.75 b4:.5 a4:2^~ | g4:.75 a4:.75 e4:2.5^~", 0, force=0.85), 0, 0, 0.36, echo=5)
    for i, (chord, cut) in enumerate((("Em", 2400), ("C", 1100), ("Em", 500))):
        put("pad", Y.pad(CHORDS[chord], at(1), [cut, cut * 0.45], 0.02 if i == 0 else 0.15, 0.7), at(i), 1, 0, 0.32)
    machine("kick", lambda f: Y.kick(f, 50.0, 0.3), 0, "X....... X....... | X....... ........ | X.......", -2, 0, 0.1, grow=(1.0, 0.5))
    # Into a stronger state: a roll and a rush of air, then the stroke.
    machine("snare", lambda f: Y.snare(f, tail=0.13, f=205.0), 4, "........ ........ x.x.x.x. xxxxXXXX", 0, 0, 0.18, grow=(0.4, 1.0), room="plate", grid=8)
    put("fx", Y.riser(at(0, 2), 500, 10000), at(4, 2), 3, 0, 0.14)
    put("kick", Y.kick(1.0, 50.0, 0.3), at(5), 1, 0, 0.05)
    put("fx", Y.boom(2.0, 41.2), at(5), 3, 0, 0.14)
    put("cymbal", D.cymbal(1.0, 2.0), at(5), 2, 0, 0.26)
    # Into a calmer one: one low stroke and an echo.
    put("fx", Y.boom(2.6, 41.2), at(7), 2, 0, 0.2)
    put("cymbal", D.cymbal(0.6, 1.8), at(7), -3, 0, 0.34)
    zheng_line(more, more.line("b5:.5 e5:.5", 7, force=0.7), 0, 0, 0.36, echo=5)
    loops = {name: song.cut(*state)[0] for name, state in states.items()}
    loops["title"] = song.cut((16, 8), ["pad", "arp", "zheng", "dizi", "fx"], 0)[0]
    pack(folder, song, loops, {"win": song.take((26, 2), 3.0), "defeat": more.take((0, 3), 2.8), "rise": more.take((4.5, 0.75), 2.0), "fall": more.take((7, 1), 2.8)}, {"rise": 2})


if __name__ == "__main__":
    main(sys.argv[1], "--stems" in sys.argv, "--game" in sys.argv)
