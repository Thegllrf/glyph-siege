extends SceneTree
## Every language has every sentence, the places for values are the same, the fonts have the letters, and the page with
## all languages works. godot --headless --path game -s res://tongue/test_tongue.gd

const Say := preload("res://tongue/say.gd")
const Options := preload("res://setup/options.gd")
const Picker := preload("res://tongue/picker.gd")
## The owner wants no "xi" in other languages, because it can be misread (2026-12-29). 仁熙 is Renxin, 熙 is Xinxin and
## 香蜜湖 is Honey Lake, each in its own language. Words such as "exit" or "próxima" are fine. For lower-case text.
const BARRED := "(?<!\\p{L})xi(?!\\p{L})|xixi|renxi(?!n)|xiang|сиэр|сиси|жэньси(?!н)|сянми|(?<!\\p{L})си(?!\\p{L})|런시|시시|レンシー|シーシー"
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _run() -> void:
	Options.load_once()
	_check(Say.code == "zh" and Say.of("继续战斗") == "继续战斗" and Say.put("第 %d 回合", 3) == "第 3 回合", "Chinese is not itself")
	_check(Options.LIMITS.tongue == [-1, Say.LIST.size() - 1], "The settings do not know every language")
	for pair: Array in [["zh_CN", "zh"], ["zh_TW", "zh-Hant"], ["zh_Hant_HK", "zh-Hant"], ["en_US", "en"], ["de", "de"], ["pt_BR", "pt"], ["sv_SE", "en"]]:
		_check(Say.nearest(pair[0]) == pair[1], "%s became %s" % [pair[0], Say.nearest(pair[0])])
	_values()
	_lines()
	_spellings()
	for language: Array in Say.LIST.slice(1):
		_language(language[0])
	Say.use("zh")
	_check(Say.SONG.base_font.get_font_name() == "Glyph Siege Serif", "The fonts do not come back")
	await _choose()
	print("Language checks complete. Failures: %d" % failures)
	quit(1 if failures else 0)


func _values() -> void:
	Say.code = "en"
	Say.table = {"第 %d 回合 · %s": "%2$s, round %1$d", "馬": "Horse", "守住 %d": "%d held"}
	_check(Say.put("第 %d 回合 · %s", [3, "馬"]) == "Horse, round 3", "The values do not change places: " + Say.put("第 %d 回合 · %s", [3, "馬"]))
	_check(Say.put("守住 %d", 4) == "4 held", "One value")
	_check(Say.of("馬") == "馬" and Say.word("馬") == "Horse", "A single character is a picture, unless it is asked for as a word")
	Say.table = {"价钱 %d": "R$ %d", "绝": "絕", "三选": "三選"}
	_check(Say.put("价钱 %d", 5) == "R$ 5", "A sign for money is taken for a number of a value")
	_check(Say.sign_of("绝") == "绝", "Readers of no characters get another picture")
	Say.code = "zh-Hant"
	_check(Say.sign_of("绝") == "絕" and Say.sign_of("三选") == "三選", "The seals are not in the traditional form")
	Say.code = "xx"
	Say.noting = true
	Say.of("没有这一句")
	_check(Say.missed.has("没有这一句") and Say.missed.size() == 1, "What is missing is not noted")
	Say.missed = {}
	Say.noting = false
	Say.code = "zh"
	Say.table = {}


func _lines() -> void:
	var font := ThemeDB.fallback_font
	_check(Say.parts("Größe zählt, ja") == PackedStringArray(["Größe ", "zählt, ", "ja"]), "Words with accents break: %s" % Say.parts("Größe zählt, ja"))
	_check(Say.parts("守住，再打") == PackedStringArray(["守", "住，", "再", "打"]), "A sign begins a line: %s" % Say.parts("守住，再打"))
	for row in Say.rows(font, "one two three four five six seven", 20, 90.0):
		_check(font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x <= 90.0, "Too long: " + row)
	_check(Say.fit(font, "a long line of words", 40, 100.0) < 40, "It does not get smaller")


func _spellings() -> void:
	var barred := RegEx.create_from_string(BARRED)
	for text: String in ["Xixi burst", "Xi'er", "To Renxi Universe", "Lago Xiangmi", "RENXI", "Во вселенную Жэньси", "Сиэр → Беглец", "Озеро Сянми", "Си", "런시 유니버스로", "レンシー"]:
		_check(barred.search(text.to_lower()) != null, "Not barred: " + text)
	for text: String in ["Xinxin burst", "To Renxin Universe", "Во вселенную Жэньсиня", "Синьсинь", "런신 유니버스로", "próxima", "existe", "Exit", "taxi", "Lexique", "명중 시 %s"]:
		_check(barred.search(text.to_lower()) == null, "Barred for no reason: " + text)


func _language(code: String) -> void:
	Say.use(code)
	_check(Say.table.size() > 900, "%s has only %d sentences" % [code, Say.table.size()])
	var barred := RegEx.create_from_string(BARRED)
	for key: String in Say.table:
		_check(barred.search(Say.table[key].to_lower()) == null, "%s: %s holds a spelling that the owner does not want: %s" % [code, key, Say.table[key]])
	# The browser has no fonts of a system behind ours, so every letter must be in a font that is really asked.
	for font: Font in [Say.SONG, Say.THEME.default_font, Say.THEME.get_font("bold", "Menu")]:
		var asked := font.get_rids()
		var none := {}
		for text: String in Say.table.values():
			for letter in text:
				if letter.unicode_at(0) > 0x20 and not asked.any(func(one: RID) -> bool: return TextServerManager.get_primary_interface().font_has_char(one, letter.unicode_at(0))):
					none[letter] = true
		_check(none.is_empty(), "%s: a font does not reach %d letters: %s" % [code, none.size(), "".join(none.keys().slice(0, 20))])
	var lost := {}
	for text: String in Say.table.values():
		for letter in text:
			if letter.unicode_at(0) > 0x20 and not _has(Say.THEME.default_font, letter):
				lost[letter] = true
	_check(lost.is_empty(), "%s: letters without a picture, run tools/fonts.py: %s" % [code, "".join(lost.keys())])


func _has(font: Font, letter: String) -> bool:
	return ThemeDB.fallback_font.has_char(letter.unicode_at(0)) or (font as FontVariation).fallbacks.any(func(one: Font) -> bool: return one.has_char(letter.unicode_at(0)))


func _choose() -> void:
	var scene := Node.new()
	root.add_child(scene)
	current_scene = scene
	Picker.open(scene)
	Picker.open(scene)
	_check(scene.get_child_count() == 1, "The page of languages opens twice")
	var page: CanvasLayer = scene.get_node(Picker.NODE)
	page.choose(2)
	_check(Say.code == "zh", "The click that opened it also chose")
	page._age = 1.0
	page.choose(2)
	_check(Say.code == "en" and Options.values.tongue == 2, "English was not chosen")
	await process_frame
	_check(not scene.has_node(Picker.NODE), "The page of languages stays")
	Options.choose_tongue(0)
	for i in Say.LIST.size() + 1:
		_check(Picker.BOX.encloses(Picker.cell(i)), "A button lies outside")
		for k in i:
			_check(not Picker.cell(i).intersects(Picker.cell(k)), "Two buttons lie on each other")
