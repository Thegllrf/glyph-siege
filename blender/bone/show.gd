extends SceneTree
# Any model of blender/bone/out on the real board, without an import:
# python3 tools/quiet.py "$GODOT" --path game --resolution 1920x1080 -s $PWD/blender/bone/show.gd -- <folder> <model> <look> <height in metres> <shot> ...
# Shots: hero front side back high low crowd check. `high` and `low` are the two cameras of the game.
# A model foe_... belongs to the crowd and is shown walking. It has one more shot, `acts`: walk, warn, strike, hit, birth, fall.
# `hours`: from the front and from behind at every hour. `looks` shows it in every lacquer of bone/paint.gd, at night (looks) and in the evening (looks_low), with 車 among them.
# `grown`: one of our four with the parts of growth/ on it, and in the colour of each element.
# `tilt`: `high` as a boss stands in it. `band`: all small enemies of out/ side by side.
# `stages`: a boss with all its covers, after the first damage and after the second.
var folder: String
var model: String
var look: String
var tall: float
var app
var camera := Camera3D.new()
var evening: Node

const Paint := preload("res://bone/paint.gd")

func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	folder = words[0]
	model = words[1]
	look = words[2]
	tall = float(words[3])
	_run.call_deferred()

func _add(at: Vector3, turn := 0.0, only := 0) -> Node3D:
	var state := GLTFState.new()
	var reader := GLTFDocument.new()
	reader.append_from_file(ProjectSettings.globalize_path("res://").path_join("../blender/bone/out/%s.glb" % model), state)
	var made := reader.generate_scene(state) as Node3D
	root.add_child(made)
	made.add_to_group("bone")
	var box := AABB()
	for part: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		if part.mesh:
			var own: AABB = made.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
			box = own if box.size == Vector3.ZERO else box.merge(own)
	var size := tall / box.size.y
	if model.begins_with("foe_"): # In metres already.
		return _enlist(made, at, turn, only)
	for skin in Paint.dress(made, look):
		skin.set_shader_parameter("reach", tall)
		skin.set_shader_parameter("only", only)
	made.scale = Vector3.ONE * size
	made.position = at + Vector3.DOWN * box.position.y * size
	made.rotation.y = deg_to_rad(turn)
	return made

func _enlist(crate: Node3D, at: Vector3, turn: float, only: int) -> Node3D:
	var Army: GDScript = load("res://foes/army.gd")
	var part: MeshInstance3D = crate.find_children("*", "MeshInstance3D", true, false)[0]
	var mount: Node3D = Army.Trooper.new()
	var body := MeshInstance3D.new()
	body.name = "Armor"
	body.mesh = Army.forge(part, look)
	body.mesh.surface_get_material(0).set_shader_parameter(&"only", only)
	crate.free()
	mount.add_child(body)
	mount.add_to_group("bone")
	mount.position = at
	mount.rotation.y = deg_to_rad(turn)
	mount.phase = at.x * 1.7 + at.z
	mount.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(mount)
	return mount

