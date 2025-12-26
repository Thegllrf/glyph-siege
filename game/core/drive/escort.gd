extends Node
## Sends the enemies with a craft of their own between the waves: 弩, 冲 and 砲.
signal sent(body: Node3D, glyph: String)
signal cue(id: String)

enum { BOW, RAM, GUN }
const GLYPHS := ["弩", "冲", "砲"] # In the order of the types.
const TYPES := [preload("res://foes/crossbow.gd"), preload("res://foes/ram.gd"), preload("res://gunner/gunner.gd")]
const SPEED: Array[float] = [3.2, 1.5, 2.2]
const HEALTH: Array[float] = [3.0, 9.0, 4.0]
const GROWTH := 0.35 # More health for each round after the fourth.
const LEAD := 4.0 # Quiet seconds at the start and at the end of a round.
const RIM := 13.0
const CLEAR := 9.0 # Never closer to the player.
## Arrivals of each round in order, spread evenly over it.
const ROSTER := [
	[], [], [],
	[BOW, BOW, BOW],
	[BOW, BOW],
	[GUN, BOW, GUN, GUN],
	[RAM, GUN, RAM, BOW, RAM],
	[GUN, RAM, BOW, GUN, RAM, BOW],
	[RAM, GUN, BOW, GUN, RAM, BOW, GUN, RAM],
	[GUN, BOW, RAM, BOW],
]

var _pilot: Node3D
var _keep: Node3D
var _waves: Node3D
var _clock := 0.0
var _pause := 0.0
var _round := 1
var _queue: Array = []
var _dice := RandomNumberGenerator.new()


func setup(pilot: Node3D, keep: Node3D, waves: Node3D) -> void:
	_pilot = pilot
	_keep = keep
	_waves = waves
	_dice.seed = randi()


func begin(number: int, seconds: float) -> void:
	_round = number
	_queue = ROSTER[number - 1].duplicate()
	_pause = (seconds - 2.0 * LEAD) / maxi(1, _queue.size())
	_clock = LEAD + _pause * 0.5


## The round got shorter by this.
func skip(seconds: float) -> void:
	_clock -= seconds


func stop() -> void:
	_queue.clear()


func _physics_process(delta: float) -> void:
	if _queue.is_empty():
		return
	_clock -= delta
	if _clock <= 0.0:
		_clock += _pause
		_send(_queue.pop_front(), _edge())


## The boss calls for help.
func summon(at: Vector3) -> void:
	_send(_dice.randi_range(BOW, GUN), at)


func _edge() -> Vector3:
	var at := Vector3.ZERO
	for attempt in 12:
		var along := _dice.randf_range(-RIM, RIM)
		at = [Vector3(along, 0, -RIM), Vector3(along, 0, RIM), Vector3(-RIM, 0, along), Vector3(RIM, 0, along)][_dice.randi_range(0, 3)]
		if at.distance_to(_pilot.global_position) > CLEAR:
			break
	return at


func _send(kind: int, at: Vector3) -> void:
	var body: Node3D = TYPES[kind].new()
	if kind == RAM:
		body.quarry = _keep
	_waves.add_foe(body)
	body.global_position = at
	if kind == RAM:
		body.besiege(_keep, _keep.RADIUS, atan2(at.z, at.x))
	elif kind == BOW:
		body.core = _keep # Its bolts end there.
	_pilot.register_foe(body)
	body.cue.connect(cue.emit)
	body.deploy(SPEED[kind], ceili(HEALTH[kind] * (1.0 + GROWTH * maxi(0, _round - 4))))
	sent.emit(body, GLYPHS[kind])
