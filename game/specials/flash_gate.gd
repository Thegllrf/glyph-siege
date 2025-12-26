extends Node3D
## 「闪」门框奇遇. Lights up a 「门」 frame near an arena edge; passing through merges into 「闪」 and leaves fading glyph afterimages.

signal triggered(glyph: String)
signal expired
signal cue(id: String)

const EDGE_LIMIT := 12.5
const AUTO_EDGE := 11.2
const TRIGGER_RADIUS := 1.35
const DEFAULT_DURATION := 6.5
const FLASH_DURATION := 0.55
const TRAIL_DURATION := 2.2
const TRAIL_INTERVAL := 0.16
const TRAIL_MIN_MOVE := 0.35
const AFTERIMAGE_LIFETIME := 0.55
const MAX_AFTERIMAGES := 8
const GATE_HEIGHT := 2.45
const FLASH_HEIGHT := 2.15

const GATE_CYAN := Color(0.24, 0.91, 1.0)
const GATE_WARN := Color(1.0, 0.56, 0.16)
const FLASH_GOLD := Color(0.55, 0.97, 1.0, 0.95)
const TRAIL_COLOR := Color(0.32, 0.92, 1.0, 0.78)

static var _meshes: Dictionary = {}
static var _shadow: CylinderMesh

var active := false
var triggered_once := false
var remaining := 0.0
var duration := DEFAULT_DURATION

var _target: Node3D
var _gate_rig: Node3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _bar_fill: MeshInstance3D
var _bar_mat: StandardMaterial3D
var _bar_base_width := 2.1
var _flash_node: Node3D
var _flash_mat: StandardMaterial3D
var _flash_remaining := 0.0
var _trail_remaining := 0.0
var _trail_cooldown := 0.0
var _last_trail_pos := Vector3.ZERO
var _afterimages: Array[Dictionary] = []
var _retired := false


func deploy(target: Node3D, edge_pos := Vector3.INF, open_seconds := DEFAULT_DURATION) -> void:
	_clear_all()
	_retired = false
	_target = target
	duration = maxf(0.1, open_seconds)
	remaining = duration
	triggered_once = false
	active = true
	_flash_remaining = 0.0
	_trail_remaining = 0.0
	_trail_cooldown = 0.0
	global_position = _resolve_edge_pos(edge_pos)
	_build_gate_visuals()
	set_physics_process(true)


func retire() -> void:
	_retired = true
	active = false
	_flash_remaining = 0.0
	_trail_remaining = 0.0
	_trail_cooldown = 0.0
	set_physics_process(false)
	_clear_all()


func afterimage_count() -> int:
	var count := 0
	for item in _afterimages:
		var node := item.get("node") as Node3D
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			count += 1
	return count


func _resolve_edge_pos(edge_pos: Vector3) -> Vector3:
	if edge_pos.is_finite():
		return Vector3(
			clampf(edge_pos.x, -EDGE_LIMIT, EDGE_LIMIT),
			0.0,
			clampf(edge_pos.z, -EDGE_LIMIT, EDGE_LIMIT)
		)
	var p := Vector3.ZERO
	if is_instance_valid(_target):
		p = _target.global_position
	if absf(p.x) >= absf(p.z):
		var sx := -1.0 if p.x >= 0.0 else 1.0
		return Vector3(sx * AUTO_EDGE, 0.0, clampf(p.z * 0.45, -8.5, 8.5))
	var sz := -1.0 if p.z >= 0.0 else 1.0
	return Vector3(clampf(p.x * 0.45, -8.5, 8.5), 0.0, sz * AUTO_EDGE)


func _player_xz() -> Vector3:
	if not is_instance_valid(_target):
		return global_position
	var p := _target.global_position
	return Vector3(p.x, 0.0, p.z)


func _physics_process(delta: float) -> void:
	if _retired or get_tree().paused:
		return
	if active:
		if not is_instance_valid(_target):
			retire()
			queue_free()
			return
		var player := _player_xz()
		var dist := Vector2(player.x - global_position.x, player.z - global_position.z).length()
		if dist <= TRIGGER_RADIUS and not triggered_once:
			_trigger(player)
			return
		remaining = maxf(0.0, remaining - delta)
		_update_gate_progress()
		if remaining <= 0.0:
			active = false
			_clear_gate_visuals()
			set_physics_process(false)
			expired.emit()
			queue_free()
			return
	else:
		_update_post_trigger(delta)


