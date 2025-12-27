#!/bin/sh
# build.sh <output folder> [車 尸 死] [draft]
cd "$(dirname "$0")" && /Applications/Blender.app/Contents/MacOS/Blender -t 4 --background --factory-startup --disable-autoexec --python-exit-code 1 --python machines.py -- "$@" 2>&1 | grep -E "GLB|Error|error|line|Too many"
