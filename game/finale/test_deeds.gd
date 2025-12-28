extends SceneTree
## 雨 becomes a 鸡, 奶奶 blows up: counted in the siege, added up over all of them, told in the report.
## godot --headless --fixed-fps 60 --path game -s res://finale/test_deeds.gd
const Deeds := preload("res://finale/deeds.gd")
const Strip := preload("res://finale/deeds_strip.gd")
const State := preload("res://last/state.gd")
const Page := preload("res://touch/page.gd")

var checks := 0
var failures := 0
var app: Node


func _initialize() -> void:
	_test.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAILED ", label)


func open() -> void:
	paused = false
	if app:
		app.queue_free()
		await process_frame
	seed(3)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.start(app.SIEGE)


## One rare guest comes and is hit until it is gone. `leave`: it goes away on its own as soon as it has changed.
func meet(glyph: String, leave := false) -> void:
	app.waves.schedule.active = glyph
	app.waves._spawn_rare(glyph)
	var unit: Node3D = app.waves.rare
	for i in 30:
		if not is_instance_valid(unit) or not unit.alive:
			return
		if leave and unit.glyph != glyph:
			unit._finish(false)
			return
		unit._clock = 9.0 # Nothing guards it any more.
		unit.take_hit(1)


func strips() -> Array:
	return app.overlay.find_children("Deeds", "Control", true, false).filter(func(node: Node) -> bool: return node.get_script() == Strip and not node.is_queued_for_deletion())


func lose() -> void:
	app.run.invulnerable = 0.0
	app.siege.keep.hurt(9999)


func numbers() -> Array:
	return app.deeds.rows().map(func(row: Array) -> Array: return [row[0].id, row[1], row[2]])


func _test() -> void:
	var temporary := DirAccess.create_temp("deeds")
	var player: String = Deeds.Slot.folder
	check(not Deeds.Slot.open() and player == "user://", "a script never touches the file of the player")

	# The first siege of all, and nobody was met: no empty strip.
	Deeds.Slot.folder = temporary.get_current_dir()
	await open()
	check(app.deeds.rows().is_empty(), "nothing to tell yet")
	lose()
	check(app.run.finished and strips().is_empty(), "no strip without a deed")

	await open()
	meet("雨")
	meet("奶奶")
	meet("熙", true)
	check(app.deeds.counts == {"chick": 1, "granny": 1, "imp": 1}, "one of each: %s" % app.deeds.counts)
	app.waves.schedule.active = "奶奶"
	app.waves._spawn_rare("奶奶")
	app.waves.rare._finish(false)
	check(app.deeds.counts.granny == 1, "奶奶 who goes home did not blow up")
	meet("雨", true)
	check(app.deeds.counts.chick == 2, "雨 became a 鸡, though that one got away")
	# 鸡 lands on the player.
	app.waves.schedule.active = "雨"
	app.waves._spawn_rare("雨")
	app.waves.rare.pecking = true
	app.run.hurt_feedback.emit(true)
	check(not app.deeds.counts.has("pecked"), "a blocked hit does not count")
	app.run.hurt_feedback.emit(false)
	app.run.hurt_feedback.emit(false)
	check(app.deeds.counts.pecked == 1, "one landing makes dizzy once")
	check(Deeds.slot.look().is_empty(), "nothing is added up before the end")

	# The save of a break takes the counts along.
	var saved: Dictionary = State._values(app.deeds, [])
	check(saved.counts == app.deeds.counts and saved.has("_added") and State.owners(app).has("deeds"), "the save of a break knows them: %s" % saved)
	app.deeds.counts = {}
	State._give(app.deeds, saved)
	check(app.deeds.counts == {"chick": 2, "granny": 1, "imp": 1, "pecked": 1}, "and gives them back")

	# A victory, then the endless rounds: nothing is added twice.
	app.run.win_siege()
	check(strips().size() == 1 and numbers() == [["chick", 2, 2], ["granny", 1, 1], ["imp", 1, 1], ["pecked", 1, 1]], "the report of the victory: %s" % [numbers()])
	check(strips()[0]._rows == app.deeds.rows(), "the strip shows the same")
	app.run.go_on()
	await process_frame
	check(strips().is_empty(), "it goes with the report")
	app.siege.bazaar.closed.emit()
	meet("奶奶")
	lose()
	check(strips().size() == 1 and numbers() == [["chick", 2, 2], ["granny", 2, 2], ["imp", 1, 1], ["pecked", 1, 1]], "the endless rounds: %s" % [numbers()])

	# The next siege, after the game was closed: this one apart from all.
	Deeds.slot._loaded = false
	await open()
	meet("雨")
	lose()
	check(numbers() == [["chick", 1, 3], ["granny", 0, 2], ["imp", 0, 1], ["pecked", 0, 1]], "in all: %s" % [numbers()])

	# A damaged file costs the sums, not the game.
	var file := FileAccess.open(temporary.get_current_dir().path_join(Deeds.FILE), FileAccess.WRITE)
	file.store_string("{")
	file.close()
	DirAccess.remove_absolute(temporary.get_current_dir().path_join(Deeds.FILE + ".bak"))
	Deeds.slot._loaded = false
	check(Deeds.slot.look().is_empty() and not Deeds.fits({"chick": -1}) and not Deeds.fits({"chick": "x"}), "a damaged file")

	_room()
	app.queue_free()
	Deeds.Slot.folder = ""
	await process_frame
	print("Deeds checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)


## Everything stays in its cell, on the computer and on the smallest phone, after a very long time too.
func _room() -> void:
	var font: Font = app.run.get_node("HUD").get_theme_default_font()
	var wide := func(text: String, px: int) -> float: return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	for deed: Dictionary in Deeds.LIST:
		var room := Strip.CELL - Strip.EDGE - Strip.SEAL * 2.0 - Strip.GAP - 4.0
		check(wide.call(deed.says, 20) + 9 + wide.call("99", 34) <= room, deed.says + " fits")
		check(wide.call("累计 9999 " + deed.unit, 19) <= room, deed.says + ": the sum fits")
		check(wide.call(deed.says, Page.SMALL) <= (1600.0 - 860.0 - 56.0 - 24.0) / 4.0 - 8.0, deed.says + " fits on a phone")
