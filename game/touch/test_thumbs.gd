extends SceneTree
## The phone, tried with fingers: godot --headless --fixed-fps 60 --path game -s res://touch/test_thumbs.gd

const Touch := preload("res://touch/touch.gd")
const Page := preload("res://touch/page.gd")
const Options := preload("res://setup/options.gd")
const Book := preload("res://strokes/book.gd")
const Aim := preload("res://aim/aim.gd")
const Say := preload("res://tongue/say.gd")
var failures := 0
var app: Node
var layer: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", what)


func _run() -> void:
	_check(not Touch.on, "off on a computer")
	_check(Touch.edges() == Vector4.ZERO, "no notch without a page")
	root.size = Vector2i(1688, 780)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app # The page with the languages lies on it.
	layer = Touch.new()
	app.add_child(layer)
	await _wait(3)
	_check(absf(root.get_visible_rect().size.x - 1947.7) < 1.0, "the picture is as wide as the phone, %s" % root.get_visible_rect().size)
	_check(app.menu.global_position.x > 2000.0 and app.menu.visible, "the page for the computer works out of sight")
	_check(layer.pad == null, "nothing to steer on the title")
	_words()
	await _title()
	app.waves.set_physics_process(false)
	await _wait(3)
	var pad: Control = layer.pad
	_check(pad.visible, "the fight has the thumbs")
	_check(not app.tiles.is_visible_in_tree() and not app.siege.bar.is_visible_in_tree() and not app.forge.belt.is_visible_in_tree(), "the small widgets are gone")
	_check(app.radar.is_visible_in_tree(), "the radar is still there")
	for wide in [667 * 2, 1688, 1830]:
		root.size = Vector2i(wide, 375 * 2 if wide < 1400 else 780)
		if not app.siege.bag.count("type"):
			app.siege.bag.add("type")
		await _wait(2)
		var boxes: Array = pad._boxes.values()
		var screen := Rect2(Vector2.ZERO, pad.size)
		for i in boxes.size():
			_check(screen.encloses(boxes[i]) and minf(boxes[i].size.x, boxes[i].size.y) >= pad.KEY, "button %d on %d" % [i, wide])
			for j in i:
				_check(not boxes[i].intersects(boxes[j]), "buttons %d and %d on %d" % [i, j, wide])
	root.size = Vector2i(1688, 780)
	await _wait(2)
	var often: int = await _painted(pad)
	_check(often > 0 and often < 8, "the plates of the fight are painted %d times in 30 pictures" % often)
	await _steer(pad)
	await _strike(pad)
	await _aim(pad)
	await _leave(pad)
	await _between()
	await _end()
	_letters()
	app.queue_free()
	paused = false
	await _wait(2)
	print("PASS" if failures == 0 else "FAILED")
	quit(int(failures > 0))


## No text that a phone shows names a key.
func _words() -> void:
	var keys := RegEx.create_from_string("按 ?([0-9A-Z]|空格|回车|对应键)|鼠标|空格|回车|右键|左键")
	for path in ["items/catalog.gd", "bazaar/intel/rounds.gd", "core/main.gd", "specials/peck.gd"]:
		var code: String = load("res://" + path).source_code
		for line in code.split("\n"):
			var part := line.get_slice("#", 0)
			_check(keys.search(Page.plain(part)) == null, "%s: %s" % [path, part.strip_edges()])
	for key: String in Page.FINGER:
		_check(["items/catalog.gd", "bazaar/intel/rounds.gd", "specials/peck.gd"].any(func(path: String) -> bool: return key in load("res://" + path).source_code), "nobody says any more: " + key)
	# What is translated is the whole sentence, so it has to stand somewhere as it is for a finger.
	var texts := RegEx.create_from_string("\"([^\"]*)\"")
	for path in ["items/catalog.gd", "bazaar/intel/rounds.gd", "core/main.gd", "specials/peck.gd"]:
		for one in texts.search_all(load("res://" + path).source_code):
			var said := Page.plain(one.get_string(1))
			_check(said == one.get_string(1) or said in Page.SAID or said in Page.FINGER.values(), "not among the sentences for a finger: " + said)
	Say.code = "en"
	Say.table = {"按 F 切回": "Press F", "点「视角」切回": "Tap View", "完成": "Done"}
	Page.point()
	_check(Say.of("按 F 切回") == "Tap View" and Say.of("完成") == "Done", "a translated sentence names a finger too")
	var shape: Array = Page.broken(app.menu.get_theme_default_font(), "one two three four five six", 40, 200.0, 90.0)
	_check(shape[1].size() > 1 and shape[0] >= Page.LEAST and shape[0] * shape[1].size() * Page.PITCH <= 90.0, "a long word takes a second line, %s" % [shape])
	Say.use("zh")


