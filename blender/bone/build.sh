#!/bin/sh
# build.sh <script.py> [characters] [draft]: writes blender/bone/out/*.glb
cd "$(dirname "$0")" && mkdir -p out && script=$1 && shift && /Applications/Blender.app/Contents/MacOS/Blender -t 4 --background --factory-startup --disable-autoexec --python-exit-code 1 --python "$script" -- "$PWD/out" "$@" 2>&1 | grep -E "GLB|Error|error|line|Too many"
