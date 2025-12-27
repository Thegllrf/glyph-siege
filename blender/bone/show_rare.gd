extends "show.gd"
# show.gd for the rare guests, straight from blender/bone/out/guests.glb, in the pose in which they are drawn:
# python3 tools/quiet.py "$GODOT" --path game --resolution 1920x1080 -s $PWD/blender/bone/show_rare.gd -- <folder> <character> <options> - <shot> ...
# Options: ruin=2 the make-up of 雨, file=guest_cloud another file of that folder, or a dash. A further shot: face, the mask from near. The two cameras of the game tilt the plate with the character, as in the game.
const Guest := preload("res://bone/guest_paint.gd")
var text := ""
var ruin := 0.0
var file := "guests"
var lean := 0.0

func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	folder = words[0]
	text = words[1]
	model = text
	tall = 3.9
	for word: String in words[2].split(","):
		if word.begins_with("ruin="):
			ruin = float(word.get_slice("=", 1))
			model = text + "_" + word.get_slice("=", 1)
		elif word.begins_with("file="):
			file = word.get_slice("=", 1)
	_run.call_deferred()

func _add(at: Vector3, turn := 0.0, only := 0) -> Node3D:
	var state := GLTFState.new()
	var reader := GLTFDocument.new()
	reader.append_from_file(ProjectSettings.globalize_path("res://").path_join("../blender/bone/out/%s.glb" % file), state)
	var crate := reader.generate_scene(state) as Node3D
	var form: Node3D
	for thing: Node3D in crate.find_children("*", "Node3D", true, false):
		if str(thing.get_meta("extras", {}).get("glyph", "")) == text:
			form = thing
	var made := Node3D.new()
	root.add_child(made)
	made.add_to_group("bone")
	form.owner = null
	form.reparent(made, false)
	form.position = Vector3.ZERO
	crate.free()
	var pivot := float(form.get_meta("extras").pivot)
	form.position = Vector3.UP * pivot - Basis(Vector3.RIGHT, deg_to_rad(lean)) * Vector3.UP * pivot
	form.rotation.x = deg_to_rad(lean)
	var skin := Guest.skin(text)
	skin.set_shader_parameter("only", only)
	for part: MeshInstance3D in form.find_children("*", "MeshInstance3D", true, false):
		var notes: Dictionary = part.get_meta("extras", {})
		part.set_surface_override_material(0, Guest.mask(notes.paint) if notes.has("paint") else skin)
		if notes.has("paint"):
			part.get_surface_override_material(0).set_shader_parameter("ruin", ruin)
		if notes.has("look"):
			var own := Guest.skin(notes.look)
			own.set_shader_parameter("only", only)
			part.set_surface_override_material(0, own)
		var id := part.name.get_slice("_", 1)
		part.visible = not notes.has("hide") or (ruin > 2.5 and id in ["Fury", "Jaw", "Fangs"])
		if id == "Face":
			part.visible = ruin <= 2.5 and only != 1
		if id == "Blade":
			for i in range(1, 9):
				var more := part.duplicate() as MeshInstance3D
				form.add_child(more)
				more.rotation.z = deg_to_rad((1 if i % 2 else -1) * 25.0 * ((i + 1) / 2))
				more.set_surface_override_material(0, skin)
	made.position = at
	made.rotation.y = deg_to_rad(turn)
	return made

func face() -> void:
	_add(Vector3(0, 0, 8), 8)
	var at := Vector3(0, {"雨": 2.95, "熙": 3.85, "区": 2.3}.get(text, 2.65), 8) + (Vector3.LEFT * 1.1 if text == "奶奶" else Vector3.ZERO)
	_look(at + Vector3.BACK * 2.6, at, 30)
	await _shot("face")

func high() -> void:
	lean = -32.0
	await super()
	lean = 0.0

func low() -> void:
	lean = -9.0
	await super()
	lean = 0.0
