extends SceneTree
## Portable input checks, then open the manual through the actual siege scene.
const Bazaar := preload("res://bazaar/panel.gd")
const Manual := preload("res://bazaar/manual.gd")
const Catalog := preload("res://items/catalog.gd")
const Data := preload("res://bazaar/tests/data.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func key(code: Key, echo := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = code
		event.echo = echo and down
		root.push_input(event, true)


func click(panel: Control, at: Vector2) -> void:
	var viewport := panel.get_viewport()
	var position := panel.global_position + at * panel.size / Bazaar.FRAME
	var motion := InputEventMouseMotion.new()
	motion.position = position
	viewport.push_input(motion, true)
	for down in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.position = position
		button.pressed = down
		viewport.push_input(button, true)


func settle() -> void:
	await create_timer(0.32, true).timeout


func _run() -> void:
	paused = true
	for dimensions in [Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(3440, 1440)]:
		var viewport := SubViewport.new()
		viewport.size = dimensions
		root.add_child(viewport)
		var panel := Bazaar.new()
		viewport.add_child(panel)
		var manual := panel._manual
		var seen := []
		panel.closed.connect(func(): seen.append("close"))
		panel.sell.connect(func(_i, _all): seen.append("sell"))
		panel.buy.connect(func(_i): seen.append("buy"))
		panel.present(Data.overview())
		click(panel, Vector2(117, 480))
		check(manual.page == 5, "opening guard")
		await settle()
		for i in 10:
			click(panel, Vector2(117 + 70 * i, 480))
			check(manual.page == i + 1 and manual.current == 5, "page %d at %s" % [i + 1, dimensions])
		for i in 5:
			click(panel, Manual.CHART.position + Manual.Compass.point(i))
			check(manual.selected == i, "star button %d at %s" % [i, dimensions])
			var other := (i + 3) % 5
			click(panel, Manual.token_box(other).get_center() + Vector2(0, 57))
			check(manual.selected == other, "inventory button over old sale area")
		check(seen.is_empty(), "no shopping from the manual")
		click(panel, Bazaar.CLOSE.get_center())
		check(seen == ["close"], "resume still clickable")
		panel.present(Data.early())
		click(panel, panel._boxes["Sell0"].get_center())
		click(panel, panel._boxes["Buy0"].get_center())
		check(seen == ["close", "sell", "buy"], "shop hit areas restored")
		viewport.queue_free()
		await process_frame
	paused = false
	for id: String in Catalog.ITEMS:
		check(Catalog.lines(id).size() <= 4, "all effects fit " + id)
	var app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	key(KEY_ENTER)
	key(KEY_V)
	var manual: RefCounted = app.siege.bazaar._manual
	app.forge.stock[0] = 6
	app.forge.wallet = 321
	key(KEY_TAB)
	var before: float = app.run.elapsed
	key(KEY_E)
	check(manual.page == 1, "held key blocked on open")
	await settle()
	key(KEY_Q)
	check(manual.page == 10, "wrap backwards to the boss")
	key(KEY_E)
	key(KEY_RIGHT)
	key(KEY_RIGHT, true)
	check(manual.page == 2, "wrap forwards, ignore repeats")
	key(KEY_HOME)
	check(manual.page == 1, "return to current")
	for i in 5:
		key(Manual.ELEMENT_KEYS[i])
		check(manual.selected == i, "inspect by hotkey")
	for code in [KEY_2, KEY_R, KEY_SPACE, KEY_G]:
		key(code)
	check(app.forge.wallet == 321 and app.forge.stock[0] == 6, "no sale, reroll or purchase")
	check(app.forge.active == 3 and app.siege.edict.charges == 1 and app.selected == "車", "battle loadout intact")
	check(paused and app.run.elapsed == before, "frozen while reading")
	key(KEY_LEFT)
	key(KEY_TAB)
	check(not paused and app.mode == app.Mode.RUNNING, "Tab resumes")
	key(KEY_TAB)
	check(manual.page == 1 and manual.current == 1, "reopen on current page")
	key(KEY_ESCAPE)
	app.queue_free()
	await process_frame
	print("Manual: %d checks, %d failed" % [checks, failures])
	quit(int(failures > 0))
