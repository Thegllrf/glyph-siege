extends SceneTree
## Pictures of 龍 in every phase, from both cameras, into an empty folder. A second word takes only those
## whose name contains it.
## godot --position 40,40 --path game -s res://dragon/preview_dragon.gd -- <folder> coil

const Dragon := preload("res://dragon/dragon.gd")
const TICK := 1.0 / 60.0

var folder: String
var only := ""
var arena := preload("res://core/arena.gd").new()
var pilot: Node3D = preload("res://pilot/pilot.tscn").instantiate()
var core := preload("res://keep/core.gd").new()
var dragon := Dragon.new()


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	folder = words[0]
	if words.size() > 1:
		only = words[1]
	_review.call_deferred()


func _review() -> void:
	root.add_child(arena)
	arena.showroom()
	arena.deploy()
	var horizon := preload("res://core/drive/horizon.gd").new()
	arena.add_child(horizon)
	horizon.open(arena.environment)
	arena.add_child(pilot)
	pilot.set_physics_process(false)
	var rig := preload("res://glyph/factory.gd").make("車")
	pilot.add_child(rig)
	pilot.configure_view("車", rig, false)
	pilot.global_position = Vector3(-1.5, 0, 5.5)
	arena.add_child(core)
	core.begin()
	arena.add_child(dragon)
	dragon.set_physics_process(false)
	dragon._dice.seed = 5
	dragon._figure._dice.seed = 5
	dragon.global_position = Vector3(7.5, 0, 1.5)
	dragon.pilot = pilot
	dragon.deploy(core)
	pilot.register_foe(dragon)
	await _show("0-entry", 1.4)
	await _show("1-rest", 1.0)
	_until(Dragon.Phase.WARN, "dive")
	await _show("1-dive-mark", 1.0)
	_until(Dragon.Phase.STRIKE, "dive")
	await _show("1-dive", 0.25)
	dragon.take_hit(100)
	await _show("2-rage", 0.7)
	_until(Dragon.Phase.COIL, "coil")
	await _show("2-coil", 3.0)
	for clasp: Node3D in dragon.clasps.duplicate():
		clasp.take_hit(99)
	await _show("2-stun", 1.0)
	dragon.take_hit(maxi(0, dragon.hp - 60))
	_until(Dragon.Phase.WARN, "breath")
	await _show("3-breath-mark", 1.2)
	_until(Dragon.Phase.STRIKE, "breath")
	await _show("3-breath", 0.5)
	dragon.take_hit(999)
	await _show("4-writhe", 1.2)
	await _show("4-burst", 0.6)
	await _show("4-rubble", 1.2)
	quit()


func _step(seconds: float) -> void:
	for i in roundi(seconds / TICK):
		dragon._physics_process(TICK)


func _until(phase: int, next: String) -> void:
	for i in 6000:
		dragon._physics_process(TICK)
		if dragon._phase == phase and dragon._next == next:
			return


func _show(label: String, after: float) -> void:
	_step(after)
	if only and not only in label:
		return
	for wide: bool in [false, true]:
		pilot.wide = wide
		pilot._pivot = pilot.global_position
		pilot._follow(5.0)
		if dragon.alive:
			dragon._pose(0.0001)
		for i in 3:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("%s-%s.png" % [label, "high" if wide else "low"]))
