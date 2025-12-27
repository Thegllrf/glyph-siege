extends SceneTree
# Our four machines with what grows on them, side by side on the real board, with the parts of blender/bone/out/gear.glb:
# python3 tools/quiet.py "$GODOT" --path game --resolution 1920x1080 -s $PWD/blender/bone/gear_show.gd -- <folder> <case> ... [near=車] [parts] [arms]
# A case is <steps 0-3><element 0-5, 6 for all of them>, as 30 or 04. Pictures: <case>_high, <case>_low, and with near= that machine alone.
const Paint := preload("res://bone/paint.gd")
const LINE := ["車", "馬", "炮", "象"]
var folder: String
var app: Node
var camera := Camera3D.new()
var evening: Node
var units := {}

func _initialize() -> void:
	_run.call_deferred()

func _save(label: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print("saved ", label, " triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func _view(high: bool) -> void:
	evening.set_hour(4 if high else 2, 0.0)
	camera.position = Vector3(0, 10.6, 13.6) if high else Vector3(0, 3.3, 16.4)
	camera.rotation = Vector3(deg_to_rad(-44 if high else -11), 0, 0)
	camera.fov = 40

func _run() -> void:
	var words := OS.get_cmdline_user_args()
	folder = words[0]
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
	app.process_mode = Node.PROCESS_MODE_DISABLED
	evening.process_mode = Node.PROCESS_MODE_ALWAYS
	for thing: Node3D in root.find_children("*", "Node3D", true, false):
		if thing.get_script() and thing.get_script().resource_path.get_slice("/", 2) in ["arms", "shot", "fx"]:
			thing.visible = false
	app.pilot.visible = false
	root.add_child(camera)
	camera.current = true
	_forge()
	if "parts" in words:
		await _parts()
	if "arms" in words:
		await _arms()
	for glyph: String in LINE:
		units[glyph] = app.growth._mechs[glyph].unit
		units[glyph].reparent(root, false)
		units[glyph].visible = true
		units[glyph].process_mode = Node.PROCESS_MODE_DISABLED
	var near := ""
	for word in words.slice(1):
		if word.begins_with("near="):
			near = word.get_slice("=", 1)
	for word in words.slice(1):
		if word.length() != 2 or not word.is_valid_int():
			continue
		_wear(int(word[0]), int(word[1]))
		for i in 4:
			units[LINE[i]].visible = true
			units[LINE[i]].transform = Transform3D(Basis.IDENTITY, Vector3(-6.0 + 4.0 * i, 0, 4.0))
		for high: bool in [true, false]:
			_view(high)
			await _save("%s_%s" % [word, "high" if high else "low"])
		if near:
			for glyph: String in LINE:
				units[glyph].visible = glyph == near
			for high: bool in [true, false]: # As in the game, only closer.
				units[near].transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, 4.0))
				_view(high)
				camera.fov = 15 if near == "馬" else 21
				camera.look_at(Vector3(0, 1.6, 4.0))
				await _save("%s_%s_%s" % [word, near, "high" if high else "low"])
			for turn: int in [20, 150]:
				units[near].transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(0, 0, 8))
				camera.position = Vector3(0, 3.0, 14.6)
				camera.fov = 36 if near == "馬" else 46
				camera.look_at(Vector3(0, 1.45, 8))
				await _save("%s_%s_%d" % [word, near, turn])
	quit()

# The parts that are in the folder of Blender, in the place of the imported ones.
func _forge() -> void:
	var state := GLTFState.new()
	var reader := GLTFDocument.new()
	reader.append_from_file(ProjectSettings.globalize_path("res://").path_join("../blender/bone/out/gear.glb"), state)
	var crate := reader.generate_scene(state)
	var shapes: Dictionary = app.growth._shapes
	var halo := ArrayMesh.new()
	for part: MeshInstance3D in crate.find_children("*", "MeshInstance3D", true, false):
		shapes[String(part.name)] = part.mesh
	for i in 5:
		var name: String = app.growth.SPROUTS[app.growth.RING[i]]
		halo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shapes["halo_" + name].surface_get_arrays(0))
		halo.surface_set_material(i, app.growth._skins[name])
	shapes["halo"] = halo
	crate.free()

func _wear(steps: int, element: int) -> void:
	var items := {}
	for group: String in app.growth.Looks.GROUPS:
		items[group] = steps
	var counts := [0, 0, 0, 0, 0]
	if element == 6:
		counts = [8, 8, 8, 8, 8]
	elif element:
		counts[element - 1] = 40
	app.growth.wear(app.growth.Looks.steps([]), app.growth.NONE)
	app.growth.wear(items, app.growth.Wheel.read(counts))
	for glyph: String in LINE:
		var sum := 0
		for part: MeshInstance3D in app.growth._mechs[glyph].worn.values():
			for i in part.mesh.get_surface_count():
				sum += part.mesh.surface_get_array_index_len(i) / 3
		print(steps, element, " ", glyph, " adds ", sum, " triangles in ", app.growth._mechs[glyph].worn.size())

# Every shape alone, twice: from the front and a little from the side.
func _parts() -> void:
	var names := ["plate", "skirt", "wall", "edge", "fang", "brake", "coil", "feeder", "pod", "thruster", "fin", "flag", "metal_1", "metal_2", "wood_1", "wood_2", "water_1", "water_2", "fire_1", "fire_2", "earth_1", "earth_2", "halo"]
	var row: Array[Node3D] = []
	for i in names.size():
		var part := MeshInstance3D.new()
		part.mesh = app.growth._shapes[names[i]]
		if names[i] != "halo":
			part.material_override = app.growth._skins.get(names[i].get_slice("_", 0), app.growth._skins.jade)
		part.position = Vector3(-9.1 + 2.6 * (i % 8), 0.6 + 3.2 * (2 - i / 8), 2)
		part.scale = Vector3.ONE * (0.6 if names[i] in ["brake", "coil"] else 1.0)
		root.add_child(part)
		row.append(part)
	evening.set_hour(2, 0.0)
	camera.position = Vector3(0, 6.0, 25)
	camera.fov = 26
	camera.look_at(Vector3(0, 5.0, 2))
	for turn: int in [0, -40]:
		for part in row:
			part.rotation = Vector3(0.15, deg_to_rad(turn), 0)
		await _save("parts%d" % absi(turn))
	for part in row:
		part.queue_free()

# The second weapons as they are in the game, in all three levels.
func _arms() -> void:
	var names := ["rod_1", "rod_2", "rod_3", "moon_1", "moon_2", "moon_3", "box_1", "box_2", "box_3", "blade", "arrow", "bracket"]
	var row: Array[Node3D] = []
	for i in names.size():
		var part: MeshInstance3D = app.arms.piece(names[i])
		part.position = Vector3(-3.6 + 1.45 * (i % 6), 4.4 - 1.8 * (i / 6), 6)
		part.rotation = Vector3(0.9 if names[i] == "blade" else 0.1, deg_to_rad(-60 if names[i] == "arrow" else -14), 0)
		root.add_child(part)
		row.append(part)
	evening.set_hour(2, 0.0)
	camera.position = Vector3(0, 4.0, 15)
	camera.fov = 28
	camera.look_at(Vector3(0, 3.6, 6))
	await _save("arms")
	for part in row:
		part.queue_free()
