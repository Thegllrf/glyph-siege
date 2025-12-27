#!/bin/sh
# all.sh <script.py> [characters]: builds, copies the models of this script into the game and imports them.
cd "$(dirname "$0")" && touch out/.mark 2>/dev/null; ./build.sh "$@" | cut -c1-110 && find out -name '*.glb' -newer out/.mark -exec cp {} ../../game/bone/ \; && cd ../.. && ../../godot-slots.sh --headless --path game --import 2>&1 | grep -E "SCRIPT|rror:" | head
