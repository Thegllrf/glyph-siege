extends RefCounted
## The solid bodies of the great blows, made of a few flat faces each: a sword, a thorn, a rock. All are one long and stand
## on their foot at the origin, the sword on its point. UV.x is the paint: 0 body, 1 edge, 2 grip. UV.y runs from the foot to the top.

const SIDES := 5
const RINGS := 6
const SEED := 7


static func sword() -> ArrayMesh:
	var made := _begin()
	const WIDE := 0.062
	const THICK := 0.024
	const NECK := 0.76 # Where the blade ends and the guard begins.
	var heights: Array[float] = [0.0, 0.13, NECK]
	var widths: Array[float] = [0.0, WIDE * 0.82, WIDE]
	for side: float in [1.0, -1.0]: # The two faces of the blade, each with a ridge in the middle.
		for flank: float in [1.0, -1.0]:
			for i in 2:
				var low := heights[i]
				var high := heights[i + 1]
				var ridge_low := Vector3(0, low + (0.0 if i else 0.0), THICK * side * (1.0 if i else 0.0))
				var ridge_high := Vector3(0, high, THICK * side)
				var edge_low := Vector3(widths[i] * flank, low, 0)
				var edge_high := Vector3(widths[i + 1] * flank, high, 0)
				if i:
					_face(made, [ridge_low, edge_low, edge_high], 0 if flank * side > 0.0 else 1, Vector3(flank * 0.3, 0, side))
				_face(made, [ridge_low, edge_high, ridge_high], 0 if flank * side > 0.0 else 1, Vector3(flank * 0.3, 0, side))
	_box(made, Vector3(0, NECK + 0.02, 0), Vector3(0.105, 0.020, 0.042), 2)
	_box(made, Vector3(0, NECK + 0.11, 0), Vector3(0.019, 0.08, 0.019), 3)
	_box(made, Vector3(0, NECK + 0.205, 0), Vector3(0.032, 0.022, 0.032), 2)
	return made.commit()


## It bends towards +x and has a few small thorns of its own, a `bare` one has none.
static func thorn(bare := false) -> ArrayMesh:
	var made := _begin()
	_spike(made, Vector3.ZERO, Vector3(0.10, 1.0, 0), 0.13, 0.34, RINGS)
	for i in 0 if bare else 5:
		var y := 0.14 + 0.15 * i
		var turn := 2.4 * i
		var root := Vector3(0.10 * y + 0.34 * y * y, y, 0)
		_spike(made, root, Vector3(cos(turn), 0.75, sin(turn)) * 0.30 * (1.0 - 0.6 * y), 0.055 * (1.0 - 0.5 * y), 0.0, 1)
	return made.commit()


static func rock() -> ArrayMesh:
	var made := _begin()
	var dice := RandomNumberGenerator.new()
	dice.seed = SEED
	var ball := SphereMesh.new()
	ball.radial_segments = 7
	ball.rings = 4
	ball.radius = 0.5
	ball.height = 1.0
	var arrays := ball.get_mesh_arrays()
	var moved := {} # The seam and the poles have one place several times.
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var key := points[i].snapped(Vector3.ONE * 0.01)
		if not moved.has(key):
			var out := points[i] * dice.randf_range(0.66, 1.18)
			moved[key] = Vector3(out.x, out.y * 0.92, out.z)
		points[i] = moved[key]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, order.size(), 3):
		var corners := [points[order[i]], points[order[i + 1]], points[order[i + 2]]]
		if (corners[1] - corners[0]).cross(corners[2] - corners[0]).length_squared() > 0.000001:
			_face(made, corners, int(dice.randf() < 0.3), corners[0] + corners[1] + corners[2])
	return made.commit()


## A piece of the board, one wide, its top at the origin: five corners, one of them broken off. Its top is paint 2, the broken sides 0 and 1.
static func slab() -> ArrayMesh:
	var made := _begin()
	const THICK := 0.24
	var rim: Array[Vector3] = [Vector3(-0.5, 0, -0.47), Vector3(0.49, 0, -0.5), Vector3(0.5, 0, 0.26), Vector3(0.24, 0, 0.5), Vector3(-0.48, 0, 0.49)]
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var low_a := a * 0.82 + Vector3.DOWN * THICK
		var low_b := b * 0.90 + Vector3.DOWN * THICK
		_face(made, [Vector3.ZERO, a, b], 2, Vector3.UP)
		_face(made, [a, b, low_a], i % 2, a + b)
		_face(made, [b, low_b, low_a], (i + 1) % 2, a + b)
		_face(made, [Vector3.DOWN * THICK * 1.3, low_a, low_b], 1, Vector3.DOWN)
	return made.commit()


## A sheet of `wide` times `high` fields, x from -0.5 to 0.5, y from 0 to 1. The shader bends it.
static func sheet(wide: int, high: int) -> ArrayMesh:
	var points := PackedVector3Array()
	var order := PackedInt32Array()
	for y in high + 1:
		for x in wide + 1:
			points.append(Vector3(float(x) / wide - 0.5, float(y) / high, 0))
			if x and y:
				var i := points.size() - 1
				order.append_array([i, i - 1, i - wide - 1, i - 1, i - wide - 2, i - wide - 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _begin() -> SurfaceTool:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	return made


static func _spike(made: SurfaceTool, root: Vector3, way: Vector3, thick: float, bend: float, rings: int) -> void:
	var up := way.normalized()
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var other := side.cross(up)
	var at := func(ring: int, i: int) -> Vector3:
		var y := float(ring) / rings
		var angle := TAU * i / SIDES + y * 0.8
		var wide := thick * pow(1.0 - y, 0.85)
		return root + way * y + Vector3(bend * y * y, 0, 0) + (side * cos(angle) + other * sin(angle)) * wide
	for ring in rings:
		for i in SIDES:
			var out := side * cos(TAU * (i + 0.5) / SIDES + float(ring) / rings * 0.8) + other * sin(TAU * (i + 0.5) / SIDES + float(ring) / rings * 0.8)
			_face(made, [at.call(ring, i), at.call(ring, i + 1), at.call(ring + 1, i)], i % 2, out)
			if ring < rings - 1:
				_face(made, [at.call(ring, i + 1), at.call(ring + 1, i + 1), at.call(ring + 1, i)], i % 2, out)


static func _box(made: SurfaceTool, at: Vector3, size: Vector3, paint: int) -> void:
	for axis in 3:
		for way: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = way
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			a[(axis + 1) % 3] = 1.0
			b[(axis + 2) % 3] = 1.0
			var corners := [at + (out - a - b) * size, at + (out + a - b) * size, at + (out + a + b) * size, at + (out - a + b) * size]
			_face(made, [corners[0], corners[1], corners[2]], paint, out)
			_face(made, [corners[0], corners[2], corners[3]], paint, out)


## `out` tells which side is seen.
static func _face(made: SurfaceTool, corners: Array, paint: int, out: Vector3) -> void:
	var normal: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	var order := [0, 2, 1] # Front faces run clockwise.
	if normal.dot(out) < 0.0:
		normal = -normal
		order = [0, 1, 2]
	for i: int in order:
		made.set_normal(normal)
		made.set_uv(Vector2(paint, corners[i].y))
		made.add_vertex(corners[i])
