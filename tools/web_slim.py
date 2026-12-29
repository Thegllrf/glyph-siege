"""A copy of the project that is small to download, for tools/web.py. The project itself stays as it is.
Needs `pip install fonttools`."""
import hashlib
import json
import pathlib
import re
import shutil

from fontTools import subset
from fontTools.ttLib import TTFont

MODELS = ["bone/chariot", "bone/horse", "bone/cannon", "bone/elephant", "bone/gear"]
# Not part of the game that is played.
UNUSED = ["showcase", "bench", "checks"]
BARE = {"meshes/generate_lods": "false", "meshes/create_shadow_meshes": "false"}
PICTURES = {"import_script/path": '"res://web/slim.gd"', "gltf/embedded_image_handling": "3"}  # As they are. The script makes them small.
SOUNDS = pathlib.Path(__file__).resolve().parent.parent / "music/web"
FONTS = ["fonts/sans.ttf", "fonts/serif.otf"] # Those of Japanese and Korean hold nothing but the characters of their words already.
TEXTS = {".gd", ".tscn", ".tres", ".json", ".godot", ".cfg", ".txt"}


def change(path: pathlib.Path, settings: dict[str, str]) -> None:
    text = path.read_text(encoding="utf-8")
    for key, value in settings.items():
        text, count = re.subn(rf"^{re.escape(key)}=.*$", lambda _: f"{key}={value}", text, flags=re.M)
        if count != 1:
            raise SystemExit(f"{path}: {key} found {count} times")
    path.write_text(text, encoding="utf-8")


def characters(folder: pathlib.Path) -> set[str]:
    """Whatever the game can write: all characters of its files (tongue/*.json for the other languages), Latin letters with accents (names in the licences) and punctuation."""
    kept = {chr(c) for c in [*range(0x20, 0x7F), *range(0xA0, 0x180), *range(0x2010, 0x2028), *range(0x2190, 0x219A),
                             *range(0x2460, 0x2474), *range(0x25A0, 0x2600), *range(0x3000, 0x3020), *range(0xFF01, 0xFF5F)]}
    for path in folder.rglob("*"):
        if path.suffix in TEXTS and ".godot" not in path.parts:
            kept.update(path.read_text(encoding="utf-8"))
    return kept


def shorten(path: pathlib.Path, kept: set[str]) -> None:
    font = TTFont(path)
    before = {chr(c) for c in font.getBestCmap()}
    tool = subset.Subsetter(subset.Options(layout_features=["kern", "liga", "ccmp"], name_IDs=["*"], notdef_outline=True, hinting=True))
    tool.populate(unicodes=map(ord, kept))
    tool.subset(font)
    font.save(path)
    # Read again from the file: a character that the desktop version can write must not become an empty box here.
    lost = (kept & before) - {chr(c) for c in TTFont(path).getBestCmap()}
    if lost:
        raise SystemExit(f"{path.name}: missing {''.join(sorted(lost))}")


def quieten(folder: pathlib.Path) -> None:
    """Puts the smaller sounds in the place of those in `folder`."""
    known = json.loads((SOUNDS / "sources.json").read_text())
    for path in folder.rglob("*.ogg"):
        name = path.relative_to(folder).as_posix()
        if known.get(name) != hashlib.sha256(path.read_bytes()).hexdigest():
            raise SystemExit(f"{name} is new or changed: run music/web_ogg.py")
        shutil.copy(SOUNDS / name, path)


def slim(source: pathlib.Path, copy: pathlib.Path, godot) -> None:
    """Copies `source` to `copy`, shrinks it there and imports it. `godot(project, *arguments)` runs the editor."""
    shutil.copytree(source, copy, ignore=shutil.ignore_patterns("test_*", "preview_*", "tests", "xx.json*"))
    for pattern in UNUSED:
        for path in copy.glob(pattern):
            shutil.rmtree(path) if path.is_dir() else path.unlink()
    for name in MODELS:
        change(copy / f"{name}.glb.import", BARE | PICTURES)
    for name in ["specials/rare", "bone/guests"]:
        change(copy / f"{name}.glb.import", BARE)
    quieten(copy / "audio")
    kept = characters(copy)
    for name in FONTS:
        shorten(copy / name, kept)
    godot(copy, "--import")
    # A crash in the middle must not end in a build without a model or a sound.
    for path in copy.rglob("*.import"):
        if ".godot" in path.parts:
            continue
        for made in re.findall(r'"res://([^"]+)"', "".join(re.findall(r"^dest_files=.*$", path.read_text(encoding="utf-8"), re.M))):
            if not (copy / made).is_file() or (copy / made).stat().st_size == 0:
                raise SystemExit(f"{path.name}: not imported")
