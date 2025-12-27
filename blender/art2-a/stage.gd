extends SceneTree
# Pictures of the real game with the new models. Window must stay visible.
# godot --path game --resolution 1920x1080 -s ../blender/art2-a/stage.gd -- <folder> [hero boss battle low front check]
var folder: String
var want: PackedStringArray
var app: Node
var eye := Camera3D.new()
var hud := true

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	want = args.slice(1)
	_run.call_deferred()

func _shot(label: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label, " objects ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func _play(frames: int) -> void:
	for i in frames:
		if paused: # The window lost the focus.
			app._action("resume")
			_huds(hud)
		if app.get("run"):
			app.run.hp = app.run.max_hp
			app.siege.keep.repair(99)
		await physics_frame

func _huds(on: bool) -> void:
	hud = on
	for layer in app.find_children("*", "CanvasLayer", true, false):
		layer.visible = on

func _look(from: Vector3, at: Vector3, fov: float, blur := 0.0) -> void:
	eye.position = from
	eye.look_at(at)
	eye.fov = fov
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = blur > 0.0
	lens.dof_blur_far_distance = from.distance_to(at) + 2.5
	lens.dof_blur_far_transition = 9.0
	lens.dof_blur_amount = blur
	eye.attributes = lens
	eye.make_current()

func _foes(points: Array) -> void:
	for p: Vector2 in points:
		var drone: Node3D = app.waves.Drone.new()
		app.waves.add_child(drone)
		drone.global_position = Vector3(p.x, 0, p.y)
		app.waves.add_foe(drone)
		drone.deploy(false, 1.0)
		app.waves.spawned.emit(drone, "口")
		drone.take_hit.call_deferred(0)

func _clear() -> void:
	for mob in get_nodes_in_group(&"mobs"):
		mob.remove_from_group(&"mobs")
		mob.queue_free()
	app.waves._swarm.clear()
	app.waves._orders.clear()

func _lord(at: Vector3) -> Node3D:
	var giant: Node3D = load("res://giant/giant.gd").new()
	app.arena.add_child(giant)
	giant.global_position = at
	app.pilot.register_foe(giant)
	giant.deploy(app.siege.keep)
	return giant

func _run() -> void:
	seed(411)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS # As sharp as the window is big.
	root.size = Vector2i(1920, 1080)
	print("window ", root.size)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 30:
		await process_frame
	if "title" in want:
		for i in 60:
			await process_frame
		await _shot("title")
	app._select_chassis("車") # A key pressed in the window may have changed it.
	app.overhead = false
	app.start(480)
	app.arena.add_child(eye)
	var kinds: Dictionary = app.waves.ROUNDS[0].duplicate(true)
	kinds.merge({"kin": 0.0, "crowd": 60, "group": 9, "beat": .7, "speed": 1.6, "core": .3, "health": [2, 2, 2, 2]}, true)
	app.waves._plan = kinds
	app.pilot.position = Vector3(0, 0, 4.0)
	await _play(20)
	if "front" in want or "check" in want or "hero" in want:
		app.waves.set_physics_process(false)
		app.pilot.set_physics_process(false)
		app.siege.keep.hide()
		_clear()
		_huds(false)
		await _play(40)
		var mech: Vector3 = app.pilot.global_position
		if "hero" in want:
			_foes([Vector2(4.6, -3.2), Vector2(7.2, -2.0), Vector2(2.2, -4.6), Vector2(6.0, -5.2), Vector2(9.4, -3.6), Vector2(-3.6, -7.0), Vector2(.2, -8.4)])
			await _play(10)
			_look(mech + Vector3(-4.0, .75, 6.1), mech + Vector3(.10, 2.38, 0), 45, .07)
			await _shot("hero")
			_look(mech + Vector3(3.9, .55, 5.6), mech + Vector3(.0, 1.95, 0), 45, .07)
			await _shot("hero3")
			_clear()
			_look(mech + Vector3(5.0, 3.4, 4.6), mech + Vector3(0, 1.4, 0), 36, .10)
			await _shot("hero2")
			var lord := _lord(mech + Vector3(-6, 0, -1))
			await _play(25)
			lord.set_physics_process(false)
			_look(mech + Vector3(-9.0, 1.3, 7.0), mech + Vector3(-5.9, 3.0, -1), 46, .08)
			await _shot("lord")
			lord.retire()
			await _play(20)
			_foes([Vector2(-1.2, 6.6), Vector2(-3.2, 5.6), Vector2(-4.6, 6.9)])
			await _play(30)
			_look(mech + Vector3(-2.6, 1.1, 6.6), mech + Vector3(-2.4, .85, 2.2), 38, .08)
			await _shot("husk")
			_clear()
		if "front" in want or "check" in want:
			app.pilot.get_node("Camera").current = false
			_foes([Vector2(5, 4)])
			var giant := _lord(Vector3(-6, 0, 4))
			giant.set_physics_process(false)
			giant._body.basis = Basis.IDENTITY
			for show in ([0, 1, 2] if "check" in want else [0]):
				await _show(show, giant)
				for i in 20:
					await process_frame
				for view in [["车", mech + Vector3(0, 1.85, 0), 2.1], ["尸", Vector3(5, .80, 4), 1.0], ["死", Vector3(-6, 3.1, 4), 3.45]]:
					for turn in ([0., -.7] if "check" in want else [0.]):
						eye.position = view[1] + Vector3(sin(turn), .10, cos(turn)) * 12.0
						eye.look_at(view[1])
						eye.fov = rad_to_deg(2.0 * atan(view[2] * 1.1 / 12.0))
						eye.attributes = null
						eye.make_current()
						await _shot("part_%s_%d_%d" % [view[0], show, 1 if turn else 0])
			await _show(0, giant)
			giant.retire()
			_clear()
		app.siege.keep.show()
		_huds(true)
		app.waves.set_physics_process(true)
		app.pilot.set_physics_process(true)
	if "boss" in want:
		_clear()
		app.waves.set_physics_process(false)
		_huds(false)
		app.siege.keep.hide()
		app.pilot.position = Vector3(3.6, 0, 5.4)
		var giant := _lord(Vector3(-2.5, 0, 3.4))
		var spots := []
		for i in 26:
			var a := i * 2.39996
			var r := 2.6 + 1.25 * sqrt(float(i)) * 1.15
			var p := Vector2(-1.4 + cos(a) * r * 1.7, 3.2 + sin(a) * r * .95)
			if p.distance_to(Vector2(3.2, 5.4)) > 2.8 and p.distance_to(Vector2(-2.5, 3.4)) > 2.6 and p.y < 8.6:
				spots.append(p)
		_foes(spots)
		await _play(26)
		_foes([Vector2(-4.9, 7.2), Vector2(-6.5, 5.4), Vector2(-5.7, 3.6), Vector2(-7.8, 3.2), Vector2(.35, 7.3), Vector2(-2.1, 6.2), Vector2(-3.6, .4), Vector2(-1.6, .2),
			Vector2(-5.2, 1.2), Vector2(-7.0, 1.0), Vector2(.7, 1.6), Vector2(7.0, 3.4), Vector2(7.6, 6.2), Vector2(5.4, .6), Vector2(8.4, 1.4)])
		await _play(8)
		_look(Vector3(.9, 1.45, 16.0), Vector3(-.05, 2.75, 3.4), 42, .04)
		for i in 9:
			await _shot("boss_%d" % i)
			await _play(2)
		giant.retire()
		app.siege.keep.show()
		_huds(true)
		app.waves.set_physics_process(true)
		await _play(30)
	if "battle" in want or "low" in want:
		_clear()
		app.pilot.position = Vector3(-1.5, 0, 4.2)
		app.pilot._camera.make_current()
		app.overhead = true
		if not app.pilot.wide:
			app.pilot.switch_view()
		var spots := []
		for side in 3:
			for i in 8:
				for k in 2:
					var a := -2.5 + side * 1.75 + i * .10
					spots.append(Vector2(-1.5 + cos(a) * (6.2 + k * 1.3), 3.0 + sin(a) * (5.6 + k * 1.2)))
		_foes(spots)
		await _play(75)
		await _shot("battle")
		var guest := _lord(Vector3(5.2, 0, .6))
		await _play(45)
		await _shot("above")
		guest.retire()
		app.pilot.switch_view()
		await _play(75)
		await _shot("low")
	quit()

func _show(what: int, giant: Node3D) -> void:
	for part in app.chassis.find_children("*", "MeshInstance3D", true, false):
		var stroke: bool = part.name.begins_with("Stroke")
		if true:
			(part as MeshInstance3D).visibility_range_begin = 0.0 if what == 0 or (what == 1) == stroke else 500.0
	giant._skin.set_shader_parameter("show", what)
	for mob in get_nodes_in_group(&"mobs"):
		for part in mob.find_children("Armor", "MeshInstance3D", true, false):
			(part.mesh as ArrayMesh).surface_get_material(0).set_shader_parameter("show", what)
	await process_frame
