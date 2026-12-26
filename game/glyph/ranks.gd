extends RefCounted
## The cinnabar army: every small enemy is one mesh with one surface, built in code.
## Vertex colour is the paint, UV.x how metallic it is, UV.y how much it glows, UV2 how a
## limb walks (phase, reach). Strokes lie in XY and face +Z. The numbers below are in the
## units of the drawing; the finished mesh is in metres, the character centred on the origin.

## Enamel, lit edge, light in the seams.
const PAINT := {
	"尸": ["8a1208", "d03416", "ff4a16"], "口": ["8a1208", "d03416", "ff4a16"],
	"刀": ["a01e08", "f0641f", "ff8a2a"], "甲": ["660b16", "b82426", "ff3a1a"], "死": ["620812", "b81c1e", "ff3512"],
	"金": ["9c6604", "dd8c0c", "ffa010"], "木": ["08642a", "1ba64a", "39ff78"], "水": ["0a4896", "2878d2", "2fb0ff"],
	"火": ["c2380a", "ff7a20", "ffa21c"], "土": ["6c3c18", "b0703a", "ffa04a"],
	"炎": ["c03006", "ff8018", "ffc22a"], "森": ["075824", "20aa4a", "9cff3a"],
}
const LACQUER := Color("0e0c0c")
const IRON := Color("262120")
const RUST := Color("4a2618")
const EMBER := Color("ff4312")
const SUN := Vector2(-0.45, 0.89)

## Machines from blender/xuan/ranks.py, one mesh each, already in metres.
const FORGED := preload("res://glyph/models/ranks.glb")

static var _meshes := {}
static var _skin: ShaderMaterial

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var finish := PackedVector2Array()
var swing := PackedVector2Array()
var box := Rect2()
var enamel: Color
var edge: Color
var light: Color
var stride := Vector2.ZERO


static func has(text: String) -> bool:
	return PAINT.has(text)


## `height` is the height of the character in metres. Horns, legs and claws reach beyond it.
static func mesh(text: String, height: float) -> ArrayMesh:
	if _meshes.is_empty():
		var crate := FORGED.instantiate()
		for part in crate.find_children("*", "MeshInstance3D"):
			part.mesh.surface_set_material(0, skin())
			_meshes[String(part.name)] = part.mesh
		crate.free()
	if not _meshes.has(text):
		_meshes[text] = new()._build(text, height)
	return _meshes[text]


static func skin() -> ShaderMaterial:
	if not _skin:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://glyph/ranks.gdshader")
	return _skin


func _build(text: String, height: float) -> ArrayMesh:
	enamel = Color(PAINT[text][0])
	edge = Color(PAINT[text][1])
	light = Color(PAINT[text][2])
	_draw(text)
	var factor := height / box.size.y
	var middle := box.get_center()
	for i in points.size():
		points[i] = (points[i] - _at(middle, 0.0)) * factor
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = finish
	arrays[Mesh.ARRAY_TEX_UV2] = swing
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	made.surface_set_material(0, skin())
	made.set_meta(&"character", box.size * factor)
	return made


# ------------------------------------------------------------ faces

## A flat face, corners counter-clockwise from outside. One tint, or one per corner.
func _face(corners: Array[Vector3], tints: Array[Color], metal := 0.0, glow := 0.0) -> void:
	var normal := Vector3.ZERO
	for i in range(1, corners.size() - 1):
		normal += (corners[i] - corners[0]).cross(corners[i + 1] - corners[0])
	normal = normal.normalized()
	for i in range(1, corners.size() - 1):
		for k: int in [0, i + 1, i]:
			points.append(corners[k])
			normals.append(normal)
			colors.append(tints[k if tints.size() > 1 else 0].srgb_to_linear())
			finish.append(Vector2(metal, glow))
			swing.append(stride)


