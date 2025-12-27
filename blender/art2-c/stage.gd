extends SceneTree
# Pictures of the raw GLBs on the real board, without the import:
# godot --path game --resolution 1920x1080 -s ../blender/art2-c/stage.gd -- <folder> <shot> ...
var folder: String
var app
var camera := Camera3D.new()
var machines := {}
var evening: Node

const Paint := preload("res://art2/paint.gd")

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _load(name: String, look: String, size: float) -> Node3D:
	var state := GLTFState.new()
	var reader := GLTFDocument.new()
	reader.append_from_file(ProjectSettings.globalize_path("res://").path_join("../blender/art2-c/out/%s.glb" % name), state)
	var made := reader.generate_scene(state) as Node3D
	made.set_meta("skins", Paint.dress(made, look))
	for skin in made.get_meta("skins"):
		skin.set_shader_parameter("reach", {"chariot": 2.4, "corpse": 1.1, "giant": 5.0}[name])
		if name == "corpse":
			skin.set_shader_parameter("scuff", 0.0)
	made.scale = Vector3.ONE * size
	return made

func _put(what: Node3D, at: Vector3, turn := 0.0) -> Node3D:
	root.add_child(what)
	what.position = at
	what.rotation.y = deg_to_rad(turn)
	return what

## What the weapon left in the air when the game stopped.
func _tidy() -> void:
	for thing: Node3D in root.find_children("*", "Node3D", true, false):
		if thing.get_script() and thing.get_script().resource_path.get_slice("/", 2) in ["arms", "shot", "fx"]:
			thing.visible = false
	for thing: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		if thing is MeshInstance3D:
			mesh = thing.mesh
		elif thing is MultiMeshInstance3D and thing.multimesh:
			mesh = thing.multimesh.mesh
		var skin := thing.material_override
		if not skin and mesh and mesh.get_surface_count():
			skin = mesh.surface_get_material(0)
		if skin is ShaderMaterial and skin.shader and skin.shader.resource_path.get_slice("/", 2) in ["arms", "shot", "fx"]:
			thing.visible = false

func _shot(label: String) -> void:
	for i in 12:
		_tidy()
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label)

func _look(from: Vector3, to: Vector3, fov: float) -> void:
	camera.position = from
	camera.look_at(to)
	camera.fov = fov

func _run() -> void:
	seed(411)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS # Otherwise the game draws 1600 x 900.
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 20:
		await process_frame
	app._select_chassis("車")
	app.start(app.SIEGE)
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
			evening.set_hour(4, 0.0)
	for i in 3:
		await process_frame
	app.process_mode = Node.PROCESS_MODE_DISABLED
	evening.process_mode = Node.PROCESS_MODE_ALWAYS
	app.pilot.visible = false
	root.add_child(camera)
	camera.current = true
	for i in 3:
		await process_frame
	for shot in OS.get_cmdline_user_args().slice(1):
		await call(shot)
	quit()

func _clear() -> void:
	for old in get_nodes_in_group("art2"):
		old.free()

func _add(name: String, at: Vector3, turn := 0.0) -> Node3D:
	var size: float = {"chariot": 0.56, "corpse": 1.0, "giant": 1.0}[name]
	var made := _put(_load(name, "jade" if name == "chariot" else "cinnabar", size), at, turn)
	made.add_to_group("art2")
	if name != "corpse":
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("5dffe0") if name == "chariot" else Color("ff6a1c")
		lamp.light_energy = 2.0 if name == "chariot" else 5.0
		lamp.omni_range = 2.4 if name == "chariot" else 4.0
		lamp.light_specular = 0.3
		made.add_child(lamp)
		lamp.position = Vector3(0, 2.0, -0.6) if name == "chariot" else Vector3(-1.1, 2.7, 0.9)
	return made

func three() -> void:
	_clear()
	_add("chariot", Vector3(-3.2, 0, 3.0), 28)
	_add("corpse", Vector3(0.2, 0, 4.2), 20)
	_add("giant", Vector3(3.4, 0, 1.0), -14)
	_look(Vector3(0, 3.0, 13.0), Vector3(0.3, 2.1, 0), 42)
	await _shot("three")

