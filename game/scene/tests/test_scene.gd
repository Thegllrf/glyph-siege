extends SceneTree
## Hours of the evening, blending, pause, pulses and leaks of the scene around the board.
## godot --headless --path game -s res://scene/tests/test_scene.gd

const Arena := preload("res://core/arena.gd")
const Evening := preload("res://scene/evening.gd")
const Horizon := preload("res://core/drive/horizon.gd")
const Fields := preload("res://scene/fields.gd")
const Options := preload("res://setup/options.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	_hours()
	await _blend()
	await _pause_and_pulse()
	await _leaks()
	await _fields()
	await _choice()
	print("scene: %s" % ("ok" if failures == 0 else "%d failed" % failures))
	quit(mini(failures, 1))


## Every round has a complete hour, and the names all belong to a shader or a light.
func _hours() -> void:
	var names: Array = Evening.hour(1).keys()
	for field in 3:
		for number in range(0, 11):
			var hour: Dictionary = Evening.hour(number, Fields.hours(field))
			_check(hour.keys() == names, "field %d, hour %d misses a value" % [field, number])
			# Little ambient light keeps the shadows deep; the key light has to make up for it.
			_check(hour.key_power + hour.ambient_power >= 1.6 and hour.ambient_power >= .25, "field %d, hour %d leaves the figures dark" % [field, number])
	_check(Evening.hour(1).sun.y > 0 and Evening.hour(1).moon.y < 0, "round 1 has no sun")
	for number in [4, 5, 6, 7]:
		_check(Evening.hour(number).stars > .9 and Evening.hour(number).storm == 0, "round %d is not a clear night" % number)
	for number in [9, 10]:
		var moon: Color = Evening.hour(number).moon_tint
		_check(moon.r > moon.b * 3 and Evening.hour(number).embers > .5, "round %d has no red moon" % number)


func _stage() -> Node3D:
	var arena := Arena.new()
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(arena)
	var horizon := Horizon.new()
	arena.add_child(horizon)
	horizon.open(arena.environment)
	return arena


func _blend() -> void:
	var arena := _stage()
	arena.deploy()
	_check(arena.evening.now == Evening.hour(Arena.QUICK), "the quick modes have no fixed hour")
	await _wait(5)
	_check(arena.evening.now == Evening.hour(Arena.QUICK), "the hour moves by itself")
	arena.mood(1, 0)
	_check(arena.evening.now == Evening.hour(1), "a mood without time is not set at once")
	_check(arena.evening.key_light.light_color.is_equal_approx(Evening.hour(1).key), "the key light did not follow")
	arena.mood(4, .5)
	_check(arena.evening.now == Evening.hour(1), "a mood with time jumps")
	await _wait(15)
	var stars: float = arena.evening.now.stars
	_check(stars > .05 and stars < .95, "no blend after a quarter of a second: %f" % stars)
	# A new round in the middle of a blend goes on from there.
	arena.mood(10, .5)
	_check(is_equal_approx(arena.evening.now.stars, stars), "a second mood jumps")
	await _wait(40)
	_check(arena.evening.now == Evening.hour(10), "the blend does not arrive")
	arena.mood(99, 0)
	_check(arena.evening.now == Evening.hour(10), "rounds after the last one")
	arena.queue_free()
	await _wait(2)


func _pause_and_pulse() -> void:
	var arena := _stage()
	arena.mood(8, 1.0)
	await _wait(5)
	paused = true
	var clock: float = arena.evening.clock
	var stars: float = arena.evening.now.stars
	await _wait(10)
	_check(arena.evening.clock == clock and arena.evening.now.stars == stars, "the scene moves in a pause")
	paused = false
	await _wait(5)
	_check(arena.evening.clock > clock, "the scene stands still after a pause")
	for i in 5:
		arena.pulse(Color("3df5d8"))
	await _wait(2)
	var board: ShaderMaterial = arena._court.get_child(0).material_override
	var waves: Array = board.get_shader_parameter("waves")
	_check(waves.size() == 3 and waves.all(func(wave: Vector4) -> bool: return wave.w < .2 and wave.y > wave.x), "the pulses do not reach the board")
	await _wait(60 * 9)
	waves = board.get_shader_parameter("waves")
	_check(waves.all(func(wave: Vector4) -> bool: return wave.w >= Evening.FAR), "the pulses never end")
	arena.queue_free()
	await _wait(2)


func _leaks() -> void:
	await _wait(2)
	var before := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for i in 2:
		var arena := _stage()
		arena.showroom()
		arena.deploy()
		arena.mood(10, .1)
		arena.pulse(Color.RED)
		await _wait(8)
		arena.queue_free()
		await _wait(2)
	_check(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == before, "nodes stay behind")
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == orphans, "orphans stay behind")


## Every battlefield has its own stone and hours and leaves nothing of the last one behind.
func _fields() -> void:
	var arena := _stage()
	arena.deploy()
	await _wait(2)
	var pieces: int = arena._court.get_child_count()
	var skins: int = arena.evening._skins.size()
	for field in [1, 2, 0]:
		arena.lay(field)
		arena.mood(10, 0)
		await _wait(2)
		_check(arena.evening.now == Evening.hour(10, Fields.hours(field)), "field %d has the hours of another" % field)
		var board: ShaderMaterial = arena._court.get_child(0).material_override
		_check(board.shader == Fields.ground(field), "field %d has the board of another" % field)
	_check(arena._court.get_child_count() == pieces and arena.evening._skins.size() == skins, "a battlefield stays behind")
	arena.queue_free()
	await _wait(2)


## The difficulty decides about the battlefield of the siege. The quick modes stay over the clouds.
func _choice() -> void:
	Options.load_once()
	for tier in 3:
		Options.tier = tier
		var app: Node = load("res://core/main.tscn").instantiate()
		root.add_child(app)
		await _wait(2)
		_check(app.arena.field == tier, "the title does not show field %d" % tier)
		app.start(app.SIEGE if tier < 2 else 30)
		_check(app.arena.field == (tier if tier < 2 else 0), "a start with difficulty %d is on field %d" % [tier, app.arena.field])
		app.queue_free()
		await _wait(2)
	Options.tier = 0
