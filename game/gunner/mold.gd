extends RefCounted
## Meshes around the 砲: its shell and the splinters from blender/bone/guns.py, and the ground under its mark.

const Hull := preload("res://foes/hull.gd")
static var _ground: PlaneMesh


## Flies along +Y.
static func shell() -> Mesh:
	return Hull.mesh(&"shell")


## Splinters thrown up by the impact.
static func plume() -> Mesh:
	return Hull.mesh(&"plume")


static func ground(radius: float) -> PlaneMesh:
	if not _ground:
		_ground = PlaneMesh.new()
		_ground.size = Vector2.ONE * radius * 2.0
	return _ground
