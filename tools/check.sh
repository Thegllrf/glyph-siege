#!/bin/sh
# Runs every test_*.gd and a few whole rounds in parallel, headless.
# Usage: sh tools/check.sh [path to Godot], or set GODOT.
set -u
godot=${1:-${GODOT:-godot}}
command -v "$godot" > /dev/null || { echo "Godot not found: $godot" >&2; exit 2; }
cd "$(git rev-parse --show-toplevel)" || exit 2
# Two tests of one name would write the same log, and one could hide the other.
twins=$(find game -name 'test_*.gd' | sed 's|.*/||' | sort | uniq -d)
test -z "$twins" || { echo "Two tests have the name: $twins" >&2; exit 1; }
logs=$(mktemp -d)
"$godot" --headless --path game --import > "$logs/import.log" 2>&1 || { cat "$logs/import.log"; exit 1; }
run() {
  name=$1; shift
  if "$godot" --headless --fixed-fps 60 --path game "$@" > "$logs/$name.log" 2>&1 && ! grep -Eq 'SCRIPT ERROR|^ERROR:|ObjectDB instances leaked' "$logs/$name.log"; then
    echo "ok    $name"
  else
    echo "FAIL  $name  ($logs/$name.log)"; touch "$logs/failed"
  fi
}
for path in $(cd game && find . -name 'test_*.gd' | sed 's|^\./||' | sort); do
  run "$(basename "$path" .gd)" -s "res://$path" &
done
round() { run "round$1_$2_card$3${4:+_$4}" -s res://checks/play_round.gd -- --duration="$1" --bot="$2" --seed="$3" --pick="$3" ${4:+"--chassis=$4"}; }
round 60 idle 1 &
round 60 kite 1 &
# Standing still must not win the short mode either, as on the Windows runner.
run round60_idle_loses_馬 -s res://checks/play_round.gd -- --duration=60 --bot=idle --seed=2 --pick=2 --chassis=馬 --expect=loss &
for card in 1 2 3; do round 480 guard $card & done
round 480 idle 1 &
# Mechs added after the first playable version.
if grep -q '_select_chassis' game/core/main.gd; then
  for glyph in 馬 炮; do round 480 guard 2 $glyph & round 60 idle 1 $glyph & done
fi
# A siege that goes on in a new process after every break stays the same one.
later() {
  name=later_$1; shift
  if python3 -I tools/play_on.py "$godot" "$@" > "$logs/$name.log" 2>&1; then echo "ok    $name"; else echo "FAIL  $name  ($logs/$name.log)"; touch "$logs/failed"; fi
}
later 馬 --chassis=馬 --seed=2 --rounds=4 &
later 象_wild --chassis=象 --seed=3 --tier=2 --wild --rounds=4 &
wait
grep -h '^bot=' "$logs"/round*.log
test ! -e "$logs/failed"
