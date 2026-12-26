extends SceneTree
## Render camera and lighting checks without menu, weapons, HUD or a director.
## godot --path game -s res://core/forge/inspect.gd -- /path/to/empty-directory

const Arena := preload("res://core/arena.gd")
const Factory := preload("res://glyph/factory.gd")
var directory: String


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
		printerr("Supply a writable capture directory after --")
		quit(1)
		return
	directory = args[0]
	_render.call_deferred()


func _capture(label: String) -> void:
	for frame in 5:
		await RenderingServer.frame_post_draw
	var path := directory.path_join(label + ".png")
	if not FileAccess.file_exists(path):
		print(path, " ", root.get_texture().get_image().save_png(path))


func _render() -> void:
	seed(4471)
	var arena := Arena.new()
	root.add_child(arena)
	arena.showroom()
	for glyph in ["車","馬","炮","象"]:
		arena.preview(glyph,Factory)
		await _capture(glyph)
	arena.deploy()
	var horizon := preload("res://core/drive/horizon.gd").new()
	arena.add_child(horizon)
	horizon.open(arena.environment)
	var pilot := preload("res://pilot/pilot.tscn").instantiate()
	arena.add_child(pilot)
	var rig := Factory.make("車")
	pilot.add_child(rig)
	pilot.configure_view("車",rig,false)
	for i in 7:
		var mob := Factory.make("死" if i%3 == 0 else "尸")
		arena.add_child(mob)
		mob.position = Vector3(6.8*sin(i*.9+.55),0,5.2*cos(i*.9+.55)-3.0)
		pilot.register_foe(mob)
	await _capture("low")
	pilot.switch_view()
	# Complete the blend before capturing, so enemies tilt with the pilot.
	pilot._process(1.0)
	await _capture("court")
	var cam := Camera3D.new()
	arena.add_child(cam)
	cam.current = true
	cam.position = Vector3(0,41,25.2)
	cam.look_at(Vector3.ZERO)
	cam.fov = 44
	await _capture("full")
	quit()
