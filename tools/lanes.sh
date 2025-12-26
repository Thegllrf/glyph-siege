#!/bin/sh
set -eu
case "${1:-}" in
  A) lanes="A1 A2 A3" ;;
  B) lanes="B1 B2 B3" ;;
  C) lanes="C1 C2 C3" ;;
  AB) lanes="A1 A2 A3 B1 B2 B3" ;;
  ABC) lanes="A1 A2 A3 B1 B2 B3 C1 C2 C3" ;;
  *) printf '%s\n' 'Usage: sh tools/lanes.sh A|B|C|AB|ABC' >&2; exit 2 ;;
esac
root=$(git rev-parse --show-toplevel)
cd "$root"
test -f docs/CONTRACT.md && test -f game/project.godot || { echo "Run from the sprint repository." >&2; exit 1; }
base=$(git rev-parse --verify HEAD)
git cat-file -e "$base:docs/CONTRACT.md"
git cat-file -e "$base:game/project.godot"
for id in $lanes; do
  dest="$root-$id"
  if test -e "$dest" || test -L "$dest" || git show-ref --verify --quiet "refs/heads/sprint/$id"; then
    echo "Already present, skipped: $id"
  else
    git worktree add -b "sprint/$id" "$dest" "$base"
    printf '%s\n' "$dest/docs/briefs/$id.md"
  fi
done
