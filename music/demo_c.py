"""C 重装机甲: heavy mecha horns, distorted guitar chugs, war drums, industrial anvils, heroic brass and choir. C minor, 110 BPM.

uv run --with numpy --with scipy python music/demo_c.py OUT_FOLDER [--stems]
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

MARCH_BRASS = """c4:1.5^ eb4:.5 f4:1 g4:1 | g4:2^ f4:1 eb4:1 | ab3:1.5^ c4:.5 eb4:1.5 -:.5 | bb3:1.5^ d4:.5 f4:1.5 g4:.5 |
                 c4:1.5^ eb4:.5 g4:1^ f4:1 | eb4:1.5^ g4:.5 bb4:1.5^ g4:.5 | f4:1.5^ ab4:.5 g4:1 f4:1 | g4:3^ -:1"""

LIFT_HORN = """ab4:2^ g4:1 eb4:1 | bb4:2^ g4:1 f4:1 | c5:1.5^ bb4:.5 c5:1 eb5:1^ | d5:2.5^~ g4:.5 -:1"""

ANTHEM = """c5:1.5^ g5:.5^ f5:1 eb5:.5 f5:.5 | g5:2^ eb5:1 c5:1 | bb4:1.5^ f5:.5 eb5:1 d5:.5 eb5:.5 | d5:2.5^ c5:.5 d5:1 |
            c5:1.5^ g5:.5^ bb5:1^ g5:.5 f5:.5 | eb5:1.5^ f5:.5 g5:1.5^ eb5:.5 | f5:1^ g5:.5 ab5:.5 g5:1^ f5:1 | g5:1.5^ bb5:.5^ c6:2^~"""

MARCH_ROOTS = ["c2", "c2", "ab1", "bb1", "c2", "eb2", "f2", "g1"]
LIFT_ROOTS = ["ab1", "bb1", "c2", "g1"]
CLIMAX_ROOTS = ["c2", "ab1", "bb1", "g1", "c2", "ab1", "f1", "g1"]

CHOIR_VOICINGS = {
    "Cm": ("c4", "g4", "c5", "eb5"),
    "Ab": ("ab3", "eb4", "ab4", "c5"),
    "Bb": ("bb3", "f4", "bb4", "d5"),
    "G5": ("g3", "d4", "g4", "d5"),
    "Fm": ("f3", "c4", "f4", "ab4"),
}


def power_chord(root):
    r = kit.midi(root)
    return [r, r + 7, r + 12]


def add_chug_bars(song, start_bar, roots, pattern, out_list):
    """Append heavy mecha guitar chug events: `X` open power chord, `x` palm-muted stomp."""
    for bar_i, root in enumerate(roots):
        chord = power_chord(root)
        for s, ch in enumerate(pattern):
            if ch == ".":
                continue
            muted = ch != "X"
            length = (0.42 if not muted else 0.17) * song.beat
            force = 1.0 if not muted else (0.82 if ch == "x" else 0.65)
            out_list.append((song.at(start_bar + bar_i, s / 4), length, chord, force, muted))


def add_sub_bass(song, start_bar, roots, pattern, db, cutoff=680.0, snap=1500.0, dirt=2.8):
    for bar_i, root in enumerate(roots):
        r = kit.midi(root)
        sub = r - 12 if r >= 41 else r
        for s, ch in enumerate(pattern):
            if ch == ".":
                continue
            force = 1.0 if ch == "X" else 0.78
            length = (0.75 if ch == "X" else 0.32) * song.beat
            x = Y.bass(sub, length, force=force, cutoff=cutoff, snap=snap, dirt=dirt)
            song.desk.put("bass", x, song.at(start_bar + bar_i, s / 4), db, 0.0, 0.04)


def main(folder, stems):
    rooms = {
        "hall": kit.hall(2.3, 0.40, 0.024, 0.30, 1.15, seed=31),
        "metal": kit.hall(1.3, 0.62, 0.012, 0.42, 0.85, seed=37),
    }
    song = Song("C", 110.0, 26, 3.5, rooms, seed=33)
    put, hits, at = song.desk.put, song.hits, song.at

    big_drum = lambda f: D.big(f, f=55.0)
    kick_hit = lambda f: Y.kick(f, f=44.0, length=0.42)
    snare_hit = lambda f: Y.snare(f, tail=0.20, f=172.0)
    army = lambda f: D.crowd(lambda: D.tang(f, kit.rng.uniform(92, 108)), 6, 0.010)
    anvil_hi = lambda f: Y.anvil(f, 760.0)
    anvil_lo = lambda f: Y.anvil(f, 470.0)

    chug_events = []
    bow_events = []

    # 0-3 Intro: reactor ignition — sub boom, great gong, colossal footsteps, mecha braams & dark choir.
    song.mark(0, "intro")
    put("gong", D.great_gong(1.0, 7.0), at(0), 0, 0, 0.26)
    put("low", Y.boom(3.4, 32.7), at(0), -1, 0, 0.16)
    put("braam", Y.braam("c2", at(2) - 0.1, force=0.85, dirt=2.4), at(0), -2, 0, 0.32)
    put("braam", Y.braam("c2", at(1, 3.5), force=0.95, dirt=2.7), at(2), 0, 0, 0.32)
    put("choir", W.choir(("c3", "g3", "c4"), at(3, 2.5), vowel="oo", singers=4, attack=0.9, release=0.7, force=0.75), at(0, 0.4), -3, 0, 0.38)
    hits("low", big_drum, 0, "X....... ........ | X....... X....... | X....... X....... | X...X... X.X.X.X.", -1, 0, 0.28, grow=(0.8, 1.0))
    hits("metal", anvil_lo, 1, "........ X....... | ........ X....... | ....X... ....X...", -4, -0.35, 0.30, room="metal")
    hits("mid", army, 2, "x....... x....... | x..x..x. x.xxXXXX", -5, 0, 0.26, grow=(0.65, 1.0))
    put("fx", Y.riser(at(1, 3.2), 200, 6200), at(2, 0.7), -5, 0, 0.18)

    # 4-11 March: Pacific Rim / Gundam heavy stomping ostinato + armored brass + pipa war accents.
    song.mark(4, "march")
    put("low", Y.boom(2.6, 32.7), at(4), -2, 0, 0.14)
    put("cymbal", D.cymbal(0.9, 1.8), at(4), -4, 0, 0.25)
    put("cymbal", D.cymbal(0.8, 1.5), at(8), -5, 0, 0.25)
    add_chug_bars(song, 4, MARCH_ROOTS, "X..x..X. x.x.X.x.", chug_events)
    add_sub_bass(song, 4, MARCH_ROOTS, "X..x..X. ..x.X...", db=0, cutoff=680, snap=1500, dirt=2.7)
    for bar_i in (0, 2, 4, 6):
        put("braam", Y.braam(MARCH_ROOTS[bar_i], at(1, 2.0), force=0.82, dirt=2.5), at(4 + bar_i), -3, 0, 0.30)

    march_line = song.line(MARCH_BRASS, 4, force=0.86)
    put("brass", W.brass(march_line, players=5, edge=1.05, spread=0.55, dark=0.95), 0.0, 0, 0, 0.30)
    put("brass", W.brass([(a, b, c - 12, f * 0.85) + tuple(r) for a, b, c, f, *r in march_line],
                         players=4, edge=0.9, spread=0.45, dark=1.15), 0.0, -1, 0, 0.28)
    for bar_i, root in enumerate(MARCH_ROOTS):
        r = kit.midi(root)
        for s in (0, 3, 6, 8, 10, 12, 14):
            bow_events.append((at(4 + bar_i, s / 4), 0.12, r, 0.95 if s in (0, 8) else 0.72))
        if bar_i >= 4:
            for s in (0, 2, 3, 6, 8, 10, 12, 14):
                p = r + (24 if s in (0, 6, 12) else 31)
                put("pipa", S.pipa(p, 0.26, 0.85 if s % 4 == 0 else 0.65, hold=0.11),
                    at(4 + bar_i, s / 4) + song.human(0.003), -2, 0.34, 0.16)

    hits("low", big_drum, 4, "X.....X. ..x.X... |" * 7 + "X.....X. X.X.XXXX", 0, 0, 0.24)
    hits("low", kick_hit, 4, "X..x..X. ..x.X... |" * 7 + "X..x..X. X.X.X.X.", -2, 0, 0.06)
    hits("mid", snare_hit, 4, "....X.......X... |" * 7 + "....X...X.x.XXXX", -1, 0, 0.22)
    hits("mid", army, 4, "x..x..x. x.xx..x. |" * 7 + "x..x..x. XxxxXXXX", -3, 0, 0.24)
    hits("metal", anvil_hi, 4, "....X.......X... |" * 4 + "....X..o....X..x |" * 4, -3, -0.42, 0.24, room="metal")
    hits("metal", anvil_lo, 4, "........ ..x..... |" * 8, -5, 0.42, 0.24, room="metal")
    hits("metal", lambda f: D.small_gong(f, 490.0), 7, "........ X...X...", -7, 0.3, 0.28)
    hits("metal", lambda f: D.small_gong(f, 490.0), 11, "........ X...X...", -6, 0.3, 0.28)

    # 12-15 Lift: heroic tension surge — choir + horn fanfare climbing into climax.
    song.mark(12, "lift")
    add_chug_bars(song, 12, LIFT_ROOTS[:3], "X.x.X.x. X.x.X.x.", chug_events)
    add_chug_bars(song, 15, ["g1"], "X.x.X.x. X.......", chug_events)
    add_sub_bass(song, 12, LIFT_ROOTS[:3], "X.x.X.x. X.x.X.x.", db=0, cutoff=820, snap=1800, dirt=2.9)
    add_sub_bass(song, 15, ["g1"], "X.x.X.x. X.......", db=0, cutoff=900, snap=1900, dirt=3.0)
    for bar_i, cname in enumerate(("Ab", "Bb", "Cm", "G5")):
        dur = at(1) if bar_i < 3 else at(0, 3.0)
        put("choir", W.choir(CHOIR_VOICINGS[cname], dur, vowel="oh" if bar_i < 2 else "ah",
                             singers=5, attack=0.22, release=0.35, force=0.82 + 0.05 * bar_i),
            at(12 + bar_i), -1, 0, 0.34)
    lift_line = song.line(LIFT_HORN, 12, force=0.90)
    put("brass", W.brass(lift_line, players=5, edge=1.1, spread=0.6, dark=0.9), 0.0, 0, 0, 0.32)
    put("brass", W.brass([(a, b, c - 12, f * 0.8) + tuple(r) for a, b, c, f, *r in lift_line],
                         players=4, edge=0.95, spread=0.5, dark=1.05), 0.0, -2, 0, 0.30)
    for bar_i, root in enumerate(LIFT_ROOTS):
        r = kit.midi(root)
        limit_s = 16 if bar_i < 3 else 12
        for s in range(0, limit_s, 2):
            bow_events.append((at(12 + bar_i, s / 4), 0.11, r + (12 if s % 4 == 2 else 0), 0.8 + 0.05 * bar_i))
    hits("low", big_drum, 12, "X...X... X...X... | X...X... X...X... | X.X.X.X. X.X.X.X. | X.X.X.X. X.......", 0, 0, 0.24, grow=(0.8, 1.0))
    hits("low", kick_hit, 12, "X...X... X...X... | X...X... X...X... | X.x.X.x. X.x.X.x. | X.X.X.X. X.......", -2, 0, 0.06)
    hits("mid", army, 12, "x.x.x.x. x.x.x.x. | x.x.x.x. x.x.x.xx | xxxxxxxx xxxxxxxx | xxxxxxxx XXXX....", -2, 0, 0.24, grow=(0.7, 1.0))
    hits("metal", anvil_hi, 12, "....X... ....X... | ....X... ....X... | ..X...X. ..X...X. | X.X.X.X. X...X...", -3, -0.35, 0.24, room="metal")
    put("cymbal", D.swell(at(1, 2.8)), at(14, 0.2), -3, 0, 0.26)
    put("fx", Y.riser(at(1, 2.8), 260, 8800), at(14, 0.2), -2, 0, 0.18)

    # 16-23 Climax: towering heroic mecha-siege anthem — full brass, soaring choir, chugs, war drums & suona!
    song.mark(16, "climax")
    put("gong", D.great_gong(1.0, 6.5), at(16), 0, 0, 0.26)
    put("gong", D.great_gong(0.85, 5.5), at(20), -4, 0, 0.26)
    put("low", Y.boom(3.0, 32.7), at(16), 1, 0, 0.14)
    put("low", Y.boom(2.6, 32.7), at(20), -1, 0, 0.14)
    add_chug_bars(song, 16, CLIMAX_ROOTS, "X.xxX.xx X.xxX.x.", chug_events)
    add_sub_bass(song, 16, CLIMAX_ROOTS, "X..xX..x X..xX.x.", db=1, cutoff=850, snap=1900, dirt=3.1)
    for bar_i in (0, 2, 4, 6):
        put("braam", Y.braam(CLIMAX_ROOTS[bar_i], at(1, 3.0), force=0.92, dirt=2.8), at(16 + bar_i), -1, 0, 0.30)

    climax_chords = ("Cm", "Ab", "Bb", "G5", "Cm", "Ab", "Fm", "G5")
    for bar_i, cname in enumerate(climax_chords):
        put("choir", W.choir(CHOIR_VOICINGS[cname], at(1) * 0.96, vowel="ah", singers=5, attack=0.14, release=0.35, force=0.95),
            at(16 + bar_i), 1, 0, 0.34)

    anthem = song.line(ANTHEM, 16, force=0.95)
    put("brass", W.brass(anthem, players=6, edge=1.2, spread=0.65, dark=0.88), 0.0, 1, 0, 0.30)
    put("brass", W.brass([(a, b, c - 12, f * 0.9) + tuple(r) for a, b, c, f, *r in anthem],
                         players=5, edge=1.05, spread=0.55, dark=1.0), 0.0, 0, 0, 0.28)
    # Suona joins in the second half (bars 20-23) as the unmistakable Chinese war-mech battle cry!
    suona_half = [n for n in anthem if n[0] >= at(20) - 0.05]
    put("suona", W.suona(suona_half), 0.0, -1, 0.12, 0.30)

    for bar_i, root in enumerate(CLIMAX_ROOTS):
        r = kit.midi(root)
        for s in (0, 2, 3, 4, 6, 8, 10, 11, 12, 14):
            bow_events.append((at(16 + bar_i, s / 4), 0.10, r, 1.0 if s in (0, 8) else 0.72))
            bow_events.append((at(16 + bar_i, s / 4), 0.10, r + 12, 0.75 if s in (0, 8) else 0.5))
        for s in (0, 3, 6, 8, 11, 14):
            put("pipa", S.pipa(r + 24 + (7 if s in (3, 11) else 12), 0.26, 0.85, hold=0.12),
                at(16 + bar_i, s / 4) + song.human(0.003), -2, -0.35, 0.16)

    hits("low", big_drum, 16, "X.....X. X..x..x. |" * 7 + "X..X..X. X.X.XXXX", 1, 0, 0.22)
    hits("low", kick_hit, 16, "X..x..X. X..x..x. |" * 7 + "X..X..X. X.X.X.X.", -1, 0, 0.05)
    hits("mid", snare_hit, 16, "....X.......X..x |" * 7 + "....X...X.x.XXXX", 1, 0, 0.20)
    hits("mid", army, 16, "X.xxX.xx X.xxXxxx |" * 7 + "X..X..X. XxXxXXXX", -1, 0, 0.24)
    hits("metal", anvil_hi, 16, "....X... ....X..x |" * 7 + "X..X..X. X...X...", -2, -0.45, 0.24, room="metal")
    hits("metal", anvil_lo, 16, "X....... ..x..... |" * 7 + "X..X..X. ........", -4, 0.45, 0.24, room="metal")
    for bar in range(16, 24):
        put("cymbal", D.cymbal(1.0 if bar % 4 == 0 else 0.65, 2.0 if bar % 4 == 0 else 1.0),
            at(bar), -1 if bar % 4 == 0 else -7, 0.18 if bar % 2 else -0.18, 0.25)
        if bar % 2:
            put("metal", D.small_gong(0.8, 500.0), at(bar, 2.0), -6, 0.32, 0.26)

    # 24-25 Outro: three seismic mech stomps and a colossal obsidian-and-brass final impact.
    song.mark(24, "outro")
    stomp_pat = "X...X...X.....xx | X..............."
    hits("low", big_drum, 24, stomp_pat, 2, 0, 0.28, spread=0.002)
    hits("low", kick_hit, 24, stomp_pat, 0, 0, 0.08, spread=0.002)
    hits("mid", army, 24, stomp_pat, 0, 0, 0.28, spread=0.002)
    hits("mid", snare_hit, 24, "X...X...X...XXXX | X...............", 1, 0, 0.24, spread=0.002)
    hits("metal", anvil_hi, 24, "X...X...X....... | X...............", -1, -0.35, 0.28, room="metal")
    hits("metal", anvil_lo, 24, "X...X...X....... | X...............", -1, 0.35, 0.28, room="metal")

    for beat, root in ((0.0, "ab1"), (1.0, "bb1"), (2.0, "g1")):
        chug_events.append((at(24, beat), 0.36 * song.beat, power_chord(root), 1.0, False))
        for n in power_chord(root):
            bow_events.append((at(24, beat), 0.24, n, 1.0))
    chug_events.append((at(25), 1.6, power_chord("c2"), 1.0, False))
    for n in power_chord("c2"):
        bow_events.append((at(25), 1.4, n, 1.0))

    put("chug", Y.chug(chug_events, dirt=15.0, tone=3200.0), 0.0, 0, 0, 0.16)
    put("bows", S.bowed(bow_events, players=7, bright=3200, release=0.08), 0.0, 0, 0, 0.22)

    outro_brass = [(at(24, b), 0.25, n, 0.95) for b, n in ((0, "ab4"), (1, "bb4"), (2, "g4"))] + [(at(25), 1.7, "c5", 1.0)]
    put("brass", W.brass(outro_brass, players=6, edge=1.2, spread=0.65), 0.0, 2, 0, 0.34)
    put("brass", W.brass([(a, b, kit.midi(c) - 12, f) for a, b, c, f in outro_brass], players=5, edge=1.1, spread=0.55), 0.0, 1, 0, 0.32)
    put("braam", Y.braam("c2", 2.4, force=1.0, dirt=2.9), at(25), 1, 0, 0.32)
    put("choir", W.choir(CHOIR_VOICINGS["Cm"], 2.0, vowel="ah", singers=5, attack=0.10, release=0.8, force=1.0), at(25), 1, 0, 0.36)
    put("suona", W.suona([(at(25), 1.7, "c5", 0.88, 140)]), 0.0, -2, 0.1, 0.36)
    put("low", Y.boom(3.6, 32.7), at(25), 2, 0, 0.18)
    put("gong", D.great_gong(1.0, 7.0), at(25), 1, 0, 0.28)
    put("cymbal", D.cymbal(1.0, 2.5), at(25), -2, 0, 0.28)
    for note in ("c4", "g4", "c5"):
        put("pipa", S.pipa(note, 1.5, 0.95, hold=1.2), at(25), -1, -0.25, 0.22)

    glue = lambda x: kit.squeeze(x, -15, 2.6, 0.018, 0.14)

    def after(s):
        # Heavy guitars, brass and choir yield briefly under each colossal stomp.
        key = kit.follow(s["low"], 0.002, 0.13)
        dip = 1.0 - 0.42 * np.clip(key / (np.percentile(key, 99) + 1e-9), 0, 1)
        for name in ("chug", "bass", "braam", "brass", "choir"):
            s[name] = s[name] * dip[:, None]
        return s

    song.mix(
        {"low": -20.2, "mid": -21.0, "metal": -24.0, "gong": -25.5, "cymbal": -24.5, "fx": -26.0,
         "bass": -20.5, "braam": -19.5, "chug": -20.0, "bows": -23.0, "brass": -17.5, "choir": -22.0,
         "pipa": -21.0, "suona": -18.0},
        {"low": lambda x: kit.eq(glue(x), "bell", 55, 0.9, 1.0),
         "mid": lambda x: kit.eq(kit.eq(glue(x), "bell", 280, 0.8, -2.5), "highshelf", 6500, 0.7, -4.5),
         "bass": lambda x: kit.eq(x, "high", 34, order=2),
         "braam": lambda x: kit.eq(kit.eq(x, "bell", 320, 0.8, -3.0), "bell", 620, 0.8, 2.0),
         "chug": lambda x: kit.eq(kit.eq(x, "high", 90), "bell", 420, 0.9, -2.5),
         "bows": lambda x: kit.eq(x, "bell", 300, 0.8, -2.0),
         "brass": lambda x: kit.squeeze(kit.eq(x, "bell", 950, 0.8, -1.2), -19, 2.0, 0.015, 0.14),
         "choir": lambda x: kit.eq(x, "high", 180),
         "pipa": lambda x: kit.squeeze(x, -19, 2.0, 0.008, 0.10),
         "suona": lambda x: kit.squeeze(x, -20, 2.0, 0.01, 0.14)},
        after,
        arc=((0, -1.0), (3.8, -0.5), (4, -1.5), (11.8, -0.5), (12, -1.5), (15.6, 0.5),
             (16, 1.5), (23.8, 1.5), (24, 1.8)),
    )
    song.export(
        folder, stems=stems, wide=1.28,
        tone=(("lowshelf", 60, 0.7, -2.2), ("bell", 280, 0.8, -2.0), ("highshelf", 5000, 0.7, 3.0)),
        layers={
            "calm": ["choir", "braam", "gong"],
            "battle": ["low", "mid", "bass", "chug", "bows"],
            "storm": ["metal", "cymbal", "brass", "pipa", "fx"],
            "boss": ["suona", "brass", "choir"],
        },
    )


if __name__ == "__main__":
    main(sys.argv[1], "--stems" in sys.argv)
