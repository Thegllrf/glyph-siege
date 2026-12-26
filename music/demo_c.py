"""C 重装机甲: half-time, 75 beats a minute. A distorted riff with a flat second and a tritone, horns above it in fifths, taiko in
triplets, iron, choir. C minor with D flat and G flat; no pentatonic tune and no Chinese solo voice, so that it stands apart from A and B.

uv run --with numpy --with scipy python music/demo_c.py OUT_FOLDER [--stems] [--game]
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

# Lengths in sixteenths. Small letters after the slash: `m` is damped with the hand.
RIFF = """c2:3 c2:1/m c2:2/m c2:2 eb2:4 db2:2 c2:2/m | c2:3 c2:1/m c2:2/m c2:2 gb2:3 f2:3 eb2:2
          c2:3 c2:1/m c2:2/m c2:2 eb2:4 db2:2 c2:2/m | ab1:3 ab1:1/m ab1:2/m ab1:2 bb1:4 b1:4"""
# The second half, for the game only: it starts on the sixth step, sinks to the flat second and comes home.
ANSWER = """ab1:3 ab1:1/m ab1:2/m ab1:2 c2:4 bb1:2 ab1:2/m | db2:3 db2:1/m db2:2/m db2:2 c2:3 bb1:3 ab1:2
            c2:3 c2:1/m c2:2/m c2:2 eb2:4 db2:2 c2:2/m | ab1:3 ab1:1/m ab1:2/m ab1:2 bb1:4 b1:4"""
# The horns sing the riff's own steps a fifth higher and in long notes; the last bar climbs into the next G.
HYMN = """g4:6^ c5:2 bb4:4^ ab4:4 | c5:6^ eb5:2 db5:3^ c5:3 bb4:2 | g4:6^ c5:2 eb5:4^~ db5:4 | eb5:8^~ f5:4^ gb5:4^
          g5:6^~ eb5:2 bb5:4^~ ab5:4 | g5:6^ eb5:2 db5:3^ c5:3 bb4:2 | c5:4^ eb5:4 g5:4^~ f5:4 | eb5:8^~ f5:4^ gb5:4^"""
# Root of the harmony for every change inside the four bars: (bar, sixteenth, length, chord).
CHANGES = [(0, 0, 8, "C"), (0, 8, 4, "Eb"), (0, 12, 4, "Db"), (1, 0, 8, "C"), (1, 8, 3, "Gb"), (1, 11, 3, "F"), (1, 14, 2, "Eb"),
           (2, 0, 8, "C"), (2, 8, 4, "Eb"), (2, 12, 4, "Db"), (3, 0, 8, "Ab"), (3, 8, 4, "Bb"), (3, 12, 4, "B")]
ANSWER_CHANGES = [(0, 0, 8, "Ab"), (0, 8, 4, "C"), (0, 12, 4, "Bb"), (1, 0, 8, "Db"), (1, 8, 3, "C"), (1, 11, 3, "Bb"), (1, 14, 2, "Ab")] + CHANGES[7:]
VOICES = {"C": ("c4", "g4", "eb5"), "Eb": ("bb3", "g4", "eb5"), "Db": ("ab3", "f4", "db5"), "Gb": ("bb3", "gb4", "db5"), "F": ("a3", "f4", "c5"),
          "Ab": ("c4", "ab4", "eb5"), "Bb": ("d4", "bb4", "f5"), "B": ("eb4", "b4", "gb5")}


def riff(song, bar, times=1, text=RIFF):
    """(second, length, note, force, damped) for every stroke."""
    out = []
    for turn in range(times):
        place = 0
        for word in text.replace("|", " ").split():
            note, length = word.split(":")
            damped = length.endswith("/m")
            length = int(length.replace("/m", ""))
            out.append((song.at(bar + turn * 4, place / 4), length * song.beat / 4, kit.midi(note), 0.75 if damped else 1.0, damped))
            place += length
    return out


def machine(song, strokes, db=0.0, horns=0.0):
    """The riff on guitars left and right, bass in the middle, and low horns that make it easy to sing along."""
    put = song.desk.put
    put("chug", Y.chug([(a, b * (0.55 if m else 0.93), [n, n + 7, n + 12], f, m) for a, b, n, f, m in strokes], dirt=15.0, tone=3600.0), 0.0, db, 0, 0.12)
    for a, b, n, f, m in strokes:
        put("bass", Y.bass(n, b * (0.5 if m else 0.95), f, 520, 1500, 2.8), a, db, 0, 0.03)
    if horns is not None:
        line = [(a, b * 0.9, n + 12, 0.9) for a, b, n, f, m in strokes if not m]
        put("horns", W.brass(line, 4, edge=0.75, spread=0.5, dark=1.1), 0.0, db + horns, 0, 0.3)


def choir(song, bar, vowels, db, force, singers=4, low=False, changes=CHANGES):
    for b, step, length, chord in changes:
        voices = VOICES[chord] + ((kit.midi(VOICES[chord][0]) - 12,) if low else ())
        song.desk.put("choir", W.choir(voices, length * song.beat / 4 * 0.98, vowels[b % len(vowels)], singers, 0.18 if length > 3 else 0.06, 0.25, force),
                      song.at(bar + b, step / 4), db, 0, 0.36)


# From the bottom up: kick 46 Hz, bass 52-78, guitars from 100, taiko 92 and 130, everything else above.
TIGHT = dict(spread=0.0015)


def kick(f):
    return Y.kick(f, f=46.0, length=0.45)


def snare(f):
    return kit.width(Y.snare(f, tail=0.26, f=164.0), 1.2)


def taiko(f):
    return D.crowd(lambda: D.skin(kit.rng.uniform(86, 98), f, 0.85, 0.4, 0.035, 0.55, 0.85), 5, 0.010)


def high(f):
    return D.crowd(lambda: D.skin(kit.rng.uniform(128, 142), f, 0.5, 0.35, 0.022, 0.7, 0.8), 3, 0.007, 0.5)


def iron(f):
    return Y.anvil(f, 760.0)


def plate(f):
    return Y.anvil(f, 430.0)


def ride(f):
    return D.cymbal(f, 0.55, 460.0, 0.8)


def walk_on(song, bar, second=False):
    """Four bars of the theme, or of its second half."""
    put, hits, at = song.desk.put, song.hits, song.at
    put("sub", Y.boom(2.8, 36.0), at(bar), -2, 0, 0.12)
    put("cymbal", D.cymbal(0.9, 2.2), at(bar), -3 - 4 * second, 0, 0.26)
    machine(song, riff(song, bar, 1, ANSWER if second else RIFF))
    choir(song, bar, ("oh", "oh", "oo", "oh") if second else ("oo", "oo", "oo", "oh"), -3, 0.7, 3, changes=ANSWER_CHANGES if second else CHANGES)
    if second:
        hits("drums", kick, bar, "X..x..X. ..x.x... | X..x..X. ....x.x. | X..x..X. ....x... | X..x..X. X.X.X.X.", 0, 0, 0.05, **TIGHT)
        hits("snare", snare, bar, "........ X....... |" * 3 + "........ X.x.X.XX", 0, 0, 0.26, room="metal", **TIGHT)
        hits("taiko", high, bar, "o..o..o. o..o..o. |" * 3 + "o..o..o. ........", -5, 0.35, 0.26)
        hits("taiko", taiko, bar, "............ .........xxx", -1, -0.15, 0.28, grid=6)
        hits("taiko", taiko, bar + 1, "........ ......x. | ........ ..x...x.", -2, -0.15, 0.28)
    else:
        hits("drums", kick, bar, "X..x..X. ....x... | X..x..X. ...x..x. | X..x..X. ....x... | X..x..X. ....X...", 0, 0, 0.05, **TIGHT)
        hits("snare", snare, bar, "........ X....... |" * 3 + "........ X...X.xx", 0, 0, 0.26, room="metal", **TIGHT)
        hits("taiko", high, bar, "o.-.o.-. o.-.o.-. |" * 3 + "o.-.o.-. ........", -5, 0.35, 0.26)
        hits("taiko", taiko, bar + 1, "............ .........xxx", -1, -0.15, 0.28, grid=6)
    hits("taiko", taiko, bar + 3, "............ xxxxxxXXXXXX", -1, 0, 0.28, grid=6, grow=(0.6, 1.0))
    hits("iron", iron, bar, "....x... ....x... |" * 4, -4, -0.45, 0.3, room="metal")
    hits("iron", plate, bar, ("..x..... ........ |" if second else "........ ......x. |") * 4, -4, 0.45, 0.3, room="metal")
    hits("cymbal", ride, bar, "o...o...o...o...|" * 4, -7, 0.3, 0.18, spread=0.003)


def main(folder, stems, game):
    rooms = {"hall": kit.hall(2.6, 0.38, 0.026, 0.30, 1.2, seed=31), "metal": kit.hall(1.4, 0.62, 0.012, 0.42, 0.85, seed=37)}
    song = Song("C", 75.0, 17, 4.6, parts=((2, 4), (8, 8), (16, 1)), seed=35, rooms=rooms)
    put, hits, at = song.desk.put, song.hits, song.at
    # 0-1 It stands up.
    song.mark(0, "intro")
    put("gong", D.great_gong(1.0, 7.5), 0.0, 0, 0, 0.26)
    put("sub", Y.boom(3.6, 36.0), 0.0, 0, 0, 0.14)
    put("horns", Y.braam("c2", at(0, 3.4), 0.85, 2.3), 0.0, 1, 0, 0.32)
    put("horns", Y.braam("db2", at(0, 1.8), 0.95, 2.6), at(1), 2, 0, 0.32)
    put("horns", Y.braam("c2", at(0, 1.5), 0.95, 2.6), at(1, 2), 2, 0, 0.32)
    put("choir", W.choir(("c3", "g3", "c4"), at(1) * 1.5, "oo", 4, 1.2, 0.8, 0.7), at(0, 1), -3, 0, 0.4)
    hits("drums", kick, 0, "X....... X....... | X....... X.....X.", 0, 0, 0.14, **TIGHT)
    hits("iron", plate, 0, "....x... ....x... | ....x... ....x...", -3, -0.4, 0.4, room="metal")
    hits("taiko", taiko, 0, "........ ......xx | ......xx", -2, 0, 0.3)
    hits("taiko", taiko, 1, "............ xxxxxxXXXXXX", -1, 0, 0.3, grid=6, grow=(0.5, 1.0))
    put("fx", Y.riser(at(1, -0.2), 200, 6500), at(1), -4, 0, 0.16)

    # 2-5 It walks.
    song.mark(2, "theme")
    walk_on(song, 2)

    # 6-7 It bends its knees: the bottom drops out, everything climbs by half steps.
    song.mark(6, "build")
    climb = [("ab1", 4), ("a1", 4), ("bb1", 4), ("b1", 4), ("c2", 4), ("db2", 4), ("d2", 2), ("eb2", 1), ("f2", 1)]
    place, low, tops = 0, [], []
    for i, (note, beats4) in enumerate(climb):
        n = kit.midi(note)
        for j in range(beats4):
            low.append((at(6, (place + j) / 4), 0.10, n, 0.6 + 0.4 * place / 28))
            low.append((at(6, (place + j) / 4), 0.10, n + 12, 0.5 + 0.4 * place / 28))
        tops.append((at(6, place / 4), beats4 * song.beat / 4 * 0.98, n + 31, 0.6 + 0.35 * place / 28))
        if beats4 == 4:
            put("choir", W.choir((n + 24, n + 31, n + 36), song.beat, "oh" if i < 3 else "ah", 4, 0.12, 0.2, 0.6 + 0.06 * i), at(6, place / 4), -1, 0, 0.36)
        place += beats4
    put("bows", S.bowed(low, 7, bright=3400), 0.0, 0, 0, 0.2)
    put("horns", W.brass(tops, 5, edge=1.0, spread=0.6), 0.0, 1, 0, 0.32)
    hits("taiko", taiko, 6, "x.....x.....x.....x..... | x..x..x..x..xxxxxxXXXXXX", 0, 0, 0.28, grid=6, grow=(0.6, 1.0))
    hits("taiko", high, 6, "..x..x..x..x..x..x..x..x | xxxxxxxxxxxxxxxxxx", -3, 0.3, 0.28, grid=6, grow=(0.5, 1.0))
    hits("drums", kick, 6, "X....... X....... | X...X... X.X.", -1, 0, 0.1, **TIGHT)
    hits("iron", iron, 6, "....x... ....x... | ..x...x. x.x.", -3, -0.4, 0.3, room="metal")
    put("cymbal", D.swell(at(1, 2.6)), at(6, 0.4), -3, 0, 0.26)
    put("fx", Y.riser(at(1, 3), 250, 9000), at(6), -2, 0, 0.16)

    # 8-15 It strikes. New: the hymn in the horns, the full choir, twice as many strokes in the second half.
    song.mark(8, "climax")
    for bar, db in ((8, 1), (12, 0)):
        put("sub", Y.boom(3.2, 36.0), at(bar), db, 0, 0.12)
        put("gong", D.great_gong(1.0, 6.5), at(bar), db - 1, 0, 0.26)
        put("cymbal", D.cymbal(1.0, 2.6), at(bar), db - 1, 0, 0.26)
    machine(song, riff(song, 8, 2), 0, -4)
    hymn = song.line(HYMN, 8, force=0.92, unit=0.25, spread=0.01)
    put("hymn", W.brass(hymn, 6, edge=1.15, spread=0.65, dark=0.9), 0.0, 0, 0, 0.32)
    put("hymn", W.brass([(a, b, n - 12, f * 0.9) + tuple(r) for a, b, n, f, *r in hymn], 4, edge=1.0, spread=0.5), 0.0, -2, 0, 0.3)
    choir(song, 8, ("ah",), 0, 0.95, 4)
    choir(song, 12, ("ah",), 1, 1.0, 5, low=True)
    beat_ = "X..x..X. ....x... | X..x..X. ...x..x. | X..x..X. ....x... |"
    hits("drums", kick, 8, beat_ + "X..x..X. ..X.X.X. |" + beat_ + "X..x..X. X.X.X.X.", 1, 0, 0.05, **TIGHT)
    hits("snare", snare, 8, "........ X....... |" * 3 + "........ X...X.xx |" + "........ X....... |" * 3 + "........ X.xxXXXX", 1, 0, 0.26, room="metal", **TIGHT)
    hits("taiko", taiko, 8, "X.....x. ..x..... |" * 3 + "X.....x. ........ |" + "X..x..x. ..x.x.x. |" * 3 + "X..x..x.", 0, -0.1, 0.26)
    for bar in (11, 15):
        hits("taiko", taiko, bar, "............ xxxxxxXXXXXX", 1, 0, 0.28, grid=6, grow=(0.6, 1.0))
    hits("taiko", high, 8, "x.o.x.o. x.o.x.o. |" * 4 + "xoooxooo xoooxooo |" * 4, -4, 0.35, 0.24)
    hits("iron", iron, 8, "....X... ....X... |" * 4 + "..x.X.x. ..x.X.x. |" * 4, -3, -0.45, 0.28, room="metal")
    hits("iron", plate, 8, "X....... ......x. |" * 8, -3, 0.45, 0.28, room="metal")
    hits("cymbal", ride, 8, "x...x...x...x...|" * 4 + "x.o.x.o.x.o.x.o.|" * 4, -5, 0.3, 0.18, spread=0.003)
    low = [(at(8 + b, (step + j) / 4), 0.10, kit.midi({"C": "c3", "Eb": "eb3", "Db": "db3", "Gb": "gb3", "F": "f3", "Ab": "ab2", "Bb": "bb2", "B": "b2"}[chord]) + (12 if j % 4 == 2 else 0),
            0.95 if j % 4 == 0 else 0.65) for turn in (0, 4) for b, step, length, chord in [(c[0] + turn,) + c[1:] for c in CHANGES] for j in range(length)]
    put("bows", S.bowed(low, 7, bright=3800), 0.0, 0, 0, 0.2)

    # 16 One step, and it stands.
    song.mark(16, "outro")
    put("sub", Y.boom(4.0, 36.0), at(16), 2, 0, 0.16)
    put("gong", D.great_gong(1.0, 7.5), at(16), 1, 0, 0.28)
    put("cymbal", D.cymbal(1.0, 2.8), at(16), -1, 0, 0.28)
    machine(song, [(at(16), 2.6 * song.beat, kit.midi("c2"), 1.0, False)], 0, 0)
    put("hymn", W.brass([(at(16), 2.6 * song.beat, "g5", 1.0, 120)], 6, edge=1.2, spread=0.65), 0.0, 0, 0, 0.34)
    put("hymn", W.brass([(at(16), 2.6 * song.beat, "c5", 1.0)], 4, edge=1.1, spread=0.5), 0.0, 0, 0, 0.34)
    put("choir", W.choir(("c3", "g3", "c4", "g4", "c5"), 2.6 * song.beat, "ah", 5, 0.08, 0.8, 1.0), at(16), 1, 0, 0.38)
    for stem, maker, db in (("drums", kick, 1), ("snare", snare, 1), ("taiko", taiko, 2), ("iron", iron, 0), ("iron", plate, 0)):
        hits(stem, maker, 16, "X", db, 0, 0.3, **TIGHT)
    hits("iron", plate, 16, "........ ....x...", -4, -0.3, 0.5, room="metal")

    def after(s):
        kit.duck(s, "drums", ("bass", "sub"), 0.70, 0.10)
        kit.duck(s, "drums", ("chug", "horns"), 0.30, 0.12)
        kit.duck(s, "snare", ("chug", "choir", "hymn"), 0.30, 0.14)

    glue = lambda x: kit.squeeze(x, -15, 2.6, 0.018, 0.14)
    song.mix({"drums": -19.5, "snare": -22.5, "taiko": -21.5, "iron": -24.0, "gong": -26.0, "cymbal": -28.0, "fx": -28.0, "sub": -22.0, "bass": -20.5,
              "chug": -17.0, "horns": -21.5, "hymn": -17.5, "bows": -24.5, "choir": -22.5},
             {"drums": glue, "snare": glue, "taiko": lambda x: kit.eq(glue(x), "high", 72, order=2),
              "bass": lambda x: kit.eq(kit.eq(x, "high", 46, order=2), "bell", 300, 0.8, -3), "sub": lambda x: kit.eq(x, "high", 30),
              "chug": lambda x: kit.eq(kit.eq(x, "high", 100, order=2), "bell", 420, 0.9, -2.5),
              "horns": lambda x: kit.eq(kit.eq(x, "high", 85), "bell", 320, 0.8, -2.5), "bows": lambda x: kit.eq(x, "high", 150),
              "hymn": lambda x: kit.squeeze(kit.eq(x, "high", 160), -19, 2.0, 0.015, 0.14), "choir": lambda x: kit.eq(x, "high", 180)},
             after, arc=((0, -1), (1.9, 0), (2, -1.5), (5.9, -1.5), (6, -3), (7.7, 0.5), (8, 0.5), (11.9, 0.5), (12.1, 1.2), (16, 1.5)))
    song.export(folder, stems=stems, wide=1.25, tone=(("bell", 290, 0.8, -2.0), ("highshelf", 4500, 0.7, 4.0)))
    theme, peak = (2, 4), (8, 8)
    walk = ["drums", "snare", "taiko", "iron", "cymbal", "sub", "bass", "chug", "horns", "choir"]
    states = {"calm": (theme, ["choir", "taiko"], 5), "battle": (theme, walk, 0), "storm": (peak, walk + ["bows", "gong"], 0), "boss": (peak, list(song.stems), 0)}
    song.loops(folder, states)
    if game:
        for_game(folder, song, rooms, states)


def for_game(folder, song, rooms, states):
    """What the demo does not have: a theme of eight bars, the entrances, and what follows when a boss goes or the game is lost."""
    more = Song("C", 75.0, 21, 4.6, parts=((0, 8), (9.5, 0.75), (11, 1), (13.5, 1.75), (18, 1)), seed=36, rooms=rooms)
    more.follow(song, -1.5)
    put, hits, at = more.desk.put, more.hits, more.at
    walk_on(more, 0)
    walk_on(more, 4, True)

    def stroke(bar, *parts):
        makers = {"drums": lambda: kick(1.0), "snare": lambda: snare(1.0), "taiko": lambda: taiko(1.0), "sub": lambda: Y.boom(2.8, 36.0),
                  "cymbal": lambda: D.cymbal(1.0, 2.4), "gong": lambda: D.great_gong(1.0, 6.0), "iron": lambda: plate(1.0)}
        for stem in parts:
            put(stem, makers[stem](), at(bar), 2 if stem != "gong" else 0, 0, 0.26)

    def rush(bar):
        """The two beats before a stroke: air that rises, and triplets."""
        put("fx", Y.riser(at(0, 1.96), 180, 7000), at(bar, 2), 4, 0, 0.16)
        put("cymbal", D.swell(at(0, 1.98)), at(bar, 2), 0, 0, 0.26)
        hits("taiko", taiko, bar, "............ ooxxxxXXXXXX", 1, 0, 0.28, grid=6, grow=(0.5, 1.0))
        hits("iron", iron, bar, "........ ....x.x.", -1, -0.3, 0.3, room="metal")

    # 死 breaks out of the ground: the rush, and the theme on the stroke. Also into a stronger state.
    rush(9)
    stroke(10, "drums", "taiko", "sub", "cymbal", "gong")
    # It goes without having fallen: iron, gong and a low step.
    for stem, x, db in (("gong", D.great_gong(0.8, 6.0), 1), ("sub", Y.boom(3.2, 36.0), 1), ("iron", plate(0.7), 0)):
        put(stem, x, at(11), db, 0, 0.34)
    # 將 comes down: the rush, the stroke, and one bar in which nothing but the great horns speaks. Then the hymn.
    rush(13)
    stroke(14, "drums", "snare", "taiko", "sub", "cymbal", "gong", "iron")
    put("horns", Y.braam("c2", at(0, 1.9), 1.0, 2.6), at(14), 4, 0, 0.32)
    put("horns", Y.braam("db2", at(0, 1.9), 1.0, 2.8), at(14, 2), 4, 0, 0.32)
    put("choir", W.choir(("c3", "g3", "c4", "g4"), at(0, 1.9), "oh", 4, 0.1, 0.3, 0.9), at(14), 1, 0, 0.4)
    put("choir", W.choir(("db3", "ab3", "db4", "f4"), at(0, 1.9), "ah", 4, 0.1, 0.3, 1.0), at(14, 2), 1, 0, 0.4)
    hits("drums", kick, 14, "........ X.....x.", 1, 0, 0.12, **TIGHT)
    hits("iron", plate, 14, "....x... ....x...", -2, 0.4, 0.4, room="metal")
    hits("taiko", taiko, 14, "............ ......XXXXXX", 1, 0, 0.28, grid=6, grow=(0.7, 1.0))
    stroke(15, "drums", "taiko", "sub", "cymbal")
    # The defeat: the horn sinks by the flat second and the steps stop.
    put("gong", D.great_gong(1.0, 6.0), at(18), 2, 0, 0.28)
    put("horns", Y.braam("db2", at(0, 1.9), 0.95, 2.5), at(18), 3, 0, 0.32)
    put("horns", Y.braam("c2", at(0, 3.4), 0.9, 2.2), at(18, 2), 3, 0, 0.32)
    put("choir", W.choir(("ab3", "f4", "db5"), at(0, 2), "oh", 4, 0.2, 0.3, 0.9), at(18), 0, 0, 0.4)
    put("choir", W.choir(("c3", "g3", "eb4", "c5"), at(0, 3.2), "oo", 4, 0.3, 1.0, 0.8), at(18, 2), 0, 0, 0.42)
    hits("drums", kick, 18, "X....... X.......", 0, 0, 0.16, grow=(1.0, 0.7), **TIGHT)
    hits("taiko", taiko, 18, "X....... x.....o.", 0, 0, 0.34)
    loops = {"walk": more.cut((0, 8), states["battle"][1], 3)[0], "storm": song.cut(*states["storm"])[0], "hymn": song.cut(*states["boss"])[0]}
    pack(folder, song, loops, {"rise": more.take((9.5, 0.75), 2.6, lift=2), "general": more.take((13.5, 1.75), 2.6, lift=2), "down": song.take((16, 1), 1.4),
                               "away": more.take((11, 1), 2.8, lift=4), "defeat": more.take((18, 1), 3.4, lift=2)}, {"rise": 2, "general": 6})


if __name__ == "__main__":
    main(sys.argv[1], "--stems" in sys.argv, "--game" in sys.argv)
