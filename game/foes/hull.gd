extends RefCounted
## The shared meshes of 弩 and 冲. Each one is a single surface: the vertex colour is the
## metal, alpha 0 marks a glowing part. Strokes are drawn in the XY plane and face +Z,
## the machines below them lie in XZ and drive towards +Z.

const Cast := preload("res://core/forge/casting.gd")
const INK := 0
const GUN := 1
const STEEL := 2
const PALE := 3
const RED := 4
const DEEP := 5
const HOT := 6
const CORE := 7
const COLORS := ["10141d", "39424f", "8d99a6", "d9dcd6", "d3231d", "7d1417", "ff6a1e", "ffb25e"]
const GLOW := [HOT, CORE]
const GUARD_RADIUS := 1.5
const GUARD_ARC := 1.05  # Half of it, 60 degrees.

static var _meshes := {}
static var _skins := {}


static func mesh(id: StringName) -> Mesh:
	if not _meshes.has(id):
		match id:
			&"crossbow_glyph": _meshes[id] = _crossbow_glyph()
			&"crossbow": _meshes[id] = _crossbow()
			&"bolt": _meshes[id] = _bolt()
			&"ram_glyph": _meshes[id] = _ram_glyph()
			&"ram": _meshes[id] = _ram()
			&"guard": _meshes[id] = _guard()
			&"line":
				var strip := PlaneMesh.new()
				strip.size = Vector2.ONE
				_meshes[id] = strip
	return _meshes[id]


static func skin(id: StringName) -> ShaderMaterial:
	if not _skins.has(id):
		var made := ShaderMaterial.new()
		made.shader = load("res://foes/%s.gdshader" % ("hull" if id == &"hurt" else String(id)))
		if id == &"hurt":
			made.set_shader_parameter("flash", 1.0)
		_skins[id] = made
	return _skins[id]


static func piece(id: StringName, material: StringName, host: Node3D) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh(id)
	view.material_override = skin(material)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(view)
	return view


static func _finish(cast: Cast) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for key: int in cast.tools:
		var made: Array = cast.tools[key].commit_to_arrays()
		points.append_array(made[Mesh.ARRAY_VERTEX])
		normals.append_array(made[Mesh.ARRAY_NORMAL])
		var tint := PackedColorArray()
		tint.resize(made[Mesh.ARRAY_VERTEX].size())
		tint.fill(Color(Color(COLORS[key]), 0.0 if key in GLOW else 1.0))
		colors.append_array(tint)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


## A solid along a polyline with a bevelled front. One half width per point.
## `cut` slants the two ends, so that a stroke looks like a blade and not like a plank.
static func _ribbon(cast: Cast, key: int, line: Array, halves: Array, front: float, depth: float, bevel := 0.03, cut := 0.0) -> void:
	var last := line.size() - 1
	var left: Array[Vector2] = []
	var right: Array[Vector2] = []
	var inner_left: Array[Vector2] = []
	var inner_right: Array[Vector2] = []
	for i in last + 1:
		var before: Vector2 = (line[maxi(i, 1)] - line[maxi(i, 1) - 1]).normalized()
		var after: Vector2 = (line[mini(i, last - 1) + 1] - line[mini(i, last - 1)]).normalized()
		var side := -(before + after).normalized().orthogonal()
		side /= -side.dot(before.orthogonal())
		var half: float = halves[i]
		var inner := maxf(0.0, half - bevel)
		var slant := after * half * cut if i == 0 else (-before * half * cut if i == last else Vector2.ZERO)
		var pull := after * minf(bevel, half) if i == 0 else (-before * minf(bevel, half) if i == last else Vector2.ZERO)
		var p: Vector2 = line[i]
		left.append(p + side * half + (slant if i == 0 else Vector2.ZERO))
		right.append(p - side * half + (slant if i == last else Vector2.ZERO))
		inner_left.append(p + side * inner + pull + (slant if i == 0 else Vector2.ZERO))
		inner_right.append(p - side * inner + pull + (slant if i == last else Vector2.ZERO))
	var back := front - depth
	var edge := front - bevel
	for i in last:
		var j := i + 1
		cast._quad(key, _at(inner_right[i], front), _at(inner_left[i], front), _at(inner_left[j], front), _at(inner_right[j], front))
		for side: Array in [[left, inner_left, i, j], [right, inner_right, j, i]]:
			var a: Vector2 = side[0][side[2]]
			var b: Vector2 = side[0][side[3]]
			cast._quad(key, _at(a, edge), _at(b, edge), _at(side[1][side[3]], front), _at(side[1][side[2]], front))
			cast._quad(key, _at(a, back), _at(b, back), _at(b, edge), _at(a, edge))
	for end: Array in [[right[0], left[0], inner_right[0], inner_left[0]], [left[last], right[last], inner_left[last], inner_right[last]]]:
		cast._quad(key, _at(end[0], edge), _at(end[1], edge), _at(end[3], front), _at(end[2], front))
		cast._quad(key, _at(end[0], back), _at(end[1], back), _at(end[1], edge), _at(end[0], edge))


