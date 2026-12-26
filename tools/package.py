#!/usr/bin/env python3
"""Builds the two packages for players, each with the licences beside the game.

  python3 tools/package.py /path/to/Godot [folder]      default folder: build

Needs the export templates of the same Godot version. Nothing is uploaded.
"""
import pathlib
import re
import subprocess
import sys
import tempfile
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
LICENCES = {"licences/godot.txt": ROOT / "licences/godot.txt", "licences/fonts.txt": ROOT / "game/fonts/OFL.txt"}


def godot(*arguments: str) -> None:
    done = subprocess.run([sys.argv[1], "--headless", "--path", str(ROOT / "game"), *arguments], capture_output=True, text=True)
    if done.returncode or ("ERROR" in done.stderr and "--import" not in arguments):
        sys.exit(done.stdout + done.stderr)


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    folder = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else ROOT / "build").resolve()
    folder.mkdir(parents=True, exist_ok=True)
    version = re.search(r'^config/version="(.+)"', (ROOT / "game/project.godot").read_text(encoding="utf-8"), re.M)[1]
    godot("--import")
    with tempfile.TemporaryDirectory() as work:
        godot("--export-release", "Windows Desktop", f"{work}/汉字机甲.exe")
        windows = folder / f"glyph-siege-{version}-windows.zip"
        # Python marks the Chinese file names as UTF-8. The zip tools of macOS do not, and Windows garbles them.
        with zipfile.ZipFile(windows, "w", zipfile.ZIP_DEFLATED) as bundle:
            for file in sorted(pathlib.Path(work).iterdir()):
                bundle.write(file, file.name)
    mac = folder / f"glyph-siege-{version}-mac.zip"
    godot("--export-release", "macOS", str(mac))
    for package in (windows, mac):
        with zipfile.ZipFile(package, "a", zipfile.ZIP_DEFLATED) as bundle:
            for name, file in LICENCES.items():
                bundle.write(file, name)
            assert bundle.testzip() is None
        print(f"{package}  {package.stat().st_size / 1e6:.0f} MB")


if __name__ == "__main__":
    main()
