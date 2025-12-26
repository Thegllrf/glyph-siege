extends "res://foes/unit.gd"
## 「冲」 walks to the core and rams it. The plough in front stops all but 1 of a hit, so it has
## to be shot from the side or from behind. The side counts from the player at that moment.

signal blocked  # A hit on the armour, for a sound.

const STRIKE := 5
## Half width of the body for a shot line.
const GIRTH := 0.8
const GUARD_COS := 0.5  # The armour covers 60 degrees to each side.
const REACH := 1.2
const NOSE := 0.9  # Its centre stops this far outside the ring when the head hits the core.
const RUNUP := 2.4
const BRACE_TIME := 0.8
const BACK_SPEED := 1.9
const CHARGE_SPEED := 7.0
const TURN := 2.5
const TOUCH_EVERY := 1.0
const GUARD_TIME := 0.22
const HEIGHT := 1.62

enum Phase { WALK, BRACE, CHARGE, BACK }

var _phase := Phase.WALK
var _player := Vector3.INF
var _yaw := INF
var _pace := 0.0
var _touch := 0.0
var _guard_left := 0.0
var _jolt := 0.0
var _clock := 0.0
var _guard: MeshInstance3D


func _init() -> void:
	_build(Node3D.new(), HEIGHT, &"ram_glyph", &"ram", 2.5)
	_guard = Hull.piece(&"guard", &"guard", _rig)
	_guard.hide()


func take_hit(amount: int) -> void:
	if alive and amount > 0 and guards(_player):
		_guard_left = GUARD_TIME
		_guard.show()
		blocked.emit()
		cue.emit("ram_clang")
		amount = 1
	super(amount)


## The armour is between the ram and this point.
func guards(point: Vector3) -> bool:
	if not is_finite(_yaw) or not point.is_finite():
		return false
	var offset := _flat(point - global_position)
	return offset.dot(facing()) >= offset.length() * GUARD_COS


func facing() -> Vector3:
	return Vector3(sin(_yaw), 0, cos(_yaw))


func retire() -> void:
	super()
	_guard.hide()


## A blocked hit does not shake the machine and does not light it up.
func _flinch() -> void:
	if _guard_left < GUARD_TIME:
		super()


func advance(delta: float, target: Vector3, player := target) -> void:
	if not alive:
		return
	_cool(delta)
	_clock += delta
	_player = player
	_remain -= delta
	_touch -= delta
	var siege := _besieging()
	var goal := quarry.global_position if siege else target
	var offset := _flat(goal - global_position)
	var gap := offset.length() - _ring - NOSE
	var ahead := offset.normalized() if offset.length_squared() > 0.01 else facing()
	var want := atan2(ahead.x, ahead.z)
	_yaw = rotate_toward(_yaw, want, TURN * delta) if is_finite(_yaw) else want
	var hit := false
	match _phase:
		Phase.WALK:
			var course := _flat(target - global_position).normalized() if siege else ahead
			position += (course * _speed + steering.limit_length(0.7)) * delta
			if siege and gap <= RUNUP:
				_phase = Phase.BRACE
				_remain = BRACE_TIME
				cue.emit("ram_charge")
		Phase.BRACE:
			if _remain <= 0.0:
				_phase = Phase.CHARGE
				_pace = 1.5
		Phase.CHARGE:
			_pace = minf(CHARGE_SPEED, _pace + 22.0 * delta)
			position += ahead * clampf(gap, 0.0, _pace * delta)
			if gap <= _pace * delta:
				_phase = Phase.BACK
				_jolt = 1.0
				hit = siege
		Phase.BACK:
			position -= ahead * BACK_SPEED * delta
			if gap >= RUNUP:
				_phase = Phase.WALK
	_bound()
	_pose(delta)
	if hit:
		strike.emit(STRIKE)
		if not alive or get_tree().paused:
			return
	if _touch <= 0.0 and _flat(player - global_position).length_squared() < REACH * REACH:
		_touch = TOUCH_EVERY
		contact.emit()


func _pose(delta: float) -> void:
	_jolt = move_toward(_jolt, 0.0, delta * 3.5)
	var tension := 1.0 - _remain / BRACE_TIME if _phase == Phase.BRACE else 0.0
	var lean := -0.13 * smoothstep(0.0, 0.7, tension) + 0.20 * _jolt * _jolt
	if _phase == Phase.CHARGE:
		lean = 0.10
	var shake := 0.035 * tension * sin(_clock * 63.0)
	if _phase == Phase.WALK:
		shake = 0.018 * sin(_clock * 11.0)
	_rig.basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, lean)
	_rig.position = _rig.basis.x * shake - facing() * 0.25 * smoothstep(0.0, 0.7, tension)
	_parts[1].set_instance_shader_parameter(&"pace", 0.0 if _phase == Phase.BRACE else 1.0)
	_mount.position = Vector3(_rig.position.x, HEIGHT + absf(shake), _rig.position.z)
	if _guard_left > 0.0:
		_guard_left -= delta
		var spent := 1.0 - maxf(0.0, _guard_left) / GUARD_TIME
		_guard.scale = Vector3.ONE * (0.96 + 0.16 * spent)
		_guard.transparency = spent * spent
		_guard.visible = _guard_left > 0.0
