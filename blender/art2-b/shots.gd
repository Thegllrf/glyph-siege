extends SceneTree
# The pictures of direction B, all from the running game.
# godot --path game --resolution 1920x1080 --fixed-fps 60 -s ../blender/art2-b/shots.gd -- <folder> <hero|boss|battle|small|check|look>...
const Skins := preload("res://art2b/skins.gd")
const Factory := preload("res://glyph/factory.gd")
const Giant := preload("res://giant/giant.gd")
const Army := preload("res://foes/army.gd")
const Dust := preload("res://art2b/dust.gd")
var folder: String
var app
var cam := Camera3D.new()
var cast: Array[Node3D] = []

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.content_scale_size = Vector2i(1920, 1080)
	_run.call_deferred()

func _shot(label: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func _aim(from: Vector3, to: Vector3, fov: float) -> void:
	cam.look_at_from_position(from, to)
	cam.fov = fov

func _clear() -> void:
	for node in cast:
		if is_instance_valid(node):
			node.queue_free()
	cast.clear()
	await process_frame

## The machine of the player as the game builds it, turned as a whole.
func _chariot(at: Vector3, turn := 0.0) -> Node3D:
	var stage := Node3D.new()
	root.add_child(stage)
	stage.position = at
	stage.rotation.y = turn
	var mech := Factory.make("車")
	stage.add_child(mech)
	mech.get_node("Chassis").rotation.x = deg_to_rad(-9)
	cast.append(stage)
	return mech

func _giant(at: Vector3, turn := 0.0) -> Node3D:
	var foe := Giant.new()
	root.add_child(foe)
	foe.position = at
	foe.rotation.y = turn
	foe.set_physics_process(false)
	foe._clock = 9.0
	foe._pose(0.0)
	cast.append(foe)
	return foe

func _wreck(at: Vector3, turn := 0.0, phase := 0.0, tilt := -9.0) -> Node3D:
	var stage := Node3D.new()
	root.add_child(stage)
	stage.position = at
	stage.rotation.y = turn
	var mount := Army.figure("尸")
	mount.phase = phase
	mount.rotation.x = deg_to_rad(tilt)
	stage.add_child(mount)
	cast.append(stage)
	return stage

func _empty() -> void:
	app.arena.process_mode = Node.PROCESS_MODE_DISABLED
	app.arena.evening.process_mode = Node.PROCESS_MODE_ALWAYS
	for child in app.arena.get_children():
		if child is Node3D and not child is DirectionalLight3D and child.name != "Chessboard" and not child.has_method("open"):
			child.hide()

func _run() -> void:
	seed(5)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 20:
		await process_frame
	if "battle" in OS.get_cmdline_user_args():
		await _battle()
		quit()
		return
	app.start(60)
	for i in 2:
		await physics_frame
	print(app.arena.get_children().map(func(n: Node) -> String: return n.name))
	_empty()
	for child in app.get_children():
		if child is CanvasLayer or child is Control:
			child.hide()
	root.add_child(cam)
	cam.far = 175
	cam.current = true
	for what in OS.get_cmdline_user_args().slice(1):
		await call("_" + what)
		await _clear()
		Skins.only(0)
	quit()

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _look() -> void:
	_chariot(Vector3(-5.8, 0, 2))
	_giant(Vector3(3.6, 0, -1))
	_wreck(Vector3(-1.4, 0, 4.4))
	await _wait(20)
	_aim(Vector3(-.8, 2.4, 15.5), Vector3(-.8, 3.1, 0), 46)
	await _shot("look_front")
	_aim(Vector3(11, 5.2, 12.5), Vector3(-1.0, 2.4, 1), 42)
	await _shot("look_side")
	await _clear()
	_chariot(Vector3.ZERO, -.62)
	await _wait(10)
	_aim(Vector3(0, 2.0, 7.6), Vector3(0, 1.75, 0), 38)
	await _shot("look_car")
	await _clear()
	_wreck(Vector3(-1.5, 0, 0)); _wreck(Vector3(.8, 0, 0), .7, 1.0); _wreck(Vector3(3.0, 0, 0), -.9, 2.0)
	await _wait(10)
	_aim(Vector3(.7, 1.5, 5.6), Vector3(.7, 1.0, 0), 38)
	await _shot("look_wreck")
	await _clear()
	_giant(Vector3.ZERO, .5)
	await _wait(10)
	_aim(Vector3(0, 2.0, 13.5), Vector3(0, 3.4, 0), 42)
	await _shot("look_death")

func _high() -> void:
	for tilt in [0]:
		var mech := _chariot(Vector3(0, 0, 1))
		mech.get_node("Chassis").rotation.x = deg_to_rad(-32)
		_giant(Vector3(6, 0, -4))
		for i in 24:
			_wreck(Vector3(-9 + (i % 8) * 1.9, 0, -7 + (i / 8) * 2.2), 0.0, i * 1.3, -32.0)
		await _wait(20)
		_aim(Vector3(0, 16.8, 16.6), Vector3(0, 16.8, 16.6) + Vector3(0, -sin(deg_to_rad(44)), -cos(deg_to_rad(44))), 40)
		await _shot("look_high")

func _front(name: String, make: Callable, height: float, width: float) -> Image:
	make.call()
	# Behind it the board, as in the high view.
	var wall := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(60, 40)
	var tone := StandardMaterial3D.new()
	tone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tone.albedo_color = Color("3c4042")
	quad.material = tone
	wall.mesh = quad
	wall.position.z = -8
	root.add_child(wall)
	cast.append(wall)
	await _wait(6)
	var far := 40.0
	_aim(Vector3(0, height * .5, far), Vector3(0, height * .5, 0), rad_to_deg(2 * atan(height * .56 / far)))
	await _shot(name)
	var im := root.get_texture().get_image()
	await _clear()
	var h := im.get_height()
	var w := int(h * width / (height * 1.12))
	return im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, h))

