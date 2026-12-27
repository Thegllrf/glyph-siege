extends RefCounted
## Which characters the player has ever formed. A small file of its own beside the others of the player.

const Words := preload("res://zaozi/words.gd")
const PATH := "user://zaozi.json"

static var found := {}
static var _loaded := false


## Tests, bots and picture scripts run as the main loop (`-s`). They must not touch the player's own file.
static func _is_ours() -> bool:
	return Engine.get_main_loop().get_script() == null


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	if not _is_ours() or not FileAccess.file_exists(PATH):
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(PATH)) != OK or not parser.data is Dictionary:
		return
	var list: Variant = parser.data.get("found")
	if list is String:
		for word: String in list:
			if Words.WORDS.has(word):
				found[word] = true


## True if the character is new.
static func note(word: String) -> bool:
	load_once()
	if found.has(word):
		return false
	found[word] = true
	if _is_ours():
		var file := FileAccess.open(PATH, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify({"found": "".join(found.keys())}))
			file.close()
	return true