func sides() -> void:
	_clear()
	_add("chariot", Vector3(-4.4, 0, 2.0), 90)
	_add("chariot", Vector3(-1.2, 0, 2.0), 0)
	_add("chariot", Vector3(-4.0, 0, 6.0), 50)
	_add("corpse", Vector3(-0.6, 0, 6.5), 0)
	_add("corpse", Vector3(1.4, 0, 6.5), 60)
	_add("giant", Vector3(2.6, 0, 1.0), 0)
	_add("giant", Vector3(7.0, 0, 0.0), 65)
	_look(Vector3(1, 3.4, 15.5), Vector3(1, 2.0, 0), 44)
	await _shot("sides")

func game() -> void:
	_clear()
	_add("chariot", Vector3(0, 0, 1), 0)
	_add("giant", Vector3(5.5, 0, -3), 0)
	for i in 16:
		_add("corpse", Vector3(-7.0 + (i % 8) * 1.25, 0, -3.6 + 1.3 * (i / 8) + 0.3 * sin(i * 2.0)), 0)
	camera.position = Vector3(0, 12.6, 13.6)
	camera.rotation = Vector3(deg_to_rad(-44), 0, 0)
	camera.fov = 40
	await _shot("game")
	camera.position = Vector3(0, 4.2, 13.5)
	camera.rotation = Vector3(deg_to_rad(-11), 0, 0)
	camera.fov = 48
	await _shot("low")

func _pose(made: Node3D, name: String, turn: Vector3) -> void:
	var part := made.find_child(name, true, false) as Node3D
	part.rotation = Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), deg_to_rad(turn.z))

func _glow(made: Node3D, heat: float, strike: float) -> void:
	for skin in made.get_meta("skins"):
		skin.set_shader_parameter("heat", heat)
		skin.set_shader_parameter("strike", strike)

func _hour(number: int) -> void:
	evening.set_hour(number, 0.0)
	for i in 3:
		await process_frame

## Bends the knees and elbows of 死: stroke -> angle in radians.
func _fold(made: Node3D, angles: Dictionary) -> void:
	for part: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		var notes: Dictionary = part.get_meta("extras", {})
		for key: String in angles:
			if String(part.name).ends_with(key) and notes.has("knee"):
				part.set_instance_shader_parameter("own_knee", Vector4(notes.knee[1] - notes.at[1], notes.knee[2] - notes.at[2], angles[key], 0))

## Both blades raised like wings.
func _wings(made: Node3D) -> void:
	_pose(made, "ArmL", Vector3(10, 30, 0))
	_pose(made, "ArmR", Vector3(0, -140, 0))

func poses() -> void:
	for i in 4:
		_clear()
		await _hour(2)
		var made := _add("chariot", Vector3(.35, 0, 8), [12, 18, 24, 38][i])
		_wings(made)
		_glow(made, 1.1, 0.08)
		_look(Vector3(-.5, [.60, .85, .60, .75][i], 13.6), Vector3(-.05, 1.62, 8), 44)
		await _shot("pose%d" % i)

func hero() -> void:
	_clear()
	await _hour(2)
	var made := _add("chariot", Vector3(.20, 0, 8), 19)
	_wings(made)
	_glow(made, 1.1, 0.0)
	_look(Vector3(-.5, .92, 13.6), Vector3(.12, 1.72, 8), 46)
	await _shot("hero1")

## What a player sees when the camera comes near.
func close() -> void:
	_clear()
	await _hour(2)
	var made := _add("chariot", Vector3(0, 0, 8), 24)
	_wings(made)
	_glow(made, 1.1, 0.0)
	_look(Vector3(-2.6, 1.6, 12.0), Vector3(-.5, 1.9, 8.4), 34)
	await _shot("close0")
	_look(Vector3(.6, 2.6, 11.6), Vector3(.1, 1.9, 8), 34)
	await _shot("close1")
	_clear()
	var lord := _add("giant", Vector3(0, 0, 0), -24)
	_fold(lord, {"stroke2": -.35, "stroke5": -.45, "stroke3": .12, "stroke6": .10})
	_look(Vector3(-2.0, 3.6, 8.0), Vector3(-.7, 4.1, 0), 34)
	await _shot("close2")

