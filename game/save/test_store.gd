extends SceneTree
## Progress and settings on the disk: the first start, the move from the folder of 0.9.0, damaged files.
## Everything happens in a temporary folder.
## godot --headless --path game -s res://save/test_store.gd
const Store := preload("res://save/store.gd")
const Options := preload("res://setup/options.gd")
const OLD := "{\"music\": 30, \"full\": 1, \"tier\": 1, \"車 round\": 10, \"車 wins\": 2, \"馬 困难 round\": 4}"

var checks := 0
var failures := 0
var home := ""
var folder := ""


func _initialize() -> void:
	_test.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAILED ", label)


func put(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


## An empty disk, with the file of 0.9.0 if there is a text for it.
func disk(old := "", title := "汉字机甲") -> void:
	for path: String in [folder, home.path_join("汉字机甲"), home.path_join("汉字机甲 试玩版")]:
		DirAccess.make_dir_recursive_absolute(path)
		for name in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(name))
	if old != "":
		put(home.path_join(title).path_join("setup.json"), old.to_utf8_buffer())


## As if the game was started.
func start() -> void:
	Options.values = {}
	Options.best = {}
	Options.higher = {}
	Options._loaded = false
	Options.load_once()


func _test() -> void:
	check(OS.get_user_data_dir().get_file() == "glyph-siege-dev", "tests have a folder of their own: " + OS.get_user_data_dir())
	check(ProjectSettings.get_setting("application/config/custom_user_dir_name") == "glyph-siege", "the folder of the players never changes")
	check(ProjectSettings.get_setting("application/config/use_custom_user_dir"), "and is used")
	check(Store.old_home == OS.get_data_dir() + "/Godot/app_userdata", "where 0.9.0 kept it")
	var temporary := DirAccess.create_temp("glyph-siege")
	home = temporary.get_current_dir()
	folder = home.path_join("new")
	Store.old_home = home
	Options.folder = folder
	var progress := folder.path_join(Store.PROGRESS)
	var settings := folder.path_join(Store.SETTINGS)
	var old := home.path_join("汉字机甲/setup.json")

	disk()
	start()
	check(Options.values == Options.DEFAULTS and Options.best["車"] == [0, 0], "nothing there: the defaults")
	check(DirAccess.get_files_at(folder).is_empty(), "and nothing is written yet")

	disk(OLD)
	start()
	check(Options.best["車"] == [10, 2] and Options.higher["馬 困难"] == [4, 0] and Options.is_open(1) and Options.tier == 1, "an old file: records and difficulties are kept")
	check(Options.values.music == 30 and Options.values.full == 1 and Options.values.sound == 100, "and the settings")
	check(text(old) == OLD, "the old file stays as it was")
	check(text(progress).contains("\"車 wins\": 2") and not text(progress).contains("music") and not text(progress).contains("full"), "the progress holds nothing about the machine")
	check(text(settings).contains("\"music\": 30") and not text(settings).contains("車") and not text(settings).contains("tier"), "the settings hold no progress")
	DirAccess.remove_absolute(old)
	start()
	check(Options.best["車"] == [10, 2] and Options.values.music == 30, "the old file is not needed any more")

	disk(OLD, "汉字机甲 试玩版")
	start()
	check(Options.best["車"] == [10, 2], "the file of the trial version")

	for damaged: String in ["{\"車 wins\": 2", "[]", "null"]:
		disk(damaged)
		start()
		check(Options.values == Options.DEFAULTS and Options.best["車"] == [0, 0] and text(old) == damaged, "a damaged old file: " + damaged)

	disk(OLD)
	put(progress, "{\"車 round\": 3}".to_utf8_buffer())
	put(settings, "{\"music\": 80}".to_utf8_buffer())
	start()
	check(Options.best["車"] == [3, 0] and Options.values.music == 80 and Options.values.full == 0, "both present: only the new ones count")

	disk()
	start()
	Options.begin_round("炮", 1)
	Options.begin_round("炮", 2)
	check(text(progress + ".bak").contains("\"炮 round\": 1") and text(progress).contains("\"炮 round\": 2"), "the version before is kept")
	var zeros := PackedByteArray()
	zeros.resize(200)
	for damaged: PackedByteArray in [PackedByteArray(), zeros, "{\"炮 rou".to_utf8_buffer(), PackedByteArray([123, 255, 254, 7])]:
		put(progress, damaged)
		start()
		check(Options.best["炮"] == [1, 0], "a damaged file: the version before")
	Options.begin_round("炮", 5)
	check(text(progress).contains("\"炮 round\": 5") and text(progress + ".bak").contains("\"炮 round\": 1"), "a damaged file does not replace the good one before it")
	DirAccess.remove_absolute(progress) # As after a crash between the two renames.
	start()
	check(Options.best["炮"] == [1, 0], "a missing file: the version before")
	put(progress, zeros)
	put(progress + ".bak", zeros)
	start()
	check(Options.best["炮"] == [0, 0] and Options.values == Options.DEFAULTS, "both damaged: from the beginning")
	disk(OLD)
	put(progress, zeros)
	put(settings, "{\"music\": 80}".to_utf8_buffer())
	start()
	check(Options.best["車"] == [10, 2] and Options.values.music == 80, "or from the old file, if there is one")

	disk()
	start()
	Options.save()
	var written := FileAccess.get_modified_time(progress)
	OS.delay_msec(1100)
	Options.values.music = 10
	Options.save()
	check(FileAccess.get_modified_time(progress) == written, "a change of the volume does not touch the progress")
	check(Array(DirAccess.get_files_at(folder)).all(func(name: String) -> bool: return not name.ends_with(".new")), "nothing is left over")

	put(folder.path_join("none"), PackedByteArray())
	Store.write(folder.path_join("none"), {}, {}) # A place where nothing can be written.
	Options.folder = ""
	Options.save()
	print("Store checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)
