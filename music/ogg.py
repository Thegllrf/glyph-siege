"""Packs NAME_game_*.wav from the demo scripts as Ogg Vorbis for the game. Blender brings a good encoder (the one inside ffmpeg
from Homebrew is weak):

blender --background --factory-startup --python-exit-code 1 --python music/ogg.py -- WAV_FOLDER game/audio/score/pieces
"""
import json
import pathlib
import struct
import sys
import aud

BITRATE = 160000


def checksum(data):
    value = 0
    for byte in data:
        value ^= byte << 24
        for _ in range(8):
            value = (value << 1 ^ 0x04C11DB7 if value & 0x80000000 else value << 1) & 0xFFFFFFFF
    return value


def cut(path, samples):
    """Ends the file on this sample, as the format provides for: no packet after the one that holds it, and its number on the last page."""
    data, place, blocks, done, last = path.read_bytes(), 0, None, 0, 0
    packet, count = b"", 0
    while place < len(data):
        head, table = data[place:place + 27], data[place + 27:place + 27 + data[place + 26]]
        body = place + 27 + len(table)
        for i, size in enumerate(table):
            packet += data[body:body + size]
            body += size
            if size == 255:
                continue
            if count == 0:
                blocks = 1 << (packet[28] & 15), 1 << (packet[28] >> 4)
            elif count >= 3:
                block = blocks[packet[0] >> 1 & 1] # Two modes, as every libvorbis file has them: short and long.
                done += (last + block) // 4 if last else 0
                last = block
                if done >= samples:
                    page = bytearray(head[:5] + bytes([head[5] | 4]) + struct.pack("<q", samples) + head[14:22] + bytes(4) + bytes([i + 1]) + table[:i + 1])
                    page += data[place + 27 + len(table):body]
                    page[22:26] = struct.pack("<I", checksum(page))
                    path.write_bytes(data[:place] + page)
                    return
            packet, count = b"", count + 1
        granule = struct.unpack("<q", head[6:14])[0]
        # The last page of the encoder may hold less than its blocks.
        assert table[-1] == 255 or granule in (0, done) or head[5] & 4, f"{path}: {granule} is not {done}"
        place = body
    raise ValueError(f"{path} is too short")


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
