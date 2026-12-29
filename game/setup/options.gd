extends RefCounted
## What the player chose on the settings page, the difficulty, and how far each mech got in the ten rounds.
## Everything is static: the scene is loaded anew for every game.

const Relief := preload("res://core/drive/relief.gd")
const Tiers := preload("res://round/tiers.gd")
const Store := preload("res://save/store.gd")
const Web := preload("res://web/bridge.gd")
const Aim := preload("res://aim/aim.gd")
const Say := preload("res://tongue/say.gd")
const FURTHEST := 999 # Of the endless rounds after the tenth.
const GLYPHS := ["車", "馬", "炮", "象"]
## Volumes in per cent. Quality is a step of Relief.SCALES, or -1 for the automatic. Tongue is a place in Say.LIST, or -1
## for the language of the computer. The others are 0 or 1.
const DEFAULTS := {"music": 100, "sound": 100, "quality": -1, "full": 0, "shake": 1, "numbers": 1, "aim": 0, "tongue": -1}
const LIMITS := {"music": [0, 100], "sound": [0, 100], "quality": [-1, 2], "full": [0, 1], "shake": [0, 1], "numbers": [0, 1], "aim": [0, 1], "tongue": [-1, 14]}

static var folder := "user://" # Empty: nothing is read or written.
static var values := DEFAULTS.duplicate()
static var best := {} # Glyph -> [furthest round reached, games won] on the first difficulty.
static var higher := {} # The same for "車 困难" and so on.
static var tier := 0
static var _loaded := false
static var _glyph := "" # The mech that began the running game, and its record before.
static var _before := 0
static var _reached := 0


## Reads the files once per process. Whatever is missing or makes no sense gets its default.
static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	# Tests, bots and picture scripts run as the main loop (`-s`). They must not touch the player's own files.
	if folder == "user://" and Engine.get_main_loop().get_script():
		folder = ""
	var saved := Store.read(folder) if folder != "" else {"progress": {}, "settings": {}, "old": false}
	for key: String in DEFAULTS:
		values[key] = _whole(saved.settings, key, LIMITS[key][0], LIMITS[key][1], DEFAULTS[key])
	for glyph: String in GLYPHS:
		best[glyph] = _record_of(saved.progress, glyph)
		for level: Dictionary in Tiers.LEVELS.slice(1):
			higher[glyph + " " + level.name] = _record_of(saved.progress, glyph + " " + level.name)
	tier = _whole(saved.progress, "tier", 0, Tiers.LEVELS.size() - 1, 0)
	if not is_open(tier):
		tier = 0
	if saved.old:
		save()


static func _record_of(data: Dictionary, id: String) -> Array:
	return [_whole(data, id + " round", 0, FURTHEST, 0), _whole(data, id + " wins", 0, 1 << 30, 0)]


## A difficulty opens with a victory of any mech on the one before.
static func is_open(number: int) -> bool:
	return number == 0 or GLYPHS.any(func(glyph: String) -> bool: return _of(glyph, number - 1)[1] > 0)


## False if it is still closed.
static func choose(number: int) -> bool:
	load_once()
	if not is_open(number):
		return false
	tier = number
	save()
	return true


## The record of a mech on one difficulty, to read and to write.
static func _of(glyph: String, number := tier) -> Array:
	return (best if number == 0 else higher).get_or_add(glyph + _suffix(number), [0, 0])


static func _suffix(number: int) -> String:
	return " " + Tiers.LEVELS[number].name if number else ""


static func _whole(data: Dictionary, key: String, low: int, high: int, otherwise: int) -> int:
	var value: Variant = data.get(key)
	return int(value) if value is float and value >= low and value <= high else otherwise


static func save() -> void:
	if folder == "":
		return
	var data := {"tier": tier}
	for book: Dictionary in [best, higher]:
		for id: String in book:
			data[id + " round"] = book[id][0]
			data[id + " wins"] = book[id][1]
	Store.write(folder, data, values)


## Makes volume, picture and aiming follow the settings.
static func apply(view: Viewport) -> void:
	for bus: String in ["Music", "Sound"]:
		var percent: int = values[bus.to_lower()]
		AudioServer.set_bus_volume_db(_bus(bus), linear_to_db(maxf(percent / 100.0, 0.001)))
		AudioServer.set_bus_mute(_bus(bus), percent == 0)
	Aim.manual = values.aim == 1
	speak()
	Relief.fixed = values.quality
	Relief.apply(view)


## The language. In the browser the page knows it, because it speaks before the game does. Tests and picture scripts speak
## Chinese, or what the environment says: TONGUE=de.
static func speak() -> void:
	if values.tongue >= 0:
		Say.use(Say.LIST[values.tongue][0])
	elif folder != "":
		Say.use(Web.tongue() if Web.on else Say.nearest(OS.get_locale()))
	else:
		Say.use(OS.get_environment("TONGUE") if OS.get_environment("TONGUE") else "zh")


## The player chose one.
static func choose_tongue(number: int) -> void:
	values.tongue = number
	speak()
	save()
	if Web.on:
		Web.speak(Say.code)


static func apply_window() -> void:
	if Web.on:
		if bool(values.full) != Web.is_full():
			Web.fill(bool(values.full))
		return
	if DisplayServer.get_name() != "headless" and bool(values.full) != is_full():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values.full else DisplayServer.WINDOW_MODE_WINDOWED)


static func is_full() -> bool:
	if Web.on:
		return Web.is_full()
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## Every player below `sfx` gets the bus for sounds. The players of the music choose theirs themselves.
static func route(sfx: Node) -> void:
	for player: AudioStreamPlayer in sfx.find_children("*", "AudioStreamPlayer", true, false):
		player.bus = &"Sound"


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
		_before = _of(glyph)[0]
	_reached = clampi(number, 1, FURTHEST)
	if _reached > _of(_glyph)[0]:
		_of(_glyph)[0] = _reached
		save()


## The game is over: counts a win and says it in one line for the report.
static func finish(won: bool) -> String:
	var level := _suffix(tier).strip_edges()
	var who := "「%s」%s" % [Say.word(_glyph), Say.of(level)]
	if not Say.code in ["zh", "zh-Hant"]:
		who = Say.word(_glyph) + (" · " + Say.of(level) if level else "")
	if won:
		var next := mini(tier + 1, Tiers.LEVELS.size() - 1)
		var closed := not is_open(next)
		_of(_glyph)[1] += 1
		save()
		if closed:
			return Say.put("%s第 %d 次通关，「%s」已开放", [who, _of(_glyph)[1], Tiers.LEVELS[next].name])
		return Say.put("%s第 %d 次通关", [who, _of(_glyph)[1]])
	if _reached > _before:
		return Say.put("%s新纪录：到达第 %d 回合", [who, _reached])
	return Say.put("%s到达第 %d 回合，最远第 %d 回合", [who, _reached, _of(_glyph)[0]])


## For the title, on the chosen difficulty.
static func record(glyph: String) -> String:
	load_once()
	var result := _of(glyph)
	if result[0] > Tiers.ROUNDS:
		return Say.put("无尽 %d 回合", result[0])
	if result[1] > 0:
		return Say.put("通关 %d 次", result[1])
	return Say.put("最远 %d 回合", result[0]) if result[0] > 0 else Say.of("尚无纪录")
