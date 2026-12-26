extends Node3D
## What 弩 and 冲 have in common. Same surface as wave/drone.gd: the director owns them
## and calls advance() on the physics clock. "Chassis" takes the tilt from pilot.register_foe.

signal destroyed
signal contact
signal strike(amount: int)  # Lands on the core. contact is the player.
signal cue(id: String)  # A sound of audio/foes.gd.

const Factory := preload("res://glyph/factory.gd")
const Hull := preload("res://foes/hull.gd")
const EDGE := 14.0
const FLASH_TIME := 0.09

var alive := false
var steering := Vector3.ZERO
var quarry: Node3D
var berth := Vector3.ZERO  # Place at the core, relative to its centre.
var element := ""
var _ring := 0.0
var _hp := 1
var _speed := 1.0
var _remain := 0.0
var _flash := 0.0
var _pulse: Tween
var _mount: Node3D
var _rig := Node3D.new()  # The machine below the character, turned towards its target.
var _parts: Array[MeshInstance3D] = []


func _build(mount: Node3D, height: float, glyph: StringName, machine: StringName, shadow: float) -> void:
	_mount = mount
	_mount.name = "Chassis"
	_mount.position.y = height
	_mount.rotation.x = deg_to_rad(-9.0)
	add_child(_mount)
	add_child(_rig)
	_parts.append(Hull.piece(glyph, &"hull", _mount))
	_parts.append(Hull.piece(machine, &"hull", _rig))
	var skirt := Factory._make_shadow()
	skirt.scale = Vector3(shadow, 1.0, shadow)
	add_child(skirt)


func deploy(speed: float, health: int) -> void:
	_speed = speed
	_hp = health
	alive = true
	add_to_group(&"mobs")
	scale = Vector3.ONE * 0.10
	_bump(0.18)


# Go for the core instead of the player.
func besiege(core: Node3D, ring: float, angle: float) -> void:
	quarry = core
	_ring = ring
	berth = Vector3(cos(angle), 0, sin(angle)) * ring * 0.8


func advance(_delta: float, _target: Vector3, _player := _target) -> void:
	pass


func take_hit(amount: int) -> void:
	if not alive or amount <= 0:
		return
	_hp -= amount
	if _hp > 0:
		_flinch()
		return
	retire()
	if _pulse:
		_pulse.kill()
	var collapse := create_tween().set_parallel()
	collapse.tween_property(self, "scale", Vector3.ONE * 0.015, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	collapse.tween_property(self, "rotation:z", 0.7, 0.16)
	collapse.chain().tween_callback(queue_free)
	destroyed.emit()


func retire() -> void:
	alive = false
	if is_in_group(&"mobs"):
		remove_from_group(&"mobs")


# The round is over: disappear without counting as a kill, even while the game pauses.
func withdraw() -> void:
	retire()
	if _pulse:
		_pulse.kill()
	var sink := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	sink.tween_property(self, "scale", Vector3.ONE * 0.015, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sink.tween_callback(queue_free)


func _flinch() -> void:
	scale = Vector3.ONE * 1.16
	_bump(0.11)
	_flash = FLASH_TIME
	for part in _parts:
		part.material_override = Hull.skin(&"hurt")


func _bump(time: float) -> void:
	if _pulse:
		_pulse.kill()
	_pulse = create_tween()
	_pulse.tween_property(self, "scale", Vector3.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _cool(delta: float) -> void:
	if _flash <= 0.0:
		return
	_flash -= delta
	if _flash <= 0.0:
		for part in _parts:
			part.material_override = Hull.skin(&"hull")


func _besieging() -> bool:
	return _ring > 0.0 and is_instance_valid(quarry)


func _bound() -> void:
	position.x = clampf(position.x, -EDGE, EDGE)
	position.z = clampf(position.z, -EDGE, EDGE)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
