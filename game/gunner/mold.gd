extends RefCounted
## Meshes of the 砲: 石 on the left, 包 on the right. The first stroke of 包 is the mortar barrel, a mesh of its own.
## Built once and shared. Glyph coordinates are metres on its face, x to the right and y up from the ground.

const Cast := preload("res://core/forge/casting.gd")
const UPRIGHT := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
const PIVOT := Vector3(0.08, 1.40, 0.10)
const REST_LEAN := -0.46
const BARREL_LENGTH := 0.92
const HULL := 0
const STEEL := 1
const RED := 2
const BOLT := 3
const GLOW := 4
const BORE := 5
const PALETTE := ["1c222e", "566072", "e0261a", "d09a4a", "ffb067", "0a0c12"]
## Points and width of every stroke except the barrel.
const STROKES := [
	[[Vector2(-1.20, 1.78), Vector2(-0.20, 1.78)], 0.25],
	[[Vector2(-0.70, 1.72), Vector2(-0.86, 1.10), Vector2(-1.26, 0.62)], 0.23],
	[[Vector2(-0.84, 1.00), Vector2(-0.28, 1.00), Vector2(-0.28, 0.22), Vector2(-0.84, 0.22), Vector2(-0.84, 1.00)], 0.22],
	[[Vector2(0.16, 1.62), Vector2(1.24, 1.62), Vector2(1.20, 0.66), Vector2(0.98, 0.58)], 0.25],
	[[Vector2(0.18, 1.20), Vector2(0.80, 1.20), Vector2(0.80, 0.74), Vector2(0.18, 0.74)], 0.21],
	[[Vector2(0.18, 1.20), Vector2(0.18, 0.18), Vector2(1.26, 0.18), Vector2(1.30, 0.48)], 0.24],
]
static var _body: ArrayMesh
static var _barrel: ArrayMesh
static var _shell: ArrayMesh
static var _plume: ArrayMesh
static var _ground: PlaneMesh
static var _skin: ShaderMaterial


static func body() -> ArrayMesh:
	if _body:
		return _body
	var cast := Cast.new()
	for stroke in STROKES:
		var points: Array = stroke[0]
		for i in points.size() - 1:
			_segment(cast, points[i], points[i + 1], stroke[1])
		for i in range(1, points.size() - 1):
			_joint(cast, points[i], stroke[1])
	# Trunnion of the barrel.
	_disc(cast, HULL, Vector2(PIVOT.x, PIVOT.y), 0.25, 0.30, 0.50)
	_disc(cast, RED, Vector2(PIVOT.x, PIVOT.y), 0.20, 0.33, 0.05)
	# Base plate with spades that bite into the board.
	cast.frame = Transform3D.IDENTITY
	cast.plate(HULL, Vector3(0.0, 0.04, 0.02), Vector3(2.5, 0.08, 0.62), 0.12, 0.02)
	for side in [-1.0, 1.0]:
		cast.plate(STEEL, Vector3(side * 1.12, 0.07, 0.16), Vector3(0.42, 0.12, 0.72), 0.10, 0.03)
		cast.plate(RED, Vector3(side * 1.12, 0.135, 0.22), Vector3(0.24, 0.05, 0.46), 0.05, 0.02)
	_body = _finish(cast)
	return _body


## Stands on its breech, which is the origin.
static func barrel() -> ArrayMesh:
	if _barrel:
		return _barrel
	var cast := Cast.new()
	var top := BARREL_LENGTH
	cast.arc(HULL, 0.01, 0.20, 0.16, 0.30, 0.0, TAU, 10)
	cast.arc(RED, 0.01, 0.165, top - 0.10, top - 0.20, 0.0, TAU, 10)
	cast.arc(STEEL, 0.01, 0.195, 0.44, 0.10, 0.0, TAU, 10)
	cast.arc(HULL, 0.11, 0.225, top, 0.17, 0.0, TAU, 10)
	cast.arc(GLOW, 0.11, 0.232, top - 0.05, 0.045, 0.0, TAU, 10)
	cast.arc(GLOW, 0.001, 0.12, top - 0.06, 0.02, 0.0, TAU, 10)
	cast.frame = Transform3D(UPRIGHT, Vector3(0, 0.62, 0.15))
	cast.plate(GLOW, Vector3.ZERO, Vector3(0.065, 0.06, 0.24))
	_barrel = _finish(cast)
	return _barrel


