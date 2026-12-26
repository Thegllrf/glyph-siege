extends SceneTree
# The army on the real board: every kind from both cameras and from close by, and what it does, step by step.
# godot --path game --fixed-fps 60 --resolution 1600x900 -s <repo>/blender/xuan/army_look.gd -- <folder> <kinds> [cams|close|acts|crowd]...
const HEADINGS := [0.0, 0.7, -0.9, PI * 0.5, PI, 2.4]
const POSES := [
	["walk", Vector4.ZERO, 0.0], ["walk2", Vector4.ZERO, 0.0], ["warn", Vector4(1, 0, 0, 0), 0.0], ["strike", Vector4(0, 1, 0, 0), 0.0],
	["hit", Vector4(0, 0, 1, 0), 0.0], ["fall", Vector4(0, 0, 0, 0.5), 0.0]]
var folder: String
var app
var Army: GDScript
var Factory: GDScript
var shown: Array[Node3D] = []


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()


func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))


func _pass(frames: int) -> void:
	for i in frames:
		await physics_frame
		if paused:
			app._action("resume")
		app.run.hp = 5


func _put(kind: String, at: Vector3, heading := 0.0, act := Vector4.ZERO, pace := 1.0) -> Node3D:
	var host := Node3D.new()
	app.arena.add_child(host)
	host.position = at
	var mount: Node3D = Army.figure(kind)
	host.add_child(mount)
	var skirt: Node3D = Factory._make_shadow()
	skirt.scale = Vector3(1.7, 1, 1.7)
	host.add_child(skirt)
	app.pilot.register_foe(host)
	mount.act = act
	mount.gait = Vector3(pace, heading, shown.size() * 1.7)
	shown.append(host)
	return mount


func _clear() -> void:
	for host in shown:
		host.queue_free()
	shown.clear()


func _front(value: float) -> void:
	for kind: String in Army._all():
		Army.mesh(kind).surface_get_material(0).set_shader_parameter(&"front", value)


func _run() -> void:
	seed(411)
	Army = load("res://foes/army.gd")
	Factory = load("res://glyph/factory.gd")
	var args := OS.get_cmdline_user_args()
	var kinds := args[1].split(",") if args[1] != "all" else PackedStringArray(Army._all().keys())
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 10:
		await process_frame
	app.start(app.SIEGE)
	await _pass(20)
	app.waves.process_mode = Node.PROCESS_MODE_DISABLED
	for mob in get_nodes_in_group("mobs"):
		mob.queue_free()
	if args.size() < 3 or "cams" in args:
		for i in 12:
			_put(kinds[(i + i / 6) % kinds.size()] if kinds.size() < 4 else kinds[i % kinds.size()],
				app.pilot.global_position + Vector3((1.7 if i % 6 > 2 else -1.7) + 2.9 * (i % 6 - 2.5), 0, -4.4 + 4.6 * (i / 6)), HEADINGS[(i * 5 + i / 6) % 6])
		await _pass(80)
		await _shot("cams_high")
		app.pilot.switch_view()
		await _pass(80)
		await _shot("cams_low")
		app.pilot.switch_view()
		_clear()
	if "crowd" in args:
		for i in 84:
			_put(kinds[i % kinds.size()], Vector3(-10.5 + 1.75 * (i % 12) + 0.5 * (i / 12 % 2), 0, -8.4 + 2.1 * (i / 12)), HEADINGS[i * 7 % 6] * 0.6)
		await _pass(80)
		await _shot("crowd_high")
		app.pilot.switch_view()
		await _pass(80)
		await _shot("crowd_low")
		app.pilot.switch_view()
		_clear()
	var eye := Camera3D.new()
	app.arena.add_child(eye)
	eye.fov = 30.0
	for layer in app.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	app.pilot.visible = false
	_front(0.0)
	if "close" in args:
		for kind in kinds:
			var tall: float = Army.mesh(kind).get_aabb().size.y
			for i in 3:
				_put(kind, Vector3(-3.3 + 3.3 * i, 0, 6.0), [0.5, -PI * 0.5, 2.6][i])
			eye.position = Vector3(0, 3.0, 6.0 + 8.2 + tall)
			eye.look_at(Vector3(0, 1.15, 6.0))
			eye.make_current()
			await _pass(30)
			await _shot("close_" + kind)
			_clear()
	if "acts" in args:
		for kind in kinds:
			var room := maxf(2.3, Army.mesh(kind).get_meta(&"character").x * 1.75)
			for i in POSES.size():
				var mount := _put(kind, Vector3((i - 2.5) * room, 0, 6.0), 0.9, POSES[i][1])
				mount.gait.z = i * 2.2
			eye.position = Vector3(0, 1.0 + room * 1.3, 6.0 + room * 6.2)
			eye.look_at(Vector3(0, 1.0, 6.0))
			eye.make_current()
			await _pass(30)
			await _shot("acts_" + kind)
			_clear()
	quit()