func _shot(label: String) -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("%s_%s.png" % [model, label]))
	print(label, " triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	for old in get_nodes_in_group("bone"):
		old.free()

func _look(from: Vector3, to: Vector3, fov: float) -> void:
	camera.position = from
	camera.look_at(to)
	camera.fov = fov

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 20:
		await process_frame
	app._select_chassis("車")
	app.start(app.SIEGE)
	if app.mode == app.Mode.PAUSED:
		app._action("resume")
	for i in 30:
		await physics_frame
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for thing in root.find_children("*", "Control", true, false):
		if thing.get_parent() is not Control:
			thing.visible = false
	for light in root.find_children("*", "Node", true, false):
		if light.get_script() and light.get_script().resource_path.ends_with("evening.gd"):
			evening = light
	evening.set_hour(2, 0.0)
	for i in 3:
		await process_frame
	app.process_mode = Node.PROCESS_MODE_DISABLED
	evening.process_mode = Node.PROCESS_MODE_ALWAYS
	for thing: Node3D in root.find_children("*", "Node3D", true, false):
		if thing.get_script() and thing.get_script().resource_path.get_slice("/", 2) in ["arms", "shot", "fx"]:
			thing.visible = false
	app.pilot.visible = false
	root.add_child(camera)
	camera.current = true
	for shot in OS.get_cmdline_user_args().slice(4):
		await call(shot)
	quit()

func hero() -> void:
	_add(Vector3(0, 0, 8), 24)
	_look(Vector3(0, tall * .45, 8 + tall * 2.5), Vector3(0, tall * .5, 8), 36)
	await _shot("hero")

func side() -> void:
	_add(Vector3(0, 0, 8), 80)
	_look(Vector3(0, tall * .6, 8 + tall * 2.5), Vector3(0, tall * .5, 8), 36)
	await _shot("side")

func back() -> void:
	_add(Vector3(0, 0, 8), 155)
	_look(Vector3(0, tall * .9, 8 + tall * 2.5), Vector3(0, tall * .5, 8), 36)
	await _shot("back")

func high() -> void:
	evening.set_hour(4, 0.0)
	_add(Vector3(0, 0, 1))
	camera.position = Vector3(0, 12.6, 13.6)
	camera.rotation = Vector3(deg_to_rad(-44), 0, 0)
	camera.fov = 40
	await _shot("high")

## `high` with the tilt of 32 degrees that a boss has in this view.
func tilt() -> void:
	evening.set_hour(4, 0.0)
	var made := _add(Vector3(0, 0, 1))
	made.rotation.x = deg_to_rad(-32)
	camera.position = Vector3(0, 12.6, 13.6)
	camera.rotation = Vector3(deg_to_rad(-44), 0, 0)
	camera.fov = 40
	await _shot("tilt")

func low() -> void:
	_add(Vector3(0, 0, 4))
	camera.position = Vector3(0, 4.2, 13.5)
	camera.rotation = Vector3(deg_to_rad(-11), 0, 0)
	camera.fov = 48
	await _shot("low")

func crowd() -> void:
	evening.set_hour(4, 0.0)
	for i in 24:
		_add(Vector3(-7.0 + (i % 8) * 2.0 + .3 * sin(i * 3.0), 0, -4.0 + 2.6 * (i / 8) + .4 * sin(i * 2.0)))
	camera.position = Vector3(0, 12.6, 13.6)
	camera.rotation = Vector3(deg_to_rad(-44), 0, 0)
	camera.fov = 40
	await _shot("crowd")

## Above it walks to the camera, to the side, away, and winds up. Below it strikes, is hurt, is put together, and breaks twice.
func acts() -> void:
	evening.set_hour(4, 0.0)
	var poses := [[Vector4.ZERO, 0.0], [Vector4.ZERO, 1.57], [Vector4.ZERO, 3.14], [Vector4(1, 0, 0, 0), 0.0],
		[Vector4(0, 1, 0, 0), 0.0], [Vector4(0, 0, 1, 0), 0.0], [Vector4(0, 0, 0, -0.45), 0.0], [Vector4(0, 0, 0, 0.2), 0.0], [Vector4(0, 0, 0, 0.5), 0.0]]
	for i in poses.size():
		var mount := _add(Vector3((i % 5 - 2) * tall * 2.2 + (i / 5) * tall * 1.1, 0, 5.0 + (i / 5) * tall * 2.4))
		mount.act = poses[i][0]
		mount.gait = Vector3(1.0, poses[i][1], i * 1.3)
	_look(Vector3(0, tall * 4.0, 5.0 + tall * 7.4), Vector3(0, tall * .3, 5.0 + tall * 1.0), 46)
	await _shot("acts")

## One machine from the front and from behind, at every hour of the game.
func hours() -> void:
	for hour in 6:
		evening.set_hour(hour, 0.0)
		_add(Vector3(-tall * .62, 0, 8), 24)
		_add(Vector3(tall * .62, 0, 8), 150)
		_look(Vector3(0, tall * 1.1, 8 + tall * 2.6), Vector3(0, tall * .5, 8), 36)
		await _shot("hour%d" % hour)

## Straight from the front, near.
func front() -> void:
	_add(Vector3(0, 0, 8))
	_look(Vector3(0, tall * .75, 8 + tall * 1.9), Vector3(0, tall * .55, 8), 36)
	await _shot("front")

## A boss as it is, after its first covers and after the last ones.
func stages() -> void:
	for stage in 3:
		var made := _add(Vector3((stage - 1) * tall * 1.35, 0, 7), 8)
		for part in made.find_children("*", "MeshInstance3D", true, false):
			var notes: Dictionary = part.get_meta(&"extras", {})
			part.visible = int(notes.get("stage", 0)) == 0 or int(notes.stage) > stage
	_look(Vector3(0, tall * .9, 7 + tall * 3.3), Vector3(0, tall * .48, 7), 36)
	await _shot("stages")

## A machine of ours with all that grows on it: nothing, one step, three steps, from the front and from behind; then the elements.
func grown() -> void:
	var growth: Node = app.growth
	var kind: GDScript = load("res://five/wheel.gd")
	var text: String = {"chariot": "車", "horse": "馬", "cannon": "炮", "elephant": "象"}[model]
	var bodies: Dictionary = growth._mechs
	var unit: Node3D = bodies[text].unit
	unit.reparent(root, false)
	unit.visible = true
	unit.process_mode = Node.PROCESS_MODE_DISABLED
	for case: Array in [[1, [0, 0, 0, 0, 0], 20], [3, [0, 0, 0, 0, 0], 20], [3, [0, 0, 0, 0, 0], 150], [0, [40, 0, 0, 0, 0], 20], [0, [0, 40, 0, 0, 0], 20], [0, [0, 0, 40, 0, 0], 20], [0, [0, 0, 0, 40, 0], 20], [0, [0, 0, 0, 0, 40], 20], [3, [8, 8, 8, 8, 8], 20]]:
		var steps := {}
		for group: String in growth.Looks.GROUPS:
			steps[group] = case[0]
		growth.wear(steps, kind.read(case[1]))
		unit.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(case[2])), Vector3(0, 0, 8))
		_look(Vector3(0, tall * .9, 8 + tall * 2.9), Vector3(0, tall * .55, 8), 36)
		await _shot("grown%d_%s_%d" % [case[0], "".join(case[1].map(func(n: int) -> String: return str(int(n > 0)))), case[2]])

