extends Node3D
## 將, the enemy general of the chess board and the last fight of the long game.
## Same surface as the giant 死: `contact` is a strike that reaches the core, and while it is
## emitted `strikes(point)` tells whether the pilot stands in it. A strike that hits only the
## pilot emits `swept` instead, so every blow hurts the pilot once at most.
## Everything runs on the physics clock, so a pause holds the blows and the fall.
## Until `deploy` it is hidden and does nothing: create it in the break before the fight, which
## keeps the cost of its meshes and shaders out of the game.

signal destroyed
signal contact
signal swept
signal toppled(at: Vector3)
signal summon(at: Vector3)
signal enraged(stage: int)
## Names of existing sounds.
signal cue(id: String)

const Figure := preload("res://boss/figure.gd")
const Blow := preload("res://boss/blow.gd")
const Order := preload("res://boss/order.gd")
const Lane := preload("res://boss/lane.gd")
const Wave := preload("res://boss/wave.gd")
const Pose := Figure.Pose
const HEALTH := 260
## Half width of the body for a shot line.
const GIRTH := 1.9
const Board := preload("res://wave/board.gd")
const QUARRY_RADIUS := 1.7
## Half extents of the feet.
const FOOT := Vector2(2.4, 0.6)
## Seconds: the drop onto the board, and the pause when it changes.
const ENTRY := 1.0
const SHIFT := 1.6
const LEAP := 1.0
const LEAP_HEIGHT := 5.0
## Where it stands beside the core. A little towards the camera, or the high view cuts off its head.
const POST := Vector2(4.5, 2.0)
## About so many metres lie between the files and the ranks of the board. See _files() and _ranks().
const FILE := 3.5
const RANK := 28.0 / 9.0
const STAGGER := 0.45
## Per third of its health. `rest` lies between two attacks, the others are warnings.
const STAGES := [
	{"speed": 1.3, "rest": 1.6, "order": 1.2, "plan": ["order"]},
	{"speed": 1.5, "rest": 1.3, "order": 1.1, "check": 1.0, "lanes": 2, "plan": ["check", "check", "order"]},
	{"speed": 2.2, "rest": 0.8, "order": 0.95, "check": 0.95, "lanes": 3, "wave": 1.0, "plan": ["wave", "check", "order", "check"]},
]

enum Phase { IDLE, ENTER, MARCH, LEAP, WARN, SHIFT, FALL, GONE }

var alive := false
var max_hp := HEALTH
var hp := HEALTH
var quarry: Node3D
var pilot: Node3D
var stage := 0
var _phase := Phase.IDLE
var _figure := Figure.new()
var _order := Order.new()
var _lanes: Array[Lane] = [Lane.new(), Lane.new(), Lane.new()]
var _wave := Wave.new()
var _blows: Array[Blow] = []
var _shock := MeshInstance3D.new()
var _calls: Array[MeshInstance3D] = []
var _clock := 0.0
var _remain := 0.0
var _since := 9.0
var _kind := Pose.STAND
var _span := 1.0
var _step := 0
## Seconds until each lane of the present attack is marked.
var _queue: Array[float] = []
var _on_core := false
var _heading := Vector3.BACK
## Where its weapons point: at the order while it falls, otherwise at the core.
var _facing := Vector3.BACK
var _side := 1.0
var _leaped := 0
var _from := Vector3.ZERO
var _stride := 0.0
var _gait := 0.0
var _landing: Blow
var _hurt := false
var _rang := false
var _burst := false
var _toppled := false
var _shocked := 9.0
var _called := 9.0
var _dice := RandomNumberGenerator.new()


func _init() -> void:
	_figure.hide()
	add_child(_figure)
	_blows.assign([_order, _lanes[0], _lanes[1], _lanes[2], _wave])
	for blow in _blows:
		add_child(blow)
	_ripple(_shock, 11.0)
	for i in 3:
		_calls.append(MeshInstance3D.new())
		_ripple(_calls[i], 1.8)


## A golden ring on the board. It hurts nobody.
func _ripple(view: MeshInstance3D, radius: float) -> void:
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * radius * 2.0
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://boss/shock.gdshader")
	skin.render_priority = -4
	view.mesh = ground
	view.material_override = skin
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.top_level = true
	view.hide()
	add_child(view)


