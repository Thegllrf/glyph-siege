extends SceneTree
## Plays a short game without a person, with the same keys. Extend it and override `way` and `pick`.
## godot --headless --fixed-fps 60 --path game -s res://trial/bot.gd -- --kind=write --chassis=車 --seed=1 --walk=look
## --shots=<folder> saves a picture every --every=1.0 seconds and needs a picture: tools/quiet.py or a window.
## The last line is RESULT with one value after the other, for tools that run many.

const Trial := preload("res://trial/trial.gd")
const LIMIT := 420.0 # Seconds after which it gives up.

var app: Node3D
var chance := RandomNumberGenerator.new()
var walk := "look" # look, random or idle. More in the ones that extend this.
var given := {} # All arguments.
var time := 0.0
var shots := ""
var every := 1.0
var _next := 0.0
var _shot := 0
var _wait := 0
var _way := Vector2.ZERO
var _cards_for := 0
var _over_for := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		given[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	Trial.kind = given.get("kind", "write")
	Trial.mech = given.get("chassis", "車")
	walk = given.get("walk", walk)
	shots = given.get("shots", "")
	every = float(given.get("every", "1.0"))
	chance.seed = int(given.get("seed", "1"))
	seed(chance.seed)
	if shots:
		DirAccess.make_dir_recursive_absolute(shots)
	_open()


func _open() -> void:
	await process_frame # `root` is there.
	app = load("res://trial/trial.tscn").instantiate()
	root.add_child(app)
	current_scene = app


func _process(delta: float) -> bool:
	if not is_instance_valid(app) or not app.page:
		return false
	time += delta
	if shots and time >= _next:
		_next += every
		root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [shots, _shot], 0.88)
		_shot += 1
	match app.mode:
		app.Mode.RUNNING:
			_wait -= 1
			if _wait <= 0:
				_wait = chance.randi_range(9, 16) # A person needs a fifth of a second.
				_way = way(Vector2(app.pilot.global_position.x, app.pilot.global_position.z)).limit_length()
			_steer(_way)
		app.Mode.CARDS:
			_steer(Vector2.ZERO)
			_cards_for += 1
			if _cards_for > 90:
				_cards_for = 0
				app.choose(pick(app.cards))
		app.Mode.RESULT:
			_steer(Vector2.ZERO)
			_over_for += 1
			if _over_for > 60:
				print("RESULT ", tell())
				return true
	if time > LIMIT:
		print("RESULT gave up ", tell())
		return true
	return false


func tell() -> String:
	return "kind=%s mech=%s walk=%s seed=%d won=%s stage=%d clock=%.1f hp=%d/%d core=%s kills=%d" % [Trial.kind, Trial.mech, walk, chance.seed, app.run.won,
		app.run.number, app.run.clock, app.run.hp, app.run.max_hp, "%d/%d" % [app.keep.hp, app.keep.max_hp] if app.keep else "-", app.run.kills]


func pick(cards: Array) -> int:
	return chance.randi_range(0, cards.size() - 1)


## Where to go from here: right and down are positive, 1 is full speed.
func way(here: Vector2) -> Vector2:
	if walk == "idle":
		return Vector2.ZERO
	if walk == "random":
		return Vector2.from_angle(chance.randf_range(0.0, TAU)) if chance.randf() < 0.3 else _way
	return away(here) - here * maxf(here.length() - Trial.EDGE + 4.0, 0.0) * 0.1


## From everybody who is close.
func away(here: Vector2, room := 4.0) -> Vector2:
	var push := Vector2.ZERO
	for mob: Node3D in get_nodes_in_group(&"mobs"):
		var off := here - Vector2(mob.global_position.x, mob.global_position.z)
		var far := maxf(off.length(), 0.2)
		if far < room:
			push += off / far * (3.0 / (far * far))
	return push


func _steer(to: Vector2) -> void:
	for pair: Array in [[&"move_left", -to.x], [&"move_right", to.x], [&"move_up", -to.y], [&"move_down", to.y]]:
		if pair[1] > 0.0:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])
