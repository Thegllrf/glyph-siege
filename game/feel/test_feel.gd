extends SceneTree
## Numbers, radar, countdown and early call, level light, low strength and trail, in the main scene.
## godot --headless --fixed-fps 60 --path game -s res://feel/test_feel.gd

const Numbers := preload("res://feel/numbers.gd")
const Next := preload("res://feel/next.gd")
const Edge := preload("res://feel/edge.gd")
const Trail := preload("res://feel/trail.gd")
const Rise := preload("res://feel/rise.gd")
const Options := preload("res://setup/options.gd")

var checks := 0
var failures := 0
var app: Node
var feel: Node


func _initialize() -> void:
	_go()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAILED ", what)


func _frames(n: int) -> void:
	for i in n:
		app.run.hp = app.run.max_hp
		app.siege.keep.hp = app.siege.keep.max_hp
		await physics_frame
	await process_frame


func _part(kind: Script) -> Node:
	for node: Node in app.find_children("*", "", true, false):
		if node.get_script() == kind:
			return node
	return null


func _press(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	await _frames(2)


## The board, and what an early call still owes unless it is to `follow`.
func _clear(follow := false) -> void:
	if not follow:
		app.waves._late = 0
	app.waves._orders.clear()
	for unit: Node in app.waves._swarm.duplicate():
		app.waves._swarm.erase(unit)
		unit.queue_free()


func _go() -> void:
	seed(3)
	Options.values.numbers = 1
	Options.tier = 0
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await process_frame
	_check(_part(Numbers) == null and _part(Trail) == null, "nothing before a game begins")
	app.start(480)
	for i in 3:
		await process_frame
	feel = app.get_node("Feel")
	await _next()
	await _numbers()
	_radar()
	await _lights()
	await _trail()
	await _lacquer()
	print("Feel: %d checks, %d failures" % [checks, failures])
	app.queue_free()
	await process_frame
	quit(mini(failures, 1))


func _next() -> void:
	var next: Control = _part(Next)
	var waves: Node = app.waves
	await _frames(30)
	_check(not waves.calm() and not next.ready_to_call(), "Enter from the shop calls nothing")
	var clock: float = app.run.elapsed
	await _press(KEY_ENTER)
	_check(app.run.skipped == 0.0 and app.run.elapsed < clock + 0.2, "the clock did not jump")
	await _frames(240)
	_check(waves.outlook().forms == ["arc"], "the first formation is announced")
	_check(not next.ready_to_call(), "not while somebody is there")
	_clear()
	waves._next_beat = waves._elapsed + 3.0
	await _frames(25)
	_check(next.ready_to_call(), "an empty board can be called")
	var left: float = waves.outlook().left
	var sum: float = app.run.elapsed + waves._ends - waves._elapsed
	await _press(KEY_ENTER)
	_check(absf(app.run.skipped - left * waves.SKIP) < 0.1, "the clock jumps by a share of the wait: %.2f of %.2f" % [app.run.skipped, left])
	_check(absf(waves._elapsed + app.run.skipped - app.run.elapsed) < 0.1, "both clocks agree")
	_check(absf(app.run.elapsed + waves._ends - waves._elapsed - sum) < 0.1, "the round still ends at its time")
	await _frames(40)
	_check(waves._swarm.size() + waves._orders.size() >= 7, "the formation and what it skipped are here: %d" % waves._swarm.size())
	_check(waves.outlook().forms.is_empty(), "then only the end is left")
	var come := [0]
	waves.spawned.connect(func(_body: Node3D, _glyph: String) -> void: come[0] += 1)
	waves._late = 3
	waves._next_beat = waves._elapsed + 9.0
	_clear(true)
	_check(not waves.calm(), "no second call while skipped groups are due")
	for i in 4: # The mech does not get to shoot them.
		await _frames(45)
		_clear(true)
	_check(waves._late == 0 and come[0] >= 8, "the skipped groups follow into the empty board: %d" % come[0])
	_check(waves._next_beat > waves._elapsed + 5.0, "beside the plan")
	# An empty board after the last formation: what is left comes, and then the round is over.
	waves._ends = waves._elapsed + 6.0
	app.run.elapsed = app.run.Schedule.ends(1) - 6.0
	_clear()
	waves._next_beat = waves._elapsed + 3.0
	await _frames(25)
	await _press(KEY_ENTER)
	_check(waves.closing and app.run.held == 0, "the last ones come first")
	await _frames(40)
	_check(waves._swarm.size() > 0 and app.run.held == 0, "they have to be beaten: %d" % waves._swarm.size())
	_clear()
	await _frames(30)
	_check(app.run.held == 1 and paused, "then the round is over")
	_check(absf(app.run.elapsed - app.run.Schedule.ends(1)) < 0.1, "with the clock at its end")
	while paused:
		await _press(KEY_1 if app.siege.step == app.siege.Step.LEVEL else KEY_ENTER)
	_check(not waves.closing and not next.ready_to_call(), "the next round begins as always")
	# A giant to come forbids it.
	await _frames(250)
	_clear()
	app.siege._guest_at = app.run.elapsed + 3.0
	waves._next_beat = waves._elapsed + 3.0
	await _frames(25)
	_check(not next.ready_to_call(), "not before a giant")
	app.siege._guest_at = INF


func _numbers() -> void:
	var numbers: Node3D = _part(Numbers)
	app.waves._next_beat = INF
	_clear()
	await _frames(60)
	var foes: Array[Node3D] = []
	for i in 30:
		app.waves._enlist("口", Vector3(-13, 0, i - 14.0), false)
		foes.append(app.waves._swarm.back())
		foes[i].set_physics_process(false)
	var value := func(foe: Node3D) -> int:
		return numbers._open[foe.get_instance_id()][2]
	numbers._busy.clear()
	Numbers.tell(foes[0], 2)
	Numbers.tell(foes[0], 3)
	_check(value.call(foes[0]) == 5, "hits on one enemy are one number")
	for foe in foes:
		Numbers.tell(foe, 1)
	_check(numbers._busy.size() == Numbers.CROWD, "no more than %d plain ones" % Numbers.CROWD)
	Numbers.tell(foes[29], 7, Numbers.CRIT)
	_check(value.call(foes[29]) == 7, "a crit always finds room")
	Options.values.numbers = 0
	app.menu.setup.changed.emit("numbers")
	numbers._open.clear()
	Numbers.tell(foes[1], 9, Numbers.CRIT)
	_check(numbers._open.is_empty(), "nothing with the setting off")
	Options.values.numbers = 1
	app.menu.setup.changed.emit("numbers")


func _radar() -> void:
	var Radar: GDScript = app.radar.get_script() # Loaded without the game it is still in use at the end.
	var seen := {}
	for script: Script in Radar.SIGNS:
		seen[Radar.SIGNS[script]] = script.can_instantiate()
	_check(seen.keys() == ["弩", "冲", "砲", "死", "將"] and not false in seen.values(), "characters of the special enemies")
	app.waves._enlist("炎", Vector3(-13, 0, 0), false)
	_check(Radar.sign_of(app.waves._swarm.back()) == "炎", "an elite")
	app.waves._enlist("火", Vector3(-13, 0, 0), false)
	_check(Radar.sign_of(app.waves._swarm.back()) == "", "the crowd stays dots")
	for layer: Control in app.radar.get_children():
		_check(layer.size == app.radar.size, "a layer as large as the radar, else it is not drawn on a phone")


func _lights() -> void:
	var rise: Node3D = _part(Rise)
	await _frames(60)
	_check(not rise.visible, "no light without a level")
	app.siege.track.gain(app.siege.track.next_xp())
	_check(rise.visible, "light with a level")
	await _frames(40)
	_check(not rise.visible, "for half a second")
	var edge: Control = _part(Edge)
	_check(not edge.visible, "no breath with full strength")
	for i in 60:
		edge.follow(1.0 / 3.0, 0.4, 1.0 / 60.0)
	_check(edge.visible and edge._mech == 1.0 and edge._core == 0.0, "the mech at a third")
	for i in 60:
		edge.follow(0.5, 0.2, 1.0 / 60.0)
	_check(edge._mech == 0.0 and edge._core == 1.0, "the core at a fifth")


## The lacquer of the mech: a flash after a blow, scratches for what is lost, light after a repair.
func _lacquer() -> void:
	var skin: ShaderMaterial = app.chassis.drive.paints[1]
	_clear() # Nobody may strike the last bit of strength.
	await _frames(60)
	var rest: float = skin.get_shader_parameter(&"power")
	_check(skin.get_shader_parameter(&"wear") == 0.0 and skin.get_shader_parameter(&"flash") == 0.0, "whole lacquer is clean")
	app.run.hurt_feedback.emit(false)
	await process_frame
	_check(skin.get_shader_parameter(&"flash") > 0.3, "a blow flashes on the lacquer")
	for i in 90:
		_clear()
		app.run.hp = 1
		await process_frame
	_check(skin.get_shader_parameter(&"flash") == 0.0 and skin.get_shader_parameter(&"wear") > 0.5, "lost strength wears the lacquer")
	app.run.hp = app.run.max_hp
	await process_frame
	await process_frame
	_check(skin.get_shader_parameter(&"power") > rest * 1.5, "a repair shines")
	await _frames(90)
	_check(is_equal_approx(skin.get_shader_parameter(&"power"), rest) and skin.get_shader_parameter(&"wear") == 0.0, "then it is as new")


func _trail() -> void:
	var trail: Node3D = _part(Trail)
	await _frames(40)
	_check(not trail.visible, "no trail while it stands")
	Input.action_press("move_left")
	await _frames(30)
	_check(trail.visible and trail._points[0].distance_to(trail._points[Trail.LENGTH - 1]) > 1.0, "a trail while it runs")
	Input.action_release("move_left")
	await _frames(60)
	_check(not trail.visible, "it ends with the run")
