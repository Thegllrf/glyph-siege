extends RefCounted

# The source GLBs retain individual mechanical parts for editing. Battle units
# share one mesh per glyph with one surface per material, not one per part.
const SOURCES := {
	"弓": preload("res://glyph/models/bow.glb"),
	"引": preload("res://glyph/models/draw.glb"),
	"口": preload("res://glyph/models/maw.glb"),
}
const HEIGHT := {"弓": 2.00, "引": 2.00, "口": 1.25, "刀": 1.47, "光": 2.00, "火": 2.00, "甲": 1.75}
const PLAYERS := ["弓", "引", "光", "火"]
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
		elif text in ["光", "火", "甲"]:
			source = _mechanical(text)
		else:
			source = SOURCES[text].instantiate() as Node3D
		_meshes[text] = _batch(source)
		source.free()
	var player := text in PLAYERS
	var anchor := Node3D.new()
	anchor.name = "Glyph_" + text
	var mount := Hover.new()
	mount.name = "Chassis"
	mount.altitude = 1.25 if player else (1.06 if text == "甲" else 0.80)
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
		var shadow := _make_shadow()
		if text == "甲":
			shadow.scale = Vector3(1.52, 1.0, 1.52)
		anchor.add_child(shadow)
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

# Draw in the XY face plane. Each stroke has a rigid spine, two segmented
# armor strips, a recessed energy rail and exposed hinge bearings.
class Frame extends Node3D:
	var graphite: Material
	var steel: Material
	var enamel: Material
	var rim: Material
	var emitter: Material
	var center: Material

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
		disc(p, r, 0.01, 0.56, graphite)
		disc(p, r * 0.99, 0.307, 0.065, steel)
		disc(p, r * 0.81, 0.35, 0.045, rim)
		disc(p, r * 0.61, 0.385, 0.04, graphite)
		disc(p, r * 0.42, 0.419, 0.038, emitter)
		if core:
			disc(p, r * 0.22, 0.45, 0.024, center)

	func stroke(a: Vector2, b: Vector2, width := 0.39) -> void:
		var axis := (b - a).normalized()
		var normal := Vector2(-axis.y, axis.x)
		var angle := axis.angle()
		var mid := (a + b) * 0.5
		var length := a.distance_to(b)
		panel(mid, angle, length, width, 0.0, 0.38, graphite)
		panel(mid, angle, length - 0.04, width * 0.96, 0.19, 0.055, steel)
		panel(mid, angle, length - 0.08, width * 0.75, 0.224, 0.035, graphite)
		panel(mid, angle, length - 0.10, width * 0.17, 0.251, 0.025, emitter)
		var count := maxi(1, roundi(length / 0.64))
		var span := (length - 0.04) / count
		for j in count:
			var p := a + axis * (0.02 + (j + 0.5) * span)
			panel(p + normal * width * 0.31, angle, span - 0.025, width * 0.32, 0.246, 0.085, enamel)
			panel(p - normal * width * 0.31, angle, span - 0.025, width * 0.30, 0.244, 0.08, rim)
			if span > 0.42:
				for k in [-1, 1]:
					var bolt: Vector2 = p + normal * width * 0.31 + axis * (k * 0.066)
					panel(bolt, angle - 0.42, 0.035, 0.092, 0.295, 0.015, graphite)
		for tip in [a, b]:
			disc(tip, width * 0.48, 0.0, 0.46, steel)
			disc(tip, width * 0.31, 0.247, 0.056, enamel)

static func _mechanical(text: String) -> Node3D:
	var rig := Frame.new()
	rig.graphite = _material("111B30")
	rig.steel = _material("9CB3D2")
	rig.center = _material("FFFBE3", true)
	match text:
		"光":
			rig.enamel = _material("94ECFF")
			rig.rim = _material("7550EB")
			rig.emitter = _material("22D7FF", true)
			rig.stroke(Vector2(0, 1.43), Vector2(0, 0.15))
			for side in [-1, 1]:
				rig.stroke(Vector2(side * 1.02, 1.18), Vector2(side * 0.62, 0.61), 0.34)
			rig.stroke(Vector2(-1.29, 0.15), Vector2(1.29, 0.15))
			rig.stroke(Vector2(-0.46, 0.15), Vector2(-0.63, -0.80))
			rig.stroke(Vector2(-0.63, -0.80), Vector2(-1.28, -1.37))
			rig.stroke(Vector2(0.40, 0.15), Vector2(0.40, -1.26))
			rig.stroke(Vector2(0.40, -1.26), Vector2(1.28, -1.26))
			rig.stroke(Vector2(1.28, -1.26), Vector2(1.32, -0.79), 0.32)
			rig.bearing(Vector2(0, 0.15), 0.37, true)
			rig.bearing(Vector2(-0.63, -0.80), 0.22)
			rig.bearing(Vector2(0.40, -1.26), 0.22)
		"火":
			rig.enamel = _material("FFCF59")
			rig.rim = _material("F53D22")
			rig.emitter = _material("FF650A", true)
			rig.stroke(Vector2(-0.76, 0.87), Vector2(-1.13, 0.11), 0.42)
			rig.stroke(Vector2(1.11, 0.98), Vector2(0.62, 0.30), 0.42)
			rig.stroke(Vector2(0.03, 1.47), Vector2(-0.05, -0.03), 0.50)
			for side in [-1, 1]:
				var knee := Vector2(side * 0.48, -0.79)
				rig.stroke(Vector2(-0.05, -0.03), knee, 0.47)
				rig.stroke(knee, Vector2(side * 1.30, -1.40), 0.42)
				rig.bearing(knee, 0.26)
			rig.bearing(Vector2(-0.05, -0.03), 0.44, true)
			rig.bearing(Vector2(0.03, 1.42), 0.245)
		"甲":
			rig.enamel = _material("AC4AE3")
			rig.rim = _material("EE2362")
			rig.emitter = _material("FF1681", true)
			for y in [1.34, 0.40, -0.54]:
				rig.stroke(Vector2(-1.16, y), Vector2(1.16, y), 0.38)
			rig.stroke(Vector2(0, 1.34), Vector2(0, -1.45), 0.415)
			for side in [-1, 1]:
				var x: float = side * 1.16
				rig.stroke(Vector2(x, 1.34), Vector2(x, -0.54), 0.46)
				rig.panel(Vector2(x + side * 0.25, 0.42), 0.0, 0.30, 1.58, 0.02, 0.49, rig.graphite)
				for i in [-1, 0, 1]:
					var p := Vector2(x + side * 0.25, 0.42 + i * 0.49)
					rig.panel(p, 0.15 * side, 0.29, 0.42, 0.26, 0.085, rig.enamel)
					rig.panel(p, 0.15 * side, 0.15, 0.06, 0.309, 0.02, rig.emitter)
				for y in [1.34, -0.54]:
					rig.bearing(Vector2(x, y), 0.285)
			rig.bearing(Vector2(0, 0.40), 0.37, true)
	return rig

static func _segment(host: Node3D, mid: Vector2, direction: Vector2, material: Material, width: float, depth: float, z: float) -> void:
	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(direction.length() + 0.10, width, depth)
	box.material = material
	beam.mesh = box
	beam.rotation.z = direction.angle()
	beam.position = Vector3(mid.x, mid.y, z)
	host.add_child(beam)