## 車 against 死, with its army around its feet.
func boss() -> void:
	_clear()
	await _hour(2)
	var made := _add("chariot", Vector3(-2.9, 0, 6.2), 40)
	_pose(made, "ArmL", Vector3(28, 8, 0))
	_pose(made, "ArmR", Vector3(0, -112, 0))
	_glow(made, 1.1, 0.1)
	var lord := _add("giant", Vector3(1.5, 0, 1.6), -16)
	lord.scale = Vector3.ONE * 1.25
	_fold(lord, {"stroke2": -.35, "stroke5": -.45, "stroke3": .12, "stroke6": .10})
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for i in 46:
		var angle := dice.randf() * TAU
		var spot := Vector3(1.6, 0, 0.6) + Vector3(cos(angle) * 1.6, 0, sin(angle)) * dice.randf_range(3.2, 7.0)
		if spot.distance_to(Vector3(-3.1, 0, 6.2)) < 3.0 or spot.z > 5.2 or absf(spot.x) > 13.0 or absf(spot.x - 1.5) < 1.9 and spot.z > 0.0:
			continue
		_add("corpse", spot, clampf(rad_to_deg(atan2(-3.1 - spot.x, 6.2 - spot.z)) * 0.6, -40, 40))
	for spot: Vector3 in [Vector3(2.5, 0, 7.6), Vector3(4.7, 0, 6.3), Vector3(6.6, 0, 7.2)]: # Near enough to see their shadows.
		_add("corpse", spot, -34 - spot.x * 2.0)
	_look(Vector3(-1.7, 2.25, 13.8), Vector3(.35, 2.75, 2), 49)
	await _shot("boss1")

## The fronts of the three on a plain ground of the board's tone. small.py brings each to 170 pixels.
func small() -> void:
	_clear()
	await _hour(4)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	for thing: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		thing.visible = false
	var wall := MeshInstance3D.new() # The tone of the board in play: 52 of 255.
	wall.mesh = QuadMesh.new()
	wall.mesh.size = Vector2(60, 60)
	var paper := StandardMaterial3D.new()
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.disable_fog = true
	paper.albedo_color = Color(.17, .21, .215)
	wall.material_override = paper
	root.add_child(wall)
	wall.position = Vector3(0, 400, -12)
	for name: String in ["chariot", "corpse", "giant"]:
		_clear()
		_add(name, Vector3(0, 400, 0), 0)
		camera.size = {"chariot": 3.6, "corpse": 2.4, "giant": 7.4}[name]
		var middle := Vector3(0, 400 + camera.size * 0.45, 0)
		camera.position = middle + Vector3(0, sin(deg_to_rad(11)), cos(deg_to_rad(11))) * 12
		camera.look_at(middle)
		await _shot("small_" + name)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE

## Left without all that is not a stroke, right without the strokes.
func check() -> void:
	_clear()
	await _hour(4)
	for only in [1, 2]:
		var x := -4.7 if only == 1 else 4.7
		for thing: Array in [["chariot", Vector3(x - 2.9, 0, 2.6), 24], ["corpse", Vector3(x + 1.0, 0, 7.0), 14], ["giant", Vector3(x + 1.4, 0, .2), -10]]:
			var made := _add(thing[0], thing[1], thing[2])
			for skin in made.get_meta("skins"):
				skin.set_shader_parameter("only", only)
	_look(Vector3(0, 3.4, 18.5), Vector3(0, 2.5, 0), 40)
	await _shot("check")

func front() -> void:
	_clear()
	_add("chariot", Vector3(0, 0, 0), 0)
	_look(Vector3(0, 2.2, 8.0), Vector3(0, 1.35, 0), 36)
	await _shot("front")

func husk() -> void:
	_clear()
	_add("corpse", Vector3(-1.7, 0, 5), 24)
	_add("corpse", Vector3(.6, 0, 5), -14)
	_look(Vector3(0, 1.1, 10.2), Vector3(-.4, .75, 5), 36)
	await _shot("husk")

func beast() -> void:
	_clear()
	var lord := _add("giant", Vector3(0, 0, 0), -24)
	_fold(lord, {"stroke2": -.35, "stroke5": -.45, "stroke3": .12, "stroke6": .10})
	_look(Vector3(0, 1.0, 9.6), Vector3(0.1, 2.9, 0), 40)
	await _shot("beast")

func back() -> void:
	_clear()
	_add("chariot", Vector3(-2.2, 0, 2), 155)
	_add("giant", Vector3(3.0, 0, 0), 150)
	_look(Vector3(0, 3.4, 12), Vector3(0.6, 2.2, 0), 44)
	await _shot("back")