static func _at(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## One armoured pen stroke: dark hull, red plate, hot strip. `sharp` ends in a point.
static func _stroke(cast: Cast, line: Array, width: float, sharp := false) -> void:
	for layer: Array in [[INK, 0.50, 0.10, 0.30], [RED, 0.37, 0.17, 0.10], [HOT, 0.12, 0.19, 0.04]]:
		var halves := []
		for i in line.size():
			halves.append(width * layer[1])
		if sharp:
			halves[-1] = width * layer[1] * 0.12
		_ribbon(cast, layer[0], line, halves, layer[2], layer[3], 0.028 if layer[0] != HOT else 0.008, 0.7)


## Dark struts behind the strokes tie them into one machine.
static func _brace(cast: Cast, a: Vector2, b: Vector2, width := 0.09) -> void:
	_ribbon(cast, INK, [a, b], [width * 0.5, width * 0.5], -0.08, 0.2, 0.02)


## Black visor with a glowing slit, the mark of the red family.
static func _visor(cast: Cast, p: Vector2, r: float) -> void:
	cast.frame = Transform3D(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN, Vector3(p.x, p.y, 0))
	cast.arc(RED, 0.001, r, 0.21, 0.3, PI / 8, TAU, 8)
	cast.arc(INK, 0.001, r * 0.8, 0.25, 0.1, PI / 8, TAU, 8)
	cast.frame = Transform3D.IDENTITY
	_ribbon(cast, CORE, [p + Vector2(-0.62 * r, 0.16 * r), p + Vector2(0, -0.10 * r), p + Vector2(0.62 * r, 0.16 * r)],
		[0.04 * r, 0.19 * r, 0.04 * r], 0.275, 0.04, 0.005)


## 弩: 女 and 又 over 弓.
static func _crossbow_glyph() -> ArrayMesh:
	var cast := Cast.new()
	_stroke(cast, [Vector2(-0.44, 0.90), Vector2(-0.63, 0.40), Vector2(-0.10, 0.08)], 0.155)
	_stroke(cast, [Vector2(-0.20, 0.64), Vector2(-0.34, 0.32), Vector2(-0.78, 0.06)], 0.155, true)
	_stroke(cast, [Vector2(-0.84, 0.59), Vector2(-0.02, 0.59)], 0.15)
	_stroke(cast, [Vector2(0.10, 0.78), Vector2(0.72, 0.78), Vector2(0.50, 0.38), Vector2(0.02, 0.06)], 0.155, true)
	_stroke(cast, [Vector2(0.14, 0.58), Vector2(0.42, 0.32), Vector2(0.86, 0.06)], 0.16, true)
	_stroke(cast, [Vector2(-0.48, -0.12), Vector2(0.44, -0.12), Vector2(0.44, -0.39), Vector2(-0.42, -0.39),
		Vector2(-0.50, -0.66), Vector2(0.54, -0.66), Vector2(0.44, -0.95), Vector2(0.12, -0.88)], 0.155)
	for side in [-1, 1]:
		_brace(cast, Vector2(side * 0.36, 0.40), Vector2(side * 0.26, -0.12))
	_brace(cast, Vector2(0, 0.30), Vector2(0, -0.66), 0.12)
	return _finish(cast)


## 冲: 冫 beside 中, whose long stroke is the ram.
static func _ram_glyph() -> ArrayMesh:
	var cast := Cast.new()
	_stroke(cast, [Vector2(-1.02, 0.66), Vector2(-0.70, 0.28)], 0.25)
	_stroke(cast, [Vector2(-1.06, -0.62), Vector2(-0.86, -0.42), Vector2(-0.60, 0.00)], 0.24, true)
	_stroke(cast, [Vector2(-0.30, 0.46), Vector2(-0.30, -0.30)], 0.23)
	_stroke(cast, [Vector2(-0.42, 0.46), Vector2(1.02, 0.46), Vector2(1.02, -0.30)], 0.23)
	_stroke(cast, [Vector2(-0.30, -0.24), Vector2(1.02, -0.24)], 0.22)
	_stroke(cast, [Vector2(0.36, 0.95), Vector2(0.36, -0.95)], 0.27)
	_brace(cast, Vector2(-0.80, 0.40), Vector2(-0.80, -0.36), 0.12)
	_brace(cast, Vector2(-0.80, 0.08), Vector2(-0.30, 0.08), 0.12)
	_visor(cast, Vector2(0.36, 0.11), 0.27)
	return _finish(cast)


## The jig for parts that lie flat: x to the side, y forward, front up.
static func _flat(cast: Cast, height: float) -> void:
	cast.frame = Transform3D(Vector3.LEFT, Vector3.BACK, Vector3.UP, Vector3(0, height, 0))


static func _crossbow() -> ArrayMesh:
	var cast := Cast.new()
	cast.arc(INK, 0.001, 0.40, 0.34, 0.20, PI / 8, TAU, 8)
	cast.arc(GUN, 0.30, 0.46, 0.27, 0.09, PI / 8, TAU, 8)
	cast.arc(HOT, 0.32, 0.38, 0.145, 0.02, PI / 8, TAU, 8)
	cast.plate(GUN, Vector3(0, 0.40, 0.02), Vector3(0.26, 0.18, 1.55), 0.07, 0.03)
	for side in [-1, 1]:
		cast.plate(STEEL, Vector3(side * 0.10, 0.51, 0.10), Vector3(0.05, 0.06, 1.30), 0.0, 0.015)
	cast.plate(DEEP, Vector3(0, 0.44, -0.62), Vector3(0.34, 0.20, 0.34), 0.08, 0.04)
	_flat(cast, 0.45)
	for side in [-1.0, 1.0]:
		var limb := [Vector2(side * 0.08, 0.66), Vector2(side * 0.58, 0.60), Vector2(side * 0.98, 0.18)]
		_ribbon(cast, INK, limb, [0.14, 0.12, 0.05], 0.03, 0.14)
		_ribbon(cast, STEEL, limb, [0.10, 0.085, 0.03], 0.08, 0.08)
		_ribbon(cast, RED, [Vector2(side * 0.24, 0.645), Vector2(side * 0.50, 0.615)], [0.045, 0.045], 0.10, 0.05, 0.01, 0.7)
		_ribbon(cast, PALE, [Vector2(side * 0.86, 0.38), Vector2(side * 1.05, 0.08)], [0.10, 0.02], 0.12, 0.14)
		_ribbon(cast, CORE, [Vector2(side * 0.99, 0.16), Vector2(0, -0.34)], [0.014, 0.014], 0.09, 0.02, 0.004)
	return _finish(cast)


## The bolt points towards +Z and has its middle in the origin.
static func _bolt() -> ArrayMesh:
	var cast := Cast.new()
	_flat(cast, 0.0)
	_ribbon(cast, INK, [Vector2(0, -0.60), Vector2(0, 0.40)], [0.10, 0.12], 0.04, 0.12)
	_ribbon(cast, HOT, [Vector2(0, -0.62), Vector2(0, 0.40)], [0.05, 0.075], 0.07, 0.12)
	_ribbon(cast, INK, [Vector2(0, 0.24), Vector2(0, 0.40), Vector2(0, 0.90)], [0.12, 0.26, 0.0], 0.06, 0.14)
	_ribbon(cast, HOT, [Vector2(0, 0.30), Vector2(0, 0.42), Vector2(0, 0.80)], [0.08, 0.19, 0.0], 0.10, 0.16)
	_ribbon(cast, CORE, [Vector2(0, 0.38), Vector2(0, 0.46), Vector2(0, 0.68)], [0.02, 0.08, 0.0], 0.12, 0.10, 0.01)
	for side in [-1.0, 1.0]:
		_ribbon(cast, HOT, [Vector2(side * 0.04, -0.28), Vector2(side * 0.19, -0.66)], [0.06, 0.02], 0.05, 0.05)
	return _finish(cast)


static func _ram() -> ArrayMesh:
	var cast := Cast.new()
	cast.plate(GUN, Vector3(0, 0.36, -0.10), Vector3(1.10, 0.28, 1.60), 0.22, 0.06)
	cast.plate(INK, Vector3(0, 0.55, 0), Vector3(0.50, 0.22, 0.42), 0.10, 0.04)
	for side in [-1, 1]:
		cast.plate(INK, Vector3(side * 0.74, 0.25, -0.12), Vector3(0.36, 0.42, 1.72), 0.14, 0.05)
		for i in 5:
			cast.plate(GUN, Vector3(side * 0.74, 0.47, 0.52 - i * 0.32), Vector3(0.40, 0.05, 0.20), 0.03, 0.02)
		cast.plate(DEEP, Vector3(side * 0.50, 0.53, -0.10), Vector3(0.14, 0.10, 1.10), 0.05, 0.03)
	# The engine is the weak side: open and glowing.
	cast.plate(DEEP, Vector3(0, 0.50, -0.82), Vector3(0.84, 0.34, 0.44), 0.10, 0.05)
	for i in 3:
		cast.plate(HOT, Vector3((i - 1) * 0.24, 0.68, -0.82), Vector3(0.13, 0.03, 0.34))
		cast.plate(CORE, Vector3((i - 1) * 0.24, 0.46, -1.05), Vector3(0.13, 0.20, 0.04))
	# The ram itself, a hexagonal beam with a steel head.
	cast.plate(INK, Vector3(0, 0.40, 1.0), Vector3(0.40, 0.36, 0.9), 0.08, 0.05)
	_flat(cast, 0.40)
	_ribbon(cast, STEEL, [Vector2(0, 1.30), Vector2(0, 1.52), Vector2(0, 1.86)], [0.30, 0.30, 0.10], 0.24, 0.44, 0.07)
	# Five leaning slabs of armour with chevrons, one arc of 120 degrees.
	for i in 5:
		var turn := (i - 2) * 0.42
		cast.frame = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -0.20), Vector3(sin(turn), 0, cos(turn)) * 1.20)
		cast.plate(INK, Vector3(0, 0.38, -0.08), Vector3(0.50, 0.62, 0.12), 0.0, 0.03)
		cast.plate(STEEL, Vector3(0, 0.40, 0.03), Vector3(0.49, 0.72, 0.13), 0.03, 0.05)
		cast.plate(PALE, Vector3(0, 0.78, 0.03), Vector3(0.44, 0.06, 0.16), 0.03, 0.02)
		for y: float in [0.22, 0.42]:
			_ribbon(cast, RED, [Vector2(-0.19, y), Vector2(0, y + 0.17), Vector2(0.19, y)], [0.045, 0.045, 0.045], 0.115, 0.05, 0.012)
	return _finish(cast)


## The ripple in front of the plough after a blocked hit. UV runs along the arc and up.
static func _guard() -> ArrayMesh:
	const STEPS := 14
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in STEPS + 1:
		var u := float(i) / STEPS
		var turn := lerpf(-GUARD_ARC, GUARD_ARC, u)
		var out := Vector3(sin(turn), 0, cos(turn)) * GUARD_RADIUS
		for v in 2:
			strip.set_uv(Vector2(u, v))
			strip.add_vertex(out * (1.0 + 0.16 * v) + Vector3.UP * (0.05 + 1.15 * v))
	return strip.commit()
