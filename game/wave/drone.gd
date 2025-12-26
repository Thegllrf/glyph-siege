extends Node3D

signal destroyed
signal contact
signal strike(amount: int)  # Lands on the core. contact is the player.

const WARNING_TIME := 0.60
const DASH_TIME := 0.42
const DASH_SPEED := 18.0
const REACH := 0.87
const ELITE_STRIKE := 3
const LUNGE := 0.9  # From here to its reach a machine draws back for the blow.
const FALL_TIME := 0.5

enum Phase { CHASE, WARNING, DASH, RECOIL }

var alive := false
var steering := Vector3.ZERO
var quarry: Node3D
var berth := Vector3.ZERO  # Place at the core, relative to its centre.
var element := ""  # One of the 五行. The weapon asks for it.
## What foes/trooper.gd shows: how far it is wound up, striking, hurt and broken, and where it heads.
var figure := Vector4.ZERO
var heading := 0.0
var _knife := false
var _elite := false
var _ring := 0.0
var _hp := 1
var _speed := 1.0
var _phase := Phase.CHASE
var _remain := 0.0
var _direction := Vector3.ZERO
var _rearm := 0.0
var _warning: MeshInstance3D

func deploy(knife: bool, speed: float, elite := false) -> void:
	_knife = knife and not elite
	_elite = elite
	_hp = 4 if elite else (2 if knife else 1)
	_speed = speed * (0.72 if elite else 1.0)
	alive = true
	add_to_group("mobs")
	scale = Vector3.ONE * 0.10
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _knife:
		_create_warning()

# Walk to the core instead of the player, and strike it from its ring.
func besiege(core: Node3D, ring: float, angle: float) -> void:
	quarry = core
	_ring = ring
	berth = Vector3(cos(angle), 0, sin(angle)) * ring * 0.8

## An enemy with an element takes more hits, unless they come from the countering one.
func attune(kind: String, health: int) -> void:
	element = kind
	_hp = health

func retire() -> void:
	alive = false
	if is_in_group("mobs"):
		remove_from_group("mobs")
	if _warning:
		_warning.hide()

# The round is over: disappear without counting as a kill, even while the game pauses.
func withdraw() -> void:
	retire()
	var sink := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	sink.tween_property(self, "scale", Vector3.ONE * 0.015, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sink.tween_callback(queue_free)

func is_knife() -> bool:
	return _knife

func take_hit(amount: int) -> void:
	if not alive or amount <= 0:
		return
	_hp -= amount
	if _hp > 0:
		figure.z = 1.0
		return
	retire()
	var collapse := create_tween()
	collapse.tween_property(self, "figure:w", 1.0, FALL_TIME)
	collapse.tween_callback(queue_free)
	destroyed.emit()

func advance(delta: float, target: Vector3, player := target) -> void:
	var offset := target - global_position
	offset.y = 0.0
	_remain -= delta
	_rearm -= delta
	match _phase:
		Phase.CHASE:
			if _knife and _rearm <= 0 and offset.length_squared() < 6.5 * 6.5 and offset.length_squared() > 1.0:
				_warn(offset.normalized())
			else:
				# Rests between two strikes on the core.
				var pace := 0.0 if _ring > 0 and _rearm > 0 else _speed
				position += (offset.normalized() * pace + steering.limit_length(1.8)) * delta
		Phase.WARNING:
			_warning.scale.x = 0.38 + 0.62 * (1.0 - _remain / WARNING_TIME)
			if _remain <= 0:
				_warning.hide()
				_phase = Phase.DASH
				_remain = DASH_TIME
		Phase.DASH:
			position += _direction * DASH_SPEED * minf(delta, _remain + delta)
			if _remain <= 0:
				_phase = Phase.CHASE
				_rearm = 2.2
		Phase.RECOIL:
			position += _direction * 6.0 * delta
			if _remain <= 0:
				_phase = Phase.CHASE
				_rearm = 2.0 if _ring > 0 else 1.2
	position.x = clampf(position.x, -14.0, 14.0)
	position.z = clampf(position.z, -14.0, 14.0)
	_pose(delta, offset)
	if _phase == Phase.RECOIL:
		return
	if _ring > 0 and is_instance_valid(quarry) and _bounce(quarry.global_position, _ring):
		strike.emit(ELITE_STRIKE if _elite else 1)
	elif _bounce(player, REACH):
		contact.emit()

func _pose(delta: float, offset: Vector3) -> void:
	var course := offset
	var drawn := 0.0
	match _phase:
		Phase.CHASE:
			drawn = 1.0 - clampf((offset.length() - maxf(REACH, _ring)) / LUNGE, 0.0, 1.0)
			if _rearm > 0.0:
				drawn = 0.0
		Phase.WARNING:
			course = _direction
			drawn = smoothstep(0.0, 0.7, 1.0 - _remain / WARNING_TIME)
		Phase.DASH:
			course = _direction
		Phase.RECOIL:
			course = -_direction
	if course.length_squared() > 0.01:
		heading = atan2(course.x, course.z)
	figure.x = move_toward(figure.x, drawn, delta * 8.0)
	figure.y = move_toward(figure.y, float(_phase == Phase.DASH), delta * (9.0 if _phase == Phase.DASH else 4.0))
	figure.z = move_toward(figure.z, 0.0, delta * 7.0)

func _bounce(point: Vector3, reach: float) -> bool:
	var offset := point - global_position
	offset.y = 0
	if offset.length_squared() >= reach * reach:
		return false
	_direction = -offset.normalized() if offset.length_squared() > 0.001 else Vector3.RIGHT
	_phase = Phase.RECOIL
	_remain = 0.32
	figure.x = 0.0
	figure.y = 1.0
	if _warning:
		_warning.hide()
	return true

func _create_warning() -> void:
	_warning = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.31, 0.022, DASH_SPEED * DASH_TIME)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.14, 0.04, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = m
	_warning.mesh = mesh
	_warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_warning)
	_warning.hide()

func _warn(direction: Vector3) -> void:
	_phase = Phase.WARNING
	_remain = WARNING_TIME
	_direction = direction
	_warning.position = direction * DASH_SPEED * DASH_TIME * 0.5 + Vector3.UP * 0.065
	_warning.rotation.y = atan2(direction.x, direction.z)
	_warning.scale.x = 0.38
	_warning.show()
