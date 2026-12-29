#!/usr/bin/env python3
"""Rebuilds the two Chinese fonts of the game: game/fonts/sans.ttf and game/fonts/serif.otf.

  python3 tools/fonts.py [folder for the downloads]
  python3 tools/fonts.py own [folder]     only sans_ja.ttf and sans_ko.ttf, after a change in game/tongue

The two for Japanese and Korean hold just the characters of game/tongue/ja.json and ko.json, in the shapes used there.

Needed when game/fonts/test_fonts.gd names a character that is missing. Needs `pip install fonttools`
and, unless the folder already holds the two archives, 350 MB from the official releases of
https://github.com/notofonts/noto-cjk (SIL Open Font License 1.1).

What is kept: every character in the files of the game, all of GB 2312 (6763 characters), the common
traditional characters (Big5, level 1) and punctuation. What is changed: the weight of the Sans is
fixed at 600, the height of a line is that of the Mac fonts the game was drawn with, and the fonts
get names of their own, because the licence reserves the name "Source" for the originals.
"""
import json
import pathlib
import sys
import tempfile
import urllib.request
import zipfile

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

GAME = pathlib.Path(__file__).resolve().parent.parent / "game"
RELEASES = "https://github.com/notofonts/noto-cjk/releases/download/"
FONTS = [  # Release, archive, file in it, version, our file, our name
    ("Sans2.004", "02_NotoSansCJK-TTF-VF.zip", "Variable/TTF/Subset/NotoSansSC-VF.ttf", "2.004", "sans.ttf", "Glyph Siege Sans"),
    ("Serif2.003", "14_NotoSerifSC.zip", "SubsetOTF/SC/NotoSerifSC-SemiBold.otf", "2.003", "serif.otf", "Glyph Siege Serif"),
]
OWN = [  # Language, file in the first archive, our file, our name, what the page with all languages writes
    ("ja", "Variable/TTF/Subset/NotoSansJP-VF.ttf", "sans_ja.ttf", "Glyph Siege Sans JA", "日本語"),
    ("ko", "Variable/TTF/Subset/NotoSansKR-VF.ttf", "sans_ko.ttf", "Glyph Siege Sans KO", "한국어"),
]
NOTICE = """The fonts in this folder are changed versions of fonts by Adobe and Google, from
https://github.com/notofonts/noto-cjk/releases (reduced to fewer characters, renamed, other line height):

Glyph Siege Sans (sans.ttf), from Noto Sans SC 2.004
  (c) 2014-2021 Adobe (http://www.adobe.com/), with Reserved Font Name 'Source'.
Glyph Siege Sans JA (sans_ja.ttf), Glyph Siege Sans KO (sans_ko.ttf), from Noto Sans JP and Noto Sans KR 2.004
  (c) 2014-2021 Adobe (http://www.adobe.com/), with Reserved Font Name 'Source'.
Glyph Siege Serif (serif.otf), from Noto Serif SC 2.003
  (c) 2017-2024 Adobe (http://www.adobe.com/).

"""
TEXTS = {".gd", ".tscn", ".tres", ".json", ".godot", ".cfg"}


def characters() -> set[str]:
    kept = {chr(c) for c in [*range(0x20, 0x7F), *range(0xA0, 0x180), *range(0x2010, 0x2028), *range(0x2190, 0x219A),
                             *range(0x2460, 0x2474), *range(0x25A0, 0x2600), *range(0x3000, 0x3020), *range(0xFF01, 0xFF5F)]}
    for codec, rows in (("gb2312", range(0xB0, 0xF8)), ("big5", range(0xA4, 0xC7))):
        for row in rows:
            for cell in range(0x40, 0xFF):
                kept.update(bytes([row, cell]).decode(codec, "ignore"))
    for path in GAME.rglob("*"):
        if path.suffix in TEXTS and ".godot" not in path.parts and path.name != "xx.json":
            kept.update(path.read_text(encoding="utf-8"))
    return kept