## All small enemies that there are, each in its own lacquer, from above at night and from below in the evening.
func band() -> void:
	var mine := [model, look, tall]
	var own := {"foe_metal": "metal", "foe_wood": "wood", "foe_forest": "wood", "foe_water": "water", "foe_fire": "fire", "foe_blaze": "fire", "foe_earth": "earth"}
	var all := Array(DirAccess.get_files_at(ProjectSettings.globalize_path("res://").path_join("../blender/bone/out"))).filter(func(name: String) -> bool: return name.begins_with("foe_") and name.ends_with(".glb"))
	for night in [true, false]:
		evening.set_hour(4 if night else 2, 0.0)
		for i in 24:
			model = String(all[i % all.size()]).get_basename()
			look = own.get(model, "cinnabar")
			_add(Vector3(-7.0 + (i % 8) * 2.0, 0, -3.0 + 2.9 * (i / 8) + .3 * sin(i * 2.0)))
		camera.position = Vector3(0, 12.6, 13.6) if night else Vector3(0, 4.2, 14.5)
		camera.rotation = Vector3(deg_to_rad(-44 if night else -11), 0, 0)
		camera.fov = 40 if night else 48
		model = mine[0]
		await _shot("band" if night else "band_low")
	look = mine[1]

func looks() -> void:
	var mine := [model, look, tall]
	for night in [true, false]:
		evening.set_hour(4 if night else 2, 0.0)
		var names: Array = Paint.LOOKS.keys()
		for i in names.size() * 3:
			look = names[i % names.size()]
			_add(Vector3(-7.4 + (i % names.size()) * 1.85, 0, -2.6 + 2.5 * (i / names.size()) + .3 * sin(i * 2.0)))
		var hero_: Node3D = load("res://glyph/factory.gd").make("車")
		hero_.add_to_group("bone")
		hero_.position = Vector3(0, 0, 5.2)
		root.add_child(hero_)
		camera.position = Vector3(0, 12.6, 13.6) if night else Vector3(0, 4.2, 14.5)
		camera.rotation = Vector3(deg_to_rad(-44 if night else -11), 0, 0)
		camera.fov = 40 if night else 48
		await _shot("looks" if night else "looks_low")
	model = mine[0]
	look = mine[1]

## Left the strokes alone, right all the rest.
func check() -> void:
	_add(Vector3(-tall * .75, 0, 8), 14, 1)
	_add(Vector3(tall * .75, 0, 8), 14, 2)
	_look(Vector3(0, tall * .7, 8 + tall * 3.0), Vector3(0, tall * .5, 8), 36)
	await _shot("check")
