extends Node3D
## Element seals are visual-only. The round owns the inventory and currency.

signal collected(index: int, amount: int)

const Cast := preload("res://core/forge/casting.gd")
const GLYPHS := ["金", "木", "水", "火", "土", "钱"] # The last one is money and shows the hole of a coin.
const TINTS := ["ffd34f", "44ef87", "3bbcff", "ff5835", "d18e60", "fff1c9"]
const MAGNET_RADIUS := 4.0
var magnet := MAGNET_RADIUS
const AUTO_PULL := 6.0
const RISE := 0.23
const HOVER := 0.71

# XY strokes are cast as solid bevelled strips, with no system font dependency.
const PATHS := [
	[[-31, 12, 0, 31, 31, 12], [-19, 9, 19, 9], [-25, -5, 25, -5],
	 [0, 9, 0, -28], [-19, -13, -13, -20], [19, -13, 13, -20], [-30, -28, 30, -28]],
	[[-29, 13, 29, 13], [0, 31, 0, -31], [0, 13, -13, -8, -30, -23],
	 [0, 13, 13, -8, 30, -23]],
	[[0, 31, 0, -31, -9, -27], [-29, 11, -11, 11, -16, -8, -31, -24],
	 [0, 15, 13, -7, 31, -23], [28, 18, 10, 2]],
	[[-20, 18, -26, 3], [26, 19, 15, 5], [1, 31, 0, 0, -9, -16, -30, -30],
	 [0, 3, 9, -16, 30, -30]],
	[[0, 30, 0, -26], [-24, 10, 24, 10], [-31, -26, 31, -26]],
	[[-15, 15, 15, 15, 15, -15, -15, -15, -15, 15]],
]

class Seal extends MeshInstance3D:
	var element: int
	var amount: int
	var age := 0.0
	var phase: float
	var base: Vector3
	var start: Vector3
	var travel := -1.0
	var duration: float
	var tail: MeshInstance3D
	var shadow: MeshInstance3D

static var _seals: Array[ArrayMesh] = []
static var _tails: Array[CylinderMesh] = []
static var _shadows: Array[ImmediateMesh] = []
var _pilot: Node3D
var _active: Array[Seal] = []
var _serial := 0
var _generation := 0


func setup(pilot: Node3D) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if _pilot != pilot:
		clear()
		_pilot = pilot
	if _seals.is_empty():
		for index in GLYPHS.size():
			_seals.append(_build_seal(index))
			_tails.append(_build_tail(index))
			_shadows.append(_build_shadow(index))


func _has_target() -> bool:
	return is_instance_valid(_pilot) and _pilot.is_inside_tree() and not _pilot.is_queued_for_deletion()


func drop(at: Vector3, index: int, amount: int) -> void:
	if index < 0 or index >= GLYPHS.size() or amount < 1 or not at.is_finite():
		return
	if not is_inside_tree() or is_queued_for_deletion() or not _has_target():
		return
	var token := Seal.new()
	token.name = "Seal_%s_%d" % [GLYPHS[index], _serial]
	token.element = index
	token.amount = amount
	token.phase = float(_serial % 13) * 2.4
	_serial += 1
	token.base = at
	token.mesh = _seals[index]
	token.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(token)
	token.tail = MeshInstance3D.new()
	token.tail.name = "Wake"
	token.tail.mesh = _tails[index]
	token.tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	token.tail.top_level = true
	token.tail.hide()
	token.add_child(token.tail)
	token.shadow = MeshInstance3D.new()
	token.shadow.name = "Footprint"
	token.shadow.mesh = _shadows[index]
	token.shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	token.shadow.top_level = true
	token.add_child(token.shadow)
	token.shadow.global_position = at + Vector3.UP * 0.047
	_active.append(token)
	_pose(token, _tilt())


func clear() -> void:
	_generation += 1
	for token in _active:
		token.hide()
		token.queue_free()
	_active.clear()


func _tilt() -> float:
	var camera := get_viewport().get_camera_3d()
	return camera.global_rotation.x if camera else -0.42


func _physics_process(delta: float) -> void:
	if _active.is_empty() or get_tree().paused or is_queued_for_deletion():
		return
	if not _has_target():
		clear()
		return
	var pilot := _pilot.global_position
	var target := pilot + Vector3.UP * 1.17
	var tilt := _tilt()
	var generation := _generation
	for i in range(_active.size() - 1, -1, -1):
		var token := _active[i]
		token.age += delta
		if token.travel < 0.0:
			_pose(token, tilt)
			var offset := token.base - pilot
			offset.y = 0.0
			if token.age < RISE or (token.age < AUTO_PULL and offset.length_squared() > magnet * magnet):
				continue
			token.start = token.global_position
			token.duration = clampf(0.22 + 0.031 * offset.length(), 0.22, 0.85)
			token.travel = 0.0
			token.shadow.hide()
			continue
		token.travel += delta
		if token.travel >= token.duration:
			# Detach from simulation before notifying listeners. A callback can
			# trigger a pause, clear the field or add new drops.
			_active.remove_at(i)
			token.hide()
			token.queue_free()
			collected.emit(token.element, token.amount)
			if _generation != generation or get_tree().paused or is_queued_for_deletion() or not _has_target():
				return
			continue
		_fly(token, target, tilt)


