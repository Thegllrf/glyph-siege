extends SceneTree
## Cost of the effects with 100 enemies on the board. Needs a window:
## godot --path game -s res://fx/tests/measure_fx.gd -- [idle|shots|deaths] [seconds]
## idle: enemies only. shots: 車 馬 炮 with 10 shots per second each. deaths: shots and 30 deaths per second.

const ENEMIES := 100
const RATE := 10.0
const DEATHS := 30.0
const GLYPHS := ["尸", "尸", "刀", "死", "金", "木", "水", "火", "土"]

class Dummy extends Node3D:
	func take_hit(_amount: int) -> void:
		pass

var mode := "shots"
var seconds := 12.0
var weapons: Array[Node3D] = []
var arena: Node3D
var shatter: Node3D
var clock := 0.0
var due := 0.0
var due_death := 0.0
var shots := 0
var turn := 0
var spots: Array[Vector3] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		mode = args[0]
	if args.size() > 1:
		seconds = float(args[1])
	_run.call_deferred()


func _run() -> void:
	seed(7)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	arena = preload("res://core/arena.gd").new()
	root.add_child(arena)
	arena.deploy()
	var horizon: Node = load("res://core/drive/horizon.gd").new()
	arena.add_child(horizon)
	horizon.open(arena.environment)
	var camera := Camera3D.new()
	camera.fov = 40.0
	arena.add_child(camera)
	camera.global_position = Vector3(0, 16.8, 16.6)
	camera.rotation.x = deg_to_rad(-44.0)
	camera.far = 175.0
	camera.make_current()
	var factory: Script = load("res://glyph/factory.gd")
	arena.add_child(factory.make("車"))
	for i in ENEMIES:
		var foe := Dummy.new()
		arena.add_child(foe)
		var angle := i * 2.39996
		foe.position = Vector3(cos(angle), 0, sin(angle)) * (3.0 + 9.5 * sqrt(i / float(ENEMIES)))
		foe.add_child(factory.make(GLYPHS[i % GLYPHS.size()]))
		foe.add_to_group(&"mobs")
		spots.append(foe.position)
	for glyph in ["車", "馬", "炮"]:
		var weapon: Node3D = load("res://shot/weapon.tscn").instantiate()
		arena.add_child(weapon)
		weapon.configure(glyph)
		weapon.upgrade()
		weapon.pierce = 2
		weapons.append(weapon)
	if mode == "deaths":
		shatter = load("res://fx/shatter.gd").new()
		arena.add_child(shatter)
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	for i in 240: # Lets the pipelines settle.
		_fight(1.0 / 60.0)
		await process_frame
	var frames: Array[float] = []
	var cpu := 0.0
	var gpu := 0.0
	var draws := 0
	var peak := 0
	var most := 0
	var spent := 0.0
	var before := Time.get_ticks_usec()
	var start := before
	while Time.get_ticks_usec() - start < seconds * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - before) / 1000.0)
		_fight((now - before) / 1e6)
		spent += Time.get_ticks_usec() - now
		before = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(view)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		var drawn := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		draws += drawn
		peak = maxi(peak, drawn)
		most = maxi(most, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	var count := frames.size()
	var total := 0.0
	for ms in frames:
		total += ms
	frames.sort()
	print("%s: frame mean %.2f ms, p95 %.2f, p99 %.2f, worst %.2f | render cpu %.2f gpu %.2f | shot code %.3f ms | draw calls mean %.0f max %d | nodes max %d | shots %d" % [
		mode, total / count, frames[int(count * 0.95)], frames[int(count * 0.99)], frames[-1], cpu / count, gpu / count,
		spent / count / 1000.0, float(draws) / count, peak, most, shots])
	quit()


func _fight(delta: float) -> void:
	if mode == "idle":
		return
	clock += delta
	while clock >= due:
		due += 1.0 / RATE / weapons.size()
		var weapon := weapons[turn % weapons.size()]
		var angle := turn * 0.7
		turn += 1
		shots += 1
		weapon.shoot(Vector3.ZERO, Vector3(cos(angle), 0, sin(angle)))
	while shatter and clock >= due_death:
		due_death += 1.0 / DEATHS
		shatter.burst(spots[randi() % ENEMIES], GLYPHS[randi() % GLYPHS.size()], Color("e0381a"), 1.0)
