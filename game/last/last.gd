extends RefCounted
## The siege that waits: one file beside the others of the player (save/store.gd), with the version before it as .bak.
## last/keeper.gd writes it in every break, last/state.gd knows what is in it. The title only needs `look`.
## A file that is damaged or from another version of the game is put aside, and the title is as without one.

const Store := preload("res://save/store.gd")
const State := preload("res://last/state.gd")
const FILE := "run.json"
const ASIDE := "run.old.json"
const VERSION := 1

static var folder := "user://" # Empty: nothing is read or written.
static var _state := {}
static var _loaded := false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	# Tests, bots and picture scripts run as the main loop (`-s`). They must not touch the player's own file.
	if folder == "user://" and Engine.get_main_loop().get_script():
		folder = ""
	if folder == "":
		return
	var path := folder.path_join(FILE)
	for ending: String in ["", ".bak"]:
		_state = _read(path + ending)
		if _state:
			return
	if FileAccess.file_exists(path):
		print(FILE, " is damaged or from another version, it is put aside")
		DirAccess.rename_absolute(path, folder.path_join(ASIDE))
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(path + ".bak")


static func _read(path: String) -> Dictionary:
	var data: Variant = Store._parse(path)
	if not data is Dictionary or data.get("version") != float(VERSION) or not data.get("state") is String or data.state.md5_text() != data.get("sum"):
		return {}
	var state: Variant = bytes_to_var(Marshalls.base64_to_raw(data.state))
	return state if State.fits(state) else {}


## Whether games are kept at all.
static func open() -> bool:
	load_once()
	return folder != ""


## The state of the game that waits, empty without one.
static func look() -> Dictionary:
	load_once()
	return _state


static func keep(state: Dictionary) -> void:
	if not open():
		return
	_state = state
	var text := Marshalls.raw_to_base64(var_to_bytes(state))
	Store.write_file(folder.path_join(FILE), {"version": VERSION, "round": state.held, "mech": state.mech, "sum": text.md5_text(), "state": text})


static func drop() -> void:
	load_once()
	if _state.is_empty():
		return
	_state = {}
	var path := folder.path_join(FILE)
	# The browser only stores its files anew after one was written, so the last thing is an empty one.
	FileAccess.open(path + ".new", FileAccess.WRITE)
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(path + ending):
			DirAccess.remove_absolute(path + ending)
