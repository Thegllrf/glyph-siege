extends Node3D
## What 弩 and 冲 have in common. Same surface as wave/drone.gd: the director owns them
## and calls advance() on the physics clock. "Chassis" takes the tilt from pilot.register_foe.

signal destroyed
signal contact
signal strike(amount: int)  # Lands on the core. contact is the player.
signal cue(id: String)  # A sound of audio/foes.gd.

const Factory := preload("res://glyph/factory.gd")
const Hull := preload("res://foes/hull.gd")
const Army := preload("res://foes/army.gd")
const EDGE := 14.0

var alive := false
var steering := Vector3.ZERO
var quarry: Node3D
var berth := Vector3.ZERO  # Place at the core, relative to its centre.
var element := ""
## What foes/trooper.gd shows: how far it is wound up, striking, hurt and broken, and where it heads.
var figure := Vector4.ZERO
var heading := 0.0
var _ring := 0.0
var _hp := 1
var _speed := 1.0
var _remain := 0.0
var _mount: Node3D
var _rig := Node3D.new()  # Carries what is not part of the machine, turned towards its target.


func _build(text: String, shadow: float) -> void:
	_mount = Army.figure(text)
	_mount.turn = 60.0 # At once. Not INF: that times a delta of 0 is no number.
	add_child(_mount)
	add_child(_rig)
	var skirt := Factory._make_shadow()
	skirt.name = "Skirt"
	skirt.scale = Vector3(shadow, 1.0, shadow)
	add_child(skirt)


func _ready() -> void:
	Hull.board(_mount, self)


func deploy(speed: float, health: int) -> void:
	_speed = speed
	_hp = health
	alive = true
	add_to_group(&"mobs")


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
	Army.Trooper.fell(self)
	destroyed.emit()


func retire() -> void:
	alive = false
	if is_in_group(&"mobs"):
		remove_from_group(&"mobs")


# The round is over: disappear without counting as a kill, even while the game pauses.
func withdraw() -> void:
	retire()
	var sink := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	sink.tween_property(self, "scale", Vector3.ONE * 0.015, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sink.tween_callback(queue_free)


func _flinch() -> void:
	figure.z = 1.0


func _cool(delta: float) -> void:
	figure.z = move_toward(figure.z, 0.0, delta * 7.0)


func _besieging() -> bool:
	return _ring > 0.0 and is_instance_valid(quarry)


func _bound() -> void:
	position.x = clampf(position.x, -EDGE, EDGE)
	position.z = clampf(position.z, -EDGE, EDGE)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
