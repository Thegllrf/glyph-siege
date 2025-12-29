#!/usr/bin/env python3
"""Builds the game for the browser: a folder that any plain web server can hand out, from any address.

  python3 tools/web.py /path/to/Godot [folder]      default folder: build/web

Needs the web export templates of the same Godot version. Nothing is uploaded.
To try it:  python3 -m http.server 8060 --bind 127.0.0.1 --directory build/web   then http://127.0.0.1:8060

The program and the pack are compressed here and cut into parts, because common hosts refuse files over
25 MB and not all of them compress. The page (game/web/page.html) puts them together again. The parts lie in
a folder named after their content, so a browser never mixes the files of two versions.
"""
import gzip
import hashlib
import html
import json
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

import web_engine
import web_split
import words
from web_slim import slim

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE = "https://renxijituan.com" # Where the page lies. Pictures in link previews need a full address.
BOARD = "https://board.renxijituan.com" # The world board, see server/board. Tests put their own address into the page.
HALL = "https://play.renxijituan.com/" # The owner's hall of games: the way back out of the game leads there.
COUNTER = "https://static.cloudflareinsights.com/beacon.min.js" # Cloudflare Web Analytics.
VISITS = "7cd86314b0b84292a322fbe5cbcfd619" # The number of the site in Cloudflare Web Analytics, the same as in the hall of games. Not a secret: every visitor's browser gets it.
ABOUT = "笔画就是机甲的身体。守住太极核心，浏览器里直接玩，手机电脑都行。"
PART = 20_000_000  # Bytes.
IMPORT_SECONDS = 300


def godot(project: pathlib.Path, *arguments: str) -> None:
    importing = "--import" in arguments
    # After an import the editor sometimes crashes while it quits, or hangs in its own crash report.
    # The next run goes on where the last one ended.
    for attempt in range(3 if importing else 1):
        try:
            done = subprocess.run([sys.argv[1], "--headless", "--path", str(project), *arguments],
                    capture_output=True, text=True, timeout=IMPORT_SECONDS if importing else None)
        except subprocess.TimeoutExpired:
            done = None
            print(f"the import did not end within {IMPORT_SECONDS} s ({attempt + 1} of 3)", flush=True)
            continue
        if done.returncode == 0:
            break
    if done is None:
        sys.exit("the import hangs")
    if done.returncode or ("ERROR" in done.stderr and not importing):
        sys.exit(done.stdout + done.stderr)


def page(manifest: dict) -> str:
    """The page with everything put in, also its words in every language."""
    names = dict(re.findall(r'^const (\w+) := "([^"]*)"', (ROOT / "game/core/names.gd").read_text(encoding="utf-8"), re.M))
    text = (ROOT / "game/web/page.html").read_text(encoding="utf-8")
    listed = re.search(r"^const LIST := \[\n(.*?)^\]", (ROOT / "game/tongue/say.gd").read_text(encoding="utf-8"), re.M | re.S)[1]
    tongues = re.findall(r'\["([^"]+)", "([^"]+)"\]', listed)
    keys = [key for key, places in words.words().items() if any(place.startswith("page.html ") for place in places)]
    # What is not translated yet stays Chinese. tools/words.py says what is missing.
    tables = {code: {key: table[key] for key in keys if key in table} for code, table in ((code, words.read(code)) for code, _ in tongues)}
    scriptless = "".join(f'<br><span lang="{code}">{html.escape(table[key])}</span>' for code, table in tables.items() for key in ["请打开浏览器的 JavaScript。"] if key in table)
    def script(value: object) -> str: # "</script>" in a text would end the script.
        return json.dumps(value, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    if ABOUT not in keys:
        sys.exit("the page does not translate ABOUT")
    for name, value in {"TITLE": f"{names['TITLE']} {names['SUBTITLE']}", "SITE": SITE, "BOARD": BOARD, "HALL": HALL, "COUNTER": COUNTER, "VISITS": VISITS, "ABOUT": ABOUT, "MANIFEST": json.dumps(manifest),
            "SCRIPTLESS": scriptless, "TONGUES": script(tongues), "WORDS": script({code: table for code, table in tables.items() if table})}.items():
        text = text.replace("{{" + name + "}}", value)
    return text


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    folder = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else ROOT / "build/web").resolve()
    if folder.exists() and any(folder.iterdir()) and not (folder / "index.html").exists():
        sys.exit(f"{folder} holds something else")
    shutil.rmtree(folder, ignore_errors=True)  # If something fails below, no older build is left to be taken for the new one.
    with tempfile.TemporaryDirectory() as work:
        raw = pathlib.Path(work, "raw")
        raw.mkdir()
        godot(ROOT / "game", "--import") # So that the copy only imports what it changes.
        small = pathlib.Path(work, "game")
        slim(ROOT / "game", small, godot)
        godot(small, "--export-release", "Web", str(raw / "index.html"))
        script = raw / "index.js"
        script.write_text(web_engine.mend(script.read_text(encoding="utf-8")), encoding="utf-8")
        # The shaders that the page has translated before the game starts.
        shutil.copy(ROOT / "game/warm/programs.js", raw)
        later = web_split.split(raw / "index.pck", web_split.plan(ROOT / "game/packs/packs.gd"))
        contents = {"wasm": (raw / "index.wasm").read_bytes(), "pack": later.pop("first"),
            "warm": (ROOT / "game/warm/index.programs.json").read_bytes()} | later
        packed = {kind: gzip.compress(content, 9, mtime=0) for kind, content in contents.items()}
        scripts = ["index.js", "index.audio.worklet.js", "index.audio.position.worklet.js", "programs.js"]
        mark = hashlib.sha256(b"".join([*packed.values(), *((raw / name).read_bytes() for name in scripts)])).hexdigest()[:10]
        shutil.rmtree(folder, ignore_errors=True)
        data = folder / f"game-{mark}"
        data.mkdir(parents=True)
        manifest = {"folder": data.name, "later": {}}
        for kind, content in packed.items():
            parts = (manifest["later"] if kind in later else manifest)[kind] = []
            label = f"later{list(later).index(kind)}" if kind in later else kind
            for number, start in enumerate(range(0, len(content), PART)):
                # A neutral ending: some servers unpack .gz on their own.
                name = f"{label}-{number}.bin"
                (data / name).write_bytes(content[start:start + PART])
                parts.append([name, (data / name).stat().st_size])
        for name in scripts:
            shutil.copy(raw / name, data / name)
        shutil.copy(raw / "index.icon.png", folder / "icon.png")
    shutil.copy(ROOT / "game/core/title.png", folder / "title.png")
    for name in ("cover.jpg", "share.jpg", "studio.mp4", "studio.webp", "studio-logo.webp"): # The pictures are drawn by store/capsule.gd, sizes page and share. The film is the owner's, the second time as a moving picture for phones.
        shutil.copy(ROOT / "store/web" / name, folder / name)
    (folder / "licences").mkdir()
    shutil.copy(ROOT / "licences/godot.txt", folder / "licences/godot.txt")
    shutil.copy(ROOT / "game/fonts/OFL.txt", folder / "licences/fonts.txt")
    (folder / "index.html").write_text(page(manifest), encoding="utf-8")
    files = sorted((path for path in folder.rglob("*") if path.is_file()), key=lambda path: -path.stat().st_size)
    for path in files:
        print(f"{path.stat().st_size / 1e6:7.2f} MB  {path.relative_to(folder)}")
    print(f"{sum(path.stat().st_size for path in files) / 1e6:7.2f} MB  in {len(files)} files, {folder}")


if __name__ == "__main__":
    main()
