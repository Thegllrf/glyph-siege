extends Node3D
## 「回 → 口」 bonus encounter. Advances on the physics clock; outer shell breaks into a retreating inner 「口」.

signal destroyed
signal escaped
signal contact
signal changed(glyph: String)
signal award(title: String)
signal cue(id: String)

const EDGE := 14.0
const MAX_AGE := 16.0
const HP := {"回": 3, "口": 2}
const HEIGHT := {"回": 1.95, "口": 1.65}
const INNER_SCALE := 0.72
const GUARD_SECONDS := 0.55
const APPROACH_SPEED := 2.65
const RETREAT_SPEED := 4.40
const CONTACT_RADIUS := 0.95
const CONTACT_COOLDOWN := 0.85
const AWARD_LABEL := "有来有回"

const SHELL_COLOR := Color(0.22, 0.98, 0.88)
const CORE_COLOR := Color(1.0, 0.72, 0.19)

static var _meshes: Dictionary = {}
static var _shadow: CylinderMesh

var alive := false
var glyph := ""
var award_title := AWARD_LABEL
var current_hp: int:
	get: return _hp
var max_hp: int:
	get: return HP.get(glyph, 0)
var guarded: bool:
	get: return alive and _clock < _protection

var _target: Node3D
var _model: Node3D
var _guard_ring: MeshInstance3D
var _hp := 0
var _age := 0.0
var _clock := 0.0
var _protection := 0.0
var _contact_cd := 0.0
var _arrival_dir := Vector3.RIGHT
var _base_scale := Vector3.ONE
var _shards: Array[Dictionary] = []


func deploy(target: Node3D, arrival_dir := Vector3.ZERO) -> void:
	_target = target
	_age = 0.0
	_clock = 0.0
	_protection = 0.0
	_contact_cd = 0.0
	global_position = _bounded(global_position)
	_arrival_dir = _resolve_arrival_dir(arrival_dir)
	alive = true
	set_physics_process(true)
	if not is_in_group(&"mobs"):
		add_to_group(&"mobs")
	_enter_form("回")


func take_hit(amount: int) -> void:
	if not alive or amount <= 0 or guarded:
		return
	_hp = maxi(0, _hp - amount)
	if _hp > 0:
		if is_instance_valid(_model):
			_model.scale = _base_scale * 1.12
			_model.create_tween().tween_property(_model, "scale", _base_scale, 0.1)
		return
	if glyph == "回":
		var anchor_pos := global_position
		anchor_pos.y = 0.0
		global_position = anchor_pos
		_enter_form("口")
		_spawn_shell_burst()
		cue.emit("shell")
		changed.emit("口")
	else:
		_finish(true)


func retire() -> void:
	alive = false
	set_physics_process(false)
	if is_in_group(&"mobs"):
		remove_from_group(&"mobs")
	_clear_form()


func _enter_form(text: String) -> void:
	_clear_form()
	glyph = text
	_hp = HP[text]
	_clock = 0.0
	_protection = GUARD_SECONDS if text == "口" else 0.0
	_base_scale = Vector3.ONE * (INNER_SCALE if text == "口" else 1.0)
	_model = _build_glyph_rig(text)
	add_child(_model)
	_model.scale = _base_scale * 0.25
	_model.create_tween().tween_property(_model, "scale", _base_scale, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if text == "口":
		_guard_ring = _make_ring(0.92, CORE_COLOR)
		_guard_ring.position = Vector3.UP * 0.09
		add_child(_guard_ring)


func _clear_form() -> void:
	_shards.clear()
	_guard_ring = null
	_model = null
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _finish(killed: bool) -> void:
	retire()
	if killed:
		award.emit(award_title)
		destroyed.emit()
	else:
		escaped.emit()
	queue_free()


func _resolve_arrival_dir(raw: Vector3) -> Vector3:
	var flat := Vector3(raw.x, 0.0, raw.z)
	if not flat.is_zero_approx():
		return flat.normalized()
	if is_instance_valid(_target):
		var toward_target := _target.global_position - global_position
		toward_target.y = 0.0
		if not toward_target.is_zero_approx():
			return toward_target.normalized()
	var toward_center := Vector3(-global_position.x, 0.0, -global_position.z)
	if not toward_center.is_zero_approx():
		return toward_center.normalized()
	return Vector3.RIGHT


func _bounded(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -EDGE, EDGE), 0.0, clampf(p.z, -EDGE, EDGE))


