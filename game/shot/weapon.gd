extends Node3D

const MAX_RANGE: float = 16.0
const MAX_LATERAL: float = 0.55
const PIERCE_INTERVAL: int = 3
const PIERCE_MAX_TARGETS: int = 3

const DIR_EPSILON_SQ: float = 1e-8
const BOUNDARY_EPSILON: float = 1e-5

const NORMAL_COLOR: Color = Color(0.03, 0.75, 1.0)
const PIERCE_COLOR: Color = Color(1.0, 0.48, 0.06)
const PIERCE_CORE_COLOR: Color = Color(1.0, 0.88, 0.52)

const NORMAL_TRACER_LIFETIME: float = 0.09
const PIERCE_TRACER_LIFETIME: float = 0.15
const NORMAL_TRACER_WIDTH: float = 0.055
const PIERCE_TRACER_WIDTH: float = 0.095
const DEFAULT_TRACER_HEIGHT: float = 1.1
const MIN_TRACER_LENGTH: float = 0.35
const MAX_ACTIVE_TRACERS: int = 64

@export var damage: int = 1

var _upgraded: bool = false
var _shot_count: int = 0

var _tracer_mesh: BoxMesh
var _normal_material: StandardMaterial3D
var _pierce_material: StandardMaterial3D
var _pierce_core_material: StandardMaterial3D
var _tracers: Array[Dictionary] = []


func _ready() -> void:
	_ensure_visual_resources()


func _exit_tree() -> void:
	_tracers.clear()


func _process(delta: float) -> void:
	if _tracers.is_empty():
		return
	var idx: int = _tracers.size() - 1
	while idx >= 0:
		var entry: Dictionary = _tracers[idx]
		var root: Node3D = entry["node"] as Node3D
		if not is_instance_valid(root):
			_tracers.remove_at(idx)
			idx -= 1
			continue
		var age: float = float(entry["age"]) + delta
		var lifetime: float = float(entry["lifetime"])
		if age >= lifetime:
			root.queue_free()
			_tracers.remove_at(idx)
			idx -= 1
			continue
		entry["age"] = age
		var remaining: float = 1.0 - (age / lifetime)
		var width_scale: float = maxf(0.01, remaining * remaining)
		var base_width: float = float(entry["base_width"])
		var length: float = float(entry["length"])
		root.scale = Vector3(base_width * width_scale, base_width * width_scale, length)
		idx -= 1


func upgrade() -> void:
	if _upgraded:
		return
	_upgraded = true
	_shot_count = 0


func is_upgraded() -> bool:
	return _upgraded


func get_shot_count() -> int:
	return _shot_count


func shoot(origin: Vector3, direction: Vector3) -> void:
	if not is_finite(origin.x) or not is_finite(origin.z):
		return
	if not is_finite(direction.x) or not is_finite(direction.z):
		return
	var flat_dir := Vector2(direction.x, direction.z)
	if flat_dir.length_squared() <= DIR_EPSILON_SQ:
		return
	var dir := flat_dir.normalized()

	_shot_count += 1
	var is_pierce: bool = _upgraded and (_shot_count % PIERCE_INTERVAL == 0)
	var max_hits: int = PIERCE_MAX_TARGETS if is_pierce else 1

	var candidates: Array[Dictionary] = _collect_candidates(origin, dir)
	candidates.sort_custom(_compare_candidates)

	var hits_applied: int = 0
	var last_hit_forward: float = -1.0
	var hit_ids: Dictionary = {}

	for entry in candidates:
		if hits_applied >= max_hits:
			break
		var target: Node3D = entry["node"] as Node3D
		if not is_instance_valid(target) or target.is_queued_for_deletion():
			continue
		var target_id: int = target.get_instance_id()
		if hit_ids.has(target_id):
			continue
		if not target.has_method("take_hit"):
			continue
		hit_ids[target_id] = true
		hits_applied += 1
		last_hit_forward = float(entry["forward"])
		target.call("take_hit", damage)

	var beam_length: float = MAX_RANGE
	if not is_pierce and hits_applied > 0:
		beam_length = clampf(last_hit_forward, MIN_TRACER_LENGTH, MAX_RANGE)
	elif is_pierce and hits_applied >= max_hits:
		beam_length = clampf(last_hit_forward + 0.65, MIN_TRACER_LENGTH, MAX_RANGE)

	_spawn_tracer(origin, dir, beam_length, is_pierce)


