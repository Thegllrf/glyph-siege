#!/bin/sh
# strips.sh <folder>: puts the frames of preview_fx.gd into one picture for each scene and camera.
# Needs ffmpeg.
cd "$1" || exit 1
mkdir -p strips
for first in *-00.png; do
  tag=${first%-00.png}
  crop="crop=1100:620:380:240"
  case "$tag" in *crowd*|*rush*|*hail*) crop="null";; *deaths*) crop="crop=1400:700:100:120";; *high) crop="crop=900:520:460:120";; esac
  ffmpeg -v error -y -i "$tag-%02d.png" -vf "$crop,scale=560:-2,tile=4x4:padding=4" -frames:v 1 "strips/$tag.png"
done
ls strips
