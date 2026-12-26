extends Node3D
## The front of the dragon: the breastplate with its character, the head that looks for its prey, and the claws.
## Named "Chassis", so the pilot tilts it towards the camera. The body behind it is chain.gd.

const Plating := preload("res://giant/plating.gd")
const Shard := preload("res://boss/shard.gd")
const Chain := preload("res://dragon/chain.gd")
const NECK := Vector3(0, 4.3, -1.5)
const MOUTH := Vector3(0, 0.1, 2.0)
const FLOAT := 0.35

var stage := 0
var chain := Chain.new()
var strokes: Array[MeshInstance3D] = []
var plates: Array[MeshInstance3D] = []
var trunk: Array[MeshInstance3D] = []
var _skull := {}  # Head, jaw and whiskers -> what Plating knows about them.
var _arms := {}
var _body := Node3D.new()
var _skin := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _clock := 0.0
var _flash := 0.0
var _yaw := 0.0
var _bank := 0.0
var _dice := RandomNumberGenerator.new()


func _init() -> void:
	name = "Chassis"
	rotation.x = deg_to_rad(-9.0)
	add_child(_body)
	_skin.shader = preload("res://giant/plating.gdshader")
	for part in Plating.parts("dragon"):
		var piece := MeshInstance3D.new()
		piece.mesh = part.mesh
		piece.material_override = _skin
		piece.basis = Plating.UPRIGHT
		piece.position = part.at
		piece.layers = 2
		piece.set_meta(&"home", part.at)
		piece.set_meta(&"stage", part.stage)
		_body.add_child(piece)
		if part.role in ["head", "jaw", "whisker"]:
			_skull[piece] = part
		elif part.role == "arm":
			_arms[piece] = part
		(plates if part.stage else trunk if part.role else strokes).append(piece)
	_light.light_cull_mask = 1
	_light.omni_range = 9.0
	_light.position = Vector3(0, 1.8, 1.6)
	_body.add_child(_light)
	chain.dress(_skin)
	add_child(chain)


func neck() -> Vector3:
	return _body.to_global(NECK)


## drift: its speed over the board. rise: metres above its usual height. look: where its prey is.
func pose(delta: float, drift: Vector3, rise: float, jaw: float, heat: float, look: Vector3) -> void:
	_clock += delta
	_flash = move_toward(_flash, 0.0, delta * 7.0)
	var ease := 1.0 - exp(-6.0 * delta)
	_bank = lerpf(_bank, clampf(-drift.x * 0.016, -0.24, 0.24), ease)
	var shake := (0.05 * _flash + 0.02 * heat) * sin(_clock * 71.0)
	_body.basis = Basis(Vector3.BACK, _bank + 0.025 * sin(_clock * 1.1)) * Basis(Vector3.UP, 0.05 * sin(_clock * 0.8))
	_body.position = Vector3(shake, FLOAT + rise + 0.16 * sin(_clock * 1.7), 0)
	var away := look - global_position
	_yaw = lerp_angle(_yaw, clampf(atan2(away.x, maxf(away.z, 0.1)), -0.95, 0.95), ease * 0.6)
	var gape := 0.10 + 0.05 * sin(_clock * 2.3) + 0.55 * jaw
	for piece: MeshInstance3D in _skull:
		var part: Dictionary = _skull[piece]
		var turn := Basis(Vector3.UP, _yaw + 0.10 * sin(_clock * 0.9)) * Basis(Vector3.RIGHT, 0.16 - 0.30 * jaw + 0.06 * sin(_clock * 1.4))
		if part.role == "jaw":
			turn *= Basis(Vector3.RIGHT, gape)
		elif part.role == "whisker":
			turn *= Basis(Vector3.UP, part.side * 0.16 * sin(_clock * 2.1)) * Basis(Vector3.RIGHT, 0.14 * sin(_clock * 2.7 + part.side))
		piece.transform = Transform3D(turn * Plating.UPRIGHT, part.pivot + turn * (part.at - part.pivot))
	for piece: MeshInstance3D in _arms:
		var part: Dictionary = _arms[piece]
		Plating.bend(piece, part, 0.18 * sin(_clock * 1.9 + part.side) - 1.1 * jaw * 0.5)
	_skin.set_shader_parameter("heat", 1.0 + 0.5 * heat + _flash * 0.8)
	_skin.set_shader_parameter("flash", _flash)
	_skin.set_shader_parameter("clock", _clock)
	_light.light_energy = 1.3 + 2.4 * heat
	_light.light_color = Color(1.0, 0.42, 0.16)
