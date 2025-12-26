extends RefCounted
## 滅 written with thirteen brush strokes inside the border of a seal, as one mesh with one surface.
## The face lies in XY and the thickness in Z. UV holds the place along the stroke and across it,
## UV2.x the turn of the stroke in the writing order, from 0 to 1.

const DEPTH := 0.15
const WEIGHT := 1.35
const STEPS := 5
## Turn, then x, y and half the width at each point of the brush.
const STROKES := [
	[0, Vector3(-0.90, 0.90, 0.045), Vector3(-0.76, 0.78, 0.100), Vector3(-0.66, 0.66, 0.050)],
	[1, Vector3(-1.00, 0.40, 0.045), Vector3(-0.86, 0.29, 0.100), Vector3(-0.75, 0.17, 0.050)],
	[2, Vector3(-0.99, -0.88, 0.055), Vector3(-0.87, -0.72, 0.105), Vector3(-0.70, -0.32, 0.050), Vector3(-0.63, -0.10, 0.016)],
	[3, Vector3(-0.47, 0.55, 0.075), Vector3(0.20, 0.58, 0.060), Vector3(1.00, 0.64, 0.085)],
	[4, Vector3(-0.42, 0.55, 0.075), Vector3(-0.42, 0.02, 0.078), Vector3(-0.49, -0.48, 0.062), Vector3(-0.68, -1.00, 0.018)],
	[5, Vector3(-0.26, 0.27, 0.060), Vector3(0.00, 0.28, 0.050), Vector3(0.25, 0.30, 0.066)],
	[6, Vector3(-0.23, 0.04, 0.034), Vector3(-0.25, -0.12, 0.066), Vector3(-0.30, -0.27, 0.040)],
	[7, Vector3(0.27, 0.08, 0.066), Vector3(0.22, -0.08, 0.052), Vector3(0.13, -0.22, 0.016)],
	[8, Vector3(0.00, 0.13, 0.066), Vector3(-0.01, -0.28, 0.066), Vector3(-0.12, -0.60, 0.056), Vector3(-0.38, -0.92, 0.016)],
	[9, Vector3(0.01, -0.34, 0.034), Vector3(0.10, -0.56, 0.062), Vector3(0.30, -0.80, 0.086)],
	[10, Vector3(0.36, 1.00, 0.080), Vector3(0.40, 0.42, 0.078), Vector3(0.52, -0.18, 0.078), Vector3(0.73, -0.70, 0.080), Vector3(0.97, -0.95, 0.076)],
	[10.7, Vector3(0.95, -0.95, 0.074), Vector3(1.00, -0.74, 0.050), Vector3(1.01, -0.52, 0.014)],
	[11, Vector3(0.88, 0.30, 0.074), Vector3(0.74, -0.18, 0.064), Vector3(0.46, -0.66, 0.050), Vector3(0.24, -1.02, 0.016)],
	[12, Vector3(0.62, 0.98, 0.040), Vector3(0.76, 0.88, 0.088), Vector3(0.85, 0.77, 0.045)],
	[13, Vector3(-1.30, 1.30, 0.045), Vector3(1.30, 1.30, 0.045)],
	[13, Vector3(1.30, 1.30, 0.045), Vector3(1.30, -1.30, 0.045)],
	[13, Vector3(1.30, -1.30, 0.045), Vector3(-1.30, -1.30, 0.045)],
	[13, Vector3(-1.30, -1.30, 0.045), Vector3(-1.30, 1.30, 0.045)],
]
const LAST_TURN := 13.0
## Cross-section of a stroke: side and height.
const RIM := [Vector2(-1, 0), Vector2(-1, 0.55), Vector2(-0.65, 1), Vector2(0.65, 1), Vector2(1, 0.55), Vector2(1, 0)]


static func bake() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stroke: Array in STROKES:
		tool.set_uv2(Vector2(stroke[0] / LAST_TURN, 0))
		_sweep(tool, _smooth(stroke.slice(1)))
	return tool.commit()


static func _smooth(points: Array) -> Array[Vector3]:
	var path: Array[Vector3] = [points[0]]
	var last := points.size() - 1
	for i in last:
		for step in range(1, STEPS + 1):
			path.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)],
				points[mini(i + 2, last)], float(step) / STEPS))
	return path


static func _sweep(tool: SurfaceTool, path: Array[Vector3]) -> void:
	var last := path.size() - 1
	var before: Array[Vector3] = []
	for i in path.size():
		var run := path[mini(i + 1, last)] - path[maxi(i - 1, 0)]
		var axis := Vector3(run.x, run.y, 0).normalized()
		var side := Vector3(axis.y, -axis.x, 0)
		var section: Array[Vector3] = []
		for corner: Vector2 in RIM:
			section.append(Vector3(path[i].x, path[i].y, corner.y * DEPTH) + side * corner.x * path[i].z * WEIGHT)
		if i > 0:
			for k in RIM.size() - 1:
				var u := float(i) / last
				var w := float(i - 1) / last
				_quad(tool, [before[k], section[k], section[k + 1], before[k + 1]],
					[Vector2(w, RIM[k].x), Vector2(u, RIM[k].x), Vector2(u, RIM[k + 1].x), Vector2(w, RIM[k + 1].x)])
		if i == 0 or i == last:
			var at := float(i) / last
			for k in range(1, RIM.size() - 1):
				var fan := [section[0], section[k], section[k + 1], section[k + 1]]
				if i == last:
					fan = [section[0], section[k + 1], section[k], section[k]]
				_quad(tool, fan, [Vector2(at, 1), Vector2(at, 1), Vector2(at, 1), Vector2(at, 1)])
		before = section


## Corners run clockwise when seen from the front.
static func _quad(tool: SurfaceTool, corners: Array, uvs: Array) -> void:
	tool.set_normal((corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized())
	for i: int in [0, 1, 2] if corners[2] == corners[3] else [0, 1, 2, 0, 2, 3]:
		tool.set_uv(uvs[i])
		tool.add_vertex(corners[i])
