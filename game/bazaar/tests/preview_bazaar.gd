extends SceneTree
## Pictures of the shop with made-up data, in a real window:
## godot --path game --resolution 1280x720 -s res://bazaar/tests/preview_bazaar.gd -- <folder>
## The game draws in 1600 x 900 and the window scales it, so the pictures are scaled to the window the same way.
const Bazaar := preload("res://bazaar/panel.gd")
const Data := preload("res://bazaar/tests/data.gd")

var folder: String
var panel := Bazaar.new()


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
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
	quit()