def narrow_quotes(font: TTFont) -> None:
    """‘ ’ “ ” are as wide as a Chinese character here. The game writes 「」 in Chinese, so they are only for the other
    languages and get the narrow shapes that the font has for them."""
    table = font["GSUB"].table
    for record in table.FeatureList.FeatureRecord:
        if record.FeatureTag != "pwid":
            continue
        for number in record.Feature.LookupListIndex:
            for part in table.LookupList.Lookup[number].SubTable:
                shapes = getattr(part, "ExtSubTable", part).mapping
                for letters in font["cmap"].tables:
                    for quote in map(ord, "‘’“”"):
                        if quote in getattr(letters, "cmap", {}) and letters.cmap[quote] in shapes:
                            letters.cmap[quote] = shapes[letters.cmap[quote]]


def build(source: pathlib.Path, version: str, target: pathlib.Path, name: str, kept: set[str]) -> None:
    font = TTFont(source)
    assert f"Version {version}" in font["name"].getDebugName(5), font["name"].getDebugName(5)
    if "fvar" in font:
        font = instancer.instantiateVariableFont(font, {"wght": 600})
    narrow_quotes(font)
    options = subset.Options(layout_features=["kern", "liga", "ccmp"], name_IDs=[0, 7, 13, 14], name_languages=[0x409],
                             notdef_outline=True, hinting=True, desubroutinize=False)
    tool = subset.Subsetter(options)
    tool.populate(unicodes=map(ord, kept))
    tool.subset(font)
    for number, text in {1: name, 2: "Regular", 3: f"{name} {version}", 4: name, 6: name.replace(" ", ""),
                         5: f"Version {version}; subset of {source.stem}, renamed"}.items():
        font["name"].setName(text, number, 3, 1, 0x409)
    if "CFF " in font:
        cff = font["CFF "].cff
        cff.fontNames = [name.replace(" ", "")]
        cff.topDictIndex[0].FullName = cff.topDictIndex[0].FamilyName = name
    font["hhea"].ascent, font["hhea"].descent, font["hhea"].lineGap = 1060, -340, 0
    font["OS/2"].sTypoAscender, font["OS/2"].sTypoDescender, font["OS/2"].sTypoLineGap = 1060, -340, 0
    font["OS/2"].usWinAscent, font["OS/2"].usWinDescent = 1060, 340
    font.save(target)
    print(f"{target.name}: {len(font.getBestCmap())} characters, {target.stat().st_size / 1e6:.1f} MB")


def fetch(folder: pathlib.Path, release: str, archive: str) -> pathlib.Path:
    path = folder / archive
    if not path.exists():
        print("Downloading", RELEASES + f"{release}/{archive}")
        urllib.request.urlretrieve(RELEASES + f"{release}/{archive}", path)
    return path


def own(folder: pathlib.Path) -> None:
    release, archive, _, version, _, _ = FONTS[0]
    with zipfile.ZipFile(fetch(folder, release, archive)) as bundle:
        for language, member, file, name, title in OWN:
            words = GAME / f"tongue/{language}.json"
            table = json.loads(words.read_text(encoding="utf-8")) if words.exists() else {}
            kept = {letter for letter in title + "".join(table.values()) if ord(letter) >= 0x2E80}
            build(pathlib.Path(bundle.extract(member, folder)), version, GAME / "fonts" / file, name, kept)


def main() -> None:
    words = [word for word in sys.argv[1:] if word != "own"]
    folder = pathlib.Path(words[0] if words else tempfile.mkdtemp())
    own(folder)
    if "own" in sys.argv:
        return
    kept = characters()
    for release, archive, member, version, file, name in FONTS:
        with zipfile.ZipFile(fetch(folder, release, archive)) as bundle:
            build(pathlib.Path(bundle.extract(member, folder)), version, GAME / "fonts" / file, name, kept)
            licence = bundle.read("LICENSE").decode()
    (GAME / "fonts" / "OFL.txt").write_text(NOTICE + licence)


if __name__ == "__main__":
    main()