func _pose(token: Seal, tilt: float) -> void:
	var rise := smoothstep(0.0, RISE, token.age)
	var bob := sin(3.65 * token.age + token.phase)
	token.global_position = token.base + Vector3.UP * (0.16 + (HOVER - 0.16) * rise + 0.076 * bob)
	token.rotation = Vector3(tilt, 0.134 * bob, 0.043 * sin(2.27 * token.age + token.phase))
	token.scale = Vector3.ONE * (0.38 + 0.62 * rise + 0.16 * sin(PI * rise))


func _fly(token: Seal, target: Vector3, tilt: float) -> void:
	var t := token.travel / token.duration
	var arc := sin(PI * t)
	var before := token.global_position
	# Re-sample the live target so even a moving pilot catches the seal.
	token.global_position = token.start.lerp(target, t * t)
	token.global_position += Vector3(0.18 * sin(token.phase), 0.36, 0.0) * arc
	token.rotation = Vector3(tilt, 0.16 * arc, -0.18 * arc)
	token.scale = Vector3.ONE * (1.0 - 0.85 * smoothstep(0.40, 1.0, t))
	var motion := token.global_position - before
	token.tail.visible = motion.length_squared() > 0.000001
	if token.tail.visible:
		var axis := motion.normalized()
		var length := clampf(token.start.distance_to(target) * 0.23, 0.15, 1.19) * arc
		var basis := Basis(Quaternion(Vector3.UP, axis)).scaled_local(Vector3(arc, length, arc))
		token.tail.global_transform = Transform3D(basis, token.global_position - axis * length * 0.5)


static func _metal(color: Color, emission := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.65
	mat.roughness = 0.35
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	return mat


static func _build_seal(index: int) -> ArrayMesh:
	var cast := Cast.new()
	var tint := Color(TINTS[index])
	var mats := [_metal(Color("141d29")), _metal(Color("c59559")), _metal(tint, 1.26)]
	var front := Basis(Vector3.RIGHT, PI * 0.5)
	cast.frame = Transform3D(front, Vector3.ZERO)
	cast.plate(0, Vector3.ZERO, Vector3(1.02, 0.16, 1.04), 0.19, 0.041)
	cast.plate(1, Vector3.UP * 0.064, Vector3(0.96, 0.094, 0.977), 0.17, 0.029)
	cast.plate(0, Vector3.UP * 0.115, Vector3(0.828, 0.064, 0.87), 0.133, 0.023)
	for side in [-1, 1]:
		cast.plate(2, Vector3(0.451 * side, 0.124, 0), Vector3(0.045, 0.05, 0.43), 0.012, 0.005)
		cast.plate(1, Vector3(0, 0.138, 0.455 * side), Vector3(0.278, 0.048, 0.089), 0.023, 0.009)
		for bolt in [-1, 1]:
			cast.plate(0, Vector3(0.365 * side, 0.112, bolt * 0.37), Vector3(0.062, 0.03, 0.062), 0.018, 0.005)
	for path in PATHS[index]:
		for i in range(2, path.size(), 2):
			var a := Vector2(path[i-2], path[i-1]) * 0.01
			var b := Vector2(path[i], path[i+1]) * 0.01
			var p := (a + b) * 0.5
			var axis := Basis(Vector3.BACK, (b - a).angle()) * front
			cast.frame = Transform3D(axis, Vector3(p.x, p.y, 0.175))
			var width := 0.059 if index == 0 else 0.073
			cast.plate(2, Vector3.ZERO, Vector3(a.distance_to(b) + 0.046, 0.078, width), 0.013, 0.007)
	var result := ArrayMesh.new()
	for key in cast.tools:
		var tool: SurfaceTool = cast.tools[key]
		tool.set_material(mats[key])
		tool.commit(result)
	return result


static func _build_tail(index: int) -> CylinderMesh:
	var trail := CylinderMesh.new()
	trail.radial_segments = 6
	trail.rings = 1
	trail.height = 1.0
	trail.top_radius = 0.063
	trail.bottom_radius = 0.001
	var hue := Color(TINTS[index])
	hue.a = 0.57
	var mat := _metal(hue, 1.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	trail.material = mat
	return trail


static func _build_shadow(index: int) -> ImmediateMesh:
	# A soft contact mark, so the low camera still conveys pickup depth.
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hue := Color(TINTS[index])
	var dark := Color("03111d")
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for i in 24:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i+1) / 24.0)
		mesh.surface_set_color(Color(dark, 0.79))
		mesh.surface_add_vertex(Vector3.ZERO)
		mesh.surface_set_color(Color(dark, 0.19))
		mesh.surface_add_vertex(a * 0.426)
		mesh.surface_add_vertex(b * 0.426)
		if i % 6 >= 3:
			continue
		mesh.surface_set_color(Color(hue, 0.72))
		for p in [a*.43, b*.43, a*.47, a*.47, b*.43, b*.47]:
			mesh.surface_add_vertex(p)
	mesh.surface_end()
	return mesh