func _trigger(player: Vector3) -> void:
	active = false
	triggered_once = true
	_clear_gate_visuals()
	_spawn_flash_silhouette()
	_flash_remaining = FLASH_DURATION
	_trail_remaining = TRAIL_DURATION
	_trail_cooldown = TRAIL_INTERVAL
	_last_trail_pos = player
	_spawn_afterimage(player)
	triggered.emit("闪")
	cue.emit("evolve")


func _update_post_trigger(delta: float) -> void:
	if _flash_remaining > 0.0:
		_flash_remaining = maxf(0.0, _flash_remaining - delta)
		var progress := 1.0 - (_flash_remaining / FLASH_DURATION)
		if is_instance_valid(_flash_node):
			_flash_node.scale = Vector3.ONE * lerpf(0.88, 1.30, progress)
			if _flash_mat:
				_flash_mat.albedo_color.a = FLASH_GOLD.a * pow(1.0 - progress, 1.35)
		if _flash_remaining <= 0.0:
			_clear_flash()
	if _trail_remaining > 0.0:
		_trail_remaining = maxf(0.0, _trail_remaining - delta)
		if is_instance_valid(_target):
			_trail_cooldown -= delta
			var now_pos := _player_xz()
			var move_vec := now_pos - _last_trail_pos
			var moved := move_vec.length()
			if _trail_cooldown <= 0.0 and moved >= TRAIL_MIN_MOVE:
				var back := move_vec.normalized() * minf(0.28, moved * 0.4)
				_spawn_afterimage(now_pos - back)
				_last_trail_pos = now_pos
				_trail_cooldown = TRAIL_INTERVAL
		else:
			_trail_remaining = 0.0
	_update_afterimages(delta)
	if not active and _flash_remaining <= 0.0 and _trail_remaining <= 0.0 and _afterimages.is_empty():
		set_physics_process(false)
		queue_free()


func _spawn_afterimage(world_pos: Vector3) -> void:
	while _afterimages.size() >= MAX_AFTERIMAGES:
		var oldest: Dictionary = _afterimages.pop_front()
		var old_node := oldest.get("node") as Node3D
		if is_instance_valid(old_node):
			if old_node.get_parent() == self:
				remove_child(old_node)
			old_node.queue_free()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = TRAIL_COLOR
	mat.emission_enabled = true
	mat.emission = Color(TRAIL_COLOR.r, TRAIL_COLOR.g, TRAIL_COLOR.b)
	mat.emission_energy_multiplier = 2.1
	var ghost := _build_glyph_silhouette("闪", FLASH_HEIGHT * 0.88, mat)
	ghost.top_level = true
	add_child(ghost)
	ghost.global_position = Vector3(world_pos.x, 0.0, world_pos.z)
	_afterimages.append({
		"node": ghost,
		"mat": mat,
		"age": 0.0,
		"life": AFTERIMAGE_LIFETIME,
	})


func _update_afterimages(delta: float) -> void:
	for i in range(_afterimages.size() - 1, -1, -1):
		var item: Dictionary = _afterimages[i]
		item["age"] = float(item["age"]) + delta
		var t: float = float(item["age"]) / float(item["life"])
		var node := item["node"] as Node3D
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				if node.get_parent() == self:
					remove_child(node)
				node.queue_free()
			_afterimages.remove_at(i)
			continue
		var mat := item["mat"] as StandardMaterial3D
		if mat:
			mat.albedo_color.a = TRAIL_COLOR.a * pow(1.0 - t, 1.5)
		node.scale = Vector3.ONE * lerpf(1.0, 0.72, t)
		node.global_position.y = 0.24 * t


