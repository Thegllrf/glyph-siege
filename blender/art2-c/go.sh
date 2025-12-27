#!/bin/sh
# go.sh <shots...>: pictures of what lies in out/
cd "$(dirname "$0")/../.."
S=/private/tmp/claude-501/s/354223807879/scratchpad/art2/c
$S/window.sh --path $PWD/game --resolution 1920x1080 -s $PWD/blender/art2-c/stage.gd -- $S/wip "$@" 2>&1 | grep -E "ERR|rror" | sort | uniq -c | head
