extends Node3D
## One clock per trigger pull, including every secondary hit. Inheriting the
## weapon's pause mode freezes the visuals in place during the upgrade menu.

enum Type { BURST, LASER, CANNON }
enum Flash { MUZZLE, HIT, ORB }
const TINT := [Color("ff9b23"), Color("32ceff"), Color("ff3d0a")]
const DURATION := [0.23, 0.32, 0.38]
const ARRIVAL := [0.057, 0.0, 0.095]
const FLIGHT := Vector2(0.052, 0.118)
const PULSE := preload("res://shot/pulse.gdshader")
const FLARE := preload("res://shot/flare.gdshader")
const BLAST := preload("res://shot/blast.gdshader")

var _type: Type
var _boost: bool
var _age := 0.0
var _materials: Array[ShaderMaterial] = []
var _flashes: ShaderMaterial
var _light: OmniLight3D
var _orb: MeshInstance3D
var _start: Vector3
var _finish: Vector3

static var _plane: PlaneMesh
static var _billboard: QuadMesh


func _init(glyph: String, powered: bool, piercing: bool) -> void:
	_type = Type.LASER if glyph == "車" else (Type.CANNON if glyph == "炮" else Type.BURST)
	_boost = piercing if _type == Type.BURST else powered
	if not _plane:
		_plane = PlaneMesh.new()
		_plane.size = Vector2.ONE
		_billboard = QuadMesh.new()
		_billboard.size = Vector2.ONE
	_flashes = _material(PULSE)


func _material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter(&"boost", _boost)
	if shader != BLAST:
		mat.set_shader_parameter(&"kind", _type)
		mat.set_shader_parameter(&"flight", FLIGHT)
	if shader != FLARE:
		mat.set_shader_parameter(&"arrival", ARRIVAL[_type])
	_materials.append(mat)
	return mat


func _layer(mesh: Mesh, mat: Material, point: Vector3, size: float) -> MeshInstance3D:
	var layer := MeshInstance3D.new()
	layer.mesh = mesh
	layer.material_override = mat
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(layer)
	layer.global_position = point
	layer.scale = Vector3.ONE * size
	return layer


func _pulse(point: Vector3, size: float, role: Flash) -> MeshInstance3D:
	var disc := _layer(_billboard, _flashes, point, size)
	disc.set_instance_shader_parameter(&"role", role)
	return disc


func fire(origin: Vector3, endpoint: Vector3) -> void:
	var axis := origin.direction_to(endpoint)
	var span := origin.distance_to(endpoint)
	# Fade in outside the chassis. Keep a readable short flash at contact range.
	_start = origin + axis * minf(1.05 if _type == Type.CANNON else 0.86, span * 0.35)
	_finish = endpoint
	var mat := _material(FLARE)
	var beam := _layer(_plane, mat, (_start + endpoint) * 0.5, 1.0)
	var up := Vector3.RIGHT if absf(axis.y) > 0.99 else Vector3.UP
	beam.global_basis = Basis.looking_at(axis, up)
	beam.scale = Vector3(2.0 if _boost else 1.5, 1.0, _start.distance_to(endpoint))
	beam.extra_cull_margin = 1.0
	_pulse(_start, 1.8 if _boost else 1.44, Flash.MUZZLE)
	if _type == Type.CANNON:
		_orb = _pulse(_start, 2.25 if _boost else 1.75, Flash.ORB)


func hit(point: Vector3, secondary := false) -> void:
	_pulse(point, 1.02 if secondary else (2.25 if _boost else 1.75), Flash.HIT)
	if not _light and (_type == Type.LASER or _boost):
		_illuminate(point)


func _illuminate(point: Vector3) -> void:
	_light = OmniLight3D.new()
	_light.light_color = TINT[_type]
	_light.omni_range = 4.0 if _type == Type.CANNON else 2.6
	_light.light_energy = 3.8 if ARRIVAL[_type] == 0.0 else 0.0
	add_child(_light)
	_light.global_position = point + Vector3.UP * 0.38


func detonate(center: Vector3, radius: float) -> void:
	var mat := _material(BLAST)
	_layer(_plane, mat, center + Vector3.UP * 0.065, radius * 2.22)
	if not _light:
		_illuminate(center + Vector3.UP * 0.8)


func _process(delta: float) -> void:
	_age += delta
	if _age >= DURATION[_type]:
		queue_free()
		return
	for mat in _materials:
		mat.set_shader_parameter(&"age", _age)
	if _light and _age >= ARRIVAL[_type]:
		_light.light_energy = 3.8 * (1.0 - smoothstep(0.025, 0.18, _age - ARRIVAL[_type]))
	if _orb:
		_orb.global_position = _start.lerp(_finish, smoothstep(FLIGHT.x, FLIGHT.y, _age))
