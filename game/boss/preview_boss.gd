extends SceneTree
## Pictures of the general from both camera heights in every stage and of its fall.
## godot --path game -s res://boss/preview_boss.gd -- <folder> [only labels that contain this]

const General := preload("res://boss/general.gd")
const Factory := preload("res://glyph/factory.gd")
const TICK := 1.0 / 60.0

var folder: String
var only := ""
var arena := preload("res://core/arena.gd").new()
var pilot: Node3D = preload("res://pilot/pilot.tscn").instantiate()
var core := preload("res://keep/core.gd").new()


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	folder = words[0]
	only = words[1] if words.size() > 1 else ""
	_review.call_deferred()


func _shot(label: String) -> void:
	if only and not label.contains(only):
		return
	for wide in [false, true]:
		pilot.wide = wide
		pilot._pivot = pilot.global_position
		pilot._follow(5.0)
		for i in 3:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("%s-%s.png" % [label, "high" if wide else "low"]))
		print(label, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))


func _step(general: General, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		general._physics_process(TICK)


func _until(general: General, kind: int, rest := 0.0) -> void:
	for i in 3000:
		general._physics_process(TICK)
		if general._phase == General.Phase.WARN and general._kind == kind:
			break
	_step(general, rest)


func _review() -> void:
	seed(4471)
	root.add_child(arena)
	arena.showroom()
	arena.deploy()
	var horizon := preload("res://core/drive/horizon.gd").new()
	arena.add_child(horizon)
	horizon.open(arena.environment)
	arena.add_child(pilot)
	pilot.set_physics_process(false)
	var rig := Factory.make("車")
	pilot.add_child(rig)
	pilot.configure_view("車", rig, false)
	arena.add_child(core)
	core.begin()
	for i in 6:
		var mob := Factory.make("死" if i % 3 == 0 else "尸")
		arena.add_child(mob)
		mob.position = Vector3(8.8 * sin(i * 1.05 + 0.55), 0, 6.2 * cos(i * 1.05 + 0.55) - 1.0)
		pilot.register_foe(mob)
	pilot.global_position = Vector3(-1.5, 0, 5.5)
	var before := Time.get_ticks_usec()
	var general := General.new()
	print("built in %.1f ms" % ((Time.get_ticks_usec() - before) / 1000.0))
	arena.add_child(general)
	general.set_physics_process(false)
	general._dice.seed = 5
	general._figure._dice.seed = 5
	general.global_position = Vector3(10, 0, 1)
	general.pilot = pilot
	general.deploy(core)
	pilot.register_foe(general)
	_step(general, 0.7)
	await _shot("0-entry")
	_step(general, 1.1)
	await _shot("1-march")
	_until(general, General.Pose.ORDER, 0.8)
	await _shot("1-order-a")
	_step(general, 0.45)
	await _shot("1-order-b")
	for i in 3000:
		general._physics_process(TICK)
		if general._order.live and general._on_core and general._order.age > 0.9:
			break
	await _shot("1-core")
	general.take_hit(90)
	_step(general, 0.45)
	await _shot("2-rage")
	_step(general, 2.0)
	await _shot("2-march")
	_until(general, General.Pose.CHECK, 0.75)
	await _shot("2-check-a")
	_step(general, 0.35)
	await _shot("2-check-b")
	for i in 3000:
		general._physics_process(TICK)
		if general._phase == General.Phase.LEAP and general._remain < 0.45:
			break
	await _shot("2-leap")
	general.take_hit(90)
	_step(general, 0.6)
	await _shot("3-rage")
	_until(general, General.Pose.WAVE, 0.7)
	await _shot("3-wave-a")
	_step(general, 0.9)
	await _shot("3-wave-b")
	_until(general, General.Pose.CHECK, 0.85)
	await _shot("3-check-a")
	_step(general, 0.2)
	await _shot("3-check-b")
	_until(general, General.Pose.ORDER, 0.55)
	await _shot("3-order-a")
	_step(general, 0.45)
	await _shot("3-order-b")
	_step(general, 1.6)
	general.take_hit(999)
	for part: Array in [["a", 0.7], ["b", 0.3], ["c", 0.35], ["d", 0.5], ["e", 0.6]]:
		_step(general, part[1])
		await _shot("4-fall-" + part[0])
	quit()