func _physics_process(delta: float) -> void:
	if not alive or get_tree().paused:
		return
	_age += delta
	_clock += delta
	if _contact_cd > 0.0:
		_contact_cd = maxf(0.0, _contact_cd - delta)
	_update_shards(delta)
	if _age >= MAX_AGE or not is_instance_valid(_target):
		_finish(false)
		return
	if is_instance_valid(_guard_ring):
		if guarded:
			var ratio := clampf(1.0 - _clock / GUARD_SECONDS, 0.0, 1.0)
			_guard_ring.scale = Vector3.ONE * (0.95 + 0.16 * sin(_clock * 22.0))
			var mat := _guard_ring.material_override as StandardMaterial3D
			if mat:
				mat.albedo_color.a = 0.35 + 0.55 * ratio
		else:
			remove_child(_guard_ring)
			_guard_ring.queue_free()
			_guard_ring = null
	var move_dir := _arrival_dir if glyph == "回" else -_arrival_dir
	var speed := APPROACH_SPEED if glyph == "回" else RETREAT_SPEED
	var next := global_position + move_dir * speed * delta
	next.y = 0.0
	if next != _bounded(next):
		global_position = _bounded(next)
		_finish(false)
		return
	global_position = next
	if is_instance_valid(_model):
		var sway_freq := 5.0 if glyph == "回" else 12.0
		var sway_amp := 0.05 if glyph == "回" else 0.14
		_model.rotation.z = sway_amp * sin(_clock * sway_freq)
	if glyph == "回" and _contact_cd <= 0.0:
		var player := _target.global_position
		player.y = 0.0
		if global_position.distance_to(player) <= CONTACT_RADIUS:
			_contact_cd = CONTACT_COOLDOWN
			contact.emit()


