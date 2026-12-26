"""A copy of the project that is small to download, for tools/web.py. The project itself stays as it is."""
import pathlib
import re
import shutil

MODELS = ["glyph/models/chariot", "glyph/models/horse", "glyph/models/cannon", "glyph/models/elephant", "growth/gear"]
# Not part of the game that is played.
UNUSED = ["showcase", "bench", "checks", "growth/gear_Obsidian_*"]
SETTINGS = {
    "import_script/path": '"res://web/slim.gd"',
    "gltf/embedded_image_handling": "3",  # As they are. The script makes them small.
    "meshes/generate_lods": "false",
    "meshes/create_shadow_meshes": "false",
}


def change(path: pathlib.Path, settings: dict[str, str]) -> None:
    text = path.read_text(encoding="utf-8")
    for key, value in settings.items():
        text, count = re.subn(rf"^{re.escape(key)}=.*$", lambda _: f"{key}={value}", text, flags=re.M)
        if count != 1:
            raise SystemExit(f"{path}: {key} found {count} times")
    path.write_text(text, encoding="utf-8")


def slim(source: pathlib.Path, copy: pathlib.Path, godot) -> None:
    """Copies `source` to `copy`, shrinks it there and imports it. `godot(project, *arguments)` runs the editor."""
    shutil.copytree(source, copy, ignore=shutil.ignore_patterns("test_*", "preview_*", "tests"))
    for pattern in UNUSED:
        for path in copy.glob(pattern):
            shutil.rmtree(path) if path.is_dir() else path.unlink()
    for name in MODELS:
        change(copy / f"{name}.glb.import", SETTINGS)
    godot(copy, "--import")
