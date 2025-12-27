extends "res://foes/unit.gd"
## 「弩」 keeps its distance and shoots. It stands still to aim: the line follows the target,
## stops for the last moment and then the bolt flies exactly along it.

const NEAR := 7.0
const FAR := 9.0
const RANGE := 12.0
const AIM_TIME := 0.8
const LOCK_TIME := 0.3  # The last part of the aim. The line no longer moves.
const STAGGER := 0.4  # Between two crossbows that start to aim, so between two shots.
const RELOAD := 2.4
const BOLT_SPEED := 8.0
const BOLT_REACH := 0.62
const REACH := 0.87
const CORE_RADIUS := 1.7
const REST := Vector3(0, 1.12, -0.03)  # Of the bolt, on the stock above the bow. blender/bone/guns.py prints it.
const DRAWN := Vector3(0, -0.03, -0.39)  # Where the string takes it from there.
const RESTING := 0.72  # The size of the bolt there: it must not hide the character.
const START := 0.30  # The bolt sets out this far in front.
const LOW := 0.56  # The bolt comes down to this height on its way.
const DIVE := 5.0
const LINE_FROM := 1.0

enum Phase { MOVE, AIM, RECOIL }

## What a bolt can hit on its way besides the player. besiege() sets it, for a crossbow
## that hunts the player whoever deploys it does.
var core: Node3D
var _phase := Phase.MOVE
var _aim := Vector3.BACK
var _side := 1.0
var _kick := 0.0
var _flying := false
var _bolt: MeshInstance3D
var _line: MeshInstance3D


func _init() -> void:
	_build("弩", 1.7)
	_mount.phase = randf_range(0.0, TAU)
	_side = 1.0 if randf() < 0.5 else -1.0
	_remain = randf_range(0.5, 1.5)
	_bolt = Hull.piece(&"bolt", &"hull", _rig)
	_bolt.position = REST
	_line = Hull.piece(&"line", &"line", self)
	_line.top_level = true
	_line.hide()


func besiege(target: Node3D, ring: float, angle: float) -> void:
	super(target, ring, angle)
	core = target


func retire() -> void:
	super()
	_line.hide()
	_flying = false
	_bolt.hide()


func advance(delta: float, target: Vector3, player := target) -> void:
	if not alive:
		return
	_cool(delta)
	if _flying:
		_fly(delta, player)
		if not alive or get_tree().paused:
			return
	_remain -= delta
	var offset := _flat((quarry.global_position if _besieging() else player) - global_position)
	var gap := maxf(offset.length(), 0.01)
	match _phase:
		Phase.MOVE:
			_move(delta, target, offset / gap, gap)
			if _remain <= 0.0 and not _flying and gap <= RANGE:
				_start()
		Phase.AIM:
			if _remain > LOCK_TIME:
				_aim = offset / gap
			_point()
			if _remain <= 0.0:
				_shoot()
		Phase.RECOIL:
			position += _aim * 6.0 * delta
			if _remain <= 0.0:
				_phase = Phase.MOVE
				_remain = 0.8
	_bound()
	_pose(delta)
	if _phase != Phase.RECOIL:
		var touch := _flat(player - global_position)
		if touch.length_squared() < REACH * REACH:
			_line.hide()
			_phase = Phase.RECOIL
			_remain = 0.32
			_aim = -touch.normalized() if touch.length_squared() > 0.001 else Vector3.RIGHT
			contact.emit()


func _move(delta: float, target: Vector3, ahead: Vector3, gap: float) -> void:
	var course := Vector3(-ahead.z, 0, ahead.x) * _side * 0.45
	if gap > FAR:
		course = _flat(target - global_position).normalized()
	elif gap < NEAR:
		course = -ahead
	position += (course * _speed + steering.limit_length(1.8)) * delta
	if absf(position.x) > EDGE or absf(position.z) > EDGE:
		_side = -_side
	if is_instance_valid(core):
		var apart := _flat(global_position - core.global_position)
		var room := CORE_RADIUS + LINE_FROM
		if apart.length_squared() < room * room:
			position += (apart.normalized() if apart else -ahead) * (room - apart.length())
	_aim = ahead


