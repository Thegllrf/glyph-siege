"""Packs what effects.py wrote as Ogg Vorbis for the game, with the table of takes and volumes next to it:

blender --background --factory-startup --python-exit-code 1 --python music/effects_ogg.py -- WAV_FOLDER game/audio/effects
"""
import json
import pathlib
import sys
import aud

BITRATE = 128000

source, target = map(pathlib.Path, sys.argv[sys.argv.index("--") + 1:])
target.mkdir(parents=True, exist_ok=True)
sheet = json.loads((source / "effects.json").read_text())
total = 0
for name, note in sheet.items():
    for take in range(1, note["takes"] + 1):
        out = target / f"{name}_{take}.ogg"
        aud.Sound.file(str(source / f"{name}_{take}.wav")).write(str(out), 44100, 2, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, BITRATE)
        total += out.stat().st_size
rows = "".join(f'\t"{name}": [{note["takes"]}, {note["db"]}],\n' for name, note in sorted(sheet.items()))
(target / "table.gd").write_text(f"""extends RefCounted
## Written by music/effects_ogg.py: sound -> number of takes, volume in dB.

const SOUNDS := {{
{rows}}}
""")
print(f"{total / 1e6:.2f} MB in {sum(note['takes'] for note in sheet.values())} files")