static func _at(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


static func _dim(tint: Color, by: float) -> Color:
	return tint.darkened(1.0 - by)


## A solid along a polyline with a broad bevel. Flanks that look up carry the lit edge.
func _bar(line: Array[Vector2], halves: Array[float], front: float, depth: float, bevel: float,
		face: Color, lit: Color, dark: Color, metal: float, glow := 0.0) -> void:
	var last := line.size() - 1
	var rings: Array = []
	for i in last + 1:
		var before := (line[maxi(i, 1)] - line[maxi(i, 1) - 1]).normalized()
		var after := (line[mini(i, last - 1) + 1] - line[mini(i, last - 1)]).normalized()
		var left := (before + after).normalized().rotated(PI / 2.0)
		left /= left.dot(before.rotated(PI / 2.0))
		var half := halves[i]
		var inner := maxf(half * 0.30, half - bevel)
		var pull := Vector2.ZERO
		if i == 0:
			pull = after * minf(bevel, half)
		elif i == last:
			pull = -before * minf(bevel, half)
		var p := line[i]
		var rim := front - bevel * 0.8
		rings.append([_at(p - left * half, front - depth), _at(p - left * half, rim), _at(p - left * inner + pull, front),
			_at(p + left * inner + pull, front), _at(p + left * half, rim), _at(p + left * half, front - depth)])
	for i in last:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var left := (line[i + 1] - line[i]).normalized().rotated(PI / 2.0)
		for k in 5:
			var corners: Array[Vector3] = [a[k], b[k], b[k + 1], a[k + 1]]
			match k:
				0: _face(corners, [_dim(dark, 0.35), _dim(dark, 0.35), dark, dark], metal, glow)
				1: _face(corners, [lit if left.dot(SUN) < -0.25 else dark], metal, glow)
				2: _face(corners, [face], metal, glow)
				3: _face(corners, [lit if left.dot(SUN) > 0.25 else dark], metal, glow)
				4: _face(corners, [dark, dark, _dim(dark, 0.35), _dim(dark, 0.35)], metal, glow)
	for cap in 2:
		var r: Array = rings[cap * last]
		var way := (line[0] - line[1] if cap == 0 else line[last] - line[last - 1]).normalized()
		var slope: Array[Vector3] = [r[4], r[1], r[2], r[3]]
		var drop: Array[Vector3] = [r[5], r[0], r[1], r[4]]
		if cap == 1:
			slope.reverse()
			drop.reverse()
		_face(slope, [lit if way.dot(SUN) > 0.25 else dark], metal, glow)
		_face(drop, [_dim(dark, 0.6)], metal, glow)


## A spike or a limb with four sides, from a to b.
func _spike(a: Vector3, b: Vector3, wide_a: float, wide_b: float, tint: Color, tip: Color, metal := 0.7, glow := 0.0) -> void:
	var along := (b - a).normalized()
	var x := along.cross(Vector3.BACK).normalized() if absf(along.z) < 0.95 else Vector3.RIGHT
	var ring: Array[Vector3] = [x, along.cross(x), -x, -along.cross(x)]
	for k in 4:
		var p := ring[k]
		var q := ring[(k + 1) % 4]
		_face([a + p * wide_a, a + q * wide_a, b + q * wide_b, b + p * wide_b], [tint, tint, tip, tip], metal, glow)


# ------------------------------------------------------------ parts

## One stroke: an iron cradle, an enamel plate broken once or twice, light in the seam.
func _stroke(path: Array, wide: Array, breaks := []) -> void:
	var line: Array[Vector2] = []
	var halves: Array[float] = []
	line.assign(path)
	for w: float in wide:
		halves.append(w * 0.5)
	for i in line.size():
		var reach := Vector2.ONE * halves[i] * 0.9
		var own := Rect2(line[i] - reach, reach * 2.0)
		box = box.merge(own) if box.has_area() else own
	var cradle: Array[float] = []
	for h in halves:
		cradle.append(h + 0.095)
	_bar(line, cradle, 0.10, 0.34, 0.07, LACQUER, RUST, LACQUER, 0.6)
	var total := 0.0
	for i in range(1, line.size()):
		total += line[i].distance_to(line[i - 1])
	var marks := [0.0]
	marks.append_array(breaks)
	marks.append(1.0)
	for i in marks.size() - 1:
		var plate := _slice(line, halves, marks[i] * total + (0.028 if i else 0.0), marks[i + 1] * total - (0.028 if i < marks.size() - 2 else 0.0))
		_bar(plate[0], plate[1], 0.27 + 0.02 * (i % 2), 0.17, 0.085, enamel, edge, enamel.darkened(0.68), 0.15, 0.10)
	var seam := _slice(line, halves, total * 0.10, total * 0.90)
	var thin: Array[float] = []
	for h: float in seam[1]:
		thin.append(minf(0.026, h * 0.3))
	_bar(seam[0], thin, 0.305, 0.05, 0.01, light, light, light, 0.0, 1.0)


## The part of a line between two lengths, with its half widths.
static func _slice(line: Array[Vector2], halves: Array[float], from: float, to: float) -> Array:
	var spots: Array[Vector2] = []
	var wide: Array[float] = []
	var gone := 0.0
	for i in range(1, line.size()):
		var length := line[i].distance_to(line[i - 1])
		var start := clampf((from - gone) / length, 0.0, 1.0)
		var stop := clampf((to - gone) / length, 0.0, 1.0)
		if stop > start:
			for t: float in [start, stop]:
				var p := line[i - 1].lerp(line[i], t)
				if spots.is_empty() or spots[-1].distance_to(p) > 0.02:
					spots.append(p)
					wide.append(lerpf(halves[i - 1], halves[i], t))
		gone += length
	return [spots, wide]


## Hip, knee and three claws on the board.
func _leg(hip: Vector2, knee: Vector2, foot: Vector2, thick := 0.13) -> void:
	var phase := PI if hip.x > 0.0 else 0.0
	stride = Vector2(phase, 0.35)
	_spike(_at(hip, -0.16), _at(knee, 0.02), thick, thick * 1.15, LACQUER, IRON)
	stride = Vector2(phase, 1.0)
	var ankle := _at(foot + Vector2(0, 0.10), -0.04)
	_spike(_at(knee + Vector2(0, 0.06), 0.02), ankle, thick * 1.25, thick * 0.6, IRON, LACQUER)
	for side in [-1, 0, 1]:
		_spike(ankle, _at(foot + Vector2(side * 0.15, -0.02), 0.22 - 0.05 * absi(side)), thick * 0.55, 0.012, IRON, RUST)
	stride = Vector2.ZERO


## Claws that go on where a stroke ends.
func _talon(at: Vector2, way: Vector2, size := 0.30) -> void:
	way = way.normalized()
	for turn: float in [-0.55, 0.0, 0.55]:
		var tip := at + way.rotated(turn) * size * (1.0 - 0.25 * absf(turn))
		_spike(_at(at - way * 0.06, 0.0), _at(tip, 0.10), size * 0.27, 0.01, IRON, RUST)


func _horn(at: Vector2, way: Vector2, size: float, wide := 0.10) -> void:
	var bend := _at(at + way * size * 0.55, -0.02)
	_spike(_at(at, -0.04), bend, wide, wide * 0.72, LACQUER, IRON)
	_spike(bend, _at(at + way.rotated(signf(way.x) * 0.45) * size, 0.06), wide * 0.72, 0.01, IRON, RUST)


## The one eye: an iron socket with a slanted slit of ember.
func _eye(at: Vector2, r: float) -> void:
	var rim: Array[Vector3] = []
	var lid: Array[Vector3] = []
	for i in 6:
		var way := Vector2.from_angle(TAU * i / 6.0)
		rim.append(_at(at + way * r, 0.20))
		lid.append(_at(at + way * r * 0.74, 0.40))
	_face(lid, [LACQUER], 0.6)
	for i in 6:
		var j := (i + 1) % 6
		_face([rim[i], rim[j], lid[j], lid[i]], [RUST if i in [1, 2] else IRON], 0.8)
	for side in [-1, 1]:
		var slit: Array[Vector3] = []
		for p: Vector2 in [Vector2(0.0, -0.20), Vector2(0.56, 0.20), Vector2(0.0, 0.10)]:
			slit.append(_at(at + Vector2(p.x * side, p.y) * r, 0.412))
		if side < 0:
			slit.reverse()
		_face(slit, [EMBER], 0.0, 1.6)


## Thorns on the outer side of a stroke.
func _thorns(from: Vector2, to: Vector2, way: Vector2, count: int, size := 0.26) -> void:
	for i in count:
		var at := from.lerp(to, (i + 0.5) / count)
		_spike(_at(at, -0.06), _at(at + way.normalized() * size * (1.0 - 0.18 * i), -0.02), size * 0.42, 0.01, IRON, RUST)


## Dark strut behind the plates.
func _strut(a: Vector2, b: Vector2) -> void:
	_spike(_at(a, -0.18), _at(b, -0.18), 0.09, 0.09, LACQUER, IRON)


# ------------------------------------------------------------ characters

func _draw(text: String) -> void:
	match text:
		"尸":
			_stroke([Vector2(-0.98, 1.18), Vector2(0.92, 1.18), Vector2(0.92, 0.22)], [0.36, 0.40, 0.34], [0.36])
			_stroke([Vector2(-0.80, 0.30), Vector2(0.92, 0.30)], [0.32, 0.36], [0.62])
			_stroke([Vector2(-0.92, 1.12), Vector2(-0.95, 0.10), Vector2(-1.30, -1.30)], [0.36, 0.40, 0.14], [0.42])
			_talon(Vector2(-1.28, -1.22), Vector2(-0.2, -1), 0.34)
			_horn(Vector2(0.86, 1.34), Vector2(0.55, 0.83), 0.42)
			_horn(Vector2(1.10, 0.72), Vector2(0.95, -0.30), 0.46, 0.10)
			_thorns(Vector2(-1.12, 1.00), Vector2(-1.24, -0.70), Vector2(-1, 0.45), 3, 0.34)
			_eye(Vector2(0.92, 1.16), 0.28)
		"刀":
			_stroke([Vector2(-1.02, 0.98), Vector2(0.92, 0.98), Vector2(0.72, -1.02), Vector2(0.22, -0.78)], [0.34, 0.42, 0.40, 0.08], [0.34, 0.70])
			_stroke([Vector2(-0.06, 0.90), Vector2(-0.30, -0.20), Vector2(-1.12, -1.10)], [0.36, 0.38, 0.10], [0.45])
			_spike(_at(Vector2(1.18, 1.10), 0.04), _at(Vector2(1.10, -1.30), 0.16), 0.07, 0.012, Color("8a7a70"), Color("ffb070"), 0.9, 0.12)
			_talon(Vector2(-1.08, -1.04), Vector2(-0.7, -0.8), 0.32)
			_horn(Vector2(-0.92, 1.12), Vector2(-0.62, 0.78), 0.50)
			_thorns(Vector2(0.40, 1.16), Vector2(1.00, 1.16), Vector2(0.5, 1), 2, 0.34)
			_eye(Vector2(-0.06, 0.98), 0.27)
		"口":
			_stroke([Vector2(-0.98, 1.05), Vector2(-0.90, -1.10)], [0.38, 0.36], [0.5])
			_stroke([Vector2(-0.98, 1.00), Vector2(0.98, 1.00), Vector2(0.88, -1.10)], [0.36, 0.40, 0.36], [0.30, 0.74])
			_stroke([Vector2(-0.90, -0.86), Vector2(0.88, -0.86)], [0.34, 0.36], [0.55])
			for side in [-1, 1]:
				_leg(Vector2(side * 0.62, -0.95), Vector2(side * 0.95, -1.18), Vector2(side * 0.80, -1.60))
				_horn(Vector2(side * 0.95, 1.18), Vector2(side * 0.5, 0.86), 0.42)
			_eye(Vector2(0.0, 1.00), 0.27)
		"甲":
			for y: float in [1.34, 0.40, -0.54]:
				_stroke([Vector2(-1.10, y), Vector2(1.10, y)], [0.34, 0.36], [0.28, 0.72])
			for side in [-1, 1]:
				_stroke([Vector2(side * 1.14, 1.34), Vector2(side * 1.08, -0.72)], [0.42, 0.38], [0.5])
			_stroke([Vector2(0, 1.34), Vector2(0, -1.62)], [0.38, 0.30], [0.64])
			for side in [-1, 1]:
				_spike(_at(Vector2(side * 1.46, 1.20), -0.02), _at(Vector2(side * 1.42, -0.70), 0.0), 0.20, 0.12, IRON, LACQUER)
				_leg(Vector2(side * 0.70, -0.70), Vector2(side * 0.92, -1.18), Vector2(side * 0.80, -1.74), 0.15)
				_horn(Vector2(side * 1.10, 1.52), Vector2(side * 0.5, 0.86), 0.50)
			_eye(Vector2(0, 0.40), 0.30)
		"死":
			_stroke([Vector2(-1.36, 1.24), Vector2(1.36, 1.24)], [0.30, 0.36], [0.30, 0.74])
			_stroke([Vector2(-0.72, 1.14), Vector2(-0.98, 0.42), Vector2(-1.38, -0.12)], [0.30, 0.30, 0.10])
			_stroke([Vector2(-0.80, 0.56), Vector2(-0.14, 0.56), Vector2(-0.42, -0.50), Vector2(-1.20, -1.34)], [0.26, 0.32, 0.32, 0.10], [0.55])
			_stroke([Vector2(-0.82, 0.10), Vector2(-0.50, -0.22)], [0.24, 0.16])
			_stroke([Vector2(1.18, 0.60), Vector2(0.44, 0.02)], [0.30, 0.18])
			_stroke([Vector2(0.38, 1.04), Vector2(0.38, -1.04), Vector2(1.24, -1.04), Vector2(1.34, -0.46)], [0.30, 0.34, 0.32, 0.10], [0.42])
			for side in [-1, 1]:
				_horn(Vector2(side * 1.24, 1.38), Vector2(side * 0.45, 0.89), 0.62, 0.13)
			_leg(Vector2(0.66, -1.05), Vector2(0.92, -1.22), Vector2(0.80, -1.66))
			_talon(Vector2(-1.16, -1.28), Vector2(-0.6, -0.8), 0.34)
			_thorns(Vector2(0.62, -1.20), Vector2(1.30, -1.20), Vector2(0.2, -1), 2, 0.30)
			_thorns(Vector2(-0.80, 1.40), Vector2(-0.30, 1.40), Vector2(-0.3, 1), 2, 0.30)
			_thorns(Vector2(0.80, 1.40), Vector2(0.30, 1.40), Vector2(0.3, 1), 2, 0.30)
			_eye(Vector2(0, 1.24), 0.33)
		"金":
			for side in [-1, 1]:
				_stroke([Vector2(0, 1.48), Vector2(side * 0.60, 0.94), Vector2(side * 1.40, 0.52)], [0.26, 0.34, 0.10])
				_stroke([Vector2(side * 0.74, -0.34), Vector2(side * 0.46, -0.88)], [0.28, 0.20])
				_leg(Vector2(side * 0.80, -1.30), Vector2(side * 1.12, -1.42), Vector2(side * 1.02, -1.86), 0.14)
				_thorns(Vector2(side * 0.26, 1.44), Vector2(side * 1.10, 0.88), Vector2(side * 0.6, 1), 2, 0.30)
			_stroke([Vector2(-0.64, 0.50), Vector2(0.64, 0.50)], [0.26, 0.28])
			_stroke([Vector2(-1.00, -0.06), Vector2(1.00, -0.06)], [0.28, 0.30], [0.5])
			_stroke([Vector2(0, 0.50), Vector2(0, -1.20)], [0.30, 0.30])
			_stroke([Vector2(-1.32, -1.24), Vector2(1.32, -1.24)], [0.32, 0.36], [0.30, 0.70])
			_eye(Vector2(0, -0.06), 0.25)
		"木":
			_tree(Vector2.ZERO, Vector2.ONE, 0.40)
			for side in [-1, 1]:
				_talon(Vector2(side * 1.30, -1.00), Vector2(side * 0.8, -0.8), 0.36)
				_horn(Vector2(side * 1.16, 0.62), Vector2(side * 0.72, 0.69), 0.44)
			_talon(Vector2(0, -1.40), Vector2.UP)
			_eye(Vector2(0, 0.52), 0.30)
		"水":
			_stroke([Vector2(0, 1.42), Vector2(0, -1.36), Vector2(-0.52, -1.02)], [0.36, 0.40, 0.08], [0.60])
			_stroke([Vector2(-1.22, 0.56), Vector2(-0.44, 0.56), Vector2(-0.70, -0.14), Vector2(-1.34, -0.90)], [0.28, 0.34, 0.34, 0.10], [0.40])
			_stroke([Vector2(1.12, 1.02), Vector2(0.24, 0.34)], [0.34, 0.20])
			_stroke([Vector2(0.20, 0.36), Vector2(0.62, -0.34), Vector2(1.42, -1.02)], [0.24, 0.36, 0.14])
			for side in [-1, 1]:
				_talon(Vector2(side * 1.34, -0.92), Vector2(side * 0.8, -0.8), 0.36)
				_horn(Vector2(side * 0.10, 1.40), Vector2(side * 0.70, 0.71), 0.46)
			_talon(Vector2(0.02, -1.42), Vector2.UP)
			_eye(Vector2(0, 0.62), 0.29)
		"火":
			_flame(Vector2.ZERO, Vector2.ONE, 0.40)
			for side in [-1, 1]:
				_talon(Vector2(side * 1.34, -1.34), Vector2(side * 0.7, -0.8), 0.36)
				_horn(Vector2(side * 0.10, 1.42), Vector2(side * 0.55, 0.83), 0.50)
			_eye(Vector2(0, 0.10), 0.29)
		"土":
			_stroke([Vector2(-0.96, 0.36), Vector2(0.96, 0.36)], [0.36, 0.40], [0.26])
			_stroke([Vector2(0, 1.32), Vector2(0, -1.10)], [0.38, 0.42], [0.66])
			_stroke([Vector2(-1.36, -1.14), Vector2(1.36, -1.14)], [0.40, 0.46], [0.30, 0.70])
			for side in [-1, 1]:
				_leg(Vector2(side * 0.84, -1.24), Vector2(side * 1.18, -1.38), Vector2(side * 1.06, -1.88), 0.17)
				_horn(Vector2(side * 0.90, 0.52), Vector2(side * 0.72, 0.69), 0.46)
			_eye(Vector2(0, 0.36), 0.31)
		"炎":
			_flame(Vector2(0, 0.86), Vector2(0.86, 0.60), 0.29)
			_flame(Vector2(0, -0.86), Vector2(1.10, 0.62), 0.31)
			_strut(Vector2(0, 0.80), Vector2(0, -0.20))
			for side in [-1, 1]:
				_strut(Vector2(side * 0.84, 0.24), Vector2(side * 1.02, -0.56))
				_horn(Vector2(side * 0.16, 1.70), Vector2(side * 0.62, 0.78), 0.62, 0.11)
				_talon(Vector2(side * 1.46, -1.66), Vector2(side * 0.7, -0.8), 0.34)
			_eye(Vector2(0, -0.80), 0.28)
		"森":
			_tree(Vector2(0, 0.86), Vector2(1.18, 0.56), 0.28)
			for side in [-1, 1]:
				_tree(Vector2(side * 0.84, -0.86), Vector2(0.62, 0.62), 0.27)
				_strut(Vector2(side * 1.24, 0.42), Vector2(side * 0.84, -0.12))
				_horn(Vector2(side * 0.14, 1.62), Vector2(side * 0.66, 0.75), 0.62, 0.11)
				_talon(Vector2(side * 0.84, -1.72), Vector2.UP, 0.34)
			_eye(Vector2(0, 1.15), 0.27)


func _tree(o: Vector2, s: Vector2, width: float) -> void:
	for side in [-1, 1]:
		_stroke([o + Vector2(side * 0.10, 0.42) * s, o + Vector2(side * 0.52, -0.28) * s, o + Vector2(side * 1.36, -1.06) * s],
			[width * 0.55, width * 0.95, width * 0.28])
	_stroke([o + Vector2(-1.22, 0.52) * s, o + Vector2(1.22, 0.52) * s], [width * 0.9, width], [0.28] if s.x > 0.9 else [])
	_stroke([o + Vector2(0, 1.42) * s, o + Vector2(0, -1.42) * s], [width, width * 0.86], [0.66] if s.y > 0.9 else [])


func _flame(o: Vector2, s: Vector2, width: float) -> void:
	_stroke([o + Vector2(-0.72, 0.88) * s, o + Vector2(-1.16, 0.06) * s], [width * 0.95, width * 0.45])
	_stroke([o + Vector2(1.16, 0.94) * s, o + Vector2(0.62, 0.20) * s], [width * 0.95, width * 0.45])
	_stroke([o + Vector2(0.08, -0.06) * s, o + Vector2(0.54, -0.74) * s, o + Vector2(1.40, -1.40) * s], [width * 0.6, width, width * 0.28])
	_stroke([o + Vector2(0, 1.44) * s, o + Vector2(0, -0.02) * s, o + Vector2(-0.50, -0.72) * s, o + Vector2(-1.40, -1.40) * s],
		[width * 0.86, width, width, width * 0.28], [0.42] if s.y > 0.9 else [])