func deploy(target: Node3D) -> void:
	quarry = target
	hp = max_hp
	alive = true
	_figure.show()
	_phase = Phase.ENTER
	_clock = 0.0
	_remain = ENTRY
	add_to_group(&"mobs")
	_settle(global_position)
	_side = 1.0 if global_position.x >= target.global_position.x else -1.0
	_pose(0.0)


func take_hit(amount: int) -> void:
	if not alive or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	_figure.wound()
	if hp == 0:
		_collapse()
	elif hp * 3 <= max_hp * (2 - stage):
		_rage(2 if hp * 3 <= max_hp else 1)


## Leaves at once and without `destroyed`, also while the tree is paused.
func retire() -> void:
	if _phase == Phase.GONE:
		return
	_stand_down()
	_phase = Phase.GONE
	_shock.hide()
	set_physics_process(false)
	var leave := create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	leave.tween_property(self, "scale", Vector3.ONE * 0.015, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for shard in _figure.shards:
		leave.tween_property(shard.node, "position:y", -2.0, 0.25)
	leave.chain().tween_callback(queue_free)


## True only while `contact` or `swept` is emitted, for a point in the blow, and only once per attack for the pilot.
func strikes(point: Vector3) -> bool:
	return _landing != null and not _hurt and _landing.covers(point)


## Whether a marked blow is still going to hit this point. Marks younger than `reaction` seconds do not count.
func threatens(point: Vector3, margin := 0.0, reaction := 0.0) -> bool:
	for blow in _blows:
		if blow.age >= reaction and blow.threatens(point, margin):
			return true
	return false


func _stand_down() -> void:
	alive = false
	_landing = null
	if is_in_group(&"mobs"):
		remove_from_group(&"mobs")
	_cancel()


func _cancel() -> void:
	_queue.clear()
	for blow in _blows:
		blow.stop()
	for call_mark in _calls:
		call_mark.hide()


func _physics_process(delta: float) -> void:
	_clock += delta
	_remain -= delta
	_since += delta
	_figure.advance(delta)
	_fade(delta)
	if _phase == Phase.FALL:
		_topple(delta)
		return
	if not alive:
		return
	if is_instance_valid(quarry):
		_figure.hub = quarry.global_position
		_figure.hub_radius = _reach()
		_act(delta)
	elif _phase != Phase.IDLE:
		_phase = Phase.IDLE
		_kind = Pose.STAND
		_cancel()
	for blow in _blows:
		if blow.live and blow.advance(delta, _aim(Vector3.INF)):
			_land(blow)
	if alive:
		_pose(delta)


func _act(delta: float) -> void:
	match _phase:
		Phase.IDLE:
			_rest()
		Phase.ENTER:
			if _remain <= 0.0:
				cue.emit("giant_strike")
				_shake(global_position)
				_since = 0.0
				_rest()
		Phase.MARCH:
			_march(delta)
			if _remain > 0.0:
				pass
			elif stage > 0 and _step != _leaped and _step % STAGES[stage].plan.size() == 0 and global_position.distance_to(_post()) < 1.0:
				_leap()
			else:
				_attack()
		Phase.LEAP:
			_settle(_from.lerp(_post(), clampf(1.0 - _remain / LEAP, 0.0, 1.0)))
			if _remain <= 0.0:
				cue.emit("giant_strike")
				_shake(global_position)
				_since = 0.0
				_rest()
				_remain = 0.5
		Phase.WARN:
			_gait = move_toward(_gait, 0.0, delta * 4.0)
			for i in _queue.size():
				_queue[i] -= delta
			while not _queue.is_empty() and _queue[0] <= 0.0:
				_queue.pop_front()
				_mark_lane(_queue.size() % 2 == (STAGES[stage].lanes - 1) % 2)
			if _queue.is_empty() and not _blows.any(func(blow: Blow) -> bool: return blow.live and not blow.struck):
				_rest()
		Phase.SHIFT:
			_gait = move_toward(_gait, 0.0, delta * 4.0)
			if _remain <= 0.0:
				_since = 0.0
				_rest()


func _rest() -> void:
	_phase = Phase.MARCH
	_kind = Pose.STAND
	_remain = STAGES[stage].rest


## Walks to its post beside the core.
func _march(delta: float) -> void:
	_heading = _flat(quarry.global_position - global_position).normalized()
	if _heading == Vector3.ZERO:
		_heading = Vector3.BACK
	var pace: float = STAGES[stage].speed * (1.0 - 0.7 * cos(_stride * 2.0))
	var before := global_position
	_settle(global_position.move_toward(_post(), pace * delta))
	var walking := not before.is_equal_approx(global_position)
	_gait = move_toward(_gait, float(walking), delta * 2.5)
	if walking:
		var foot := floori(_stride / PI)
		_stride += delta * (3.4 + 0.8 * stage)
		if floori(_stride / PI) != foot:
			cue.emit("giant_step")


func _post() -> Vector3:
	return _flat(quarry.global_position) + Vector3(_side * POST.x, 0, POST.y)


## The flying general: over the core to its other side. Only the blows are dangerous, not the landing.
func _leap() -> void:
	_side = -_side
	_leaped = _step
	_from = global_position
	_phase = Phase.LEAP
	_remain = LEAP
	_gait = 0.0


func _attack() -> void:
	var plan: Array = STAGES[stage].plan
	var name_of: String = plan[_step % plan.size()]
	if name_of == "wave" and _wave.live:
		return
	var warning: float = STAGES[stage][name_of]
	_hurt = false
	_rang = false
	match name_of:
		"order":
			if not _give_order(warning):
				return
		"check":
			_kind = Pose.CHECK
			_queue.clear()
			for i: int in STAGES[stage].lanes:
				_queue.append(i * STAGGER)
			_span = warning
		"wave":
			_kind = Pose.WAVE
			_span = warning
			_wave.begin(global_position, _gap(), warning)
			_call_up(2)
	cue.emit("edict_charge")
	_step += 1
	_phase = Phase.WARN
	_remain = _span


## In turn at the pilot and at the core, once it is close enough to that.
func _give_order(warning: float) -> bool:
	var close := _flat(global_position - quarry.global_position).length() < POST.length() + 0.6
	var there := is_instance_valid(pilot)
	if not close and not there:
		return false
	_on_core = close and (not there or not _on_core)
	_kind = Pose.ORDER
	_span = warning
	_order.begin(quarry.global_position - _heading * _reach() if _on_core else pilot.global_position, warning)
	return true


## The file or the rank closest to the pilot. If that one is still marked, its neighbour.
func _mark_lane(file: bool) -> void:
	var near := _aim(quarry.global_position)
	var most := _files() if file else _ranks()
	var gap := Board.edge / most if file else Board.edge * 2.0 / (most * 2 + 1)
	var index := clampi(roundi(near.x / gap), -most, most) if file else clampi(roundi(near.z / gap + 0.5), -most, most + 1)
	var place := index * gap if file else (index - 0.5) * gap
	var free: Lane
	for lane in _lanes:
		if not lane.live:
			free = lane
		elif lane.file == file and not lane.struck and is_equal_approx(lane.place, place):
			var side := -signf(place) if absf(place) > Board.edge - 1.0 else signf((near.x if file else near.z) - place + 0.001)
			place += side * gap
	if free:
		free.begin(file, place, near, _span, signf(_dice.randf() - 0.5))


## Files to each side of the middle one, and ranks to each side of the river: the last ones run along the edge of the
## board, 4 and 4 in the siege, 6 and 6 on the larger one of the short modes.
func _files() -> int:
	return roundi(Board.edge / FILE)


func _ranks() -> int:
	return floori(Board.edge / RANK)


## The direction of the gap in the ring: a short way from the pilot and on the board.
func _gap() -> float:
	var offset := _aim(global_position + Vector3.BACK) - global_position
	var angle := Vector2(offset.x, offset.z).angle()
	var first := signf(_dice.randf() - 0.5) * _dice.randf_range(0.75, 1.15)
	for aside: float in [first, -first, first * 0.6, -first * 0.6]:
		var way := Vector2.from_angle(angle + aside) * maxf(3.0, Vector2(offset.x, offset.z).length())
		var spot := global_position + Vector3(way.x, 0, way.y)
		if maxf(absf(spot.x), absf(spot.z)) < Board.edge - 0.5:
			return angle + aside
	return angle


## Asks for reinforcements at the far edges of the board, never beside the pilot.
func _call_up(count: int) -> void:
	_called = 0.0
	for i in count:
		var at := Vector3.ZERO
		for attempt in 12:
			var along := _dice.randf_range(2.0 - Board.edge, Board.edge - 2.0)
			var out := Board.edge - 0.8
			match _dice.randi_range(0, 2):
				0: at = Vector3(-out, 0, along)
				1: at = Vector3(out, 0, along)
				2: at = Vector3(along, 0, -out)
			if _flat(at - _aim(Vector3.ZERO)).length() > 9.0:
				break
		_calls[i].global_position = at + Vector3.UP * 0.07
		_calls[i].show()
		summon.emit(at)


func _land(blow: Blow) -> void:
	_since = 0.0
	if blow != _wave:
		cue.emit("giant_strike")
	var hit := not _hurt and is_instance_valid(pilot) and blow.covers(pilot.global_position)
	var core := blow != _wave and not _rang and blow.covers(quarry.global_position, _reach())
	_landing = blow
	if core:
		_rang = true
		contact.emit()
	elif hit:
		swept.emit()
	_landing = null
	_hurt = _hurt or hit


func _rage(next: int) -> void:
	_cancel()
	while stage < next:
		stage += 1
		_figure.shed()
	_step = 0
	_leaped = 0
	_phase = Phase.SHIFT
	_kind = Pose.SHIFT
	_span = SHIFT
	_remain = SHIFT
	_shake(global_position)
	cue.emit("core_low")
	enraged.emit(stage)
	if alive and stage == 2:
		_call_up(3)


func _collapse() -> void:
	_stand_down()
	_phase = Phase.FALL
	_clock = 0.0
	_burst = false
	_toppled = false
	cue.emit("edict_charge")
	destroyed.emit()


func _topple(delta: float) -> void:
	if _clock < Figure.KNEEL:
		_figure.kneel(delta, _clock / Figure.KNEEL)
		return
	if not _burst:
		_burst = true
		_figure.burst()
		_shake(global_position)
		cue.emit("edict_strike")
	_figure.cool(delta, _clock - Figure.KNEEL)
	if not _toppled and _figure.fallen():
		_toppled = true
		cue.emit("giant_fall")
		_shake(global_position)
		toppled.emit(global_position)
	if _figure.shards.is_empty():
		_phase = Phase.GONE
		queue_free()


func _shake(at: Vector3) -> void:
	_shocked = 0.0
	_shock.global_position = Vector3(at.x, 0.065, at.z)
	_shock.show()


func _fade(delta: float) -> void:
	_shocked += delta
	_called += delta
	_shock.visible = _shocked < 0.7
	_shock.material_override.set_shader_parameter("progress", minf(1.0, _shocked / 0.7))
	for mark in _calls:
		mark.visible = mark.visible and _called < 1.2
		mark.material_override.set_shader_parameter("progress", 1.0 - fmod(_called / 0.6, 1.0))


func _pose(delta: float) -> void:
	var t := clampf(1.0 - _remain / _span, 0.0, 1.0)
	if _phase == Phase.WARN and _remain <= 0.0:
		t = 0.0
	if _phase == Phase.WARN and _kind == Pose.ORDER:
		_facing = _flat(_order.global_position - global_position).normalized()
	elif _since > 0.9:
		_facing = _heading
	_figure.pose(delta, _kind if t > 0.0 else Pose.STAND, t if _kind != Pose.STAND else 0.0, _since, _facing if _facing else _heading, _stride, _gait)
	# It comes down from the sky.
	var fallen := clampf(_clock / ENTRY, 0.0, 1.0) if _phase == Phase.ENTER else 1.0
	var arc := clampf(_remain / LEAP, 0.0, 1.0) if _phase == Phase.LEAP else 0.0
	_figure.position.y = (Board.edge - 1.0) * (1.0 - fallen * fallen) + LEAP_HEIGHT * 4.0 * arc * (1.0 - arc)


func _settle(at: Vector3) -> void:
	var bound := Vector2(Board.edge - FOOT.x, Board.edge - FOOT.y)
	global_position = Vector3(clampf(at.x, -bound.x, bound.x), 0, clampf(at.z, -bound.y, bound.y))


func _aim(otherwise: Vector3) -> Vector3:
	return pilot.global_position if is_instance_valid(pilot) else otherwise


func _reach() -> float:
	var own: Variant = quarry.get(&"RADIUS")
	return own if own != null else QUARRY_RADIUS


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
