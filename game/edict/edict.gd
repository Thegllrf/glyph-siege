extends Node3D
## The heavenly edict 滅. A seal is written above the target, drops, and strikes every
## enemy in range once, at the moment it lands.

signal spent(left: int)
signal landed(kills: int)

const Seal := preload("res://edict/seal.gd")
const Numbers := preload("res://feel/numbers.gd")
const RADIUS := 9.0
const DAMAGE := 3
const GIANT_DAMAGE := 12
## Seconds after the release.
const WRITTEN := 0.42
const FALLING := 0.52
const LANDING := 0.66
const GONE := 1.50
const HOVER := 4.6
const FLOOR := 0.07

var damage := DAMAGE # Grows with the enemies.
var charges := 0
var _running := false
var _struck := false
var _age := 0.0
var _seal := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _materials: Array[ShaderMaterial] = []

static var _mesh: ArrayMesh


func _init() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	top_level = true


func _ready() -> void:
	if not _mesh:
		_mesh = Seal.bake()
	_seal.mesh = _mesh
	_part(_seal, preload("res://edict/seal.gdshader"))
	var floor_plane := PlaneMesh.new()
	floor_plane.size = Vector2.ONE * (RADIUS + 0.5) * 2.0
	_ring.mesh = floor_plane
	_ring.position.y = FLOOR
	_part(_ring, preload("res://edict/ring.gdshader"))
	_light.light_color = Color("ffab58")
	_light.omni_range = RADIUS + 2.0
	_light.position.y = 2.4
	add_child(_light)
	_rest()


func _part(part: MeshInstance3D, shader: Shader) -> void:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"beats", Vector3(WRITTEN, LANDING, GONE))
	material.set_shader_parameter(&"radius", RADIUS)
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_materials.append(material)
	add_child(part)


## The seal comes down where `at` was, also if the player moves on.
func release(at: Vector3) -> bool:
	if charges <= 0 or _running or not is_inside_tree():
		return false
	charges -= 1
	_running = true
	_struck = false
	_age = 0.0
	global_position = Vector3(at.x, 0.0, at.z)
	_pose()
	show()
	set_process(true)
	spent.emit(charges)
	return true


## Gives the charge back when the round ends before the seal has landed.
func recall() -> void:
	if _running and not _struck:
		_rest()
		charges += 1
		spent.emit(charges)


func _rest() -> void:
	_running = false
	hide()
	set_process(false)


func _process(delta: float) -> void:
	_age += delta
	if not _struck and _age >= LANDING:
		_struck = true
		_strike()
	if _age >= GONE:
		_rest()
	else:
		_pose()


func _strike() -> void:
	var targets: Array[Node3D] = []
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or not mob.has_method(&"take_hit"):
			continue
		var offset: Vector3 = mob.global_position - global_position
		if Vector2(offset.x, offset.z).length() <= RADIUS:
			targets.append(mob)
	var kills := 0
	for mob in targets:
		# One death can remove other enemies before their turn.
		if _left(mob):
			continue
		var amount := GIANT_DAMAGE if &"GIRTH" in mob else damage
		Numbers.tell(mob, amount, Numbers.CRIT)
		mob.call(&"take_hit", amount)
		if _left(mob):
			kills += 1
	landed.emit(kills)


func _left(mob: Variant) -> bool:
	return not is_instance_valid(mob) or mob.is_queued_for_deletion() or not mob.is_in_group(&"mobs")


func _pose() -> void:
	for material in _materials:
		material.set_shader_parameter(&"age", _age)
	var since := _age - LANDING
	_light.visible = since >= 0.0
	_light.light_energy = 3.2 * exp(-7.0 * maxf(0.0, since))
	if since >= 0.0:
		_seal.position = Vector3.UP * FLOOR
		_seal.rotation.x = -PI / 2
		_seal.scale = Vector3(2.55, 2.55, 0.5)
		return
	# Face the camera until it falls, then turn flat.
	var camera := get_viewport().get_camera_3d()
	var tilt := camera.global_rotation.x if camera else -0.47
	var lift := smoothstep(WRITTEN, FALLING, _age)
	var fall := clampf((_age - FALLING) / (LANDING - FALLING), 0.0, 1.0)
	_seal.position = Vector3.UP * lerpf(HOVER + 0.3 * lift, FLOOR, fall * fall)
	_seal.rotation.x = lerpf(tilt, -PI / 2, smoothstep(0.0, 0.85, fall))
	_seal.scale = Vector3.ONE * lerpf(1.36 + 0.08 * lift, 2.55, fall * fall)