func _spawn_shell_burst() -> void:
	var origin := global_position + Vector3.UP * 0.95
	var ring := _make_ring(0.95, SHELL_COLOR)
	ring.top_level = true
	ring.position = global_position + Vector3.UP * 0.09
	add_child(ring)
	_shards.append({
		"node": ring,
		"mat": ring.material_override,
		"velocity": Vector3.ZERO,
		"spin": Vector3.ZERO,
		"age": 0.0,
		"life": 0.30,
		"ring": true,
	})
	var dirs := [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	for i in dirs.size():
		var dir: Vector3 = dirs[i]
		var bar := BoxMesh.new()
		bar.size = Vector3(0.72, 0.22, 0.24) if i >= 2 else Vector3(0.24, 0.22, 0.72)
		var mat := _fx_material(SHELL_COLOR)
		var piece := MeshInstance3D.new()
		piece.mesh = bar
		piece.material_override = mat
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.top_level = true
		add_child(piece)
		piece.global_position = origin + dir * 0.45
		_shards.append({
			"node": piece,
			"mat": mat,
			"velocity": dir * 5.2 + Vector3.UP * 1.4,
			"spin": Vector3(dir.z * 7.0, 4.0, -dir.x * 7.0),
			"age": 0.0,
			"life": 0.34,
			"ring": false,
		})


func _update_shards(delta: float) -> void:
	for i in range(_shards.size() - 1, -1, -1):
		var item: Dictionary = _shards[i]
		item["age"] = float(item["age"]) + delta
		var t: float = float(item["age"]) / float(item["life"])
		var node := item["node"] as MeshInstance3D
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				if node.get_parent() == self:
					remove_child(node)
				node.queue_free()
			_shards.remove_at(i)
			continue
		var mat := item["mat"] as StandardMaterial3D
		if mat:
			mat.albedo_color.a = 1.0 - t
		if bool(item["ring"]):
			var s := 1.0 + 1.45 * t
			node.scale = Vector3(s, 1.0 - 0.9 * t, s)
		else:
			var vel: Vector3 = item["velocity"]
			vel.y -= 5.2 * delta
			item["velocity"] = vel
			node.global_position += vel * delta
			node.rotation += (item["spin"] as Vector3) * delta
			node.scale = Vector3.ONE * maxf(0.05, 1.0 - t * 0.85)


func _fx_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.7
	return mat


func _make_ring(radius: float, color: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.055
	mesh.outer_radius = radius
	mesh.rings = 36
	mesh.ring_segments = 5
	var fx := MeshInstance3D.new()
	fx.mesh = mesh
	fx.material_override = _fx_material(color)
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fx


# --- Procedural batched hard-surface glyphs (matching res://glyph/factory.gd) ---

class _Hover extends Node3D:
	var altitude := 1.0
	var phase := 0.0

	func _process(delta: float) -> void:
		phase += delta * 3.9
		position.y = altitude + sin(phase) * 0.044
		rotation.z = cos(phase * 0.5) * 0.022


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


static func _get_glyph_mesh(text: String) -> ArrayMesh:
	if _meshes.has(text):
		return _meshes[text]
	var rig := _Frame.new()
	rig.graphite = _armor_material("111B30")
	rig.steel = _armor_material("9CB3D2")
	rig.center = _armor_material("FFFBE3", true)
	if text == "回":
		rig.enamel = _armor_material("8CF7E8")
		rig.rim = _armor_material("1B8EA6")
		rig.emitter = _armor_material("38FFE0", true)
		var inner_enamel := _armor_material("FFE58A")
		var inner_rim := _armor_material("E07A18")
		var inner_emit := _armor_material("FFB830", true)
		# Outer frame of 回
		var outer := [
			Vector2(-1.38, 1.32), Vector2(1.38, 1.32),
			Vector2(1.38, -1.32), Vector2(-1.38, -1.32), Vector2(-1.38, 1.32)
		]
		rig.path(outer, 0.34)
		for side in [-1, 1]:
			rig.panel(Vector2(side * 1.56, 0.0), 0.0, 0.24, 1.48, 0.02, 0.44, rig.graphite)
			rig.panel(Vector2(side * 1.58, 0.0), 0.0, 0.16, 1.12, 0.25, 0.07, rig.enamel)
			for y in [-1.32, 1.32]:
				rig.bearing(Vector2(side * 1.38, y), 0.24, side == 1 and y > 0.0)
		# Inner nested 口 visible inside 回
		var inner := [
			Vector2(-0.60, 0.56), Vector2(0.60, 0.56),
			Vector2(0.60, -0.56), Vector2(-0.60, -0.56), Vector2(-0.60, 0.56)
		]
		for i in range(1, inner.size()):
			rig.stroke(inner[i - 1], inner[i], 0.24, inner_enamel, inner_rim, inner_emit)
	else:
		# Retreating inner 口
		rig.enamel = _armor_material("FFE58A")
		rig.rim = _armor_material("E07A18")
		rig.emitter = _armor_material("FFB830", true)
		var box := [
			Vector2(-0.96, 0.90), Vector2(0.96, 0.90),
			Vector2(0.96, -0.90), Vector2(-0.96, -0.90), Vector2(-0.96, 0.90)
		]
		rig.path(box, 0.36)
		for x in [-0.96, 0.96]:
			for y in [-0.90, 0.90]:
				rig.bearing(Vector2(x, y), 0.23, x > 0.0 and y > 0.0)
	var mesh := _batch(rig)
	rig.free()
	_meshes[text] = mesh
	return mesh


static func _make_shadow(radius_scale: float) -> MeshInstance3D:
	if not _shadow:
		_shadow = CylinderMesh.new()
		_shadow.top_radius = 0.52
		_shadow.bottom_radius = 0.52
		_shadow.radial_segments = 16
		_shadow.height = 0.008
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.005, 0.01, 0.022, 0.50)
		_shadow.material = m
	var shadow := MeshInstance3D.new()
	shadow.mesh = _shadow
	shadow.name = "Skirt"
	shadow.position.y = 0.026
	shadow.scale = Vector3(radius_scale, 1.0, radius_scale)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shadow


static func _build_glyph_rig(text: String) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = "Glyph_" + text
	var mount := _Hover.new()
	mount.name = "Chassis"
	mount.altitude = HEIGHT[text] * 0.5 + 0.18
	mount.phase = randf_range(0.0, TAU)
	mount.position.y = mount.altitude
	mount.rotation.x = deg_to_rad(-27.0)
	anchor.add_child(mount)
	var body := MeshInstance3D.new()
	body.name = "Armor"
	body.mesh = _get_glyph_mesh(text)
	var bounds := body.mesh.get_aabb()
	var factor: float = HEIGHT[text] / maxf(0.001, bounds.size.y)
	body.scale = Vector3.ONE * factor
	body.position = -bounds.get_center() * factor
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(body)
	anchor.add_child(_make_shadow(1.55 if text == "回" else 1.05))
	return anchor
