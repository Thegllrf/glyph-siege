extends RefCounted

# The source GLBs retain individual mechanical parts for editing. Battle units
# share one mesh per glyph with one surface per material, not one per part.
const SOURCES := {
	"弓": preload("res://glyph/models/bow.glb"),
	"引": preload("res://glyph/models/draw.glb"),
	"口": preload("res://glyph/models/maw.glb"),
}
const HEIGHT := {"弓": 2.00, "引": 2.00, "口": 1.25, "刀": 1.47}
static var _meshes: Dictionary = {}
static var _shadow: CylinderMesh

static func make(text: String) -> Node3D:
	if not HEIGHT.has(text):
		push_warning("Unrecognized glyph %s, using 口" % text)
		text = "口"
	if not _meshes.has(text):
		var source: Node3D
		if text == "刀":
			source = _blade()
		else:
			source = SOURCES[text].instantiate() as Node3D
		_meshes[text] = _batch(source)
		source.free()
	var player := text == "弓" or text == "引"
	var anchor := Node3D.new()
	anchor.name = "Glyph_" + text
	var mount := Hover.new()
	mount.name = "Chassis"
	mount.altitude = 1.25 if player else 0.80
	mount.phase = 0.0 if player else randf_range(0.0, TAU)
	mount.position.y = mount.altitude
	mount.rotation.x = deg_to_rad(-27.0)
	anchor.add_child(mount)
	var body := MeshInstance3D.new()
	body.name = "Armor"
	body.mesh = _meshes[text]
	var bounds := body.mesh.get_aabb()
	var factor: float = HEIGHT[text] / bounds.size.y
	body.scale = Vector3.ONE * factor
	body.position = -bounds.get_center() * factor
	if not player:
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(_make_shadow())
	mount.add_child(body)
	return anchor

class Hover extends Node3D:
	var altitude: float
	var phase: float
	func _process(delta: float) -> void:
		phase += delta * 3.9
		position.y = altitude + sin(phase) * 0.046
		rotation.z = cos(phase * 0.5) * 0.025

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
						skin.emission_energy_multiplier = 3.45
					st.set_material(skin)
				groups[metal] = st
			groups[metal].append_from(part.mesh, s, xform)
	var merged := ArrayMesh.new()
	for st in groups.values():
		st.commit(merged)
	return merged

static func _make_shadow() -> MeshInstance3D:
	if not _shadow:
		_shadow = CylinderMesh.new()
		_shadow.top_radius = 0.48
		_shadow.bottom_radius = 0.48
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
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shadow

static func _blade() -> Node3D:
	var root := Node3D.new()
	var dark := _material("273144")
	var trim := _material("F05729")
	var edge := _material("FFBB48", true)
	# 横折钩 and 撇. The diagonal's foot extends left of the horizontal bar.
	var points := [
		Vector2(-0.97, 1.02), Vector2(0.99, 1.02),
		Vector2(0.79, -1.06), Vector2(0.29, -0.85),
		Vector2(-0.10, 0.93), Vector2(-0.36, -0.16), Vector2(-1.16, -1.06)
	]
	for i in [0, 1, 2, 4, 5]:
		var difference: Vector2 = points[i+1] - points[i]
		var mid: Vector2 = (points[i+1] + points[i]) * 0.5
		_segment(root, mid, difference, dark, 0.45, 0.45, 0.0)
		_segment(root, mid, difference, trim, 0.32, 0.11, 0.24)
		_segment(root, mid, difference, edge, 0.078, 0.04, 0.315)
	for i in [1, 2, 4, 5]:
		_segment(root, points[i], Vector2(0.285, 0), dark, 0.41, 0.20, 0.32)
		_segment(root, points[i], Vector2(0.05, 0), edge, 0.14, 0.045, 0.43)
	return root

static func _material(color: String, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.from_string(color, Color.WHITE)
	m.metallic = 0.46
	m.roughness = 0.34
	m.emission_enabled = glow
	m.emission = m.albedo_color
	return m

static func _segment(host: Node3D, mid: Vector2, direction: Vector2, material: Material, width: float, depth: float, z: float) -> void:
	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(direction.length() + 0.10, width, depth)
	box.material = material
	beam.mesh = box
	beam.rotation.z = direction.angle()
	beam.position = Vector3(mid.x, mid.y, z)
	host.add_child(beam)
