extends Node3D
## Lightweight vertical rail charge lamp (竖轨亮灯) attachable to the player root.
## Designed for 「引」's right rail and adaptable for 「弓」/「光」/「火」.
## When disabled, stays hidden and performs zero allocations or per-frame updates.

const CHASSIS_GLYPHS := ["弓", "引", "光", "火"]
const TILT_RAD := deg_to_rad(-27.0)
const OVERLOAD_DURATION := 0.24
const EVOLVE_DURATION := 0.40

const OFFSETS := {
	"弓": Vector3(0.74, 1.25, 0.08),
	"引": Vector3(0.80, 1.25, 0.10),
	"光": Vector3(0.82, 1.25, 0.10),
	"火": Vector3(0.84, 1.25, 0.10),
}

const CYAN := Color(0.05, 0.78, 1.0)
const GOLD := Color(1.0, 0.48, 0.035)
const PLASMA := Color(0.46, 0.21, 1.0)
const EMBER := Color(1.0, 0.071, 0.015)
const CORE := Color(0.95, 1.0, 1.0)
const EVOLVE := Color(1.0, 0.76, 0.16)

static var _shared_ready := false
static var _box_mesh: BoxMesh
static var _ring_mesh: TorusMesh
static var _mat_housing: StandardMaterial3D
static var _mat_dim: StandardMaterial3D
static var _mat_core: StandardMaterial3D
static var _mat_evolve: StandardMaterial3D
static var _chassis_lit: Dictionary = {}
static var _chassis_peak: Dictionary = {}

@export var enabled: bool = true: set = set_enabled

var _chassis := "弓"
var _charge := 0
var _phase := 0.0
var _overload_timer := 0.0
var _evolve_timer := 0.0

var _rig: Node3D
var _segments: Array[MeshInstance3D] = []
var _flare: MeshInstance3D
var _evolve_ring: MeshInstance3D


static func _ensure_shared() -> void:
	if _shared_ready:
		return
	_shared_ready = true
	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3.ONE
	_ring_mesh = TorusMesh.new()
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.inner_radius = 0.92
	_ring_mesh.rings = 32
	_ring_mesh.ring_segments = 4
	_mat_housing = _make_material(Color.from_string("111B30", Color.BLACK), 0.0)
	_mat_dim = _make_material(Color(0.09, 0.17, 0.26), 0.22)
	_mat_core = _make_material(CORE, 4.2)
	_mat_evolve = _make_material(EVOLVE, 4.4)
	_chassis_lit = {
		"弓": _make_material(CYAN, 2.7),
		"引": _make_material(GOLD, 3.2),
		"光": _make_material(PLASMA, 3.2),
		"火": _make_material(EMBER, 3.2),
	}
	_chassis_peak = {
		"弓": _make_material(GOLD, 4.0),
		"引": _mat_core,
		"光": _make_material(CYAN, 4.2),
		"火": _make_material(GOLD, 4.2),
	}


