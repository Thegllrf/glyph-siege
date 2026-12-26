"""Smaller sounds for the browser: packs every sound of the game again at 64 kbit/s into music/web, where
tools/web_slim.py takes them. Run it again when a sound changes; the build stops until then.

blender --background --factory-startup --python-exit-code 1 --python music/web_ogg.py
"""
import hashlib
import json
import pathlib
import re
import shutil
import sys
import aud

HERE = pathlib.Path(__file__).resolve().parent
sys.path.append(str(HERE))
from oggfile import cut, samples

BITRATE = 64000
source, target = HERE.parent / "game/audio", HERE / "web"
shutil.rmtree(target, ignore_errors=True)
pieces = (source / "score/pieces.gd").read_text(encoding="utf-8")
loops = {f"score/pieces/{piece}/{part}.ogg" for piece, parts in re.findall(r'^\t"(\w)": .*?"loops": \[(.*?)\]', pieces, re.M) for part in re.findall(r"\w+", parts)}
assert len(loops) == 9, loops
sheet, before, after = {}, 0, 0
for path in sorted(source.rglob("*.ogg")):
    name = path.relative_to(source).as_posix()
    out = target / name
    out.parent.mkdir(parents=True, exist_ok=True)
    aud.Sound.file(str(path)).write(str(out), 44100, 2, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, BITRATE)
    if name in loops:
        cut(out, samples(path))
    if out.stat().st_size >= path.stat().st_size:
        shutil.copy(path, out)
    sheet[name] = hashlib.sha256(path.read_bytes()).hexdigest()
    before += path.stat().st_size
    after += out.stat().st_size
(target / "sources.json").write_text(json.dumps(sheet, indent=0) + "\n")
print(f"{len(sheet)} sounds, {before / 1e6:.2f} MB become {after / 1e6:.2f} MB")
