extends RefCounted
## The body of 卒. One hard surface mesh, baked once and shared by every wingman.

const Cast := preload("res://core/forge/casting.gd")
const INK := 0
const SHELL := 3
const JADE := 6
const PALE := Color("7df2c4")
# From, to, width, in metres around the middle of the 1.42 m high glyph.
const STROKES := [
	[Vector2(0,.63), Vector2(0,.56), .17],
	[Vector2(-.55,.41), Vector2(.55,.41), .16],
	[Vector2(-.27,.31), Vector2(-.53,-.03), .13],
	[Vector2(-.33,.15), Vector2(-.15,-.03), .13],
	[Vector2(.30,.31), Vector2(.11,-.03), .13],
	[Vector2(.28,.15), Vector2(.53,-.03), .13],
	[Vector2(-.66,-.26), Vector2(.66,-.26), .18],
	[Vector2(0,-.14), Vector2(0,-.62), .19],
]
const JOINTS := [Vector2(-.55,.41), Vector2(.55,.41), Vector2(-.66,-.26), Vector2(.66,-.26)]

static var _body: ArrayMesh
static var _ring: ArrayMesh


static func body() -> ArrayMesh:
	if not _body:
		var cast := Cast.new()
		for line: Array in STROKES:
			_stroke(cast, line[0], line[1], line[2])
		for joint: Vector2 in JOINTS:
			_disc(cast, joint, .10)
		_disc(cast, Vector2(0,-.26), .155)
		_body = _bake(cast)
		var enamel := StandardMaterial3D.new()
		enamel.albedo_color = PALE
		enamel.metallic = .25
		enamel.roughness = .38
		_body.surface_set_material(1, enamel)
	return _body


# Marks the place on the ground, so a friend is told apart from above.
static func ring() -> ArrayMesh:
	if not _ring:
		var cast := Cast.new()
		for i in 4:
			cast.arc(JADE, .60, .64, .035, .01, i*PI/2 + .12, PI/2 - .24, 10)
		_ring = _bake(cast)
	return _ring


# The jig stands plates upright: their top faces the camera, X runs along the stroke.
static func _stroke(cast: Cast, a: Vector2, b: Vector2, width: float) -> void:
	var axis := (b-a).normalized()
	var mid := (a+b)*.5
	var length := a.distance_to(b)
	cast.frame = Transform3D(Vector3(axis.x,axis.y,0), Vector3.BACK, Vector3(axis.y,-axis.x,0), Vector3(mid.x,mid.y,0))
	cast.plate(INK, Vector3.ZERO, Vector3(length+width,.22,width), width*.3, .02)
	# Armour in short plates. The dark joints between them keep it mechanical.
	var count := maxi(1, roundi(length/.42))
	var span := (length+width*.6) / count
	for i in count:
		cast.plate(SHELL, Vector3((i+.5)*span - (length+width*.6)*.5,.12,0), Vector3(span-.03,.05,width*.72), width*.2, .015)
	cast.plate(JADE, Vector3.UP*.148, Vector3(length*.8,.012,width*.16))


static func _disc(cast: Cast, at: Vector2, radius: float) -> void:
	cast.frame = Transform3D(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN, Vector3(at.x,at.y,0))
	cast.arc(INK, .001, radius, .15, .28, 0, TAU, 8)
	cast.arc(SHELL, radius*.55, radius*.86, .175, .04, 0, TAU, 8)
	cast.arc(JADE, .001, radius*.42, .17, .03, 0, TAU, 8)


static func _bake(cast: Cast) -> ArrayMesh:
	var bench := Node3D.new()
	var mesh: ArrayMesh = cast.bake(bench).mesh
	bench.free()
	return mesh
