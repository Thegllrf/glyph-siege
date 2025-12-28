#!/bin/sh
# Records game/warm/index.programs.json again. Needed after a change of shaders, lights or materials.
# Usage: sh tools/web_record.sh <folder made by tools/web.py> [runs at the same time, default 4]
# Needs Chrome, opens no window, takes ten minutes with 4 on an M4 Pro. A program that is missing in the list costs a stop.
site=${1:?folder made by tools/web.py}
jobs=${2:-4}
cd "$(git rev-parse --show-toplevel)" || exit 2
new=$(mktemp -d)
runs=0
play() { runs=$((runs + 1)); echo "$@" > "$new/$(printf %02d $runs).run"; }
# Whole games as a player sees them, on a phone: which round needs a program first. The phone prepares only those.
seed=400
for mech in 馬 車 炮 象; do seed=$((seed + 1)); play --phone tour=3 mech=$mech seed=$seed relief=0; done
# Chance decides what comes early, so the first rounds again and again.
for mech in 馬 車 炮 象 馬 車 炮 象; do seed=$((seed + 1)); play --phone tour=3 to=3 mech=$mech seed=$seed relief=0; done
for mech in 馬 炮; do
	play --phone tour=3 to=1 aim=1 mech=$mech relief=0
	play --phone tour=3 to=3 still=1 mech=$mech relief=0 # Whoever stands still sees other warnings.
done
play --phone tour=3 mode=zaozi play=4
play mode=zaozi play=6
# The short games, each mech in each of them once.
for mech in 車 馬 炮 象; do
	case $mech in 車|炮) mode=write;; *) mode=train;; esac
	play --phone mode=$mode mech=$mech play=6
	play mode=$([ $mode = write ] && echo train || echo write) mech=$mech play=6
done
# Everything the game can show, for computers.
for tier in 0 1 2; do for from in 1 6 11; do play tour=1 tier=$tier from=$from to=$((from + 4)) aim=$((tier % 2)); done; done
export site
ls "$new"/*.run | xargs -n 1 -P "$jobs" sh -c '
	node tools/web_probe.mjs "$site" --hidden --uncapped --unwarmed --limit=800 --record="${1%.run}.json" $(cat "$1") > "${1%.run}.log" 2>&1
	echo "$(date +%T) $(basename "$1" .run): $(cat "$1"): $(grep "programs, \|EXCEPTION\|time is up" "${1%.run}.log" | tr "\n" " ")"' sh
[ "$(ls "$new"/*.json | wc -l)" -eq "$runs" ] || { echo "a run is missing, see $new"; exit 1; }
node tools/web_probe.mjs --merge "$new/all.json" "$new"/[0-9]*.json | tail -2
cp "$new/all.json" game/warm/index.programs.json
