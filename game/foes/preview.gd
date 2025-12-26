extends SceneTree
## Pictures of 弩 and 冲 in the real scene, from both cameras. Needs a window.
## godot --path game -s res://foes/preview.gd -- <empty folder>

const Crossbow := preload("res://foes/crossbow.gd")
const Ram := preload("res://foes/ram.gd")
const TICK := 1.0 / 60.0

var app: Node
var foes: Array[Node3D] = []


func _initialize() -> void:
	_review.call_deferred()


func _review() -> void:
	seed(5)
	for id in [&"crossbow_glyph", &"crossbow", &"bolt", &"ram_glyph", &"ram", &"guard"]:
		var since := Time.get_ticks_usec()
		var mesh: Mesh = Crossbow.Hull.mesh(id)
		print("%s %.1f ms, %d triangles" % [id, (Time.get_ticks_usec() - since) / 1000.0, mesh.get_faces().size() / 3])
	app = preload("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.start(180)
	app.waves.set_physics_process(false)
	app.pilot.fire.disconnect(app._fire)
	app.siege.barrage.set_physics_process(false)
	for mob in get_nodes_in_group(&"mobs"):
		mob.queue_free()
	for layer in app.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	app.pilot.global_position = Vector3(-4, 0, 6)
	for high in [false, true]:
		var view := "high" if high else "low"
		app.pilot.wide = high
		await _run(60)
		# Every direction once.
		for i in 4:
			_add(Crossbow, Vector3(-9.5 + i * 3.6, 0, 1.0), 0.0, i * TAU / 4)
			_add(Ram, Vector3(-9.5 + i * 3.6, 0, -2.6), 0.0, i * TAU / 4)
		await _run(30)
		await _shot("1-sheet-" + view)
		_clear()
		# A volley: one aims, one stands ready, one has shot. The rams are at three stages.
		app.pilot.global_position = Vector3(1, 0, 6.5)
		await _run(40)
		for at in [Vector3(-7, 0, 3), Vector3(8.5, 0, 2), Vector3(-2, 0, -4)]:
			_add(Crossbow, at)._remain = 0.1 + foes.size() * 0.5
		_add(Ram, Vector3(6.5, 0, -1), 1.2)
		_add(Ram, Vector3(-9, 0, -2), 1.2)
		var struck := _add(Ram, Vector3(0.5, 0, -8), 1.2)
		await _run(96)
		await _shot("2-aim-" + view)
		for ram in foes.slice(3):
			ram.take_hit(2)
		await _run(4)
		await _shot("3-blocked-" + view)
		await _run(40)
		app.pilot.global_position = Vector3(2, 0, -11)
		await _run(30)
		struck.take_hit(2)
		await _run(2)
		await _shot("4-hurt-" + view)
		_clear()
		# Among the others.
		app.pilot.global_position = Vector3(-2, 0, 5)
		await _run(40)
		app.waves._elapsed = 100.0
		for i in 14:
			var turn := i * 2.4
			app.waves._deploy(app.pilot.global_position + Vector3(cos(turn), 0, sin(turn)) * (4.5 + i * 0.5), i % 5 == 4, i % 6 == 5)
		for i in 5:
			_add(Crossbow, app.pilot.global_position + Vector3(cos(i * 1.3), 0, -sin(i * 1.3)) * 8.0)._remain = i * 0.3
		for i in 3:
			_add(Ram, Vector3(-6 + i * 6, 0, -7), 1.2)
		await _run(75)
		await _shot("5-crowd-" + view)
		_clear()
		for mob in get_nodes_in_group(&"mobs"):
			mob.queue_free()
		app.pilot.global_position = Vector3(-4, 0, 6)
	quit()


func _add(kind: Script, at: Vector3, speed := 1.8, yaw := INF) -> Node3D:
	var foe: Node3D = kind.new()
	app.waves.add_child(foe)
	foe.global_position = at
	if kind == Ram:
		foe.besiege(app.siege.keep, 1.7, atan2(at.z, at.x))
	else:
		foe.core = app.siege.keep
	foe.deploy(speed, 9)
	app.pilot.register_foe(foe)
	if is_finite(yaw):
		foe.set_meta(&"still", true)
		foe._rig.rotation.y = yaw
	foes.append(foe)
	return foe


func _clear() -> void:
	for foe in foes:
		foe.queue_free()
	foes.clear()


func _run(frames: int) -> void:
	for i in frames:
		if app.mode == app.Mode.PAUSED:
			app._action("resume")
		await physics_frame
		for foe in foes:
			if not foe.has_meta(&"still"):
				foe.advance(TICK, app.pilot.global_position if foe.quarry == null else foe.quarry.global_position + foe.berth, app.pilot.global_position)


func _shot(label: String) -> void:
	paused = true
	for i in 3:
		await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0].path_join(label + ".png")
	print(label, " ", error_string(root.get_texture().get_image().save_png(path)))
	paused = false