func _build_gate_visuals() -> void:
	_gate_rig = _build_mechanical_gate()
	add_child(_gate_rig)
	_gate_rig.scale = Vector3.ONE * 0.25
	_gate_rig.create_tween().tween_property(_gate_rig, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Closing trigger ring on arena floor
	var torus := TorusMesh.new()
	torus.inner_radius = TRIGGER_RADIUS - 0.07
	torus.outer_radius = TRIGGER_RADIUS
	torus.rings = 48
	torus.ring_segments = 6
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(GATE_CYAN.r, GATE_CYAN.g, GATE_CYAN.b, 0.85)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = GATE_CYAN
	_ring_mat.emission_energy_multiplier = 2.0
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.material_override = _ring_mat
	_ring.position = Vector3.UP * 0.08
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	# Ground closing progress bar under the gate threshold
	var track := BoxMesh.new()
	track.size = Vector3(_bar_base_width + 0.12, 0.03, 0.22)
	var track_mat := StandardMaterial3D.new()
	track_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	track_mat.albedo_color = Color(0.05, 0.10, 0.18, 0.88)
	track_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var track_node := MeshInstance3D.new()
	track_node.mesh = track
	track_node.material_override = track_mat
	track_node.position = Vector3(0.0, 0.05, 1.52)
	track_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gate_rig.add_child(track_node)

	var fill := BoxMesh.new()
	fill.size = Vector3(_bar_base_width, 0.045, 0.14)
	_bar_mat = StandardMaterial3D.new()
	_bar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bar_mat.albedo_color = GATE_CYAN
	_bar_mat.emission_enabled = true
	_bar_mat.emission = GATE_CYAN
	_bar_mat.emission_energy_multiplier = 2.1
	_bar_fill = MeshInstance3D.new()
	_bar_fill.mesh = fill
	_bar_fill.material_override = _bar_mat
	_bar_fill.position = Vector3(0.0, 0.065, 1.52)
	_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gate_rig.add_child(_bar_fill)


func _update_gate_progress() -> void:
	var frac := clampf(remaining / duration, 0.0, 1.0)
	var tint := GATE_WARN.lerp(GATE_CYAN, clampf(frac * 1.4, 0.0, 1.0))
	if is_instance_valid(_bar_fill):
		_bar_fill.scale.x = maxf(0.001, frac)
		_bar_fill.position.x = -_bar_base_width * 0.5 * (1.0 - frac)
	if _bar_mat:
		_bar_mat.albedo_color = tint
		_bar_mat.emission = tint
	if is_instance_valid(_ring):
		var pulse := 1.0 + (0.045 if frac > 0.3 else 0.09) * sin((duration - remaining) * (8.0 if frac > 0.3 else 18.0))
		var ring_scale := lerpf(0.76, 1.0, frac) * pulse
		_ring.scale = Vector3(ring_scale, 1.0, ring_scale)
	if _ring_mat:
		_ring_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.45 + 0.45 * frac)
		_ring_mat.emission = tint


func _spawn_flash_silhouette() -> void:
	_clear_flash()
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.albedo_color = FLASH_GOLD
	_flash_mat.emission_enabled = true
	_flash_mat.emission = Color(FLASH_GOLD.r, FLASH_GOLD.g, FLASH_GOLD.b)
	_flash_mat.emission_energy_multiplier = 3.2
	_flash_node = _build_glyph_silhouette("闪", GATE_HEIGHT, _flash_mat)
	add_child(_flash_node)


func _clear_gate_visuals() -> void:
	for node in [_gate_rig, _ring]:
		if is_instance_valid(node):
			if node.get_parent() == self:
				remove_child(node)
			node.queue_free()
	_gate_rig = null
	_ring = null
	_ring_mat = null
	_bar_fill = null
	_bar_mat = null


func _clear_flash() -> void:
	if is_instance_valid(_flash_node):
		if _flash_node.get_parent() == self:
			remove_child(_flash_node)
		_flash_node.queue_free()
	_flash_node = null
	_flash_mat = null


func _clear_all() -> void:
	_clear_gate_visuals()
	_clear_flash()
	_afterimages.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()


# --- Procedural batched hard-surface 「门」 & 「闪」 glyphs ---

class _Hover extends Node3D:
	var altitude := 1.2
	var phase := 0.0

	func _process(delta: float) -> void:
		phase += delta * 3.4
		position.y = altitude + sin(phase) * 0.04