static func _make_material(color: Color, strength: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if strength > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = strength
	return mat


static func _normalize_chassis(glyph: String) -> String:
	return glyph if glyph in CHASSIS_GLYPHS else "弓"


func _ready() -> void:
	visible = enabled
	if enabled:
		_ensure_rig()
		_apply_visuals()
		_sync_processing()
	else:
		set_process(false)


func set_enabled(active: bool) -> void:
	enabled = active
	visible = active
	if not active:
		_overload_timer = 0.0
		_evolve_timer = 0.0
		if _flare != null:
			_flare.visible = false
		if _evolve_ring != null:
			_evolve_ring.visible = false
		set_process(false)
		return
	if is_inside_tree():
		_ensure_rig()
		_apply_visuals()
		_sync_processing()


func is_enabled() -> bool:
	return enabled


func set_chassis(glyph: String) -> void:
	_chassis = _normalize_chassis(glyph)
	if enabled and _rig != null:
		_apply_visuals()


func get_chassis() -> String:
	return _chassis


func set_charge(level: int) -> void:
	_charge = clampi(level, 0, 3)
	if enabled and _rig != null:
		_apply_visuals()
		_sync_processing()


func get_charge() -> int:
	return _charge


func pulse_overload() -> void:
	if not enabled:
		return
	if is_inside_tree():
		_ensure_rig()
	_overload_timer = OVERLOAD_DURATION
	if _flare != null:
		_flare.visible = true
		_flare.material_override = _chassis_peak[_chassis]
		_flare.scale = Vector3(0.14, 1.18, 0.11)
		_flare.transparency = 0.0
	_sync_processing()


func trigger_evolve() -> void:
	if not enabled:
		return
	if is_inside_tree():
		_ensure_rig()
	_evolve_timer = EVOLVE_DURATION
	if _flare != null:
		_flare.visible = true
		_flare.material_override = _mat_evolve
		_flare.scale = Vector3(0.18, 1.38, 0.14)
		_flare.transparency = 0.0
	if _evolve_ring != null:
		_evolve_ring.visible = true
		_evolve_ring.scale = Vector3(0.35, 0.10, 0.35)
		_evolve_ring.transparency = 0.0
	_sync_processing()


func is_pulsing() -> bool:
	return _overload_timer > 0.0 or _evolve_timer > 0.0


func _process(delta: float) -> void:
	if not enabled or _rig == null:
		set_process(false)
		return
	_phase += delta * 7.5
	var active_pulse := false
	if _overload_timer > 0.0:
		_overload_timer = maxf(0.0, _overload_timer - delta)
		var t := 1.0 - (_overload_timer / OVERLOAD_DURATION)
		_flare.visible = _overload_timer > 0.0
		_flare.scale = Vector3(lerpf(0.14, 0.07, t), lerpf(1.18, 1.04, t), lerpf(0.11, 0.06, t))
		_flare.transparency = t
		active_pulse = true
	if _evolve_timer > 0.0:
		_evolve_timer = maxf(0.0, _evolve_timer - delta)
		var t := 1.0 - (_evolve_timer / EVOLVE_DURATION)
		var ease_t := 1.0 - (1.0 - t) * (1.0 - t)
		_evolve_ring.visible = _evolve_timer > 0.0
		var radius := lerpf(0.35, 1.48, ease_t)
		_evolve_ring.scale = Vector3(radius, 0.08, radius)
		_evolve_ring.transparency = t
		if _overload_timer <= 0.0:
			_flare.visible = _evolve_timer > 0.0
			_flare.scale = Vector3(lerpf(0.18, 0.06, t), lerpf(1.38, 1.05, t), lerpf(0.14, 0.06, t))
			_flare.transparency = t
		active_pulse = true
	if _charge >= 3:
		var breath := 1.0 + 0.18 * sin(_phase)
		for seg in _segments:
			seg.scale = Vector3(0.072 * breath, 0.28, 0.058 * breath)
	if not active_pulse and _charge < 3:
		_apply_visuals()
		set_process(false)


func _ensure_rig() -> void:
	if _rig != null:
		return
	_ensure_shared()
	_rig = Node3D.new()
	_rig.name = "RailRig"
	_rig.rotation.x = TILT_RAD
	add_child(_rig)

	var housing := MeshInstance3D.new()
	housing.name = "Housing"
	housing.mesh = _box_mesh
	housing.material_override = _mat_housing
	housing.scale = Vector3(0.056, 1.08, 0.044)
	housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(housing)

	_segments.clear()
	for i in 3:
		var seg := MeshInstance3D.new()
		seg.name = "Lamp_%d" % (i + 1)
		seg.mesh = _box_mesh
		seg.position = Vector3(0.0, -0.34 + float(i) * 0.34, 0.022)
		seg.scale = Vector3(0.066, 0.28, 0.052)
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rig.add_child(seg)
		_segments.append(seg)

	_flare = MeshInstance3D.new()
	_flare.name = "Flare"
	_flare.mesh = _box_mesh
	_flare.material_override = _chassis_peak[_chassis]
	_flare.position = Vector3(0.0, 0.0, 0.03)
	_flare.visible = false
	_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(_flare)

	_evolve_ring = MeshInstance3D.new()
	_evolve_ring.name = "EvolveRing"
	_evolve_ring.mesh = _ring_mesh
	_evolve_ring.material_override = _mat_evolve
	_evolve_ring.position = Vector3(0.0, 0.22, 0.0)
	_evolve_ring.visible = false
	_evolve_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_evolve_ring)


func _apply_visuals() -> void:
	if _rig == null:
		return
	_rig.position = OFFSETS[_chassis]
	var lit_mat: Material = _chassis_lit[_chassis]
	var peak_mat: Material = _chassis_peak[_chassis]
	for i in _segments.size():
		var seg := _segments[i]
		var lit := i < _charge
		if _charge >= 3:
			seg.material_override = peak_mat
			seg.transparency = 0.0
			seg.scale = Vector3(0.072, 0.28, 0.058)
		elif lit:
			seg.material_override = lit_mat
			seg.transparency = 0.0
			seg.scale = Vector3(0.068, 0.28, 0.054)
		else:
			seg.material_override = _mat_dim
			seg.transparency = 0.45
			seg.scale = Vector3(0.060, 0.26, 0.044)


func _sync_processing() -> void:
	set_process(enabled and _rig != null and (_charge >= 3 or _overload_timer > 0.0 or _evolve_timer > 0.0))
