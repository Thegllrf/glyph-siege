#!/usr/bin/env python3
"""Shows what a change to weapons or waves does to the balance: bots play whole rounds headless.

  python3 tools/balance.py                         this checkout, with uncommitted changes
  python3 tools/balance.py --against origin/main   the same seeds there too, as "before -> now"

Every mech on the title menu plays four cases: idle (stands still) and human (reacts late, steers
roughly) for 60 s, human and kite (dodges well) for the 480 s siege with level cards 1 to 3 in turn.
In the shop between the rounds every bot sells its tokens and buys what helps most.
  wins     rounds survived / rounds that finished
  end      median second at which the round ended, the full time if most were won
  hits     median hits taken
  evolved  median second of the evolution, over the rounds that got that far
A guard bot that defends the core plays the siege too, and:
  held     mean number of siege rounds survived, 0 to 10
  core     median health the core had left
  lost     lost through the mech / through the core

How to read it:
- Few rounds mislead. Here 8 rounds could not tell 1/8 from 10/16. With 24 a win rate is good to
  about 20 points either way, with 96 to about 10. Look at end and hits too.
- Bot win rates are not human difficulty. Compare revisions, do not aim for a number. Only idle
  has a meaning of its own: standing still should not win.
- The seeds are always 1 to N. If you tried several values and kept the best, confirm it with a
  larger --rounds, because the best of several looks good partly by luck.

Winning or losing never fails the run. Rounds that crash, print FAIL or SCRIPT ERROR are listed
and make the exit code 1.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import re
import shutil
import signal
from statistics import mean, median
import subprocess
import sys
import tempfile
import unicodedata

SIEGE = 480
CASES = [("idle", 60), ("human", 60), ("human", SIEGE), ("kite", SIEGE)]
BOT = "checks/play_round.gd"
TIMEOUT = 180  # A quick game takes about a second, a whole siege about ten.
PROBLEM = re.compile(r"^FAIL .*|SCRIPT ERROR.*", re.M)


def run(*command):
    done = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    text = done.stdout.decode("utf8", "replace").strip()
    if done.returncode:
        sys.exit(f"{text}\nFailed: {' '.join(command)}")
    return text


def mechs(game):
    text = (game / "core/menu.gd").read_text(encoding="utf8")
    found = re.search(r"^const GLYPHS\b[^=]*=\s*\[(.*?)\]", text, re.M | re.S)
    if not found:
        sys.exit(f"No mech list (const GLYPHS) in {game}/core/menu.gd")
    return re.findall(r'"(.+?)"', found[1])


def cases(game):
    # An older bot takes a name it does not know for kite, so ask for guard only where it exists.
    guard = re.search(r"\bguard\b", (game / BOT).read_text(encoding="utf8"))
    return CASES + [("guard", SIEGE)] if guard else CASES


def play(godot, game, mech, bot, seconds, seed):
    """Plays one round. Returns the fields of its result line, or None, and its problems."""
    command = [godot, "--headless", "--fixed-fps", "60", "--path", str(game), "-s", "res://" + BOT,
               "--", f"--bot={bot}", f"--duration={seconds}", f"--chassis={mech}",
               f"--seed={seed}", f"--pick={(seed - 1) % 3 + 1}"]
    try:
        done = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              timeout=TIMEOUT)
        output, code = done.stdout, done.returncode
    except subprocess.TimeoutExpired as late:
        output, code = (late.stdout or b"") + b"\nFAIL stopped after %d s" % TIMEOUT, 1
    text = output.decode("utf8", "replace")
    line = re.search(r"^bot=.*", text, re.M)
    # "evolved=1 at 2.7s" is the only field without its own "=".
    fields = dict(re.findall(r"(\w+)=(\S+)", line[0].replace(" at ", " at="))) if line else {}
    finished = "won" in fields and not fields.get("end", "-").startswith("-")
    problems = list(dict.fromkeys(PROBLEM.findall(text)))
    if not problems and (code or not finished):
        problems = [f"exit code {code}" + ("" if finished else ", no result")]
    return fields if finished else None, problems


def middle(values, average=median):
    numbers = [float(value.rstrip("s")) for value in values if not value.startswith("-")]
    return f"{average(numbers):.1f}" if numbers else "-"


# Heading: the field it reads, and how the values of all rounds become one cell.
COLUMNS = {
    "wins": ("won", lambda values: f"{values.count('true')}/{len(values)}"),
    "end": ("end", middle),
    "hits": ("hits", middle),
    "evolved": ("at", middle),
    "held": ("held", lambda values: middle(values, mean)),
    "core": ("core", middle),
    "lost": ("lost", lambda values: f"{values.count('mech')}/{values.count('core')}"),
}


def print_table(results, sides, rows):
    columns = []
    for heading, (field, show) in COLUMNS.items():
        values = [[[each[field] for each in results.get((side, *row), []) if field in each]
                   for side in sides] for row in rows]
        if not any(map(any, values)):
            continue  # Only the siege has the last three.
        cells = [[show(some) if some else "-" for some in pair] for pair in values]
        size = max(len(cell) for pair in cells for cell in pair)
        texts = [heading] + [" -> ".join(cell.rjust(size) for cell in pair) for pair in cells]
        columns.append([text.rjust(max(map(len, texts)) + 3) for text in texts])
    labels = [""] + [f"{mech} {bot} {seconds}" for mech, bot, seconds in rows]
    for label, *texts in zip(labels, *columns):
        # Chinese characters take two columns.
        wide = sum(unicodedata.east_asian_width(char) in "WF" for char in label)
        print(label.ljust(14 - wide) + "".join(texts))


def measure(godot, games, rounds, jobs):
    """Plays all rounds, prints the table and returns whether every round was sound."""
    offered = {side: mechs(game) for side, game in games.items()}
    if len({(game / BOT).read_bytes() for game in games.values()}) > 1:
        print(f"Note: {BOT} differs too, so the bots may not play the same way.")
    for game in games.values():
        run(godot, "--headless", "--path", str(game), "--import")
    todo = [(side, mech, bot, seconds, seed) for side in games for mech in offered[side]
            for bot, seconds in cases(games[side]) for seed in range(1, rounds + 1)]
    print(f"{len(todo)} rounds, {jobs} at a time\n", flush=True)
    results, problems = {}, {}
    pool = ThreadPoolExecutor(jobs)
    try:
        played = pool.map(lambda job: play(godot, games[job[0]], *job[1:]), todo)
        for (*case, seed), (result, found) in zip(todo, played):
            if result:
                results.setdefault(tuple(case), []).append(result)
            for problem in found:
                problems.setdefault((*case, problem), []).append(str(seed))
    finally:
        pool.shutdown(cancel_futures=True)
    names = sum(offered.values(), [])
    rows = sorted(dict.fromkeys(job[1:4] for job in todo), key=lambda row: names.index(row[0]))
    print_table(results, list(games), rows)
    print("\nProblems:" if problems else "\nNo FAIL, SCRIPT ERROR or crash.")
    for (side, mech, bot, seconds, problem), seeds in problems.items():
        print(f"  {side}: {mech} {bot} {seconds}, seed {' '.join(seeds)}: {problem}")
    return not problems


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"),
                        help="path to Godot (default: $GODOT, then godot)")
    parser.add_argument("--rounds", type=int, default=24, help="rounds per mech and case (24)")
    parser.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 4) * 3 // 4),
                        help="rounds at a time (three quarters of the cores)")
    parser.add_argument("--against", metavar="REF", help="git revision to compare with")
    args = parser.parse_args()
    if not shutil.which(args.godot):
        parser.error(f"Godot not found: {args.godot}")
    godot = os.path.abspath(shutil.which(args.godot))
    os.chdir(run("git", "rev-parse", "--show-toplevel"))
    games = {"now": Path("game")}
    with tempfile.TemporaryDirectory(prefix="balance-") as folder:
        if args.against:
            print("before:", run("git", "log", "-1", "--format=%h %s", args.against))
            run("git", "archive", "-o", folder + "/old.tar", args.against, "game")
            run("tar", "-xf", folder + "/old.tar", "-C", folder)
            games = {"before": Path(folder, "game"), **games}
        changed = run("git", "status", "--porcelain", "--", "game")
        print("now:   ", run("git", "log", "-1", "--format=%h %s")
              + (" + uncommitted changes" if changed else ""))
        return measure(godot, games, max(1, args.rounds), max(1, args.jobs))


if __name__ == "__main__":
    for stop in (signal.SIGINT, signal.SIGTERM):
        signal.signal(stop, lambda *_: sys.exit(130))  # Still removes the temporary folder.
    try:
        sys.exit(0 if main() else 1)
    except OSError as exc:
        sys.exit(str(exc))