class _Frame extends Node3D:
	var graphite: Material
	var steel: Material
	var enamel: Material
	var rim: Material
	var emitter: Material
	var center: Material

	func path(points: Array, width: float) -> void:
		for i in range(1, points.size()):
			stroke(points[i - 1], points[i], width)

	func panel(p: Vector2, angle: float, length: float, width: float, z: float, depth: float, m: Material) -> void:
		var plate := BoxMesh.new()
		plate.size = Vector3(length, width, depth)
		plate.material = m
		var obj := MeshInstance3D.new()
		obj.mesh = plate
		obj.position = Vector3(p.x, p.y, z)
		obj.rotation.z = angle
		add_child(obj)

	func disc(p: Vector2, r: float, z: float, depth: float, m: Material) -> void:
		var cap := CylinderMesh.new()
		cap.radial_segments = 8
		cap.rings = 1
		cap.bottom_radius = r
		cap.top_radius = r * 0.91
		cap.height = depth
		cap.material = m
		var obj := MeshInstance3D.new()
		obj.mesh = cap
		obj.rotation.x = PI * 0.5
		obj.position = Vector3(p.x, p.y, z)
		add_child(obj)

	func bearing(p: Vector2, r: float, core := false) -> void:
		disc(p, r, 0.01, 0.54, graphite)
		disc(p, r * 0.96, 0.29, 0.06, steel)
		disc(p, r * 0.78, 0.33, 0.045, rim)
		disc(p, r * 0.58, 0.365, 0.04, graphite)
		disc(p, r * 0.40, 0.398, 0.036, emitter)
		if core:
			disc(p, r * 0.22, 0.425, 0.024, center)

	func stroke(a: Vector2, b: Vector2, width := 0.34, custom_enamel: Material = null, custom_rim: Material = null, custom_emitter: Material = null) -> void:
		var axis := (b - a).normalized()
		var normal := Vector2(-axis.y, axis.x)
		var angle := axis.angle()
		var mid := (a + b) * 0.5
		var length := a.distance_to(b)
		var m_enamel := custom_enamel if custom_enamel else enamel
		var m_rim := custom_rim if custom_rim else rim
		var m_emit := custom_emitter if custom_emitter else emitter
		panel(mid, angle, length, width, 0.0, 0.38, graphite)
		panel(mid, angle, maxf(0.05, length - 0.04), width * 0.95, 0.19, 0.055, steel)
		panel(mid, angle, maxf(0.05, length - 0.08), width * 0.74, 0.224, 0.035, graphite)
		panel(mid, angle, maxf(0.05, length - 0.10), width * 0.18, 0.251, 0.025, m_emit)
		var count := maxi(1, roundi(length / 0.64))
		var span := maxf(0.06, (length - 0.04) / count)
		for j in count:
			var p := a + axis * (0.02 + (j + 0.5) * span)
			panel(p + normal * width * 0.30, angle, maxf(0.04, span - 0.025), width * 0.31, 0.246, 0.085, m_enamel)
			panel(p - normal * width * 0.30, angle, maxf(0.04, span - 0.025), width * 0.29, 0.244, 0.08, m_rim)
		for tip in [a, b]:
			disc(tip, width * 0.46, 0.0, 0.44, steel)
			disc(tip, width * 0.29, 0.24, 0.052, m_enamel)


