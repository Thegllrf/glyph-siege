extends SceneTree
## The whole cinnabar army under the light of the arena, from both cameras. Needs a window.
## godot --path game --position 40,40 -s res://foes/muster.gd -- <folder> [round for the light] [only labels with this]
## Prints triangles, draw calls and the time of a frame without vsync. "crowd" shows 30 of each small machine at once.

const TICK := 1.0 / 60.0
const SMALL := ["res://foes/crossbow.gd", "res://foes/ram.gd", "res://gunner/gunner.gd"]
var folder: String
var arena := preload("res://core/arena.gd").new()
var pilot: Node3D = preload("res://pilot/pilot.tscn").instantiate()
var core := preload("res://keep/core.gd").new()
var _only := ""


func _initialize() -> void:
	_review.call_deferred()


func _triangles(host: Node) -> int:
	var sum := 0
	for view: MeshInstance3D in host.find_children("*", "MeshInstance3D", true, false):
		if view.mesh:
			for i in view.mesh.get_surface_count():
				var made := view.mesh.surface_get_arrays(i)
				sum += (made[Mesh.ARRAY_INDEX].size() if made[Mesh.ARRAY_INDEX] else made[Mesh.ARRAY_VERTEX].size()) / 3
	return sum


func _add(path: String, at: Vector3, yaw := 0.0) -> Node3D:
	var foe: Node3D = load(path).new()
	arena.add_child(foe)
	foe.position = at
	pilot.register_foe(foe)
	if path in SMALL:
		if foe.get("core") == null and "core" in foe:
			foe.core = core
		foe.deploy(1.8, 9)
		if "_rig" in foe and yaw != 0.0:
			foe._rig.rotation.y = yaw
	else:
		if "pilot" in foe:
			foe.pilot = pilot
		foe.deploy(core)
	return foe


func _shot(label: String) -> void:
	for wide in [false, true]:
		var id := "%s-%s" % [label, "high" if wide else "low"]
		if _only and not id.contains(_only):
			continue
		pilot.wide = wide
		pilot._pivot = pilot.global_position
		pilot._follow(5.0)
		for i in 4:
			await RenderingServer.frame_post_draw
		var since := Time.get_ticks_usec()
		for i in 60:
			await RenderingServer.frame_post_draw
		var spent := (Time.get_ticks_usec() - since) / 60000.0
		root.get_texture().get_image().save_png(folder.path_join(id + ".png"))
		print(id, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " ms per frame ", snappedf(spent, 0.01))


func _review() -> void:
	var words := OS.get_cmdline_user_args()
	folder = words[0]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	seed(4471)
	root.add_child(arena)
	arena.showroom()
	arena.deploy()
	arena.mood(int(words[1]) if words.size() > 1 else 6, 0.0)
	_only = words[2] if words.size() > 2 else ""
	var horizon := preload("res://core/drive/horizon.gd").new()
	arena.add_child(horizon)
	horizon.open(arena.environment)
	arena.add_child(pilot)
	pilot.set_physics_process(false)
	var rig := preload("res://glyph/factory.gd").make("車")
	pilot.add_child(rig)
	pilot.configure_view("車", rig, false)
	arena.add_child(core)
	core.begin()
	pilot.global_position = Vector3(0, 0, 5.5)
	var foes: Array[Node3D] = []
	for i in 3:
		for path in SMALL:
			var foe := _add(path, Vector3(-7.2 + 3.6 * (SMALL.find(path) + i * 0.33) + (4.6 if path == SMALL[2] else 0.0), 0, 2.6 - 3.4 * i), [0.0, 0.7, -0.9][i])
			if i == 0:
				print(path, " triangles ", _triangles(foe), " nodes ", foe.find_children("*", "", true, false).size())
			foes.append(foe)
	for i in 30:
		await physics_frame
	await _shot("1-small")
	for foe in foes:
		foe.queue_free()
	for path in ["res://giant/giant.gd", "res://boss/general.gd"]:
		var lord := _add(path, Vector3(6.5, 0, -0.5))
		print(path, " triangles ", _triangles(lord), " nodes ", lord.find_children("*", "", true, false).size())
		for i in 150:
			await physics_frame
		await _shot("2-giant" if path.contains("giant") else "3-general")
		lord.queue_free()
	if _only.is_empty() or "4-crowd-high-low".contains(_only):
		for i in 90:
			_add(SMALL[i % 3], Vector3(-12.0 + 2.6 * (i % 10), 0, 5.0 - 1.9 * (i / 10)), 0.01 + 0.2 * (i % 5))
		for i in 30:
			await physics_frame
		await _shot("4-crowd")
	quit()