func _collect_candidates(origin: Vector3, dir: Vector2) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var tree := get_tree()
	if tree == null:
		return candidates

	var seen_ids: Dictionary = {}
	var mobs: Array[Node] = tree.get_nodes_in_group("mobs")
	for node in mobs:
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if not (node is Node3D):
			continue
		if not node.has_method("take_hit"):
			continue
		var node_id: int = node.get_instance_id()
		if seen_ids.has(node_id):
			continue
		seen_ids[node_id] = true

		var mob: Node3D = node as Node3D
		var mob_pos: Vector3 = mob.global_position
		var rel := Vector2(mob_pos.x - origin.x, mob_pos.z - origin.z)
		var forward: float = rel.dot(dir)
		if forward < -BOUNDARY_EPSILON or forward > MAX_RANGE + BOUNDARY_EPSILON:
			continue
		var lateral: float = absf(dir.cross(rel))
		if lateral > MAX_LATERAL + BOUNDARY_EPSILON:
			continue

		candidates.append({
			"node": mob,
			"forward": maxf(0.0, forward),
			"lateral": lateral,
			"id": node_id,
		})
	return candidates


func _compare_candidates(a: Dictionary, b: Dictionary) -> bool:
	var fa: float = float(a["forward"])
	var fb: float = float(b["forward"])
	if fa != fb:
		return fa < fb
	var la: float = float(a["lateral"])
	var lb: float = float(b["lateral"])
	if la != lb:
		return la < lb
	return int(a["id"]) < int(b["id"])


func _ensure_visual_resources() -> void:
	if _tracer_mesh != null:
		return
	_tracer_mesh = BoxMesh.new()
	_tracer_mesh.size = Vector3.ONE

	_normal_material = _make_tracer_material(Color(0.2, 0.86, 1.0), NORMAL_COLOR, 2.8)
	_pierce_material = _make_tracer_material(Color(1.0, 0.62, 0.16), PIERCE_COLOR, 3.6)
	_pierce_core_material = _make_tracer_material(PIERCE_CORE_COLOR, PIERCE_CORE_COLOR, 4.2)


func _make_tracer_material(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = 0.25
	mat.metallic = 0.1
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = energy
	return mat


func _spawn_tracer(origin: Vector3, dir: Vector2, beam_length: float, is_pierce: bool) -> void:
	if not is_inside_tree():
		return
	_ensure_visual_resources()

	while _tracers.size() >= MAX_ACTIVE_TRACERS:
		var oldest: Dictionary = _tracers[0]
		var old_node: Node3D = oldest["node"] as Node3D
		if is_instance_valid(old_node):
			old_node.queue_free()
		_tracers.remove_at(0)

	var base_width: float = PIERCE_TRACER_WIDTH if is_pierce else NORMAL_TRACER_WIDTH
	var lifetime: float = PIERCE_TRACER_LIFETIME if is_pierce else NORMAL_TRACER_LIFETIME

	var tracer := MeshInstance3D.new()
	tracer.mesh = _tracer_mesh
	tracer.material_override = _pierce_core_material if is_pierce else _normal_material
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tracer.top_level = true

	if is_pierce:
		for side in [-1.0, 1.0]:
			var rail := MeshInstance3D.new()
			rail.mesh = _tracer_mesh
			rail.material_override = _pierce_material
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rail.position = Vector3(side * 1.15, 0.0, 0.0)
			rail.scale = Vector3(0.32, 0.36, 0.94)
			tracer.add_child(rail)

	var z_axis := Vector3(-dir.x, 0.0, -dir.y)
	var y_axis := Vector3.UP
	var x_axis := y_axis.cross(z_axis)
	var beam_basis := Basis(x_axis, y_axis, z_axis)
	var beam_y: float = origin.y if origin.y > 0.2 else DEFAULT_TRACER_HEIGHT
	var start := Vector3(origin.x, beam_y, origin.z)
	var center := start + Vector3(dir.x, 0.0, dir.y) * (beam_length * 0.5)

	add_child(tracer)
	tracer.transform = Transform3D(beam_basis, center)
	tracer.scale = Vector3(base_width, base_width, beam_length)

	_tracers.append({
		"node": tracer,
		"age": 0.0,
		"lifetime": lifetime,
		"base_width": base_width,
		"length": beam_length,
	})