func _small() -> void:
	await _front("_small_1", func() -> void: _chariot(Vector3.ZERO).get_node("Chassis").rotation.x = 0, 3.3, 5.2)
	await _front("_small_2", func() -> void: _wreck(Vector3.ZERO, 0, 0, 0), 1.95, 2.3)
	await _front("_small_3", func() -> void: _giant(Vector3.ZERO), 7.0, 8.4)

func _check() -> void:
	for k in [1, 2]:
		Skins.only(k)
		_chariot(Vector3(-7.4, 0, 1.0), .62)
		_chariot(Vector3(-2.7, 0, 1.6))
		_wreck(Vector3(-5.0, 0, 5.6), .6)
		_wreck(Vector3(-.2, 0, 5.6))
		var g := _giant(Vector3(5.2, 0, -.6), 0.0)
		g._skin.set_shader_parameter(&"only", k)
		for part in root.find_children("*", "MeshInstance3D", true, false):
			if part.material_override is ShaderMaterial and part.material_override.shader == load("res://art2b/beam.gdshader"):
				part.visible = false
		await _wait(8)
		_aim(Vector3(-1.0, 3.4, 16.5), Vector3(-1.0, 2.6, 0), 44)
		await _shot("_check_%d" % k)
		await _clear()

func _dust(at: Vector3, count: int, size: float, spread: Vector3, rise := .5) -> void:
	var cloud := Dust.cloud(count, size, spread, rise)
	root.add_child(cloud)
	cloud.position = at
	cast.append(cloud)

func _roll(mech: Node3D) -> void:
	for cloud in mech.find_children("*", "GPUParticles3D", true, false):
		cloud.amount_ratio = 1.0
	for drive in mech.find_children("Drive", "", true, false):
		drive.dust.amount_ratio = 1.0

func _hero() -> void:
	_chariot(Vector3(0, 0, 0), -.62)
	_giant(Vector3(10.2, 0, -14.5), -.45)
	for i in 9:
		_wreck(Vector3(4.9 + (i % 5) * 2.1, 0, -7.6 - (i / 5) * 3.4), -.5, i * 1.7)
	_dust(Vector3(.4, .1, -1.5), 34, 2.2, Vector3(3.6, .1, 1.0), .6)
	_dust(Vector3(6, .1, -7.5), 30, 4.2, Vector3(7, .1, .6), .7)
	var hot := Dust.sparks(46, Vector3(-.35, .9, -.6), 4.5)
	root.add_child(hot)
	hot.position = Vector3(1.62, .12, .55)
	cast.append(hot)
	await _wait(170)
	_aim(Vector3(-.10, .55, 7.2), Vector3(.62, 1.90, 0), 42)
	await _shot("hero")

func _boss() -> void:
	_chariot(Vector3(-4.6, 0, 1.6), .80)
	_giant(Vector3(2.9, 0, -.6), -.38)
	for spot: Vector3 in [Vector3(-1.5, 0, -.6), Vector3(-.5, 0, 2.6), Vector3(6.3, 0, 2.7), Vector3(8.0, 0, .6), Vector3(5.7, 0, -2.6), Vector3(1.0, 0, -3.4), Vector3(-2.6, 0, -4.4), Vector3(-.2, 0, -5.2), Vector3(7.0, 0, -3.0), Vector3(-5.6, 0, -6.4), Vector3(4.8, 0, -6.4), Vector3(-8.4, 0, -4.6), Vector3(1.8, 0, -8.4), Vector3(9.4, 0, -6.6)]:
		_wreck(spot, atan2(-4.6 - spot.x, 1.6 - spot.z) * .5, spot.x * 1.9)
	_dust(Vector3(2.5, .1, .4), 34, 2.6, Vector3(5, .1, 1.6), .6)
	await _wait(150)
	_aim(Vector3(-1.1, .70, 11.4), Vector3(-.60, 3.28, 0), 49.5)
	await _shot("boss")

## The running game, played by its own automatic fire. Every small enemy wears the one sample there is.
func _battle() -> void:
	app.overhead = true
	Army.mesh("尸")
	for key: String in Army._meshes:
		Army._meshes[key] = Army._meshes["尸"]
	app.selected = "車"
	app.start(app.SIEGE)
	await _play(60)
	for number in [5]:
		while app.run.held < number - 1:
			app.run._physics_process(99)
			for i in 200:
				if app.siege.step == app.siege.Step.LEVEL:
					app.siege._learn(0)
				await process_frame
				if app.siege.step != app.siege.Step.LEVEL:
					break
			app.siege.leave()
			app.siege.release()
			await _play(4)
	for i in 6:
		await _play(200)
		await _shot("battle_hud_%d" % i)
		var over: Array[Node] = app.find_children("*", "CanvasLayer", true, false).filter(func(n: Node) -> bool: return n.visible)
		for layer in over:
			layer.hide()
		await _shot("battle_%d" % i)
		for layer in over:
			layer.show()

func _play(frames: int) -> void:
	for i in frames:
		if app.mode == app.Mode.PAUSED:
			app._action("resume")
		app.run.hp = app.run.max_hp
		app.siege.keep.repair(99)
		await physics_frame