static func _armor_material(hex: String, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.from_string(hex, Color.WHITE)
	m.metallic = 0.46
	m.roughness = 0.34
	m.emission_enabled = glow
	m.emission = m.albedo_color
	return m


static func _batch(source: Node3D) -> ArrayMesh:
	var groups := {}
	for item in source.find_children("*", "MeshInstance3D", true, false):
		var part := item as MeshInstance3D
		var xform := part.transform
		var parent := part.get_parent()
		while parent and parent != source:
			if parent is Node3D:
				xform = parent.transform * xform
			parent = parent.get_parent()
		for s in part.mesh.get_surface_count():
			var metal := part.get_active_material(s) as StandardMaterial3D
			if not groups.has(metal):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				if metal:
					var skin := metal.duplicate() as StandardMaterial3D
					if skin.emission_enabled:
						skin.emission_energy_multiplier = 3.2
					st.set_material(skin)
				groups[metal] = st
			groups[metal].append_from(part.mesh, s, xform)
	var merged := ArrayMesh.new()
	for st in groups.values():
		st.commit(merged)
	return merged


static func _add_gate_strokes(rig: _Frame) -> void:
	# Simplified 「门」: top-left dot, left post, top lintel + right post with hook
	rig.stroke(Vector2(-1.14, 1.38), Vector2(-0.78, 1.00), 0.34)
	rig.stroke(Vector2(-1.26, 0.72), Vector2(-1.26, -1.38), 0.36)
	rig.path([
		Vector2(-0.38, 1.18), Vector2(1.26, 1.18),
		Vector2(1.26, -1.38), Vector2(0.84, -1.24)
	], 0.36)
	rig.bearing(Vector2(1.26, 1.18), 0.25, true)
	rig.bearing(Vector2(-1.26, 0.72), 0.22)


static func _get_glyph_mesh(text: String) -> ArrayMesh:
	if _meshes.has(text):
		return _meshes[text]
	var rig := _Frame.new()
	rig.graphite = _armor_material("111B30")
	rig.steel = _armor_material("9CB3D2")
	rig.center = _armor_material("FFFBE3", true)
	rig.enamel = _armor_material("A6F0FF")
	rig.rim = _armor_material("2B68E8")
	rig.emitter = _armor_material("3CE8FF", true)
	_add_gate_strokes(rig)
	if text == "闪":
		# Inner 「人」 merged inside 「门」
		var person_enamel := _armor_material("FFF2A6")
		var person_rim := _armor_material("FF9C2A")
		var person_emit := _armor_material("FFE66D", true)
		rig.stroke(Vector2(0.02, 0.74), Vector2(-0.22, -0.14), 0.28, person_enamel, person_rim, person_emit)
		rig.stroke(Vector2(-0.22, -0.14), Vector2(-0.74, -0.96), 0.27, person_enamel, person_rim, person_emit)
		rig.stroke(Vector2(-0.08, 0.14), Vector2(0.32, -0.44), 0.28, person_enamel, person_rim, person_emit)
		rig.stroke(Vector2(0.32, -0.44), Vector2(0.76, -0.96), 0.27, person_enamel, person_rim, person_emit)
		rig.bearing(Vector2(0.0, 0.66), 0.20, true)
	var mesh := _batch(rig)
	rig.free()
	_meshes[text] = mesh
	return mesh


static func _make_shadow() -> MeshInstance3D:
	if not _shadow:
		_shadow = CylinderMesh.new()
		_shadow.top_radius = 0.72
		_shadow.bottom_radius = 0.72
		_shadow.radial_segments = 16
		_shadow.height = 0.008
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.005, 0.01, 0.022, 0.48)
		_shadow.material = m
	var shadow := MeshInstance3D.new()
	shadow.mesh = _shadow
	shadow.name = "Skirt"
	shadow.position.y = 0.026
	shadow.scale = Vector3(1.65, 1.0, 1.0)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shadow


static func _build_mechanical_gate() -> Node3D:
	var anchor := Node3D.new()
	anchor.name = "Glyph_门"
	var mount := _Hover.new()
	mount.name = "Chassis"
	mount.altitude = GATE_HEIGHT * 0.5 + 0.16
	mount.position.y = mount.altitude
	mount.rotation.x = deg_to_rad(-27.0)
	anchor.add_child(mount)
	var body := MeshInstance3D.new()
	body.name = "Armor"
	body.mesh = _get_glyph_mesh("门")
	var bounds := body.mesh.get_aabb()
	var factor: float = GATE_HEIGHT / maxf(0.001, bounds.size.y)
	body.scale = Vector3.ONE * factor
	body.position = -bounds.get_center() * factor
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(body)
	anchor.add_child(_make_shadow())
	return anchor


static func _build_glyph_silhouette(text: String, height: float, mat: Material) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = "Silhouette_" + text
	var mount := Node3D.new()
	mount.position.y = height * 0.5 + 0.16
	mount.rotation.x = deg_to_rad(-27.0)
	anchor.add_child(mount)
	var body := MeshInstance3D.new()
	body.mesh = _get_glyph_mesh(text)
	body.material_override = mat
	var bounds := body.mesh.get_aabb()
	var factor: float = height / maxf(0.001, bounds.size.y)
	body.scale = Vector3.ONE * factor
	body.position = -bounds.get_center() * factor
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(body)
	return anchor