## The page that is open. Never two of them.
func _page() -> Control:
	var open: Array = layer.pages.filter(func(page: Control) -> bool: return page.visible)
	_check(open.size() == 1, "one page, not %d" % open.size())
	return open[-1] if open else layer.pages[0]


## Everything on a page is large enough for a thumb, apart from the others and clear of notch and home bar.
func _roomy(what: String) -> void:
	for edge: Vector4 in [Vector4.ZERO, Vector4(136, 0, 136, 48)]:
		Touch.notch = edge
		await _wait(3)
		var page := _page()
		var safe := Rect2(edge.x, 0, page.size.x - edge.x - edge.z, page.size.y - edge.w)
		var keys: Array = page._boxes.keys()
		_check(not keys.is_empty(), what + " can be pressed")
		for i in keys.size():
			var box: Rect2 = page._boxes[keys[i]]
			var least := 60.0 if keys[i].begins_with("item") else 100.0
			_check(safe.encloses(box) and minf(box.size.x, box.size.y) >= least, "%s: %s %s" % [what, keys[i], box])
			for j in i:
				_check(not box.intersects(page._boxes[keys[j]]), "%s: %s and %s" % [what, keys[i], keys[j]])
	Touch.notch = Vector4.ZERO
	await _wait(2)


## Every plate takes new memory on the graphics card, so a page that rests is painted seldom and one that moves always.
func _painted(view: Control) -> int:
	var count := [0]
	var add := func() -> void: count[0] += 1
	view.draw.connect(add)
	await _wait(30)
	view.draw.disconnect(add)
	return count[0]


func _press(key: String) -> void:
	await _wait(20) # The pages of the game do not listen in the first quarter of a second.
	var page := _page()
	_check(page._boxes.has(key), "there is a button " + key)
	if page._boxes.has(key):
		OS.delay_msec(maxi(0, page.GUARD + 20 - (Time.get_ticks_msec() - page._since)))
		_tap(page._boxes[key].get_center())
	await _wait(2)


func _title() -> void:
	Book.folder = "" # Nothing is saved.
	Book.practised(8)
	Book.earn(100)
	await _roomy("title")
	await _press("馬")
	_check(app.selected == "馬", "another mech")
	await _press("車")
	await _press("level")
	_check(layer.pages[3]._say != "" and Options.tier == 0, "a closed difficulty says why")
	await _press("tongue")
	_check(app.has_node("Tongues"), "the languages from the title")
	await _wait(25)
	app.get_node("Tongues").choose(Say.LIST.size())
	await _press("setup")
	_check(_page() == layer.pages[4], "the settings are open")
	await _roomy("settings")
	var before: int = Options.values.music
	var track: Rect2 = _page()._tracks.music
	OS.delay_msec(320)
	_tap(Vector2(track.position.x + track.size.x * 0.4, track.get_center().y))
	await _wait(2)
	_check(Options.values.music == 40, "a volume follows the finger, %d" % Options.values.music)
	app.menu.setup._change("music", before)
	await _press("shake:0")
	_check(Options.values.shake == 0, "a switch")
	await _press("shake:1")
	await _press("credits")
	_check(_page() == layer.pages[6], "the names")
	await _press("leaf")
	await _roomy("names")
	for i in 60: # The licences are laid out in a thread.
		await _wait(1)
	var box: Rect2 = _page()._boxes.words
	OS.delay_msec(320)
	_finger(3, box.get_center(), true)
	_drag(3, box.get_center() - Vector2(0, 140))
	await _wait(2)
	_check(absf(_page()._label.get_v_scroll_bar().value - 100.0) < 2.0, "the text follows the finger, %.1f" % _page()._label.get_v_scroll_bar().value)
	_finger(3, box.get_center() - Vector2(0, 140), false)
	await _press("done")
	_check(_page() == layer.pages[4], "back to the settings")
	await _press("done")
	await _press("strokes")
	_check(_page() == layer.pages[5], "永字八法 is open")
	await _roomy("strokes")
	await _press("捺")
	var level := Book.level("捺")
	await _press("learn")
	_check(Book.level("捺") == level + 1, "a stroke is practised")
	await _press("back")
	_check(Book.level("捺") == level, "and taken back")
	await _press("done")
	app.get_node("Feel").set_process(false) # As when the start waited for files: what comes next is made after the pad.
	await _press("long")
	_check(app.siege != null and _page() == layer.pages[1], "the ten rounds begin with a gift for the whole 永")
	_check(layer.pad != null and layer.pad._next == null, "the pad is there first")
	app.get_node("Feel").set_process(true)
	await _roomy("gift")
	await _press("2")
	_check(app.siege.bag.owned().size() == 1 and app.mode == app.Mode.RUNNING, "it is taken, and the fight begins")
	await _wait(3)
	_check(layer.pad._next != null and not layer.pad._next.is_visible_in_tree(), "the pad tells what comes next, and the small one is gone")


