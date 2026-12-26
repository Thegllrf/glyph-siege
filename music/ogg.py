"""Packs NAME_game_*.wav from the demo scripts as Ogg Vorbis for the game. Blender brings a good encoder (the one inside ffmpeg
from Homebrew is weak):

blender --background --factory-startup --python-exit-code 1 --python music/ogg.py -- WAV_FOLDER game/audio/score/pieces
"""
import json
import pathlib
import sys
import aud

sys.path.append(str(pathlib.Path(__file__).parent))
from oggfile import cut

BITRATE = 160000

source, target = map(pathlib.Path, sys.argv[sys.argv.index("--") + 1:])
total = 0
for sheet in sorted(source.glob("?_game.json")):
    name = sheet.name[0]
    folder = target / name.lower()
    folder.mkdir(parents=True, exist_ok=True)
    note = json.loads(sheet.read_text())
    for part in note["loops"] + list(note["takes"]):
        out = folder / f"{part}.ogg"
        aud.Sound.file(str(source / f"{name}_game_{part}.wav")).write(str(out), 44100, 2, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, BITRATE)
        if part in note["loops"]:
            cut(out, note["samples"])
        total += out.stat().st_size
print(f"{total / 1e6:.1f} MB")
