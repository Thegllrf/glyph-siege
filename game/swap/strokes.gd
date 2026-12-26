extends RefCounted
## The strokes of a machine: its parts "Stroke_1", "Stroke_2" and so on, in writing order.

static var _axes := {}


static func own(armor: Node3D) -> Array[MeshInstance3D]:
	var strokes: Array[MeshInstance3D] = []
	while armor.has_node("Stroke_%d" % (strokes.size() + 1)):
		strokes.append(armor.get_node("Stroke_%d" % (strokes.size() + 1)))
	return strokes


## Half the length of a stroke, along its longest direction in the plane of the character.
static func axis(mesh: Mesh) -> Vector3:
	if not _axes.has(mesh):
		var middle := mesh.get_aabb().get_center()
		var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var sum := Vector3.ZERO # Of xx, yy and xy.
		var reach := 0.0
		for i in range(0, points.size(), 9):
			var off := points[i] - middle
			sum += Vector3(off.x * off.x, off.y * off.y, off.x * off.y)
		var way := Vector3.RIGHT.rotated(Vector3.BACK, 0.5 * atan2(2.0 * sum.z, sum.x - sum.y))
		for i in range(0, points.size(), 9):
			reach = maxf(reach, absf((points[i] - middle).dot(way)))
		_axes[mesh] = way * reach
	return _axes[mesh]
