#!/bin/sh
# Models, import. all.sh [車 尸 死] [draft]
cd "$(dirname "$0")" && ./build.sh $PWD/out "$@" | cut -c1-110 && cp out/*.glb ../../game/art2/ && cd ../.. && ../../godot-slots.sh --headless --path game --import 2>&1 | grep -E "SCRIPT|rror:" | head