## Flies along +Y.
static func shell() -> ArrayMesh:
	if _shell:
		return _shell
	var cast := Cast.new()
	cast.arc(HULL, 0.001, 0.24, 0.18, 0.36, 0.0, TAU, 8)
	cast.arc(RED, 0.001, 0.17, 0.34, 0.16, 0.0, TAU, 8)
	cast.arc(GLOW, 0.001, 0.255, 0.07, 0.10, 0.0, TAU, 8)
	for i in 5:
		cast.arc(GLOW, 0.001, 0.17 - 0.03 * i, -0.20 - 0.30 * i, 0.27, 0.4 * i, TAU, 4)
	_shell = _finish(cast)
	return _shell


## Splinters thrown up by the impact.
static func plume() -> ArrayMesh:
	if _plume:
		return _plume
	var cast := Cast.new()
	for i in 9:
		var out := 0.25 + 0.30 * (i % 3)
		var turn := Basis(Vector3.UP, TAU * i / 9.0) * Basis(Vector3.RIGHT, 0.25 + 0.22 * (i % 3))
		var high := 1.5 - 0.35 * (i % 3)
		cast.frame = Transform3D(turn, Vector3(sin(TAU * i / 9.0), 0, cos(TAU * i / 9.0)) * out)
		cast.plate(GLOW if i % 3 else HULL, Vector3.UP * high * 0.5, Vector3(0.24, high, 0.16), 0.0, 0.07)
	_plume = _finish(cast)
	return _plume


static func ground(radius: float) -> PlaneMesh:
	if not _ground:
		_ground = PlaneMesh.new()
		_ground.size = Vector2.ONE * radius * 2.0
	return _ground


static func _segment(cast: Cast, a: Vector2, b: Vector2, width: float) -> void:
	var axis := (b - a).normalized()
	var mid := (a + b) * 0.5
	var length := a.distance_to(b)
	cast.frame = Transform3D(UPRIGHT, Vector3(mid.x, mid.y, 0)) * Transform3D(Basis(Vector3(axis.x, 0, -axis.y), Vector3.UP, Vector3(axis.y, 0, axis.x)), Vector3.ZERO)
	cast.plate(HULL, Vector3.ZERO, Vector3(length + width, 0.34, width), width * 0.3, 0.03)
	# Red on both sides of the glowing seam. Steel clamps on long strokes only.
	for side in [-1, 1]:
		cast.plate(RED, Vector3(0, 0.19, side * width * 0.29), Vector3(length + width * 0.6, 0.10, width * 0.34), 0.02, 0.02)
	cast.plate(GLOW, Vector3.UP * 0.18, Vector3(length + width * 0.3, 0.06, width * 0.22))
	if length > 0.9:
		for side in [-1, 1]:
			cast.plate(STEEL, Vector3(side * length * 0.22, 0.20, 0), Vector3(0.12, 0.13, width * 1.12), 0.03, 0.02)


static func _joint(cast: Cast, at: Vector2, width: float) -> void:
	_disc(cast, HULL, at, width * 0.62, 0.25, 0.42)
	_disc(cast, RED, at, width * 0.50, 0.28, 0.05)
	_disc(cast, BOLT, at, width * 0.22, 0.30, 0.04)


static func _disc(cast: Cast, key: int, at: Vector2, radius: float, front: float, depth: float) -> void:
	cast.frame = Transform3D(UPRIGHT, Vector3(at.x, at.y, 0))
	cast.arc(key, 0.001, radius, front, depth, PI / 8, TAU, 8)


## One surface, one material: the colour of a vertex is the metal, alpha 0 marks the parts that glow.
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
		tint.fill(Color(PALETTE[key], 0.0 if key == GLOW else 1.0))
		colors.append_array(tint)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if not _skin:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://gunner/steel.gdshader")
	mesh.surface_set_material(0, _skin)
	return mesh
