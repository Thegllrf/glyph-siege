extends Node3D
## Self-playing, self-freeing lightweight 3D combat impact effect.
## Shares static meshes and materials so spawning incurs zero resource churn.

const STYLES := ["hit", "pierce", "laser", "blast", "evolve", "block"]

const CYAN := Color(0.05, 0.78, 1.0)
const GOLD := Color(1.0, 0.48, 0.035)
const PLASMA := Color(0.46, 0.21, 1.0)
const EMBER := Color(1.0, 0.071, 0.015)
const CORE := Color(0.95, 1.0, 1.0)
const SHIELD := Color(0.28, 0.94, 1.0)
const EVOLVE := Color(1.0, 0.76, 0.16)

static var _shared_ready := false
static var _spark_mesh: BoxMesh
static var _ring_mesh: TorusMesh
static var _materials: Dictionary = {}


class SparkPart:
	var node: MeshInstance3D
	var start_pos: Vector3
	var end_pos: Vector3
	var start_scale: Vector3
	var end_scale: Vector3
	var duration: float


class RingPart:
	var node: MeshInstance3D
	var start_pos: Vector3
	var end_pos: Vector3
	var start_scale: Vector3
	var end_scale: Vector3
	var duration: float


var _style := "hit"
var _direction := Vector3.ZERO
var _queued_pos := Vector3.ZERO
var _has_queued_pos := false
var _playing := false
var _elapsed := 0.0
var _duration := 0.18
var _sparks: Array[SparkPart] = []
var _rings: Array[RingPart] = []


static func _ensure_shared() -> void:
	if _shared_ready:
		return
	_shared_ready = true
	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3.ONE
	_ring_mesh = TorusMesh.new()
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.inner_radius = 0.92
	_ring_mesh.rings = 32
	_ring_mesh.ring_segments = 4
	_materials = {
		"cyan": _make_material(CYAN, 2.8),
		"gold": _make_material(GOLD, 3.8),
		"plasma": _make_material(PLASMA, 4.0),
		"ember": _make_material(EMBER, 3.8),
		"core": _make_material(CORE, 3.4),
		"shield": _make_material(SHIELD, 3.2),
		"evolve": _make_material(EVOLVE, 4.2),
	}


