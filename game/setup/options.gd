extends RefCounted
## What the player chose on the settings page, and how far each mech got in the ten rounds.
## Everything is static: the scene is loaded anew for every game.

const Relief := preload("res://core/drive/relief.gd")
const ROUNDS := 10
const GLYPHS := ["車", "馬", "炮", "象"]
## Volumes in per cent. Quality is a step of Relief.SCALES, or -1 for the automatic. The others are 0 or 1.
const DEFAULTS := {"music": 100, "sound": 100, "quality": -1, "full": 0, "shake": 1}
const LIMITS := {"music": [0, 100], "sound": [0, 100], "quality": [-1, 2], "full": [0, 1], "shake": [0, 1]}

static var path := "user://setup.json" # Empty: nothing is read or written.
static var values := DEFAULTS.duplicate()
static var best := {} # Glyph -> [furthest round reached, games won]
static var _loaded := false
static var _glyph := "" # The mech that began the running game, and its record before.
static var _before := 0
static var _reached := 0


## Reads the file once per process. Whatever is missing or makes no sense gets its default.
static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	# Tests, bots and picture scripts run as the main loop (`-s`). They must not touch the player's own file.
	if path == "user://setup.json" and Engine.get_main_loop().get_script():
		path = ""
	var parser := JSON.new() # Its static function would report a broken file as an error.
	var data := {}
	if path != "" and parser.parse(FileAccess.get_file_as_string(path)) == OK and parser.data is Dictionary:
		data = parser.data
	for key: String in DEFAULTS:
		values[key] = _whole(data, key, LIMITS[key][0], LIMITS[key][1], DEFAULTS[key])
	for glyph: String in GLYPHS:
		best[glyph] = [_whole(data, glyph + " round", 0, ROUNDS, 0), _whole(data, glyph + " wins", 0, 1 << 30, 0)]


static func _whole(data: Dictionary, key: String, low: int, high: int, otherwise: int) -> int:
	var value: Variant = data.get(key)
	return int(value) if value is float and value >= low and value <= high else otherwise


static func save() -> void:
	if path == "":
		return
	var data := values.duplicate()
	for glyph: String in best:
		data[glyph + " round"] = best[glyph][0]
		data[glyph + " wins"] = best[glyph][1]
	# A crash while writing must not cost the old file.
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file and file.store_string(JSON.stringify(data, "\t")):
		file.close()
		DirAccess.rename_absolute(path + ".new", path)


## Makes volume and picture follow the settings.
static func apply(view: Viewport) -> void:
	for bus: String in ["Music", "Sound"]:
		var percent: int = values[bus.to_lower()]
		AudioServer.set_bus_volume_db(_bus(bus), linear_to_db(maxf(percent / 100.0, 0.001)))
		AudioServer.set_bus_mute(_bus(bus), percent == 0)
	Relief.fixed = values.quality
	Relief.apply(view)


static func apply_window() -> void:
	if DisplayServer.get_name() != "headless" and bool(values.full) != is_full():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values.full else DisplayServer.WINDOW_MODE_WINDOWED)


static func is_full() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## The player of the music gets the music bus, every other one below `sfx` the bus for sounds.
static func route(sfx: Node) -> void:
	for player: AudioStreamPlayer in sfx.find_children("*", "AudioStreamPlayer", true, false):
		player.bus = &"Music" if player.get_parent() == sfx.score else &"Sound"


static func _bus(bus: String) -> int:
	if AudioServer.get_bus_index(bus) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	return AudioServer.get_bus_index(bus)


## Called at the start of every round, also of the first, with the mech chosen on the title.
static func begin_round(glyph: String, number: int) -> void:
	load_once()
	if number == 1:
		_glyph = glyph
		_before = best[glyph][0]
	_reached = clampi(number, 1, ROUNDS)
	if _reached > best[_glyph][0]:
		best[_glyph][0] = _reached
		save()


## The game is over: counts a win and says it in one line for the report.
static func finish(won: bool) -> String:
	if won:
		best[_glyph][1] += 1
		save()
		return "「%s」第 %d 次通关" % [_glyph, best[_glyph][1]]
	if _reached > _before:
		return "「%s」新纪录：到达第 %d 回合" % [_glyph, _reached]
	return "「%s」到达第 %d 回合，最远第 %d 回合" % [_glyph, _reached, best[_glyph][0]]


## For the title.
static func record(glyph: String) -> String:
	load_once()
	if best[glyph][1] > 0:
		return "通关 %d 次" % best[glyph][1]
	return "最远 %d 回合" % best[glyph][0] if best[glyph][0] > 0 else "尚无纪录"
