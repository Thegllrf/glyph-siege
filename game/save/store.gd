extends RefCounted
## The files of the player. They lie in `user://`, which is the folder "glyph-siege" whatever the
## game is called (project.godot, custom_user_dir_name).
##   progress.json  difficulties and records. A cloud save may carry this file alone.
##   settings.json  volume, picture, full screen: they belong to the machine.
##   strokes.json   ink and strokes, written by strokes/book.gd. It belongs into a cloud save too.
##   deeds.json     how often 雨 became a 鸡 and the like, written by finale/deeds.gd. The same.
## Each has a .bak beside it, the version before, for the day when the file turns out damaged.

const PROGRESS := "progress.json"
const SETTINGS := "settings.json"
## Up to 0.9.0 there was one file for everything, in a folder with the title of the game.
const OLD_TITLES := ["汉字机甲", "汉字机甲 试玩版"]
const OLD_FILE := "setup.json"

static var old_home := OS.get_data_dir().path_join("Godot/app_userdata") # Tests choose another.


## {"progress": Dictionary, "settings": Dictionary, "old": whether something comes from the old file}.
## The old file is only read, never changed, and only for what the new files cannot tell.
static func read(folder: String) -> Dictionary:
	var found := {"progress": read_file(folder.path_join(PROGRESS)), "settings": read_file(folder.path_join(SETTINGS)), "old": false}
	for title: String in OLD_TITLES:
		if not found.progress.is_empty() and not found.settings.is_empty():
			break
		var data: Variant = _parse(old_home.path_join(title).path_join(OLD_FILE))
		if data is Dictionary:
			print("Progress or settings taken over from the folder ", title)
			for part: String in ["progress", "settings"]:
				if found[part].is_empty():
					found[part] = data
					found.old = true
	return found


static func write(folder: String, progress: Dictionary, settings: Dictionary) -> void:
	write_file(folder.path_join(PROGRESS), progress)
	write_file(folder.path_join(SETTINGS), settings)


static func read_file(path: String) -> Dictionary:
	var data: Variant = _parse(path)
	if data is Dictionary:
		return data
	data = _parse(path + ".bak")
	if data is Dictionary:
		print(path.get_file(), " is missing or damaged, the version before is used")
		return data
	return {}


## Null if there is no such file or no sense in it.
static func _parse(path: String) -> Variant:
	var parser := JSON.new() # Its static function would report a broken file as an error.
	var text := FileAccess.get_file_as_bytes(path).get_string_from_utf8()
	return parser.data if parser.parse(text) == OK and parser.data is Dictionary else null


## The new text is written beside the file and read again before it takes the place of the old one:
## neither a crash nor a full disk can cost more than the last change.
static func write_file(path: String, data: Dictionary) -> void:
	var text := JSON.stringify(data, "\t")
	if FileAccess.get_file_as_string(path) == text:
		return
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(path + ".new") != text:
		return
	if _parse(path) is Dictionary: # A damaged one must not replace the good one before it.
		DirAccess.rename_absolute(path, path + ".bak")
	DirAccess.rename_absolute(path + ".new", path)