## Upgrades and shop after the first round.
func _between() -> void:
	var siege: Node = app.siege
	siege.track.gain(60)
	app.forge.credit(3000)
	for i in 5:
		app.forge.wheel.gain(i, 6)
	app.run.elapsed = app.run.Schedule.ends(1) - 0.05
	await _wait(60)
	_check(_page() == layer.pages[1], "a level comes first")
	await _roomy("upgrades")
	for i in 12:
		if siege.step != siege.Step.LEVEL:
			break
		await _press("0")
		await _wait(20)
	_check(siege.step == siege.Step.SHOP and _page() == layer.pages[0], "then the shop")
	await _roomy("shop")
	await _wait(60)
	var often: int = await _painted(_page())
	_check(often > 0 and often < 5, "a shop that rests is painted %d times in 30 pictures" % often)
	siege.bazaar._beats["poor"] = [0.4, 0.4]
	often = await _painted(_page())
	_check(often > 20, "a shop that says no is painted %d times in 30 pictures" % often)
	var money: int = app.forge.wallet
	await _press("buy0")
	_check(siege.stall.offers[0].sold and app.forge.wallet < money, "something is bought")
	await _press("lock1")
	_check(siege.stall.offers[1].locked, "something is kept")
	await _press("reroll")
	_check(not siege.stall.offers[0].sold and siege.stall.offers[1].locked, "new offers beside it")
	await _press("five")
	await _roomy("elements")
	var held: int = app.forge.wheel.held[0]
	await _press("sell0")
	_check(app.forge.wheel.held[0] == held - 1, "a token is sold")
	await _press("gear")
	await _roomy("items")
	await _press("item0")
	_check(_page()._item == 0, "an item says what it does")
	await _press("go")
	_check(app.mode == app.Mode.RUNNING, "the next round")
	app._open_shop()
	await _wait(3)
	await _press("brief")
	await _roomy("what comes")
	await _press("go")
	_check(app.mode == app.Mode.RUNNING, "back in the fight")


func _end() -> void:
	app.run.win_siege()
	var report: Control = layer.pages[2]
	var steps := {}
	for i in 500:
		await _wait(1)
		if report.visible:
			_check(report.modulate == app.run.get_node("HUD").modulate, "the report comes in smoothly")
			steps[report.modulate.a] = true
	_check(steps.size() > 10, "it comes in with %d steps" % steps.size())
	_check(_page() == layer.pages[2], "the report")
	await _roomy("report")
	await _press("strokes")
	_check(_page() == layer.pages[5], "永字八法 from the report")
	await _press("done")
	_check(_page() == layer.pages[2], "and back")
	await _press("on")
	_check(app.run.endless and app.mode in [app.Mode.RUNNING, app.Mode.PREP], "the endless rounds")


