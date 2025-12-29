extends SceneTree
## Pictures of the shop with made-up data, in a real window:
## godot --path game --resolution 1280x720 -s res://bazaar/tests/preview_bazaar.gd -- <folder>
## The game draws in 1600 x 900 and the window scales it, so the pictures are scaled to the window the same way.
const Bazaar := preload("res://bazaar/panel.gd")
const Data := preload("res://bazaar/tests/data.gd")
const Catalog := preload("res://items/catalog.gd")

var folder: String
var panel := Bazaar.new()


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	if OS.get_environment("TONGUE"):
		preload("res://tongue/say.gd").use(OS.get_environment("TONGUE"))
	_run.call_deferred()


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var window := DisplayServer.window_get_size()
	if picture.get_size() != window:
		picture.resize(window.x, window.y, Image.INTERPOLATE_BILINEAR)
	picture.save_png(folder.path_join("%s-%d.png" % [label, window.y]))


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _point(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move, true)


func _show(state: Dictionary, label: String, at := Vector2(800, 10)) -> void:
	panel.close()
	panel.present(state)
	_point(at)
	await _wait(0.6)
	await _shot(label)


func _run() -> void:
	root.add_child(panel)
	await _show(Data.early(), "1-early", Vector2(200, 497))
	await _show(Data.late(), "2-late", Vector2(1380, 780))
	await _show(Data.sold_out(), "3-sold")
	await _show(Data.overview(), "4-overview")
	# The moments after a click.
	var state := Data.late()
	state.offers[2].locked = false
	await _show(state, "5-calm", Vector2(500, 497))
	state.offers[1].sold = true
	state.offers[2].locked = true
	state.wallet -= 188
	state.owned[5].count += 1
	state.sheet[1].value = "+82%"
	state.sheet[3].value = "+4"
	state.message = "买下天枢齿轮组。"
	panel.present(state)
	await _wait(0.09)
	await _shot("6-bought")
	await _wait(0.5)
	var fresh := Data.offers()
	fresh[2] = state.offers[2]
	state.offers = fresh
	state.wallet = 60
	panel.present(state)
	await _wait(0.09)
	await _shot("7-turning")
	await _wait(0.4)
	panel._buy(3)
	await _wait(0.05)
	await _shot("8-too-poor")
	await _real()
	quit()


## Real items, the texts under the mouse and every page of the manual: see them with TONGUE=xx.
func _real() -> void:
	var state := Data.late()
	state.message = ""
	state.owned = []
	for id: String in Catalog.ITEMS:
		state.owned.append({"id": id, "glyph": Catalog.ITEMS[id].glyph, "title": Catalog.ITEMS[id].title, "tier": Catalog.ITEMS[id].tier,
			"count": 2, "lines": Catalog.effect(id, 2)})
	var sorted := Catalog.ITEMS.keys()
	sorted.sort_custom(func(a: String, b: String) -> bool: return _length(a) > _length(b))
	for page in 3:
		state.offers = sorted.slice(page * 4, page * 4 + 4).map(func(id: String) -> Dictionary:
			var item: Dictionary = Catalog.ITEMS[id]
			var made := Data.offer(id, item.title, item.tier, item.price, Catalog.lines(id, page), page, 3)
			made.glyph = item.glyph
			made.arm = Catalog.is_arm(id)
			return made)
		state.wallet = 80 if page else 4000
		await _show(state, "9-real-%d" % page)
	state.wallet = 900
	panel.preview = func(id: String) -> Array: return Catalog.lines(id).map(func(_line: Dictionary) -> String: return "12% → 24%")
	for what: String in ["Lock0", "Call1", "Turn0", "Sell2", "All4"]:
		await _show(state, "10-" + what, panel.get_node(what).get_global_rect().get_center())
	await _over_item(state, "10-item", 3)
	state.stock = [0, 1, 0, 2, 0]
	state.called = 3
	await _show(state, "10-called", panel.get_node("Call1").get_global_rect().get_center())
	panel.preview = Callable()
	state = Data.overview()
	for stock: Array in [[6, 6, 6, 6, 6], [0, 12, 0, 10, 0], [12, 10, 0, 0, 0], [0, 0, 0, 0, 0]]:
		state.stock = stock
		state.round += 1
		if stock.max() == 0:
			state.owned = []
		await _show(state, "11-manual-%d" % state.round)
	state.owned = [{"id": "a", "glyph": "箭", "title": Catalog.ITEMS.arrow.title, "tier": 1, "count": 2, "lines": Catalog.lines("arrow")}]
	await _over_item(state, "11-item", 0)
	state.rounds = 10
	for page in 10:
		panel._manual.page = page + 1
		panel._manual.selected = page % 5
		panel.queue_redraw()
		await _wait(0.05)
		await _shot("12-page-%d" % (page + 1))


## The page asks for the real mouse, which a picture without a window has not.
func _over_item(state: Dictionary, label: String, index: int) -> void:
	panel.close()
	panel.present(state)
	await _wait(0.6)
	panel.set_process(false)
	panel._tile_under = index
	panel.queue_redraw()
	await _shot(label)
	panel.set_process(true)


func _length(id: String) -> int:
	return Catalog.lines(id).reduce(func(sum: int, line: Dictionary) -> int: return sum + line.text.length() + 6, 0)
