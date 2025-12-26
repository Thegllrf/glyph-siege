extends SceneTree
## Checks theme.tres on any machine, with or without the fonts it names.
## godot --headless --path game -s res://fonts/test_fonts.gd

const LATIN := "HANZI MECHA 0123456789 +%:/"
const CHINESE := "汉字机甲直角边将，。「」"
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


## The glyphs that a font really draws. Characters without any font are left out.
func _shape(font: Font, text: String) -> Array[Dictionary]:
	var server := TextServerManager.get_primary_interface()
	var line := server.create_shaped_text()
	server.shaped_text_add_string(line, text, font.get_rids(), 32)
	var drawn: Array[Dictionary] = []
	for glyph in server.shaped_text_get_glyphs(line):
		if glyph.font_rid.is_valid() and glyph.index != 0:
			drawn.append({"rid": glyph.font_rid, "name": server.font_get_name(glyph.font_rid),
				"index": glyph.index, "embolden": server.font_get_embolden(glyph.font_rid)})
	server.free_rid(line)
	return drawn


func _look(font: Font, text: String) -> Array:
	return _shape(font, text).map(func(glyph: Dictionary) -> Array: return [glyph.name, glyph.index])


func _run() -> void:
	# A separate copy, because the test changes the names below.
	var theme: Theme = ResourceLoader.load("res://fonts/theme.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	var plain := theme.default_font
	var bold := theme.get_font("bold", "Menu")
	var chinese: SystemFont = plain.fallbacks[0]
	var names := chinese.font_names
	var installed := ""
	for font_name in names.slice(0, -1):
		if installed == "" and OS.get_system_font_path(font_name, chinese.font_weight) != "":
			installed = font_name
	if installed != "":
		for glyph in _shape(plain, CHINESE):
			_check(glyph.rid == chinese.get_rids()[0], "Chinese text should come from " + installed)
	# If no name matches, SystemFont takes the theme's own font as its base. That loop leaks at exit.
	_check(names[-1] == "sans-serif", "The last name must exist on every system")
	var engine := ThemeDB.fallback_font
	for list: PackedStringArray in [names, PackedStringArray(["No such font", "sans-serif"])]:
		chinese.font_names = list
		for font: Font in [plain, bold]:
			_check(_look(font, LATIN) == _look(engine, LATIN), "Latin letters changed")
			_check(_shape(font, CHINESE).size() >= _shape(engine, CHINESE).size(), "Chinese text lost")
		for glyph in _shape(bold, LATIN + CHINESE):
			_check(is_equal_approx(glyph.embolden, 0.55), "Bold text is not bold: " + glyph.name)
	print("Font checks complete. Chinese font: ", installed if installed != "" else "system fallback", ". Failures: ", failures)
	quit(1 if failures else 0)
