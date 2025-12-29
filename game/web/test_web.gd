extends SceneTree
## What is different in the browser, tried without one: godot --headless --path game -s res://web/test_web.gd

const Web := preload("res://web/bridge.gd")
const Options := preload("res://setup/options.gd")
const Page := preload("res://credits/page.gd")
const Names := preload("res://core/names.gd")
const Trial := preload("res://trial/trial.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", what)


func _run() -> void:
	_check(not Web.on, "off outside the browser")
	Web.on = true
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	Web.pause()
	_check(app.mode == app.Mode.TITLE and not paused, "nothing to pause on the title")
	_check(Web.is_fresh(), "nothing to lose yet")
	Options.best["馬"] = [1, 0]
	_check(not Web.is_fresh(), "a record is something")
	Options.best["馬"] = [0, 0]
	Web.Book.earned = 1
	_check(not Web.is_fresh(), "ink is something")
	Web.Book.earned = 0
	for slot: RefCounted in [Web.Last.slot, app.Menu.Spelling.slot]:
		slot._state = {"held": 1}
		_check(not Web.is_fresh(), "a game that waits is something")
		slot._state = {}
	_check(Web.is_fresh(), "and without them there is nothing")
	app._action("exit")
	_check(is_instance_valid(app) and not app.is_queued_for_deletion(), "the button beside the sound does not quit")
	Options.values.full = 1
	Options.apply_window()
	_check(not Options.is_full(), "the page has the full screen, not the engine")
	Options.values.full = 0
	app.start(30)
	await process_frame
	Web.pause()
	_check(app.mode == app.Mode.PAUSED and paused, "a hidden tab pauses the fight")
	Web.pause()
	_check(app.mode == app.Mode.PAUSED, "and hiding it again changes nothing")
	app._action("resume")
	_check(app.mode == app.Mode.RUNNING, "the player goes on")
	app.queue_free()
	paused = false
	await process_frame
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	_check(Web.fate() == Web.KEPT, "what is left on the title")
	app.start(app.SIEGE)
	await process_frame
	_check(Web.coming() == 0, "nothing to prepare in the fight")
	_fate()
	app.run._physics_process(99)
	_check(app.siege.step != app.siege.Step.FIGHT and Web.coming() == 2, "the second round in the first break")
	app.queue_free()
	paused = false
	await process_frame
	await _board()
	Web.on = false
	_page()
	print("PASS" if failures == 0 else "FAILED")
	quit(int(failures > 0))


## What is left of the game, in Chinese and in a language with spaces.
func _fate() -> void:
	const Say := preload("res://tongue/say.gd")
	_check(Web.fate() == "第 1 回合还没有存档，难度、纪录和墨都还在。", "nothing is saved in the first round: " + Web.fate())
	Say.code = "de"
	for first: String in ["Runde 1 ist nicht gespeichert, ", "Runde 1 ist nicht gespeichert."]: # The translations end in different ways.
		Say.table = {"第 1 回合还没有存档，": first, Web.KEPT: "Tinte bleibt."}
		_check(Web.fate() == "Runde 1 ist nicht gespeichert. Tinte bleibt.", "two sentences: " + Web.fate())
	Say.code = "zh"
	Say.table = {}
	_check(Web.tongue() == "zh", "without a page it is Chinese")


