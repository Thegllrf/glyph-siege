#!/bin/sh
# Records game/warm/index.programs.json again. Needed after a change of shaders, lights or materials, takes about an hour.
# Usage: sh tools/web_record.sh <folder made by tools/web.py>, needs Chrome. A program that is missing in the list costs a stop.
site=${1:?folder made by tools/web.py}
cd "$(git rev-parse --show-toplevel)" || exit 2
new=$(mktemp -d)/programs.json
play() { node tools/web_probe.mjs "$site" --hidden --uncapped --unwarmed --limit=800 --record="$new" "$@" | grep 'plain play\|programs,\|EXCEPTION\|time is up'; }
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
# Everything the game can show, for computers.
for tier in 0 1 2; do for from in 1 6 11; do play tour=1 tier=$tier from=$from to=$((from + 4)) aim=$((tier % 2)); done; done
cp "$new" game/warm/index.programs.json
