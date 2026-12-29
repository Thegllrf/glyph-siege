extends SceneTree
## The game brings its own Chinese fonts. Every character in its files must be in both of them.
## The words of the other languages (game/tongue) are checked in the fonts that each language uses.
## If one is missing: python3 tools/fonts.py
## godot --headless --path game -s res://fonts/test_fonts.gd

const LATIN := "HANZI MECHA 0123456789 +%:/"
const CHINESE := "汉字机甲直角边将，。「」車馬炮象龍滅"
const TEXTS := ["gd", "tscn", "tres", "json", "godot"]
const LIMIT := 8000000 # Bytes, both together.
const Elements := preload("res://phases/elements.gd")
const Say := preload("res://tongue/say.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


## The glyphs that a font draws, without help from the fonts of the system.
func _shape(font: Font, text: String) -> Array[Dictionary]:
	var server := TextServerManager.get_primary_interface()
	var line := server.create_shaped_text()
	server.shaped_text_add_string(line, text, font.get_rids(), 32)
	var drawn: Array[Dictionary] = []
	for glyph in server.shaped_text_get_glyphs(line):
		if glyph.font_rid.is_valid() and glyph.index != 0:
			drawn.append({"name": server.font_get_name(glyph.font_rid), "index": glyph.index,
				"embolden": server.font_get_embolden(glyph.font_rid)})
	server.free_rid(line)
	return drawn


func _names(font: Font, text: String) -> Array:
	return _shape(font, text).map(func(glyph: Dictionary) -> String: return glyph.name)


func _look(font: Font, text: String) -> Array:
	return _shape(font, text).map(func(glyph: Dictionary) -> Array: return [glyph.name, glyph.index])


## Character -> the first file that uses it.
func _characters(folder: String, found: Dictionary) -> void:
	for child in DirAccess.get_directories_at(folder):
		if not child.begins_with(".") and child != "tongue":
			_characters(folder.path_join(child), found)
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in TEXTS:
			for letter in FileAccess.get_file_as_string(folder.path_join(file)):
				if letter.unicode_at(0) > 0x7f and not found.has(letter):
					found[letter] = folder.path_join(file)


func _tongues(plain: Font, bold: Font, serif: Font) -> void:
	for row: Array in Say.LIST:
		var code: String = row[0]
		var path := "res://tongue/%s.json" % code
		if code == "zh" or not FileAccess.file_exists(path):
			continue
		var fonts: Array[Font] = [plain, bold]
		if not code in Say.PLAIN:
			fonts.append(serif)
		var own: Font = load(Say.FONTS[code]) if Say.FONTS.has(code) else null
		var lost := {}
		for words: String in JSON.parse_string(FileAccess.get_file_as_string(path)).values():
			for letter in words:
				var number := letter.unicode_at(0)
				if number > 0x7f and not (own and own.has_char(number)) and not fonts.all(func(font: Font) -> bool: return font.has_char(number)):
					lost[letter] = true
		_check(lost.is_empty(), "No font has these letters of %s: %s, run tools/fonts.py" % [code, "".join(lost.keys())])


func _run() -> void:
	var theme: Theme = load("res://fonts/theme.tres")
	var plain := theme.default_font
	var bold := theme.get_font("bold", "Menu")
	var serif := Elements.song()
	var found := {}
	_characters("res://", found)
	_check(found.size() > 600, "Found too few characters in the files: %d" % found.size())
	for letter: String in found:
		for font: Font in [plain, bold, serif]:
			_check(font.has_char(letter.unicode_at(0)), "%s (%s) is missing in %s, run tools/fonts.py" % [letter, found[letter], "serif.otf" if font == serif else "sans.ttf"])
	for font: Font in [plain, bold]:
		_check(_look(font, LATIN) == _look(ThemeDB.fallback_font, LATIN), "Latin letters changed")
		_check(_names(font, CHINESE).all(func(name: String) -> bool: return name == "Glyph Siege Sans"), "Chinese text comes from another font: %s" % [_names(font, CHINESE)])
	_check(_shape(plain, CHINESE).size() == CHINESE.length() and _shape(serif, CHINESE).size() == CHINESE.length(), "Chinese text lost")
	_check(_names(serif, LATIN + CHINESE).all(func(name: String) -> bool: return name == "Glyph Siege Serif"), "The serif is another font")
	_check(serif.get_string_size("“’", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x < 120, "Quotation marks as wide as Chinese characters")
	for glyph in _shape(bold, LATIN + CHINESE):
		_check(is_equal_approx(glyph.embolden, 0.55), "Bold text is not bold: " + glyph.name)
	_tongues(plain, bold, serif)
	var size := 0
	for file: String in ["sans.ttf", "serif.otf", "sans_ja.ttf", "sans_ko.ttf"]:
		size += FileAccess.get_file_as_bytes("res://fonts/" + file).size()
	_check(size < LIMIT, "The fonts are too big: %d bytes" % size)
	_check(FileAccess.get_file_as_string("res://fonts/OFL.txt").contains("SIL OPEN FONT LICENSE"), "The licence of the fonts is missing")
	print("Font checks complete. %d characters, %.1f MB. Failures: %d" % [found.size(), size / 1e6, failures])
	quit(1 if failures else 0)
