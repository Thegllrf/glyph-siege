extends Node3D

signal destroyed
signal contact

const WARNING_TIME := 0.60
const DASH_TIME := 0.42
const DASH_SPEED := 18.0
const REACH := 0.87

enum Phase { CHASE, WARNING, DASH, RECOIL }

var alive := false
var steering := Vector3.ZERO
var _knife := false
var _hp := 1
var _speed := 1.0
var _phase := Phase.CHASE
var _remain := 0.0
var _direction := Vector3.ZERO
var _rearm := 0.0
var _warning: MeshInstance3D

func deploy(knife: bool, speed: float, elite := false) -> void:
	_knife = knife and not elite
	_hp = 4 if elite else (2 if knife else 1)
	_speed = speed * (0.72 if elite else 1.0)
	alive = true
	add_to_group("mobs")
	scale = Vector3.ONE * 0.10
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _knife:
		_create_warning()

func retire() -> void:
	alive = false
	if is_in_group("mobs"):
		remove_from_group("mobs")
	if _warning:
		_warning.hide()

func take_hit(amount: int) -> void:
	if not alive or amount <= 0:
		return
	_hp -= amount
	if _hp > 0:
		scale = Vector3.ONE * 1.16
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.11)
		return
	retire()
	var collapse := create_tween().set_parallel()
	collapse.tween_property(self, "scale", Vector3.ONE * 0.015, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	collapse.tween_property(self, "rotation:z", 0.7, 0.13)
	collapse.chain().tween_callback(queue_free)
	destroyed.emit()

func advance(delta: float, target: Vector3) -> void:
	var offset := target - global_position
	offset.y = 0.0
	_remain -= delta
	_rearm -= delta
	match _phase:
		Phase.CHASE:
			if _knife and _rearm <= 0 and offset.length_squared() < 6.5 * 6.5 and offset.length_squared() > 1.0:
				_warn(offset.normalized())
			else:
				position += (offset.normalized() * _speed + steering.limit_length(1.8)) * delta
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
				_rearm = 1.2
	position.x = clampf(position.x, -14.0, 14.0)
	position.z = clampf(position.z, -14.0, 14.0)
	offset = target - global_position
	offset.y = 0
	if _phase != Phase.RECOIL and offset.length_squared() < REACH * REACH:
		_direction = -offset.normalized() if offset.length_squared() > 0.001 else Vector3.RIGHT
		_phase = Phase.RECOIL
		_remain = 0.32
		if _warning:
			_warning.hide()
		contact.emit()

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