## A size of the large font from about 65 on takes 2 MB for good. Below 150 the pages share one.
func _letters() -> void:
	var font: FontFile = load("res://fonts/serif.otf")
	for size in font.get_size_cache_list(0):
		if size.x > 64 and size.x <= Page.SHARED.y and font.get_texture_count(0, size):
			_check(size.x in [Page.LETTER, 96], "letters of size %d" % size.x) # 96: core/drive/pops.gd.
	Touch.forget_letters()
	for i in font.get_cache_count():
		_check(font.get_size_cache_list(i).is_empty(), "the next title begins without them")


func _steer(pad: Control) -> void:
	var start: Vector3 = app.pilot.global_position
	_finger(4, Vector2(400, 600), true)
	await _wait(3)
	_check(app.pilot.global_position == start, "the thumb alone does not move it")
	_drag(4, Vector2(470, 600))
	await _wait(2)
	var slow := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_check(slow.x > 0.2 and slow.x < 0.95 and slow.y == 0.0, "half way is slower, %s" % slow)
	_drag(4, Vector2(700, 600))
	await _wait(10)
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down").is_equal_approx(Vector2.RIGHT), "full speed")
	_check(app.pilot.global_position.x > start.x and is_equal_approx(app.pilot.global_position.z, start.z), "to the right")
	_drag(4, Vector2(640, 600))
	await _wait(2)
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down").x > 0.0, "the stick has followed the thumb")
	_drag(4, Vector2(500, 600))
	await _wait(2)
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down").x < 0.0, "and turns after a short way")


## The left thumb is still down.
func _strike(pad: Control) -> void:
	var before: int = app.siege.edict.charges
	_finger(7, pad._boxes.strike.get_center(), true)
	await _wait(2)
	_finger(7, pad._boxes.strike.get_center(), false)
	await _wait(2)
	_check(before > 0 and app.siege.edict.charges == before - 1, "a second finger releases the strike")
	_check(Input.is_action_pressed("move_left"), "while the first one goes on steering")
	_finger(4, Vector2(500, 600), false)
	await _wait(2)
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down") == Vector2.ZERO, "lifted: it stands")
	var wide: bool = app.pilot.wide
	_tap(pad._boxes.view.get_center())
	await _wait(2)
	_check(app.pilot.wide != wide, "the other view")


func _aim(pad: Control) -> void:
	_finger(2, Vector2(1300, 500), true)
	_drag(2, Vector2(1300, 400))
	await _wait(1)
	_check(pad._aim.finger < 0, "no right stick while the mech aims by itself")
	_finger(2, Vector2(1300, 400), false)
	Aim.manual = true
	_finger(2, Vector2(1300, 500), true)
	_drag(2, Vector2(1300, 480))
	await _wait(1)
	_check(Aim.hand.y < 0.0 and not Aim.trigger, "a little: it only aims")
	_drag(2, Vector2(1300, 400))
	await _wait(1)
	_check(Aim.hand.is_equal_approx(Vector2.UP * Aim.hand.length()) and Aim.trigger, "more: it fires")
	_finger(2, Vector2(1300, 400), false)
	await _wait(1)
	_check(Aim.hand == Vector2.ZERO and not Aim.trigger, "lifted: it stops")
	Aim.manual = false


func _leave(pad: Control) -> void:
	_finger(4, Vector2(400, 600), true)
	_drag(4, Vector2(600, 600))
	await _wait(2)
	_tap(pad._boxes.items.get_center())
	await _wait(3)
	_check(app.mode == app.Mode.WORKSHOP and not pad.visible, "the page with the items")
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down") == Vector2.ZERO, "a finger left on the glass does not steer on")
	_finger(4, Vector2(600, 600), false)
	app._close_shop()
	await _wait(3)
	_check(pad.visible and app.mode == app.Mode.RUNNING, "back to the fight")
	_tap(pad._boxes.pause.get_center())
	await _wait(3)
	_check(app.mode == app.Mode.PAUSED and _page() == layer.pages[3], "pause")
	await _roomy("pause")
	await _press("resume")
	_check(app.mode == app.Mode.RUNNING, "a finger presses the buttons of a page")


func _tap(at: Vector2) -> void:
	_finger(9, at, true)
	_finger(9, at, false)


func _finger(index: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)


func _drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
		await process_frame
