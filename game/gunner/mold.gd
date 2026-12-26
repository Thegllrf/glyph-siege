extends RefCounted
## Meshes of the 砲: 石 on the left, 包 on the right. The first stroke of 包 is the mortar barrel, a mesh of its own.
## Built once and shared. Glyph coordinates are metres on its face, x to the right and y up from the ground.

const Cast := preload("res://core/forge/casting.gd")
const Smith := preload("res://foes/smith.gd")
const UPRIGHT := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
const PIVOT := Vector3(0.08, 1.40, 0.10)
const REST_LEAN := -0.46
const BARREL_LENGTH := 1.08
const HULL := Smith.IRON
const STEEL := Smith.EDGE
const RED := Smith.RED
const GLOW := Smith.SEAM
const BORE := Smith.BORE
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
		Smith.stroke(cast, stroke[0], stroke[1], 0.08, 0.30)
	# Trunnion of the barrel.
	_disc(cast, HULL, Vector2(PIVOT.x, PIVOT.y), 0.21, 0.30, 0.50)
	_disc(cast, STEEL, Vector2(PIVOT.x, PIVOT.y), 0.15, 0.33, 0.05)
	# Base plate with spades that bite into the board.
	cast.frame = Transform3D.IDENTITY
	Smith.plate(cast, Smith.LACQUER, STEEL, Vector3(0.0, 0.06, 0.02), Vector3(2.5, 0.12, 0.62), 0.12, 0.03)
	for side in [-1.0, 1.0]:
		Smith.plate(cast, HULL, STEEL, Vector3(side * 1.12, 0.10, 0.16), Vector3(0.46, 0.18, 0.76), 0.10, 0.04)
		Smith.spike(cast, HULL, STEEL, Vector3(side * 1.12, 0.10, 0.46), Vector3(side * 1.20, 0.02, 0.86), 0.13)
	_body = _finish(cast)
	return _body


## Stands on its breech, which is the origin.
static func barrel() -> ArrayMesh:
	if _barrel:
		return _barrel
	var cast := Cast.new()
	var top := BARREL_LENGTH
	cast.arc(HULL, 0.01, 0.19, 0.20, 0.34, 0.0, TAU, 10)
	cast.arc(RED, 0.01, 0.155, top - 0.20, top - 0.36, 0.0, TAU, 10)
	for y: float in [0.34, 0.62]:
		cast.arc(STEEL, 0.01, 0.185, y, 0.09, 0.0, TAU, 10)
	# Flared muzzle with a dark bore and an ember at its bottom.
	_cone(cast, STEEL, top - 0.24, 0.16, top - 0.07, 0.25)
	cast.arc(STEEL, 0.155, 0.25, top, 0.07, 0.0, TAU, 10)
	_cone(cast, BORE, top, 0.16, top - 0.16, 0.10)
	cast.arc(GLOW, 0.001, 0.11, top - 0.12, 0.02, 0.0, TAU, 10)
	cast.frame = Transform3D(UPRIGHT, Vector3(0, 0.48, 0.15))
	cast.plate(GLOW, Vector3.ZERO, Vector3(0.06, 0.05, 0.5))
	_barrel = _finish(cast)
	return _barrel


## Flies along +Y.
static func shell() -> ArrayMesh:
	if _shell:
		return _shell
	var cast := Cast.new()
	_cone(cast, HULL, -0.18, 0.15, 0.10, 0.25)
	cast.arc(GLOW, 0.001, 0.262, 0.08, 0.07, 0.0, TAU, 10)
	_cone(cast, RED, 0.10, 0.25, 0.42, 0.03)
	_cone(cast, GLOW, -1.9, 0.01, -0.16, 0.15)
	_shell = _finish(cast)
	return _shell


## Splinters thrown up by the impact.
static func plume() -> ArrayMesh:
	if _plume:
		return _plume
	var cast := Cast.new()
	for i in 12:
		var ring := i % 3
		var around := Basis(Vector3.UP, TAU * i / 12.0)
		cast.frame = Transform3D(around * Basis(Vector3.RIGHT, 0.12 + 0.36 * ring), around.z * (0.12 + 0.26 * ring))
		_cone(cast, RED if ring == 1 else GLOW, 0.0, 0.15, 1.7 - 0.45 * ring, 0.01, 4)
	_plume = _finish(cast)
	return _plume


static func ground(radius: float) -> PlaneMesh:
	if not _ground:
		_ground = PlaneMesh.new()
		_ground.size = Vector2.ONE * radius * 2.0
	return _ground


static func _cone(cast: Cast, key: int, low: float, low_radius: float, high: float, high_radius: float, sides := 10) -> void:
	for i in sides:
		var a := Vector3(sin(TAU * i / sides), 0, cos(TAU * i / sides))
		var b := Vector3(sin(TAU * (i + 1) / sides), 0, cos(TAU * (i + 1) / sides))
		var top := Vector3.UP * high
		var foot := Vector3.UP * low
		cast._quad(key, top + a * high_radius, top + b * high_radius, foot + b * low_radius, foot + a * low_radius)


static func _disc(cast: Cast, key: int, at: Vector2, radius: float, front: float, depth: float) -> void:
	cast.frame = Transform3D(UPRIGHT, Vector3(at.x, at.y, 0))
	cast.arc(key, 0.001, radius, front, depth, PI / 8, TAU, 8)


## The mesh carries its material: one for all of them.
static func _finish(cast: Cast) -> ArrayMesh:
	var mesh := Smith.finish(cast)
	if not _skin:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://foes/hull.gdshader")
	mesh.surface_set_material(0, _skin)
	return mesh
