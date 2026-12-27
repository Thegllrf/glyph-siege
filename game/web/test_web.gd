extends SceneTree
## What is different in the browser, tried without one: godot --headless --path game -s res://web/test_web.gd

const Web := preload("res://web/bridge.gd")
const Options := preload("res://setup/options.gd")
const Page := preload("res://credits/page.gd")
const Names := preload("res://core/names.gd")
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
	app.start(app.SIEGE)
	await process_frame
	_check(Web.coming() == 0, "nothing to prepare in the fight")
	app.run._physics_process(99)
	_check(app.siege.step != app.siege.Step.FIGHT and Web.coming() == 2, "the second round in the first break")
	app.queue_free()
	paused = false
	Web.on = false
	await process_frame
	_page()
	print("PASS" if failures == 0 else "FAILED")
	quit(int(failures > 0))


func _page() -> void:
	var text := FileAccess.get_file_as_string("res://web/page.html")
	for word: String in ["battle.pause", "battle.shown", "fill, isFull", "noindex", "touch, edges", "lean: 0", "battle.info", "上次内存不够", "请把手机横过来", "添加到主屏幕。那边的进度从头算", "关掉静音模式", "navigator.storage.persist()", "battle.fresh", Names.SUBTITLE, "licences/godot.txt", "licences/fonts.txt"]:
		_check(text.contains(word), "the page has " + word)
	_check(not text.contains("://"), "the page asks no other address")
	for line: String in Page.CREDITS[0][1].split("\n").slice(0, 2):
		_check(text.contains(line), "the page says as the credits do: " + line)
