"""Takes the large files that nobody needs at first out of a pack of Godot and puts them into packs of their own.
Used by tools/web.py. What belongs into which pack stands in game/packs/packs.gd.

Scripts preload scenes and sounds, so in the first pack each of these has a stand-in under the same path: an
empty scene, or the shortest sound of the game. packs.gd puts the real content into it when its pack is there.
"""
import json
import pathlib
import re
import struct

ALIGN = 32


def read(path: pathlib.Path) -> tuple[list[int], dict[str, tuple[bytes, bytes, int]]]:
    """The versions in the head, and name -> (content, md5, flags)."""
    data = path.read_bytes()
    kind, *engine, flags = struct.unpack_from("<5I", data, 4)
    if data[:4] != b"GDPC" or kind != 3 or flags != 2:
        raise SystemExit(f"{path}: this kind of pack is new ({kind}, {flags}), see core/io/file_access_pack.cpp")
    base, at = struct.unpack_from("<QQ", data, 24)
    count = struct.unpack_from("<I", data, at)[0]
    at += 4
    files = {}
    for _ in range(count):
        length = struct.unpack_from("<I", data, at)[0]
        name = data[at + 4:at + 4 + length].rstrip(b"\0").decode()
        at += 4 + length
        start, size = struct.unpack_from("<QQ", data, at)
        md5, mark = data[at + 16:at + 32], struct.unpack_from("<I", data, at + 32)[0]
        at += 36
        files[name] = data[base + start:base + start + size], md5, mark
    return engine, files


def write(engine: list[int], files: dict[str, tuple[bytes, bytes, int]]) -> bytes:
    base = 128
    body, listing = bytearray(), bytearray(struct.pack("<I", len(files)))
    for name, (content, md5, mark) in files.items():
        body += bytes(-len(body) % ALIGN)
        path = name.encode()
        path += bytes(-len(path) % 4)
        listing += struct.pack("<I", len(path)) + path + struct.pack("<QQ", len(body), len(content)) + md5 + struct.pack("<I", mark)
        body += content
    body += bytes(-len(body) % ALIGN)
    head = b"GDPC" + struct.pack("<5I", 3, *engine, 2) + struct.pack("<QQ", base, base + len(body))
    return head.ljust(base, b"\0") + bytes(body) + bytes(listing)


def plan(script: pathlib.Path) -> dict[str, list[str]]:
    """LIST of packs.gd: name of a pack -> its files, or the beginnings of their names."""
    found = re.search(r"^const LIST := (\{.*?^\})", script.read_text(encoding="utf-8"), re.M | re.S)
    return json.loads(re.sub(r",(\s*[}\]])", r"\1", found[1]))


def split(pack: pathlib.Path, wanted: dict[str, list[str]]) -> dict[str, bytes]:
    """"first" -> the pack to start with, then the others but "unused"."""
    engine, files = read(pack)

    def imported(source: str) -> list[str]:
        """The files that Godot made of this one."""
        text = files[source + ".import"][0].decode()
        return [path for path in re.findall(r'^path(?:\.\w+)?="res://([^"]+)"', text, re.M) if path in files]

    blank = next(entry for name, entry in files.items() if name.endswith("-blank.scn"))
    silence = min((entry for name, entry in files.items() if name.endswith(".oggvorbisstr")), key=lambda entry: len(entry[0]))
    first, packs = dict(files), {}
    for name, starts in wanted.items():
        packs[name] = {}
        for start in starts:
            sources = [path[:-len(".import")] for path in files if path.startswith(start) and path.endswith(".import")]
            if not sources:
                raise SystemExit(f"packs.gd: there is no {start} for {name}")
            for path in (path for source in sources for path in imported(source)):
                packs[name][path] = first.pop(path)
                if path.endswith(".scn"):
                    first[path] = blank
                elif path.endswith(".oggvorbisstr"):
                    first[path] = silence
    return {"first": write(engine, first)} | {name: write(engine, content) for name, content in packs.items() if name != "unused"}
