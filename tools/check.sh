#!/bin/sh
# Runs every test_*.gd and a few whole rounds in parallel, headless.
# Usage: sh tools/check.sh [path to Godot], or set GODOT.
set -u
godot=${1:-${GODOT:-godot}}
command -v "$godot" > /dev/null || { echo "Godot not found: $godot" >&2; exit 2; }
cd "$(git rev-parse --show-toplevel)" || exit 2
logs=$(mktemp -d)
"$godot" --headless --path game --import > "$logs/import.log" 2>&1 || { cat "$logs/import.log"; exit 1; }
run() {
  name=$1; shift
  if "$godot" --headless --fixed-fps 60 --path game "$@" > "$logs/$name.log" 2>&1 && ! grep -q 'SCRIPT ERROR' "$logs/$name.log"; then
    echo "ok    $name"
  else
    echo "FAIL  $name  ($logs/$name.log)"; touch "$logs/failed"
  fi
}
for path in $(cd game && find . -name 'test_*.gd' | sed 's|^\./||' | sort); do
  run "$(basename "$path" .gd)" -s "res://$path" &
done
round() { run "round$1_$2_card$3" -s res://checks/play_round.gd -- --duration="$1" --bot="$2" --seed="$3" --pick="$3"; }
round 60 idle 1 &
round 60 kite 1 &
for card in 1 2 3; do round 180 kite $card & done
wait
grep -h '^bot=' "$logs"/round*.log
test ! -e "$logs/failed"
