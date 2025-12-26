#!/usr/bin/env python3
"""Shows what a change to weapons or waves does to the balance: bots play whole rounds headless.

  python3 tools/balance.py                         this checkout, with uncommitted changes
  python3 tools/balance.py --against origin/main   the same seeds there too, as "before -> now"

Every mech on the title menu plays four cases: idle (stands still) and human (reacts late, steers
roughly) for 60 s, human and kite (dodges well) for 180 s with upgrade cards 1 to 3 in turn.
  wins     rounds survived / rounds that finished
  end      median second at which the round ended, the full time if most were won
  hits     median hits taken
  evolved  median second of the evolution, over the rounds that got that far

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
from statistics import median
import subprocess
import sys
import tempfile
import unicodedata

CASES = [("idle", 60), ("human", 60), ("human", 180), ("kite", 180)]
BOT = "checks/play_round.gd"
TIMEOUT = 60  # A round takes about a second.
RESULT = re.compile(r"^bot=.* won=(\w+) end=([\d.]+)s .*hits=(\d+) .* at (-?[\d.]+)s", re.M)
PROBLEM = re.compile(r"^FAIL .*|SCRIPT ERROR.*", re.M)


def run(*command):
    done = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    text = done.stdout.decode("utf8", "replace").strip()
    if done.returncode:
        sys.exit(f"{text}\nFailed: {' '.join(command)}")
    return text


def mechs(game):
    menu = game / "core/menu.gd"
    text = menu.read_text(encoding="utf8")
    found = re.search(r"^const GLYPHS\b[^=]*=\s*\[(.*?)\]", text, re.M | re.S)
    if not found:
        sys.exit(f"No mech list (const GLYPHS) in {menu}")
    return re.findall(r'"(.+?)"', found[1])


def play(godot, game, mech, bot, seconds, seed):
    """Plays one round. Returns (won, end, hits, evolved) or None, and its problems."""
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
    found = RESULT.search(text)
    problems = list(dict.fromkeys(PROBLEM.findall(text)))
    if not problems and (code or not found):
        problems = [f"exit code {code}" + ("" if found else ", no result")]
    if not found:
        return None, problems
    return (found[1] == "true", float(found[2]), int(found[3]), float(found[4])), problems


def summary(rounds):
    if not rounds:
        return ["-"] * 4
    won, end, hits, evolved = zip(*rounds)
    evolved = [second for second in evolved if second >= 0]
    return [f"{sum(won)}/{len(won)}", f"{median(end):.1f}", f"{median(hits):g}",
            f"{median(evolved):.1f}" if evolved else "-"]


def print_table(results, sides, names, rounds):
    sizes = {"wins": 2 * len(str(rounds)) + 1, "end": 5, "hits": 4, "evolved": 4}
    full = [max(len(head), (size + 4) * len(sides) - 4) + 3 for head, size in sizes.items()]
    print(" " * 14 + "".join(head.rjust(size) for head, size in zip(sizes, full)))
    for name in names:
        # Chinese characters take two columns.
        wide = sum(unicodedata.east_asian_width(char) in "WF" for char in name)
        for bot, seconds in CASES:
            cells = zip(*(summary(results.get((side, name, bot, seconds))) for side in sides))
            joined = (" -> ".join(cell.rjust(size) for cell in pair)
                      for pair, size in zip(cells, sizes.values()))
            print(f"{name} {bot} {seconds}".ljust(14 - wide)
                  + "".join(cell.rjust(size) for cell, size in zip(joined, full)))


def measure(godot, games, rounds, jobs):
    """Plays all rounds, prints the table and returns whether every round was sound."""
    offered = {side: mechs(game) for side, game in games.items()}
    if len({(game / BOT).read_bytes() for game in games.values()}) > 1:
        print(f"Note: {BOT} differs too, so the bots may not play the same way.")
    for game in games.values():
        run(godot, "--headless", "--path", str(game), "--import")
    todo = [(side, mech, bot, seconds, seed) for side in games for mech in offered[side]
            for bot, seconds in CASES for seed in range(1, rounds + 1)]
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
    print_table(results, list(games), list(dict.fromkeys(sum(offered.values(), []))), rounds)
    print("\nProblems:" if problems else "\nNo crashes or errors.")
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
    try:
        sys.exit(0 if main() else 1)
    except KeyboardInterrupt:
        sys.exit(130)
    except OSError as exc:
        sys.exit(str(exc))
