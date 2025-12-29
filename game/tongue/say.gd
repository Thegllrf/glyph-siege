extends RefCounted
## The words of the game in the language of the player. The game is written in simplified Chinese, and its own
## sentences are the keys: tongue/en.json holds {"继续战斗": "Resume", ...}. A sentence without a translation stays Chinese.
##
##   Say.of("继续战斗")                      a sentence that is shown. One single character stays as it is: here it is a picture.
##   Say.put("第 %d 回合 · %s", [3, "馬"])   the same with something put in; the words that are put in are translated too.
##   Say.word("关")                         one character that is a word: a label such as 关, or the name of 馬 in a sentence.
##
## Only for what is shown. Keys, files and rules keep the Chinese words.
## A translation may put the values in another order: "%2$s in round %1$d".
## `python3 tools/words.py` finds what is not translated; `use("xx")` shows long invented words, to see where they do not fit.

## Code, name in the language itself. Only add at the end: the settings keep the number.
const LIST := [
	["zh", "简体中文"], ["zh-Hant", "繁體中文"], ["en", "English"], ["ja", "日本語"], ["ko", "한국어"],
	["es", "Español"], ["pt", "Português"], ["fr", "Français"], ["de", "Deutsch"], ["it", "Italiano"],
	["ru", "Русский"], ["vi", "Tiếng Việt"], ["id", "Bahasa Indonesia"], ["tr", "Türkçe"], ["pl", "Polski"],
]
const THEME := preload("res://fonts/theme.tres")
const SONG := preload("res://fonts/serif.tres")
## Languages whose characters the Chinese font has not, or in another shape.
const FONTS := {"ja": "res://fonts/sans_ja.ttf", "ko": "res://fonts/sans_ko.ttf"}
## The large font lacks some of their letters, so the plain one writes the titles.
const PLAIN := ["pl", "tr", "ko", "xx"]

static var code := "zh"
static var table := {}
static var noting := false # Tests switch it on: then `missed` holds what was asked for and is not there.
static var missed := {}
static var _order := RegEx.create_from_string("%(\\d)\\$")
static var _own: Array[Font] = [] # The fonts as they are for Chinese.


static func use(which: String) -> void:
	if which == code:
		return
	code = which
	table = {}
	if code != "zh":
		var file := "res://tongue/%s.json" % code
		if ResourceLoader.exists(file):
			table = (load(file) as JSON).data
		else:
			push_error("No words for " + code)
	_dress()


static func number(which: String) -> int:
	for i in LIST.size():
		if LIST[i][0] == which:
			return i
	return 0


## The language for a computer that is set to `locale`, such as "de_AT" or "zh_TW".
static func nearest(locale: String) -> String:
	var parts := locale.replace("-", "_").split("_")
	if parts[0] == "zh":
		return "zh-Hant" if parts.has("Hant") or parts.has("TW") or parts.has("HK") or parts.has("MO") else "zh"
	return parts[0] if LIST.any(func(one: Array) -> bool: return one[0] == parts[0]) else "en"


static func of(text: String) -> String:
	if code == "zh" or text.length() < 2:
		return text
	return word(text)


static func word(text: String) -> String:
	if code == "zh":
		return text
	var found: Variant = table.get(text)
	if found != null:
		return found
	if noting and is_chinese(text) and not text in table.values():
		missed[text] = true
	return text


## Characters that are a picture, such as a red seal, in the form that readers of characters are used to: 絕 for 绝.
static func sign_of(text: String) -> String:
	if not code in ["zh-Hant", "ja"]:
		return text
	var said := word(text)
	return said if said.length() == text.length() else text


static func put(text: String, values: Variant) -> String:
	if code == "zh":
		return text % values
	var given: Array = values.duplicate() if values is Array else [values]
	for i in given.size():
		if given[i] is String:
			given[i] = word(given[i])
	var frame := word(text)
	if "$" in frame and _order.search(frame): # A lone $ is the sign for money.
		var turned := []
		for one in _order.search_all(frame):
			turned.append(given[int(one.get_string(1)) - 1])
		return _order.sub(frame, "%", true) % turned
	return frame % given


## A Chinese character in it, not only signs.
static func is_chinese(text: String) -> bool:
	for i in text.length():
		if text.unicode_at(i) >= 0x4e00 and text.unicode_at(i) < 0xa000:
			return true
	return false


## The size in which the text fits into `room`, at most `px` and at least `least`.
static func fit(font: Font, text: String, px: int, room: float, least := 12) -> int:
	while px > least and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	return px


## The text in lines that are no longer than `room`.
static func rows(font: Font, text: String, px: int, room: float) -> PackedStringArray:
	var made := PackedStringArray()
	for line in text.split("\n"):
		var row := ""
		for part in parts(line):
			if row and font.get_string_size((row + part).strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
				made.append(row.strip_edges())
				row = ""
			row += part
		made.append(row.strip_edges())
	return made


## The pieces between which a line may end: behind a space, and between Chinese or Japanese characters, but
## no sign such as 。 begins a line.
static func parts(text: String) -> PackedStringArray:
	var made := PackedStringArray()
	var part := ""
	for i in text.length():
		part += text[i]
		var next := text[i + 1] if i + 1 < text.length() else ""
		if next == "":
			break
		if next == " " or next in "，。、；：！？）」』】〉》％%·…‥～ーぁぃぅぇぉっゃゅょァィゥェォッャュョ" or text[i] in "+-−（「『【〈《$￥":
			continue
		if text[i] == " " or _is_wide(text.unicode_at(i)) or _is_wide(next.unicode_at(0)):
			made.append(part)
			part = ""
	if part:
		made.append(part)
	return made


## Characters that need no space between words. Korean does need it.
static func _is_wide(letter: int) -> bool:
	return letter >= 0x2e80 and letter < 0xac00 or letter >= 0xf900 and letter < 0xfb00 or letter >= 0xff00 and letter < 0xffa0


## Puts the fonts of the language in front of the Chinese ones.
static func _dress() -> void:
	var text := THEME.default_font as FontVariation
	var bold := THEME.get_font("bold", "Menu") as FontVariation
	if _own.is_empty():
		_own = [text.fallbacks[0], bold.fallbacks[0], SONG.base_font]
	var plain: Array[Font] = [_own[0]]
	var heavy: Array[Font] = [_own[1]]
	var behind: Array[Font] = [_own[2]] # A font asks its own fallbacks, never those of its base font.
	if FONTS.has(code):
		var own: Font = load(FONTS[code])
		var thick := FontVariation.new()
		thick.base_font = own
		thick.variation_embolden = 0.55
		plain.push_front(own)
		heavy.push_front(thick)
		behind.push_front(thick)
	text.fallbacks = plain
	bold.fallbacks = heavy
	var song := SONG as FontVariation
	song.base_font = bold if code in PLAIN else _own[2]
	song.fallbacks = behind if code in PLAIN else [] as Array[Font]
