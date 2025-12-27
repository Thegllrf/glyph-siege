extends SceneTree
# 冲, 弩 and 砲 at work in the running game, seen by its two cameras. Needs a window.
# python3 tools/quiet.py "$GODOT" --path game --fixed-fps 60 --resolution 1920x1080 -s $PWD/blender/bone/guns.gd -- <folder> [low]
const Crossbow := preload("res://foes/crossbow.gd")
const Ram := preload("res://foes/ram.gd")
const Gunner := preload("res://gunner/gunner.gd")
const TICK := 1.0 / 60.0
var folder: String
var view := "high"
var app
var foes: Array[Node3D] = []


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()


func _pass(frames: int, done := Callable()) -> void:
	for i in frames:
		if done.is_valid() and done.call():
			return
		await physics_frame
		if paused:
			app._action("resume")
		app.run.hp = 8
		var player: Vector3 = app.pilot.global_position
		for foe in foes:
			if foe.alive:
				foe.advance(TICK, foe.quarry.global_position + foe.berth if foe.quarry else player, player)


func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("game_%s_%s.png" % [view, label]))
	print(label, " triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))


func _add(kind: Script, at: Vector3, speed := 1.8) -> Node3D:
	var foe: Node3D = kind.new()
	app.waves.add_child(foe)
	foe.global_position = at
	if kind == Ram:
		foe.besiege(app.siege.keep, 1.7, atan2(at.z, at.x))
	foe.deploy(speed, 9)
	app.pilot.register_foe(foe)
	foes.append(foe)
	return foe


func _run() -> void:
	seed(5)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 30:
		await process_frame
	app._select_chassis("車")
	app.start(app.SIEGE)
	await _pass(20)
	app.arena.mood(4, 0.0)
	app.waves.set_physics_process(false)
	app.siege.set_physics_process(false)
	app.pilot.fire_interval = 1e6
	app.pilot._cooldown = 1e6
	for mob in get_nodes_in_group(&"mobs"):
		mob.queue_free()
	if "low" in OS.get_cmdline_user_args():
		view = "low"
		app.pilot.switch_view()
	app.pilot.global_position = Vector3(0, app.pilot.global_position.y, 5)
	await _pass(60)
	# One of each walks in, at first still putting itself together.
	var bow := _add(Crossbow, Vector3(-6, 0, 1))
	bow._remain = 1.2
	var bow_2 := _add(Crossbow, Vector3(6.5, 0, 3))
	bow_2._remain = 1.7
	var ram := _add(Ram, Vector3(5.5, 0, -3.5), 1.2)
	_add(Ram, Vector3(-7.5, 0, -2.5), 1.2)
	var gun := _add(Gunner, Vector3(1.5, 0, -6))
	_add(Gunner, Vector3(-4, 0, -6))
	await _pass(12)
	await _shot("0_birth")
	await _pass(40)
	await _shot("1_walk")
	await _pass(400, func() -> bool: return bow._phase == Crossbow.Phase.AIM and bow._remain < 0.25)
	await _shot("2_aim")
	await _pass(400, func() -> bool: return bow._flying)
	await _pass(2)
	await _shot("3_loose")
	await _pass(400, func() -> bool: return ram._phase == Ram.Phase.BRACE and ram._remain < 0.15)
	await _shot("4_brace")
	await _pass(400, func() -> bool: return ram._phase == Ram.Phase.BACK)
	await _shot("5_ram")
	await _pass(900, func() -> bool: return gun._raise >= 0.95)
	await _shot("6_raised")
	await _pass(400, func() -> bool: return gun._flight >= 0.0)
	await _pass(3)
	await _shot("7_shot")
	await _pass(400, func() -> bool: return gun._flight >= 0.75)
	await _shot("8_air")
	await _pass(400, func() -> bool: return gun._flight >= Gunner.FLIGHT + 0.08)
	await _shot("9_impact")
	for foe in foes:
		foe.take_hit(2)
	await _pass(3)
	print(foes.map(func(foe: Node3D) -> Array: return [foe.alive, foe.figure, foe._hp]))
	await _shot("a_hurt")
	for foe in foes:
		foe.take_hit(99)
	await _pass(12)
	print(foes.map(func(foe: Node3D) -> Array: return [foe.alive, foe.figure, foe._hp]))
	await _shot("b_fall")
	quit()