## What the world board gets to know.
func _board() -> void:
	Web.ended("siege", "車", 0, false, 1, 2, 3.0)
	_check(Web.result.is_empty(), "the game of a script does not count")
	Web.counts = true
	Trial.Tally.Slot.folder = "" # Keeps nothing.
	var app := await _open("res://core/main.tscn")
	_check(Web.place == "title", "the button on the title")
	app.menu.setup.open()
	await process_frame
	await process_frame
	_check(Web.place == "", "none over the settings")
	app.menu.setup.hide()
	app.start(60)
	await process_frame
	_check(Web.place == "", "none in the fight")
	app._action("pause")
	await process_frame
	await process_frame
	_check(Web.place == "pause", "the way back in the pause")
	var hall: Button = app.menu.buttons[app.menu.HALL]
	_check(hall.visible and hall.position.y > app.menu.buttons[app.menu.SETUP].position.y and hall.get_rect().end.y < 900, "its last button leads to the hall")
	app.menu.setup.open()
	await process_frame
	await process_frame
	_check(Web.place == "", "none over the settings there")
	app.menu.setup.hide()
	app._action("resume")
	await process_frame
	await process_frame
	_check(Web.place == "" and not hall.is_visible_in_tree(), "gone when the fight goes on")
	app.run.hurt(99)
	await _wait(1.0)
	_check(app.mode == app.Mode.RESULT and Web.place == "" and Web.result.is_empty(), "the quick game has no board")

	app = await _open("res://core/main.tscn")
	app.start(app.SIEGE)
	await process_frame
	app._reload(0)
	await process_frame
	await process_frame
	_check(Web.result.is_empty(), "a game that was given up has no result")
	app = await _open("res://core/main.tscn")
	Options.tier = 1
	app.start(app.SIEGE)
	await process_frame
	app.run.held = 10
	app.run.kills = 321
	app.run.elapsed = 400.9
	app.run.skipped = -20.0
	app.run.win_siege()
	_check(Web.place == "", "first the last picture")
	await _wait(1.0)
	_check(Web.place == "report", "then the button beside the report")
	var version: String = ProjectSettings.get_setting("application/config/version")
	_check(Web.result == {"mode": "siege", "version": version, "mech": "車", "tier": 1, "won": true, "stage": 10, "kills": 321, "seconds": 420}, "the victory: %s" % Web.result)
	var slip: Node = Web.Copybook.slip(self)
	_check(slip != null, "the ink")
	if slip:
		slip.page.show()
		await process_frame
		await process_frame
		_check(Web.place == "" and Web.result, "none over 永字八法")
		slip.page.hide()
		await process_frame
		await process_frame
		_check(Web.place == "report", "and it comes back")
	app.run.go_on()
	await process_frame
	await process_frame
	_check(Web.place == "" and Web.result.is_empty(), "the fight goes on")
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(0)
	app.siege.leave()
	await process_frame
	app.run.held = 12
	app.run.invulnerable = 0.0
	app.run.lose_core()
	await _wait(1.0)
	_check(Web.place == "report" and Web.result.stage == 12 and Web.result.won, "without end: still a victory, with more rounds: %s" % Web.result)
	Options.tier = 0

	for kind: String in ["write", "train"]:
		Trial.kind = kind
		app = await _open("res://trial/trial.tscn")
		_check(Web.place == "" and Web.result.is_empty(), "nothing left of the game before")
		app._action("pause")
		var ids: Array = app.page.doors().map(func(door: Dictionary) -> String: return door.id)
		_check(Web.place == "pause" and ids == ["resume", "again", "sound", "leave", "hall"], "the way back in the pause of the short game: %s" % [ids])
		_check(app.page.doors()[-1].box.end.y < 900, "inside the picture")
		app._action("resume")
		_check(Web.place == "", "gone in the fight")
		app.run.number = 2
		app.run.kills = 45
		app.run.clock = 99.5
		app.run.finish(kind == "train")
		_check(Web.place == "report" and Web.result == {"mode": kind, "version": version, "mech": Trial.mech, "tier": 0, "won": kind == "train", "stage": 2, "kills": 45, "seconds": 99}, "the short game: %s" % Web.result)
		app._go("")
		_check(Web.place == "" and Web.result.is_empty(), "gone with the report")
		await process_frame
		await process_frame
	await _open("")
	Web.counts = false


## In place of the scene that is there.
func _open(path: String) -> Node:
	if current_scene:
		current_scene.queue_free()
		current_scene = null
	paused = false
	await process_frame
	if path == "":
		return null
	var scene: Node = load(path).instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	await process_frame
	return scene


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _page() -> void:
	var text := FileAccess.get_file_as_string("res://web/page.html")
	for word: String in ["battle.pause", "battle.shown", "fill, isFull", "noindex", "touch, edges", "lean: 0", "battle.info", "上次内存不够", "请把手机横过来", "添加到主屏幕。那边的进度从头算", "关掉静音模式", "navigator.storage.persist()", "battle.fresh", Names.SUBTITLE, "licences/godot.txt", "licences/fonts.txt"]:
		_check(text.contains(word), "the page has " + word)
	_check(not text.contains("://") and text.count("{{BOARD}}") == 1 and text.count("{{COUNTER}}") == 1, "the page asks no other address but the world board and the counter of visits")
	_check(text.contains("if (location.origin === '{{SITE}}') addEventListener('load', () => {\n\tconst tag") and text.contains("spa: false"), "visits are counted at the real address only, after everything else, and once")
	_check(text.count("{{HALL}}") == 3 and text.contains("← 返回游戏厅") and text.contains("studio-logo.webp"), "the way back: the words, the sign of the studio and the pause")
	for word: String in ["上世界榜", "世界榜", "从榜上撤下我", "只提交昵称和这局成绩", "再试一次", "PATIENCE = 8000", "stand, hall, move"]:
		_check(text.contains(word), "the world board has " + word)
	for word: String in ["{{WORDS}}", "{{TONGUES}}", "'lang'", "localStorage.setItem(TONGUE", "navigator.languages", "battle.hear?.()", "tongue: preferred(), speak"]:
		_check(text.contains(word), "the languages have " + word)
	for word: String in ["innerHTML", "insertAdjacentHTML", "document.write"]:
		_check(not text.contains(word), "names of players are never read as HTML: " + word)
	for line: String in Page.CREDITS[0][1].split("\n").slice(0, 2):
		_check(text.contains(line), "the page says as the credits do: " + line)
