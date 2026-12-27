extends RefCounted
## One game that waits for the player: a file beside the others (save/store.gd), with the version before it as .bak.
## last/last.gd has the one of the ten rounds, zaozi/zaozi.gd the one of 造字.
## A file that is damaged or from another version of the game is put aside, and all is as without one.

const Store := preload("res://save/store.gd")

static var folder := "user://" # Empty: nothing is read or written.
var _file: String
var _version: int
var _fits: Callable # Whether this version of the game knows everything in a state.
var _state := {}
var _loaded := false


func _init(file: String, version: int, fits: Callable) -> void:
	_file = file
	_version = version
	_fits = fits


## Whether games are kept at all.
static func open() -> bool:
	# Tests, bots and picture scripts run as the main loop (`-s`). They must not touch the player's own files.
	if folder == "user://" and Engine.get_main_loop().get_script():
		folder = ""
	return folder != ""


func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	_state = {}
	if not open():
		return
	var path := folder.path_join(_file)
	for ending: String in ["", ".bak"]:
		_state = _read(path + ending)
		if _state:
			return
	if FileAccess.file_exists(path):
		print(_file, " is damaged or from another version, it is put aside")
		DirAccess.rename_absolute(path, folder.path_join(_file.get_basename() + ".old.json"))
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(path + ".bak")


func _read(path: String) -> Dictionary:
	var data: Variant = Store._parse(path)
	if not data is Dictionary or data.get("version") != float(_version) or not data.get("state") is String or data.state.md5_text() != data.get("sum"):
		return {}
	var state: Variant = bytes_to_var(Marshalls.base64_to_raw(data.state))
	return state if state is Dictionary and _fits.call(state) else {}


## The state that waits, empty without one.
func look() -> Dictionary:
	load_once()
	return _state


func keep(state: Dictionary) -> void:
	load_once()
	if not open():
		return
	_state = state
	var text := Marshalls.raw_to_base64(var_to_bytes(state))
	Store.write_file(folder.path_join(_file), {"version": _version, "sum": text.md5_text(), "state": text})


func drop() -> void:
	if look().is_empty():
		return
	_state = {}
	var path := folder.path_join(_file)
	# The browser only stores its files anew after one was written, so the last thing is an empty one.
	FileAccess.open(path + ".new", FileAccess.WRITE)
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(path + ending):
			DirAccess.remove_absolute(path + ending)