static func _make_material(color: Color, strength: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = strength
	return mat


static func _normalize_style(style: String) -> String:
	return style if style in STYLES else "hit"


func _ready() -> void:
	if _playing:
		if _has_queued_pos:
			global_position = _queued_pos
		_build_visuals()
		set_process(true)
	else:
		play(global_position, _style, _direction)


func play(pos: Vector3, style: String = "hit", direction: Vector3 = Vector3.ZERO) -> void:
	if is_queued_for_deletion():
		return
	_style = _normalize_style(style)
	_direction = direction.normalized() if direction.length_squared() > 1e-6 else Vector3.ZERO
	_elapsed = 0.0
	_playing = true
	if is_inside_tree():
		_clear_visuals()
		global_position = pos
		_build_visuals()
		set_process(true)
	else:
		_queued_pos = pos
		_has_queued_pos = true
		set_process(false)


func get_style() -> String:
	return _style


func get_duration() -> float:
	return _duration


func is_playing() -> bool:
	return _playing


func _process(delta: float) -> void:
	if not _playing:
		set_process(false)
		return
	_elapsed += delta
	for part in _sparks:
		var t := clampf(_elapsed / part.duration, 0.0, 1.0)
		var ease_t := 1.0 - (1.0 - t) * (1.0 - t)
		part.node.position = part.start_pos.lerp(part.end_pos, ease_t)
		part.node.scale = part.start_scale.lerp(part.end_scale, ease_t)
		part.node.transparency = t
	for ring in _rings:
		var t := clampf(_elapsed / ring.duration, 0.0, 1.0)
		var ease_t := 1.0 - (1.0 - t) * (1.0 - t)
		ring.node.position = ring.start_pos.lerp(ring.end_pos, ease_t)
		ring.node.scale = ring.start_scale.lerp(ring.end_scale, ease_t)
		ring.node.transparency = t
	if _elapsed >= _duration:
		_playing = false
		set_process(false)
		queue_free()


func _clear_visuals() -> void:
	_sparks.clear()
	_rings.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _build_visuals() -> void:
	_ensure_shared()
	_sparks.clear()
	_rings.clear()
	match _style:
		"pierce":
			_duration = 0.22
			_build_pierce()
		"laser":
			_duration = 0.20
			_build_laser()
		"blast":
			_duration = 0.28
			_build_blast()
		"evolve":
			_duration = 0.34
			_build_evolve()
		"block":
			_duration = 0.24
			_build_block()
		_:
			_duration = 0.18
			_build_hit()


func _build_hit() -> void:
	var cyan: Material = _materials["cyan"]
	var core: Material = _materials["core"]
	_add_core_flash(0.14, 0.11, core)
	var base := -_direction if _direction != Vector3.ZERO else Vector3.ZERO
	var count := 5
	for i in count:
		var angle := TAU * float(i) / float(count) + 0.35
		var spread := Vector3(cos(angle), 0.38 + 0.28 * sin(angle * 2.0), sin(angle))
		var axis := (spread + base * 0.75).normalized()
		_add_spark(axis, 0.042, 0.24, 0.58, 0.18, core if i == 0 else cyan)


func _build_pierce() -> void:
	var gold: Material = _materials["gold"]
	var core: Material = _materials["core"]
	_add_core_flash(0.18, 0.12, core)
	_add_ring(
		Vector3(0.0, 0.02, 0.0), Vector3(0.0, 0.04, 0.0),
		Vector3(0.16, 0.08, 0.16), Vector3(0.88, 0.05, 0.88),
		Basis.IDENTITY, 0.20, gold
	)
	var forward := _direction if _direction != Vector3.ZERO else Vector3.FORWARD
	var count := 8
	for i in count:
		var angle := TAU * float(i) / float(count)
		var radial := Vector3(cos(angle), 0.24 * sin(angle * 3.0) + 0.22, sin(angle))
		var axis := (radial + forward * 1.15).normalized()
		_add_spark(axis, 0.046, 0.36, 0.92, 0.22, core if i % 3 == 0 else gold)


func _build_laser() -> void:
	var plasma: Material = _materials["plasma"]
	var cyan: Material = _materials["cyan"]
	var core: Material = _materials["core"]
	_add_core_flash(0.16, 0.11, core)
	var strike := _direction if _direction != Vector3.ZERO else Vector3.FORWARD
	var side := strike.cross(Vector3.UP)
	if side.length_squared() < 1e-6:
		side = Vector3.RIGHT
	side = side.normalized()
	_add_spark(side, 0.04, 0.42, 0.55, 0.17, cyan)
	_add_spark(-side, 0.04, 0.42, 0.55, 0.17, cyan)
	var count := 6
	for i in count:
		var angle := TAU * float(i) / float(count) + 0.52
		var axis := Vector3(cos(angle), 0.42 * sin(angle * 2.0) + 0.18, sin(angle)).normalized()
		_add_spark(axis, 0.044, 0.30, 0.72, 0.20, core if i % 3 == 0 else plasma)


func _build_blast() -> void:
	var ember: Material = _materials["ember"]
	var gold: Material = _materials["gold"]
	var core: Material = _materials["core"]
	_add_core_flash(0.20, 0.14, core)
	_add_ring(
		Vector3(0.0, 0.05, 0.0), Vector3(0.0, 0.05, 0.0),
		Vector3(0.20, 0.12, 0.20), Vector3(2.35, 0.06, 2.35),
		Basis.IDENTITY, 0.28, ember
	)
	_add_ring(
		Vector3(0.0, 0.08, 0.0), Vector3(0.0, 0.08, 0.0),
		Vector3(0.16, 0.10, 0.16), Vector3(1.85, 0.05, 1.85),
		Basis.IDENTITY, 0.22, gold
	)
	var count := 8
	for i in count:
		var angle := TAU * float(i) / float(count) + 0.2
		var axis := Vector3(cos(angle), 0.52 + 0.25 * sin(angle * 2.0), sin(angle)).normalized()
		_add_spark(axis, 0.052, 0.34, 1.15, 0.26, gold if i % 2 == 0 else ember)


func _build_evolve() -> void:
	var evolve_mat: Material = _materials["evolve"]
	var gold: Material = _materials["gold"]
	var core: Material = _materials["core"]
	_add_ring(
		Vector3(0.0, 0.12, 0.0), Vector3(0.0, 1.15, 0.0),
		Vector3(0.42, 0.12, 0.42), Vector3(1.55, 0.06, 1.55),
		Basis.IDENTITY, 0.34, evolve_mat
	)
	_add_ring(
		Vector3(0.0, 0.40, 0.0), Vector3(0.0, 1.60, 0.0),
		Vector3(0.32, 0.10, 0.32), Vector3(1.22, 0.05, 1.22),
		Basis.IDENTITY, 0.28, core
	)
	var count := 10
	for i in count:
		var angle := TAU * float(i) / float(count)
		var start := Vector3(cos(angle) * 0.55, 0.25, sin(angle) * 0.55)
		var travel := Vector3(cos(angle) * 0.95, 1.65 + 0.25 * (i % 3), sin(angle) * 0.95)
		var axis := (travel - start).normalized()
		var part := SparkPart.new()
		part.node = _make_mesh(_spark_mesh, core if i % 3 == 0 else gold)
		part.node.transform = Transform3D(_basis_for_axis(axis), start)
		part.start_pos = start
		part.end_pos = travel
		part.start_scale = Vector3(0.045, 0.045, 0.34)
		part.end_scale = Vector3(0.004, 0.004, 0.08)
		part.duration = 0.32
		part.node.scale = part.start_scale
		_sparks.append(part)


func _build_block() -> void:
	var shield: Material = _materials["shield"]
	var core: Material = _materials["core"]
	var ring_basis := Basis.IDENTITY
	if _direction != Vector3.ZERO:
		var flat := Vector3(_direction.x, 0.0, _direction.z)
		if flat.length_squared() > 1e-6:
			ring_basis = Basis.looking_at(flat.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
	_add_ring(
		Vector3(0.0, 0.15, 0.0), Vector3(0.0, 0.15, 0.0),
		Vector3(0.34, 0.12, 0.34), Vector3(1.18, 0.06, 1.18),
		ring_basis, 0.24, shield
	)
	var deflect := -_direction if _direction != Vector3.ZERO else Vector3.UP
	var count := 6
	for i in count:
		var angle := TAU * float(i) / float(count)
		var spread := Vector3(cos(angle), 0.35, sin(angle))
		var axis := (spread + deflect * 0.65).normalized()
		_add_spark(axis, 0.042, 0.24, 0.72, 0.22, core if i % 2 == 0 else shield)


func _add_core_flash(size: float, duration: float, mat: Material) -> void:
	var node := _make_mesh(_spark_mesh, mat)
	node.rotation = Vector3(0.6, 0.785, 0.4)
	var part := SparkPart.new()
	part.node = node
	part.start_pos = Vector3.ZERO
	part.end_pos = Vector3.ZERO
	part.start_scale = Vector3.ONE * size
	part.end_scale = Vector3.ONE * 0.004
	part.duration = duration
	node.scale = part.start_scale
	_sparks.append(part)


func _add_spark(axis: Vector3, width: float, length: float, travel: float,
		duration: float, mat: Material) -> void:
	var dir := axis.normalized() if axis.length_squared() > 1e-6 else Vector3.UP
	var node := _make_mesh(_spark_mesh, mat)
	node.transform = Transform3D(_basis_for_axis(dir), Vector3.ZERO)
	var part := SparkPart.new()
	part.node = node
	part.start_pos = dir * 0.06
	part.end_pos = dir * travel
	part.start_scale = Vector3(width, width, length)
	part.end_scale = Vector3(0.003, 0.003, length * 0.2)
	part.duration = duration
	node.position = part.start_pos
	node.scale = part.start_scale
	_sparks.append(part)


func _add_ring(start_pos: Vector3, end_pos: Vector3, start_scale: Vector3,
		end_scale: Vector3, ring_basis: Basis, duration: float, mat: Material) -> void:
	var node := _make_mesh(_ring_mesh, mat)
	node.transform = Transform3D(ring_basis, start_pos)
	var part := RingPart.new()
	part.node = node
	part.start_pos = start_pos
	part.end_pos = end_pos
	part.start_scale = start_scale
	part.end_scale = end_scale
	part.duration = duration
	node.scale = start_scale
	_rings.append(part)


func _make_mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _basis_for_axis(axis: Vector3) -> Basis:
	var up := Vector3.RIGHT if absf(axis.y) > 0.95 else Vector3.UP
	return Basis.looking_at(axis, up)
