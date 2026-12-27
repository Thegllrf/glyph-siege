#!/bin/sh
# all.sh <script.py> [characters]: builds, copies the models of this script into the game and imports them.
cd "$(dirname "$0")" && mkdir -p out && touch out/.mark && ./build.sh "$@" | cut -c1-110
for model in $(find out -name '*.glb' -newer out/.mark); do
	name=$(basename "$model" .glb)
	cp "$model" ../../game/bone/
	# The crowd: no levels of detail of the engine, or the order of the triangles is lost.
	case $name in foe_*) test -f "../../game/bone/$name.glb.import" || sed -e '/^uid=/d; /^path=/d; /^dest_files=/d' -e "s|res://bone/foe_corpse.glb|res://bone/$name.glb|" ../../game/bone/foe_corpse.glb.import > "../../game/bone/$name.glb.import" ;; esac
done
cd ../.. && "${GODOT:-/Applications/Godot-4.5.2.app/Contents/MacOS/Godot}" --headless --path game --import 2>&1 | grep -E "SCRIPT|rror:" | head
