extends SceneTree
## How well the warnings on the floor stand out on each battlefield, and how bright the empty board is.
## Needs a window: godot --path game --resolution 1600x900 --fixed-fps 60 -s res://scene/tests/measure_fields.gd -- fields=0,1,2
## Difference is the distance in CIELAB between the floor with and without the warning, over all its pixels and
## for the weakest tenth. The board of the first field is the measure for the others.

const Options := preload("res://setup/options.gd")
const MARKS := {"giant": "res://giant/mark.gdshader", "lane": "res://boss/lane.gdshader", "gunner": "res://gunner/mark.gdshader"}
const SPOTS := [Vector3(-9, .05, -8), Vector3(8.6, .05, -7), Vector3(-8.4, .05, 6.6), Vector3(9, .05, 7.4), Vector3(2.5, .05, -11), Vector3(-1, .05, 9.6)]
var app: Node
var opt := {"fields": "0,1,2", "rounds": "1,5,8,10"}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	Options.load_once()
	print("field round view | board L mean, 95% | giant mean, weakest | lane | gunner")
	for field: String in opt.fields.split(","):
		Options.tier = int(field)
		app = load("res://core/main.tscn").instantiate()
		root.add_child(app)
		current_scene = app
		app.sfx.muted = true
		app.start(app.SIEGE)
		for layer: CanvasLayer in app.find_children("*", "CanvasLayer", true, false):
			layer.hide()
		app.run.hide()
		app.pilot.set_physics_process(false)
		for number: String in opt.rounds.split(","):
			app.arena.mood(int(number), 0)
			for view in ["high", "low"]:
				if app.pilot.wide != (view == "high"):
					app.pilot.switch_view()
				app.pilot.set_physics_process(true)
				for i in 60:
					if app.mode == app.Mode.PAUSED:
						app._action("resume")
					_clear()
					await physics_frame
				app.pilot.set_physics_process(false)
				await _measure("%s %3s %4s" % [field, number, view])
		app.queue_free()
		await process_frame
		await process_frame
	quit()


func _clear() -> void:
	for mob in get_nodes_in_group("mobs"):
		mob.free()
	app.pilot.hide()
	app.siege.keep.hide()


func _measure(label: String) -> void:
	_clear()
	var plain := await _shot()
	var whole := _plane(Vector3.UP * .05, Vector2(27, 27), _paint())
	var where := await _shot()
	whole.free()
	var lights := PackedFloat32Array()
	for at in _inside(plain, where):
		lights.append(_lab(plain.get_pixelv(at)).x)
	lights.sort()
	var line := "%s | %5.1f %5.1f" % [label, _mean(lights), lights[int(lights.size() * .95)]]
	for mark: String in MARKS:
		var skin := ShaderMaterial.new()
		skin.shader = load(MARKS[mark])
		skin.set_shader_parameter("progress", .5)
		var planes: Array[MeshInstance3D] = []
		for i in SPOTS.size():
			var size := Vector2(24, 2.2) if mark == "lane" else Vector2.ONE * 5.0
			planes.append(_plane(SPOTS[i] * (Vector3(0, 1, 1) if mark == "lane" else Vector3.ONE), size, skin))
		var marked := await _shot()
		for plane in planes:
			plane.material_override = _paint()
			if mark != "lane":
				var disc := CylinderMesh.new()
				disc.top_radius = 2.35
				disc.bottom_radius = 2.35
				disc.height = .001
				plane.mesh = disc
		where = await _shot()
		for plane in planes:
			plane.free()
		var gaps := PackedFloat32Array()
		for at in _inside(plain, where):
			gaps.append(_lab(plain.get_pixelv(at)).distance_to(_lab(marked.get_pixelv(at))))
		gaps.sort()
		var weak := gaps.slice(0, gaps.size() / 10)
		line += " | %5.1f %5.1f" % [_mean(gaps), _mean(weak)]
	print(line)


func _plane(at: Vector3, size: Vector2, skin: Material) -> MeshInstance3D:
	var plane := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = size
	plane.mesh = mesh
	plane.material_override = skin
	plane.position = at
	app.arena.add_child(plane)
	return plane


func _paint() -> StandardMaterial3D:
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = Color.MAGENTA
	skin.disable_fog = true
	return skin


func _shot() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## Every third pixel that the paint covers.
func _inside(plain: Image, painted: Image) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y in range(0, plain.get_height(), 3):
		for x in range(0, plain.get_width(), 3):
			var paint := painted.get_pixel(x, y)
			if paint.r > .6 and paint.b > .6 and paint.g < .35 and paint.g - plain.get_pixel(x, y).g < .3:
				found.append(Vector2i(x, y))
	return found


func _lab(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	var x := _bend((.4124 * c.r + .3576 * c.g + .1805 * c.b) / .9505)
	var y := _bend(.2126 * c.r + .7152 * c.g + .0722 * c.b)
	var z := _bend((.0193 * c.r + .1192 * c.g + .9505 * c.b) / 1.089)
	return Vector3(116 * y - 16, 500 * (x - y), 200 * (y - z))


func _bend(t: float) -> float:
	return pow(t, 1 / 3.0) if t > .008856 else 7.787 * t + 16 / 116.0


func _mean(all: PackedFloat32Array) -> float:
	var sum := 0.0
	for each in all:
		sum += each
	return sum / maxi(1, all.size())
