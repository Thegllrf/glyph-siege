"""A 战鼓国乐: war drums, pipa, zheng, dizi and suona. D minor pentatonic with a sixth step, 112.5 beats a minute.

uv run --with numpy --with scipy python music/demo_a.py OUT_FOLDER [--stems] [--game]
"""
import sys
sys.dont_write_bytecode = True
import numpy as np
import kit
import drums as D
import strings as S
import winds as W
from song import Song, pack

THEME = """d5:1.5^ a5:.5 g5:1 f5:.5 g5:.5 | a5:2^ d5:1 c5:1 | d5:1.5^ a5:.5 c6:1 a5:.5 g5:.5 | a5:3^ -:1
           c6:1.5^ a5:.5 d6:1^ c6:.5 a5:.5 | f5:1 g5:.5 a5:.5 d5:2^ | f5:1.5 g5:.5 f5:.5 d5:.5 c5:1 | d5:3.5^ -:.5"""
PEAK = """d5:1.5^ a5:.5^ g5:1 f5:.5 g5:.5 | a5:2^ d5:1 c5:1 | d5:1.5^ a5:.5 c6:1^ a5:.5 g5:.5 | a5:3^~ -:.5 c6:.5
          d6:1.5^~ f6:.5 d6:.5 c6:.5 a5:1 | c6:1^ a5:.5 g5:.5 a5:2^ | f5:1 g5:.5 a5:.5 g5:.5 a5:.5 c6:1^ | d6:4^~"""
# Root of every half bar under the two forms of the tune.
ROOTS = "d2 d2 d2 c2 f2 f2 a1 a1 c2 c2 a#1 a#1 g1 c2 d2 d2".replace("a#1", "bb1").split()
ROOTS_PEAK = "d2 d2 d2 c2 f2 f2 a1 a1 bb1 bb1 f2 f2 g1 c2 d2 d2".split()
FIVE = [0, 3, 5, 7, 10]


def scale(low, count):
    """Pentatonic steps upward from a note of the scale."""
    low = kit.midi(low)
    start = [i for i in range(low, low + 60) if (i - 62) % 12 in FIVE]
    return start[:count]


def run(song, stem, notes, at, step, forces, db, send, player=S.zheng, spread=0.5, length=2.2):
    for i, note in enumerate(notes):
        force = np.interp(i / max(1, len(notes) - 1), np.linspace(0, 1, len(forces)), forces)
        pan = np.interp(i, (0, len(notes)), (-spread, spread))
        song.desk.put(stem, player(note, length, force), at + i * step + song.human(0.002), db + 14 * np.log10(force), pan, send)


def pipa_line(song, notes, db, pan, low=True):
    """Long notes roll on (轮指), short ones are single strokes with the octave under them."""
    for note in notes:
        at, length, pitch, force = note[:4]
        long_ = length > 0.75
        x = S.pipa(pitch, length + 0.35, force, hold=length * 0.97, roll=15.5 if long_ else 0, swell=[0.55, 0.7, 0.95, 0.75] if long_ else None)
        song.desk.put("pipa", x, at, db, pan, 0.16)
        if low:
            song.desk.put("pipa", S.pipa(pitch - 12, min(length, 0.8) + 0.3, force * 0.8, hold=min(length, 0.8)), at + 0.006, db - 5, pan - 0.08, 0.14)


