extends RefCounted
## Meshes of the 砲 from blender/xuan/foes.py: 石 on the left, 包 on the right. The first stroke of 包 is the
## mortar barrel, a mesh of its own that stands on its breech.

const Hull := preload("res://foes/hull.gd")
const PIVOT := Vector3(0.08, 1.40, 0.10)
const REST_LEAN := -0.46
const BARREL_LENGTH := 1.08
static var _ground: PlaneMesh


static func body() -> Mesh:
	return Hull.mesh(&"mortar")


static func barrel() -> Mesh:
	return Hull.mesh(&"barrel")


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
