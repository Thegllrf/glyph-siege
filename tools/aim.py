#!/usr/bin/env python3
"""Compares automatic aiming with aiming by hand: the same bots play the same seeds of the ten rounds.

  python3 tools/aim.py --godot /path/to/Godot --rounds 24 --jobs 3 [--tier 1] [--aims auto near dense perfect]

The ways to aim are explained in game/aim/play_by_hand.gd. For every mech and way: games won, mean number
of rounds held, median kills, and how the lost games were lost, through the mech or through the core.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import re
from statistics import mean, median
import subprocess
import sys

GAME = Path(__file__).resolve().parent.parent / "game"
PROBLEM = re.compile(r"^FAIL .*|SCRIPT ERROR.*|^ERROR.*", re.M)


def play(godot, bot, mech, aim, tier, seed):
    command = [godot, "--headless", "--fixed-fps", "60", "--path", str(GAME), "-s", "res://aim/play_by_hand.gd", "--",
               f"--aim={aim}", f"--bot={bot}", "--duration=480", f"--chassis={mech}", f"--tier={tier}",
               f"--seed={seed}", f"--pick={(seed - 1) % 3 + 1}"]
    try:
        text = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300).stdout.decode("utf8", "replace")
    except subprocess.TimeoutExpired:
        text = "FAIL no result after 300 s"
    line = re.search(r"^bot=.*", text, re.M)
    return dict(re.findall(r"(\w+)=(\S+)", line[0])) if line else None, PROBLEM.findall(text)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--rounds", type=int, default=24, help="games for every mech and way to aim")
    parser.add_argument("--first", type=int, default=1, help="the first seed")
    parser.add_argument("--jobs", type=int, default=3)
    parser.add_argument("--tier", type=int, default=0)
    parser.add_argument("--bot", default="guard")
    parser.add_argument("--aims", nargs="+", default=["auto", "near", "dense"])
    parser.add_argument("--mechs", nargs="+", default=list("車馬炮象"))
    args = parser.parse_args()
    cases = [(mech, aim) for mech in args.mechs for aim in args.aims]
    seeds = range(args.first, args.first + args.rounds)
    with ThreadPoolExecutor(args.jobs) as pool:
        played = list(pool.map(lambda job: play(args.godot, args.bot, *job[0], args.tier, job[1]),
                               [(case, seed) for case in cases for seed in seeds]))
    bad = 0
    print("mech aim       won     held   kills   mech/core")
    totals = {}
    for i, (mech, aim) in enumerate(cases):
        some = played[i * len(seeds):(i + 1) * len(seeds)]
        games = [game for game, _ in some if game]
        for seed, (game, found) in zip(seeds, some):
            for problem in found or ([] if game else ["no result"]):
                bad += 1
                print(f"  {mech} {aim} seed {seed}: {problem}")
        if not games:
            continue
        won = sum(game["won"] == "true" for game in games)
        lost = [game["lost"] for game in games]
        totals.setdefault(aim, []).extend(game["won"] == "true" for game in games)
        print(f"{mech}  {aim:8} {won:3}/{len(games):<3} {mean(int(g['held']) for g in games):6.1f} "
              f"{median(int(g['kills']) for g in games):7.0f}   {lost.count('mech')}/{lost.count('core')}", flush=True)
    for aim, wins in totals.items():
        print(f"all {aim:8} {sum(wins)}/{len(wins)} = {100 * mean(wins):.0f}%")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