def main(folder, stems, game):
    rooms = {"hall": kit.hall(2.1, 0.42, 0.022, 0.32), "near": kit.hall(0.9, 0.5, 0.008, 0.5, 0.6, seed=9)}
    song = Song("A", 112.5, 26, 3.4, parts=((4, 8), (16, 8), (24, 2)), seed=11, rooms=rooms)
    put, hits, at = song.desk.put, song.hits, song.at
    big = lambda f: D.big(f)
    army = lambda f: D.crowd(lambda: D.tang(f, kit.rng.uniform(98, 112)), 6, 0.009)
    tang = lambda f: D.tang(f, 108)
    small = lambda f: D.tang(f, 151)

    # 0-3 The gate: one stroke, then the drums come nearer.
    song.mark(0, "intro")
    put("gong", D.great_gong(1.0, 7.0), 0.0, 0, 0, 0.25)
    hits("low", big, 0, "X....... ........ | X......x ........ | X......x X....... | X..x..x. X.x.X.x.", -1, 0, 0.30, grow=(0.9, 1.0))
    hits("mid", tang, 1, "........ ....o.o. | o..oo.o. o..oo.oo | x.oxx.ox x.xxxxxx", -4, 0.25, 0.32, grow=(0.7, 1.0))
    hits("mid", small, 2, "..o...o. ..o...oo | .xo..xo. .oxoxoxx", -7, -0.4, 0.30, grow=(0.7, 1.0))
    hits("high", D.rim, 1, "....o... ....o... | ....x... ....x..o | ....x..x ..x.x.xx", -6, 0.45, 0.25)
    for note, when, force in (("d2", 0.0, 0.9), ("a2", 0.5, 0.7), ("d3", 1.0, 0.8), ("d2", 4.0, 0.8), ("c3", 6.0, 0.6), ("a2", 6.5, 0.6)):
        put("zheng", S.zheng(note, 5.0, force, shake=12), at(0, when), 0, -0.3, 0.32)
    for note, when, slide in (("a4", 4.5, 200), ("g4", 5.5, 0), ("a4", 6.0, 0), ("d5", 8.5, 300), ("c5", 9.5, 0), ("a4", 10.0, 0)):
        put("zheng", S.zheng(note, 3.2, 0.75, slide=slide, shake=28), at(0, when), -2, -0.25, 0.34)
    call = song.line("a4:3~ c5:.5 d5:.5 | f5:1 d5:.5 c5:.5 d5:2~ | -:4", 1, force=0.7)
    put("dizi", W.dizi(call, breath=0.2, shake=(5.0, 32, 0.35)), 0.0, -3, 0.12, 0.42)
    roll = S.pipa("d4", at(2) + 0.2, 0.8, hold=at(2), roll=14, swell=[0.12, 0.3, 0.6, 1.0])
    put("pipa", roll, at(2), -3, 0.3, 0.2)
    put("pipa", S.pipa("a4", at(1) + 0.2, 0.8, hold=at(1), roll=15, swell=[0.15, 0.5, 1.0]), at(3), -5, 0.36, 0.2)
    run(song, "zheng", scale("d3", 17), at(3, 2.35), 0.044, (0.35, 0.9), -4, 0.3)
    put("cymbal", D.swell(at(1)), at(3), -7, 0, 0.25)

    # 4-11 The tune: pipa first, the flute joins in the second half.
    song.mark(4, "theme")
    pipa_line(song, song.line(THEME, 4, octave=0, force=0.86), 0, 0.22)
    answer = song.line("a5:1.5~ c6:.5 d6:.5 c6:.5 a5:1 | d6:1 c6:.5 a5:.5 a5:2 | c6:1.5 d6:.5 c6:.5 a5:.5 g5:1 | a5:3.5~ -:.5", 8, force=0.72)
    put("dizi", W.dizi(answer, shake=(5.3, 26, 0.28)), 0.0, -2, -0.15, 0.34)
    for half in range(16):
        root = kit.midi(ROOTS[half])
        notes = [root + 12, root + 19, root + 24, root + 31 if (root + 31 - 62) % 12 in FIVE else root + 24]
        order = [0, 1, 2, 3, 2, 1, 2, 1] if half >= 8 else [0, None, 1, None, 2, 1, None, 1]
        for i, pick in enumerate(order):
            if pick is not None:
                put("zheng", S.zheng(notes[pick], 1.8, 0.75 if i == 0 else 0.5), at(4, half * 2 + i / 4) + song.human(0.006), -3, -0.45 + 0.1 * pick, 0.24)
    beat = "X..x..x. X..x..xo"
    hits("low", big, 4, "X....... x..x.... |" * 3 + "X....... X..x..x. |" + "X....... x..x..x. |" * 3 + "X....... X.x.XxXx", -2, 0, 0.26)
    hits("mid", tang, 4, (beat + "|") * 3 + "X..x..x. X.xxX.xx" + (beat + "|") * 3 + "X..xx.xx XxxxXXXX", -5, 0.2, 0.26, spread=0.005)
    hits("mid", small, 4, "..o..o.. ..o..o.o|" * 4 + "..x.ox.. ..x.ox.o|" * 4, -8, -0.42, 0.26, spread=0.006)
    hits("high", D.rim, 4, "....x... ....x...|" * 3 + "....x... ....x.xx|" + "....x..o ....x.o.|" * 4, -5, 0.4, 0.2)
    hits("high", lambda f: D.small_gong(f), 7, "........ x.......", -9, -0.3, 0.3)
    hits("high", lambda f: D.small_gong(f), 11, "........ x...x...", -8, -0.3, 0.3)
    put("cymbal", D.cymbal(0.8, 1.8), at(4), -4, 0, 0.25)
    put("cymbal", D.cymbal(0.7, 1.4), at(8), -6, 0, 0.25)
    low = []
    for half in range(16):
        for i in ((0, 3, 6) if half < 8 else (0, 2, 3, 4, 6, 7)):
            low.append((at(4, half * 2 + i / 4), 0.10, ROOTS[half], 0.9 if i == 0 else 0.6))
    put("bows", S.bowed(low, 6), 0.0, -2, 0, 0.2)
    run(song, "zheng", list(reversed(scale("d3", 14))), at(7, 2.6), 0.05, (0.7, 0.4), -6, 0.3)

    # 12-15 The charge gathers.
    song.mark(12, "build")
    steps = ["d2"] * 4 + ["f2"] * 4 + ["g2"] * 4 + ["a2"] * 2 + ["c3"] * 2
    low = []
    for i, note in enumerate(steps):
        for j in range(4):
            if j or i < 15:
                low.append((at(12, i + j / 4), 0.085, note if j != 2 else kit.midi(note) + 12, (0.55 + 0.45 * i / 15) * (1.0 if j == 0 else 0.7)))
    put("bows", S.bowed(low, 7, bright=3400), 0.0, 0, 0, 0.2)
    for i in range(60):
        note = kit.midi(steps[i // 4]) + 24 + (12 if i % 8 in (3, 6) else 0)
        put("pipa", S.pipa(note, 0.3, 0.5 + 0.45 * i / 60, hold=0.11), at(12, i / 4) + song.human(0.003), -4 + 3 * i / 60, 0.25, 0.14)
    hits("low", big, 12, "X....... X....... | X....... X....... | X...X... X...X... | X.X.X.X. X.X.....", -1, 0, 0.26, grow=(0.8, 1.0))
    hits("mid", army, 12, "x...x... x...x... | x.x.x.x. x.x.x.xx | x.xxx.xx x.xxx.xx | xxxxxxxx XXXX....", -4, 0, 0.26, grow=(0.6, 1.0))
    hits("high", D.ban, 14, "o.o.o.o. oooooooo | xxxxxxxx xxxx.XXX", -6, 0.1, 0.2, grow=(0.6, 1.0))
    horn = song.line("-:4 | a4:3.5~ -:.5 | d5:1.5~ c5:.5 d5:1.5 -:.5 | f5:1~ g5:1~ a5:1.6~ -:.4", 12, force=0.8)
    put("suona", W.suona(horn), 0.0, -2, -0.05, 0.36)
    put("cymbal", D.swell(at(1, 2.7)), at(14), -4, 0, 0.25)
    run(song, "zheng", scale("d3", 19), at(15, 2.3), 0.030, (0.4, 1.0), -3, 0.3)

    # 16-23 The breach: suona over everything.
    song.mark(16, "climax")
    tune = song.line(PEAK, 16, force=0.88)
    put("suona", W.suona(tune), 0.0, 0, -0.06, 0.30)
    # The flute answers in the gaps, then flies its own line over the second half.
    over = song.line("-:4 | -:2 a6:.25 c7:.25 a6:.25 g6:.25 a6:1~ | -:4 | -:1 a6:.5 g6:.5 a6:.5 c7:.5 a6:1", 16, force=0.7)
    put("dizi", W.dizi(over, breath=0.08), 0.0, -4, 0.3, 0.34)
    over = song.line("a6:3~ f6:.5 a6:.5 | g6:2 c7:2~ | d7:1.5~ c7:.5 a6:1 g6:.5 a6:.5 | d7:4~", 20, force=0.8)
    put("dizi", W.dizi(over, breath=0.08, shake=(6.2, 45, 0.2)), 0.0, -2, 0.3, 0.34)
    pipa_line(song, song.line(PEAK, 16, force=0.9), -1, 0.4, low=True)
    low, chords = [], []
    for half in range(16):
        root = ROOTS_PEAK[half]
        for i in (0, 2, 3, 4, 6, 7):
            low.append((at(16, half * 2 + i / 4), 0.095, root, 1.0 if i in (0, 4) else 0.7))
            low.append((at(16, half * 2 + i / 4), 0.095, kit.midi(root) + 12, 0.7 if i in (0, 4) else 0.45))
        chords.append(root)
    put("bows", S.bowed(low, 8, bright=3600), 0.0, 0, 0, 0.2)
    for voice in (0, 7, 12):
        notes = []
        for half in range(0, 16):
            pitch = kit.midi(chords[half]) + 12 + voice
            if notes and half % 2 and chords[half] == chords[half - 1]:
                notes[-1] = (notes[-1][0], 4 * song.beat * 0.94) + notes[-1][2:]
            else:
                notes.append((at(16, half * 2), 2 * song.beat * 0.92, pitch, 0.8))
        put("brass", W.brass(notes, 3, edge=0.8, spread=0.6), 0.0, 0 if voice else 1, 0, 0.32)
    for i in range(128):
        half = i // 8
        root = kit.midi(ROOTS_PEAK[half])
        steps_ = scale(root + 24 if (root - 62) % 12 in FIVE else root + 28, 5)
        put("zheng", S.zheng(steps_[[0, 2, 1, 3, 2, 4, 3, 1][i % 8]], 1.2, 0.7 if i % 4 == 0 else 0.5), at(16, i / 4) + song.human(0.005), -4, -0.5, 0.2)
    hits("low", big, 16, "X.....x. X..x.... | X.....x. X..x..x. |" * 3 + "X.....x. X..x..x. | X..X..X. X.X.XXXX", 0, 0, 0.24)
    groove = "X.xxX.xx X.xxXxxx | X.xxX.xx XxxxX.xx |"
    hits("mid", army, 16, groove + "X.xxX.xx X.xxXxxx | X.xxX... XXXXXXXX |" + groove + "X.xxX.xx XxxxXxxx | X..X..X. XxXxXXXX", -3, 0, 0.24, spread=0.005)
    hits("mid", small, 16, "..o...o. ..o..oo. |" * 7 + "........ ........", -8, -0.5, 0.26, spread=0.006)
    hits("high", D.ban, 16, "....x... ....x..x | ....x... ....x.xx |" * 4, -5, 0.15, 0.2)
    hits("high", D.rim, 16, "o.x.o.x. o.x.o.xo |" * 7 + "o..o..o. ........", -9, 0.55, 0.2)
    for bar in range(16, 24):
        put("cymbal", D.cymbal(1.0 if bar % 4 == 0 else 0.6, 2.0 if bar % 4 == 0 else 0.9), at(bar), -2 if bar % 4 == 0 else -9, 0.15 if bar % 2 else -0.15, 0.25)
        if bar % 2:
            put("high", D.small_gong(0.8), at(bar, 2), -8, -0.3, 0.3)
    put("gong", D.great_gong(1.0, 6.0), at(16), -1, 0, 0.25)
    put("gong", D.great_gong(0.8, 5.0), at(20), -5, 0, 0.25)
    run(song, "zheng", scale("d3", 19), at(19, 3.3), 0.030, (0.5, 1.0), -3, 0.3)

    # 24-25 Three strokes and the gate is shut.
    song.mark(24, "outro")
    last = "X..X..X. ........ | X....... ........"
    hits("low", big, 24, last, 1, 0, 0.32, spread=0.002)
    hits("mid", army, 24, last, -1, 0, 0.32, spread=0.002)
    notes = [(at(24, b), 0.2, n, 1.0) for b in (0, 0.75, 1.5) for n in ("d2", "d3", "a2")] + [(at(25), 1.1, n, 1.0) for n in ("d2", "d3")]
    put("bows", S.bowed(notes, 8, bright=3600, release=0.12), 0.0, 1, 0, 0.3)
    for voice in ("d3", "a3", "d4"):
        put("brass", W.brass([(at(24, b), 0.17, voice, 0.95) for b in (0, 0.75, 1.5)] + [(at(25), 1.4, voice, 1.0)], 3, spread=0.6), 0.0, 1, 0, 0.34)
    for b in (0, 0.75, 1.5, 4):
        for note in ("d4", "a4", "d5"):
            put("pipa", S.pipa(note, 1.4, 0.95, hold=0.25 if b < 4 else 1.4), at(24, b), 0, 0.25, 0.22)
    run(song, "zheng", list(reversed(scale("d3", 17))), at(24, 2.1), 0.046, (0.9, 0.5), -2, 0.34)
    for note in ("d2", "a2", "d3", "a3", "d4"):
        put("zheng", S.zheng(note, 5.0, 0.9), at(25), -2, -0.2, 0.36)
    put("gong", D.great_gong(1.0, 7.0), at(25), 1, 0, 0.28)
    put("cymbal", D.cymbal(1.0, 2.4), at(25), -3, 0, 0.28)
    put("suona", W.suona([(at(25), 1.7, "d5", 0.8, 160)]), 0.0, -3, -0.05, 0.4)

    glue = lambda x: kit.squeeze(x, -16, 2.5, 0.02, 0.14)

    def after(s):
        # The low strings and the horns step back for a moment under the great drum.
        kit.duck(s, "low", ("bows", "brass"), 0.45, 0.12)

    song.mix({"low": -21.5, "mid": -20, "high": -25.5, "gong": -26, "cymbal": -27.5, "pipa": -20, "zheng": -23, "dizi": -23,
              "suona": -18.5, "bows": -22, "brass": -22},
             {"low": glue, "mid": lambda x: kit.eq(glue(x), "bell", 300, 0.8, -2), "bows": lambda x: kit.eq(x, "bell", 300, 0.7, -2),
              "zheng": lambda x: kit.eq(x, "high", 110), "suona": lambda x: kit.squeeze(x, -20, 2, 0.01, 0.15),
              "pipa": lambda x: kit.squeeze(x, -20, 2, 0.01, 0.12), "brass": lambda x: kit.eq(x, "bell", 1100, 0.8, -2)}, after,
             arc=((0, -1), (3.9, 0), (4, -2), (11.9, -1), (12, -5), (15.6, 0), (16, 1), (24, 1.5)))
    song.export(folder, stems=stems, wide=1.25, tone=(("lowshelf", 70, 0.7, -2), ("bell", 260, 0.8, -1.5), ("highshelf", 4500, 0.7, 4)))
    theme, peak = (4, 8), (16, 8)
    states = {"calm": (theme, ["zheng", "dizi"], 3), "battle": (theme, ["low", "mid", "high", "cymbal", "pipa", "bows", "zheng", "dizi"], 0),
              "storm": (peak, ["low", "mid", "high", "cymbal", "gong", "bows", "brass", "zheng", "pipa"], 0), "boss": (peak, list(song.stems), 0)}
    song.loops(folder, states)
    if game:
        for_game(folder, song, rooms, states)


def for_game(folder, song, rooms, states):
    """What the game needs and the demo does not have: the theme with few drums, a victory, and the stroke that leads into a battle."""
    more = Song("A", 112.5, 9, 3.4, parts=((0.5, 0.75), (3, 3)), seed=12, rooms=rooms)
    more.follow(song, 0)
    put, hits, at = more.desk.put, more.hits, more.at
    army = lambda f: D.crowd(lambda: D.tang(f, kit.rng.uniform(98, 112)), 6, 0.009)
    # Into the battle: half a bar of drums, then the stroke. Nothing in it has a pitch, because the battle is in another key.
    hits("mid", army, 0, "........ x.xxXXXX", 0, 0, 0.26, grow=(0.6, 1.0))
    hits("high", D.ban, 0, "........ ooooxxxx", -4, 0.1, 0.2, grow=(0.6, 1.0))
    put("low", D.big(1.0), at(1), 1, 0, 0.28)
    put("cymbal", D.cymbal(1.0, 2.2), at(1), 1, 0, 0.26)
    # The victory: the three strokes that shut the gate, then the last two bars of the tune.
    hits("low", D.big, 3, "X..X..X. ....x.xx | X..x..X. x.X.XXXX | X", 0, 0, 0.3, spread=0.002)
    hits("mid", army, 3, "X..X..X. ....xxXX | X.xxX.xx X.xxXXXX | X", -2, 0, 0.3, spread=0.003)
    hits("high", D.ban, 4, "....x... ....x.xx", -5, 0.15, 0.2)
    strokes = (0, 0.75, 1.5)
    low = [(at(3, b), 0.2, n, 1.0) for b in strokes for n in ("d2", "d3", "a2")]
    for half, root in enumerate(ROOTS_PEAK[12:14]):
        low += [(at(4, half * 2 + i / 4), 0.095, kit.midi(root) + up, 1.0 if i in (0, 4) else 0.7) for i in (0, 2, 3, 4, 6, 7) for up in (0, 12)]
    put("bows", S.bowed(low + [(at(5), 1.7, n, 1.0) for n in ("d2", "d3")], 8, bright=3600, release=0.2), 0.0, 1, 0, 0.3)
    for voice in (0, 7, 12):
        notes = [(at(3, b), 0.17, 50 + voice, 0.95) for b in strokes]
        notes += [(at(4, half * 2), 2 * more.beat * 0.92, kit.midi(root) + 12 + voice, 0.85) for half, root in enumerate(ROOTS_PEAK[12:14])]
        put("brass", W.brass(notes + [(at(5), 1.9, 50 + voice, 1.0)], 3, edge=0.8, spread=0.6), 0.0, 1, 0, 0.34)
    end = more.line("f5:1 g5:.5 a5:.5 g5:.5 a5:.5 c6:1^ | d6:3.3^~", 4, force=0.9)
    put("suona", W.suona(end), 0.0, 0, -0.06, 0.34)
    pipa_line(more, end, -1, 0.3)
    for b in strokes:
        for note in ("d4", "a4", "d5"):
            put("pipa", S.pipa(note, 1.0, 0.95, hold=0.25), at(3, b), 0, 0.25, 0.22)
    run(more, "zheng", scale("d3", 19), at(3, 2.25), 0.046, (0.4, 1.0), -2, 0.34)
    run(more, "zheng", list(reversed(scale("d3", 17))), at(5, 1.0), 0.07, (0.7, 0.3), -4, 0.36)
    for bar, force in ((3, 0.8), (5, 1.0)):
        put("gong", D.great_gong(force, 7.0), at(bar), 0, 0, 0.28)
        put("cymbal", D.cymbal(force, 2.4), at(bar), -3, 0, 0.28)
    for note in ("d2", "a2", "d3", "a3", "d4"):
        put("zheng", S.zheng(note, 5.0, 0.9), at(5), -2, -0.2, 0.36)
    loops = {"calm": song.cut(*states["calm"][:2], 5.5)[0],
             "theme": song.cut((4, 8), ["pipa", "zheng", "dizi", "bows", "low", "high"], 1.5)[0],
             "bright": song.cut((16, 8), ["zheng", "pipa", "dizi", "brass", "bows", "gong"], -2)[0]}
    pack(folder, song, loops, {"start": more.take((0.5, 0.75), 2.2), "win": more.take((3, 3), 2.4, lift=0.5)}, {"start": 2, "win": 12})


if __name__ == "__main__":
    main(sys.argv[1], "--stems" in sys.argv, "--game" in sys.argv)
