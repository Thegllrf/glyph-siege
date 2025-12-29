#!/usr/bin/env python3
"""The words of the game and their translations, game/tongue/*.json. The Chinese sentence in the code is the key.

  python3 tools/words.py               what is missing or wrong in every language; ends with 1 if something is
  python3 tools/words.py list [file]   every sentence that is shown, numbered, with the place it comes from (tab separated)
  python3 tools/words.py xx            game/tongue/xx.json: long invented words, to see on pictures what does not fit
  python3 tools/words.py join en file  takes "Chinese<tab>translation" lines into game/tongue/en.json

Every text with a Chinese character in the scripts counts, except those of tests, previews and bots. Texts that nobody
sees, such as names of files, stand in tools/words_skip.txt (a line that begins with / is a regular expression). A single
character is a picture and stays; those that are a word somewhere (Say.word, or put into a sentence) stand in tools/words_single.txt.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
FOLDER = GAME / "tongue"
CHINESE = re.compile(r"[\u4e00-\u9fff]")
TEXT = re.compile(r'"((?:[^"\\]|\\.)*)"')
SPECS = re.compile(r"%(?:(\d)\$)?([+]?[\d.]*[dsf%])|(\{\w+\})")
OUTSIDE = re.compile(r"/tests/|/test_|/preview|^bench/|^checks/|^showcase/|/bot|/play_by_hand|/measure_|^tongue/")
LANGUAGES = ["zh-Hant", "en", "ja", "ko", "es", "pt", "fr", "de", "it", "ru", "vi", "id", "tr", "pl"]


def lines(name: str) -> list[str]:
    path = ROOT / "tools" / name
    return [line.split("\t")[0] for line in path.read_text(encoding="utf-8").splitlines() if line and not line.startswith("#")]


def unquote(text: str) -> str:
    return text.replace("\\n", "\n").replace('\\"', '"').replace("\\t", "\t").replace("\\\\", "\\")


def words() -> dict[str, list[str]]:
    """Sentence -> the places where it stands."""
    skip = lines("words_skip.txt")
    plain = {unquote(line) for line in skip if not line.startswith("/")}
    patterns = [re.compile(line[1:]) for line in skip if line.startswith("/")]
    single = {line[0] for line in lines("words_single.txt")}
    found: dict[str, list[str]] = {}
    def take(text: str, place: str) -> None:
        if not CHINESE.search(text) or text in plain or any(pattern.search(text) for pattern in patterns) or len(text) == 1 and text not in single:
            return
        found.setdefault(text, []).append(place)
    for path in sorted(GAME.rglob("*.gd")):
        name = path.relative_to(GAME).as_posix()
        if OUTSIDE.search("/" + name) or OUTSIDE.search(name):
            continue
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            for match in TEXT.finditer(line):
                take(unquote(match[1]), f"{name}:{number} {line.strip()}")
    # In the page: t('…') in its script, and data-t before the text of an element or for its attributes.
    page = (GAME / "web/page.html").read_text(encoding="utf-8")
    for match in re.finditer(r"\bt\('((?:[^'\\]|\\.)*)'|<[^<>]*\bdata-t(?:=\"([\w -]*)\")?[^<>]*>([^<]*)", page):
        place = "page.html " + page[max(0, match.start() - 60):match.end() + 40].replace("\n", " ")
        if match[1] is not None:
            take(unquote(match[1]), place)
            continue
        take(match[3].strip(), place)
        for name in (match[2] or "").split():
            take(re.search(rf'\b{name}="([^"]*)"', match[0])[1], place)
    for text in sorted(single):
        found.setdefault(text, ["single"])
    return found


def specs(text: str) -> list[str]:
    """The places for values. %% is only a sign, and a translation may write "30%%" where the Chinese says 三成."""
    return sorted(part[1] or part[2] for part in SPECS.findall(text) if part[1] != "%")


def read(language: str) -> dict[str, str]:
    path = FOLDER / f"{language}.json"
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}


def write(language: str, table: dict[str, str], known: dict) -> None:
    ordered = {text: table[text] for text in known if text in table}
    (FOLDER / f"{language}.json").write_text(json.dumps(ordered, ensure_ascii=False, indent=0) + "\n", encoding="utf-8")


def wrong(language: str, text: str, said: str) -> str:
    if not said.strip():
        return "empty"
    if specs(text) != specs(said):
        return f"{specs(text)} became {specs(said)}"
    if any(part.startswith("%") for part in specs(text)) and "%" in SPECS.sub("", said):
        return "a single % where values are put in, write %%"
    turned = [part[0] for part in SPECS.findall(said) if part[0]]
    if turned and len(turned) != len([part for part in SPECS.findall(said) if not part[2] and part[1] != "%"]):
        return "either all of the values have a number or none"
    if language not in ("zh-Hant", "ja") and len(CHINESE.findall(said)) > 3 and len(CHINESE.findall(said)) > len(said) / 4:
        return "still Chinese"
    return ""


def check() -> int:
    known = words()
    failures = 0
    for language in LANGUAGES:
        table = read(language)
        missing = [text for text in known if text not in table]
        bad = [(text, wrong(language, text, table[text])) for text in known if text in table and wrong(language, text, table[text])]
        left = [text for text in table if text not in known]
        print(f"{language:8} {len(table):5} words, {len(missing)} missing, {len(bad)} wrong, {len(left)} not used any more")
        for text in missing[:8]:
            print("   missing:", repr(text))
        for text, why in bad[:20]:
            print("   wrong:", repr(text), "->", repr(table[text]), "|", why)
        failures += len(missing) + len(bad) + len(left)
    return 1 if failures else 0


def invented(text: str) -> str:
    """As long as a long German translation, and with the same places for values."""
    letters = "Lorem ipsum dolor sit amet consetetur sadipscing elitr sed diam nonumy eirmod tempor invidunt ut labore et dolore magna aliquyam erat sed diam voluptua at vero eos et accusam et justo duo dolores et ea rebum stet clita kasd gubergren "
    def stretch(match: re.Match) -> str:
        count = len(match[0])
        return letters[:max(4, round(count * 2.7))].strip().capitalize() + ("·" if count > 1 else "")
    return re.sub(r"[\u4e00-\u9fff，。、；：（）]+", stretch, text)


def main() -> int:
    order = sys.argv[1] if len(sys.argv) > 1 else "check"
    known = words()
    if order == "list":
        rows = [f"{number}\t{json.dumps(text, ensure_ascii=False)[1:-1]}\t{' ‖ '.join(places)[:240]}" for number, (text, places) in enumerate(known.items(), 1)]
        text = "\n".join(rows) + "\n"
        pathlib.Path(sys.argv[2]).write_text(text, encoding="utf-8") if len(sys.argv) > 2 else print(text, end="")
        return 0
    if order == "xx":
        write("xx", {text: invented(text) for text in known}, known)
        print(len(known), "invented")
        return 0
    if order == "join":
        table = read(sys.argv[2])
        for number, line in enumerate(pathlib.Path(sys.argv[3]).read_text(encoding="utf-8").splitlines(), 1):
            if not line.strip():
                continue
            parts = line.split("\t")
            if len(parts) != 2:
                sys.exit(f"line {number}: not two columns: {line[:80]}")
            text, said = map(unquote, parts)
            if text not in known:
                print(f"line {number}: not in the game: {text}")
                continue
            table[text] = said
        write(sys.argv[2], table, known)
        return 0
    return check()


if __name__ == "__main__":
    sys.exit(main())
