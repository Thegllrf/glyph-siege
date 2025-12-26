extends RefCounted
## The strokes of a mech as separate parts: its own ones, or cut out of a one-piece armour.

## Centre lines on the model's front face, in writing order.
const PATHS := {
	"車": [
		[Vector2(-1.98, 1.64), Vector2(1.98, 1.64)],
		[Vector2(-1.24, 0.83), Vector2(-1.24, -0.83)],
		[Vector2(-1.24, 0.83), Vector2(1.24, 0.83), Vector2(1.24, -0.83)],
		[Vector2(-1.24, 0), Vector2(1.24, 0)],
		[Vector2(-1.24, -0.83), Vector2(1.24, -0.83)],
		[Vector2(-2.1, -1.64), Vector2(2.1, -1.64)],
		[Vector2(0, 2.26), Vector2(0, -2.26)],
	],
	"馬": [
		[Vector2(-1.3, 1.95), Vector2(-1.3, -0.72)],
		[Vector2(-1.3, 1.85), Vector2(1.46, 1.85)],
		[Vector2(-1.3, 1.05), Vector2(1.2, 1.05)],
		[Vector2(-1.3, 0.22), Vector2(1.15, 0.22)],
		[Vector2(-0.09, 1.95), Vector2(-0.09, -0.72)],
		[Vector2(-1.3, -0.64), Vector2(1.49, -0.64), Vector2(1.33, -1.98), Vector2(0.86, -1.8)],
		[Vector2(-1.4, -0.7), Vector2(-1.86, -1.98)],
		[Vector2(-0.8, -0.7), Vector2(-0.59, -1.9)],
		[Vector2(-0.1, -0.7), Vector2(0.11, -1.84)],
		[Vector2(0.58, -0.7), Vector2(0.8, -1.76)],
	],
	"炮": [
		[Vector2(-1.75, 1.14), Vector2(-2.0, 0.18)],
		[Vector2(-0.46, 1.3), Vector2(-0.86, 0.48)],
		[Vector2(-1.2, 2.0), Vector2(-1.24, -0.2), Vector2(-1.5, -1.2), Vector2(-2.08, -2.02)],
		[Vector2(-1.24, -0.3), Vector2(-0.46, -1.52)],
		[Vector2(0.62, 2.04), Vector2(-0.12, 0.76)],
		[Vector2(0.3, 1.58), Vector2(1.95, 1.58), Vector2(1.81, -0.89), Vector2(1.48, -0.66)],
		[Vector2(0.23, 0.78), Vector2(1.06, 0.78), Vector2(1.06, -0.11)],
		[Vector2(0.23, -0.11), Vector2(1.06, -0.11)],
		[Vector2(0.23, 0.8), Vector2(0.23, -1.6), Vector2(0.36, -1.85), Vector2(1.94, -1.85), Vector2(2.08, -1.3)],
	],
}
const HALF_WIDTH := 0.3
const CELL := 0.06

static var _cut := {}


## The parts Stroke_1, Stroke_2 ... of the model in writing order. Empty when it has none.
static func own(armor: Node3D) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	while armor.has_node("Stroke_%d" % (found.size() + 1)):
		found.append(armor.get_node("Stroke_%d" % (found.size() + 1)))
	return found


## One mesh per stroke, in the model's own coordinates. Made once per game.
static func cut(glyph: String, armor: Mesh) -> Array:
	if _cut.has(glyph):
		return _cut[glyph]
	var paths: Array = PATHS[glyph]
	var pieces := []
	for path in paths:
		pieces.append(ArrayMesh.new())
	var cells := {}
	for s in armor.get_surface_count():
		_divide(armor, s, paths, cells, pieces)
	_cut[glyph] = pieces
	return pieces


static func _divide(armor: Mesh, s: int, paths: Array, cells: Dictionary, pieces: Array) -> void:
	var source := armor.surface_get_arrays(s)
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = source[Mesh.ARRAY_TANGENT]
	var charts := PackedVector2Array()
	if source[Mesh.ARRAY_TEX_UV]:
		charts = source[Mesh.ARRAY_TEX_UV]
	var corners: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var total := points.size()
	var reach := PackedInt32Array()
	var closest := PackedInt32Array()
	for point in points:
		var cell := Vector2i(roundi(point.x / CELL), roundi(point.y / CELL))
		var found = cells.get(cell)
		if found == null:
			found = _survey(Vector2(cell) * CELL, paths)
			cells[cell] = found
		reach.append(found.x)
		closest.append(found.y)
	var lists: Array[PackedInt32Array] = []
	for piece in pieces:
		lists.append(PackedInt32Array())
	for t in range(0, corners.size(), 3):
		var a := corners[t]
		var b := corners[t + 1]
		var c := corners[t + 2]
		# A long plate belongs to the stroke that holds all its corners, also where strokes cross.
		var shared := reach[a] & reach[b] & reach[c]
		var owner := closest[a]
		if shared and not shared & (1 << owner):
			owner = 0
			while not shared & (1 << owner):
				owner += 1
		lists[owner].append(a)
		lists[owner].append(b)
		lists[owner].append(c)
	var slots := PackedInt32Array()
	slots.resize(total)
	for i in pieces.size():
		if lists[i].is_empty():
			continue
		slots.fill(-1)
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var g := PackedFloat32Array()
		var uv := PackedVector2Array()
		var index := PackedInt32Array()
		for v in lists[i]:
			if slots[v] < 0:
				slots[v] = p.size()
				p.append(points[v])
				n.append(normals[v])
				g.append_array(tangents.slice(v * 4, v * 4 + 4))
				if charts:
					uv.append(charts[v])
			index.append(slots[v])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = p
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TANGENT] = g
		if charts:
			arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = index
		var piece: ArrayMesh = pieces[i]
		# The same vertex layout as the armour, so that no new pipelines are compiled.
		piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		piece.surface_set_material(piece.get_surface_count() - 1, armor.surface_get_material(s))


## x: a bit for every stroke that covers the point, y: the nearest stroke.
static func _survey(point: Vector2, paths: Array) -> Vector2i:
	var covered := 0
	var nearest := 0
	var best := INF
	for i in paths.size():
		var path: Array = paths[i]
		for j in range(1, path.size()):
			var gap := point.distance_to(Geometry2D.get_closest_point_to_segment(point, path[j - 1], path[j]))
			if gap < HALF_WIDTH:
				covered |= 1 << i
			if gap < best:
				best = gap
				nearest = i
	return Vector2i(covered, nearest)
