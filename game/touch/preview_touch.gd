extends SceneTree
## Pictures of every page as a phone shows it. Needs a window:
## godot --path game --resolution 1688x780 -s res://touch/preview_touch.gd -- <folder> [notch]

const Touch := preload("res://touch/touch.gd")
const Book := preload("res://strokes/book.gd")
const Say := preload("res://tongue/say.gd")
const Last := preload("res://last/last.gd")
var app: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(5)
	if "notch" in OS.get_cmdline_user_args():
		Touch.notch = Vector4(136, 0, 136, 48)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.add_child(Touch.new())
	app.sfx.muted = true
	await _shot("1-title", 40)
	Last.look()
	Last.slot._state = {"held": 7, "mech": "炮", "tier": 2} # A siege that waits.
	await _shot("1-title-last")
	Last.slot._state = {}
	app.menu.setup.open()
	await _shot("2-settings")
	layer()._credits.open()
	await _shot("2-names", 20)
	layer()._credits.hide()
	app.menu.setup.hide()
	Book.folder = ""
	Book.practised(9)
	Book.earn(40)
	app.menu.strokes.page.open()
	await _shot("2-strokes")
	app.menu.strokes.page.close()
	app.start(480)
	await _shot("3-gift", 60)
	layer().pages[1]._act("1")
	await _shot("3-fight", 300)
	app.siege.bag.add("type")
	app._action("pause")
	await _shot("4-pause")
	app._action("resume")
	app.run.announce(Say.of("被鸡啄晕了！3 秒后可按 F 切回"))
	await _shot("4-notice")
	app._open_shop()
	await _shot("5-items")
	app._close_shop()
	app.siege.track.gain(60)
	app.forge.credit(400)
	for i in 5:
		app.forge.wheel.gain(i, [12, 3, 0, 5, 1][i])
	app.run.elapsed = app.run.Schedule.ends(1) - 0.05
	await _shot("6-levels", 40)
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(0)
	app.forge.credit(2000)
	app.siege.stall.offers[2] = app.siege.stall._offer("bolt")
	app.siege._buy(0)
	app.siege._lock(1)
	await _shot("7-shop")
	layer().pages[0]._act("five")
	await _shot("7-shop-five", 5)
	for id: String in app.siege.Catalog.ITEMS.keys().slice(0, 34):
		app.siege.bag.add(id)
	app.siege._show()
	layer().pages[0]._act("gear")
	layer().pages[0]._act("item3")
	await _shot("7-shop-gear", 5)
	app._close_shop()
	await _shot("8-round", 100)
	app._open_shop()
	layer().pages[0]._act("five")
	await _shot("8-items-five", 5)
	layer().pages[0]._act("brief")
	await _shot("8-items-brief", 5)
	app._close_shop()
	app.arrival.beaten = {"死": 2, "將": 1}
	app.deeds.slot.load_once()
	app.deeds.slot._state = {"chick": 126, "granny": 118, "imp": 97, "pecked": 341}
	app.deeds.counts = {"chick": 12, "granny": 1, "pecked": 14}
	app.run.win_siege()
	await _shot("9-result", 400)
	layer().pages[2]._act("strokes")
	await _shot("9-strokes", 5)
	quit()


func layer() -> Node:
	return app.get_children().filter(func(node: Node) -> bool: return node is Touch)[0]


func _shot(label: String, frames := 20) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(label + ".png"))