## Only one crossbow may start within STAGGER. The others ask again a moment later.
func _start() -> void:
	for other in get_tree().get_nodes_in_group(&"mobs"):
		if other != self and other.has_method(&"aims_since") and other.aims_since() < STAGGER:
			_remain = randf_range(0.08, 0.16)
			return
	_phase = Phase.AIM
	_remain = AIM_TIME
	cue.emit("bow_draw")
	_bolt.show()
	_line.show()
	_point()


func aims_since() -> float:
	return AIM_TIME - _remain if _phase == Phase.AIM else INF


func _shoot() -> void:
	_phase = Phase.MOVE
	_remain = RELOAD
	_kick = 1.0
	cue.emit("bow_shot")
	_line.hide()
	_flying = true
	_bolt.top_level = true
	_bolt.global_transform = Transform3D(Basis(Vector3.UP, atan2(_aim.x, _aim.z)), global_position + _aim * START + Vector3.UP * REST.y)


func _fly(delta: float, player: Vector3) -> void:
	var at := _bolt.global_position + _bolt.global_basis.z * BOLT_SPEED * delta
	at.y = move_toward(at.y, LOW, DIVE * delta)
	_bolt.global_position = at
	if _flat(player - at).length_squared() < BOLT_REACH * BOLT_REACH:
		_land()
		contact.emit()
	elif is_instance_valid(core) and _flat(core.global_position - at).length_squared() < CORE_RADIUS * CORE_RADIUS:
		_land()
		strike.emit(1)
	elif absf(at.x) > EDGE or absf(at.z) > EDGE:
		_land()


func _land() -> void:
	_flying = false
	_bolt.hide()
	_bolt.top_level = false
	_nock(REST)


func _pose(delta: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	if _phase != Phase.RECOIL:
		_rig.rotation.y = lerp_angle(_rig.rotation.y, atan2(_aim.x, _aim.z), minf(1.0, delta * 14.0))
	heading = _rig.rotation.y
	figure.x = smoothstep(0.0, 0.7, 1.0 - _remain / AIM_TIME) if _phase == Phase.AIM else 0.0
	figure.y = _kick * _kick
	if _flying:
		return
	if not _bolt.visible and _remain < 0.7:
		_bolt.show()
	_nock(REST + DRAWN * figure.x)


## The bolt lies on the machine, which does not turn as far as the aim.
func _nock(at: Vector3) -> void:
	_bolt.transform = Transform3D(Basis(Vector3.UP, Hull.glance("弩", heading) - _rig.rotation.y)) * Transform3D(Basis.from_scale(Vector3.ONE * RESTING), at)


## Puts the line on the ground, from the crossbow to the place where the bolt will end.
func _point() -> void:
	var here := _flat(global_position)
	var length := minf(_until(here.x, _aim.x), _until(here.z, _aim.z))
	if is_instance_valid(core):
		var offset := _flat(core.global_position) - here
		var along := offset.dot(_aim)
		var aside := offset.length_squared() - along * along
		if along > 0.0 and aside < CORE_RADIUS * CORE_RADIUS:
			length = minf(length, along - sqrt(CORE_RADIUS * CORE_RADIUS - aside))
	length = maxf(0.1, length - LINE_FROM)
	var width := 0.42 if _remain <= LOCK_TIME else lerpf(0.14, 0.28, (AIM_TIME - _remain) / (AIM_TIME - LOCK_TIME))
	_line.global_transform = Transform3D(Basis(Vector3.UP, atan2(_aim.x, _aim.z)) * Basis.from_scale(Vector3(width, 1.0, length)),
		here + _aim * (LINE_FROM + length * 0.5) + Vector3.UP * 0.06)


static func _until(at: float, pace: float) -> float:
	return (EDGE * signf(pace) - at) / pace if absf(pace) > 0.0001 else INF
