extends "res://boss/blow.gd"
## The breath of the dragon: a marked fan of the board, then a jet of fire that sweeps over it from one edge to the
## other. Close to its chin and behind the jet nobody is hurt.

const NEAR := 3.2
const FAR := 17.0
## Half the angle of the fan and of the jet.
const HALF := 0.66
const JET := 0.11
const SWEEP := 1.05
const STEPS := 20
var heading := 0.0
var way := 1.0
## Where the fire leaves the mouth. The dragon moves it.
var mouth := Vector3.ZERO
var _angle := 0.0
var _before := 0.0
var _mark := _paint(preload("res://dragon/fan.gdshader"))
var _over := _paint(preload("res://dragon/over.gdshader"))
var _fire := _paint(preload("res://dragon/jet.gdshader"))
var _jet: MeshInstance3D


func _init() -> void:
	super()
	var fan := _fan()
	_layer(fan, _mark).position.y = 0.058
	_layer(fan, _over).position.y = 0.058
	_over.set_shader_parameter("shape", 1)
	_over.set_shader_parameter("size", Vector2(NEAR, FAR))
	_over.set_shader_parameter("angle", HALF)
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 14
	tube.rings = 14
	tube.cap_top = false
	tube.cap_bottom = false
	tube.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 30, 80)) # The shader bends it from the mouth over the board.
	_jet = _layer(tube, _fire)
	_jet.top_level = true
	_fire.render_priority = 1


## In the plane of the board around the origin, UV = (from edge to edge, from near to far).
static func _fan() -> ArrayMesh:
	var spots := PackedVector3Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var ray := Vector3(cos((2.0 * t - 1.0) * HALF), 0, sin((2.0 * t - 1.0) * HALF))
		spots.append_array([ray * NEAR, ray * FAR])
		uvs.append_array([Vector2(t, 0), Vector2(t, 1)])
		if i:
			var k := 2 * i
			order.append_array([k - 2, k - 1, k, k, k - 1, k + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	var fan := ArrayMesh.new()
	fan.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return fan


## turn: 1 sweeps clockwise as seen from above, -1 the other way.
func begin(at: Vector3, target: Vector3, turn: float, seconds: float) -> void:
	heading = atan2(target.z - at.z, target.x - at.x)
	way = turn
	_angle = -HALF
	_before = -HALF
	global_transform = Transform3D(Basis(Vector3.UP, -heading), Vector3(at.x, 0, at.z))
	_mark.set_shader_parameter("way", way)
	_jet.global_transform = Transform3D.IDENTITY
	_start(seconds)


func burning() -> bool:
	return live and age >= warning and not struck


## The point at which the jet reaches the board, and before that the edge at which it will begin.
func aim() -> Vector3:
	return global_position + _ray() * 7.0


func _ray() -> Vector3:
	var angle := heading + _angle * way
	return Vector3(cos(angle), 0, sin(angle))


## True in every tick in which the fire sweeps.
func advance(delta: float, _target: Vector3) -> bool:
	age += delta
	var was := struck
	_before = _angle
	_angle = lerpf(-HALF, HALF, clampf((age - warning) / SWEEP, 0.0, 1.0))
	struck = age >= warning + SWEEP
	if age >= warning + SWEEP + LIFE:
		stop()
	_draw(age - warning)
	return age >= warning and not was


func covers(point: Vector3, margin := 0.0) -> bool:
	return _within(point, _before - JET, _angle + JET, margin)


func threatens(point: Vector3, margin := 0.0) -> bool:
	return live and not struck and _within(point, _angle - JET, HALF + JET, margin)


func _within(point: Vector3, first: float, last: float, margin: float) -> bool:
	var offset := Vector2(point.x - global_position.x, point.z - global_position.z)
	var far := offset.length()
	if far < NEAR - margin or far > FAR + margin:
		return false
	var angle := angle_difference(heading, offset.angle()) * way
	var room := margin / maxf(far, 0.5)
	return angle >= first - room and angle <= last + room


func _draw(since: float) -> void:
	var gone := clampf((since - SWEEP) / LIFE, 0.0, 1.0)
	_mark.set_shader_parameter("progress", 1.0 + since / warning if since < 0.0 else 1.0 + gone)
	_mark.set_shader_parameter("swept", _angle / HALF * 0.5 + 0.5 if since >= 0.0 else -1.0)
	_mark.set_shader_parameter("clock", age)
	_over.set_shader_parameter("progress", 1.0 + since / warning if since < 0.0 else 1.0 + minf(1.0, since / SWEEP))
	_jet.visible = since >= 0.0
	_fire.set_shader_parameter("mouth", mouth)
	var ray := _ray()
	_fire.set_shader_parameter("root", global_position)
	_fire.set_shader_parameter("ray", Vector2(ray.x, ray.z))
	_fire.set_shader_parameter("reach", FAR * smoothstep(-0.05, 0.22, since))
	_fire.set_shader_parameter("clock", age)
	_fire.set_shader_parameter("strength", 1.0 - smoothstep(0.0, 0.5, gone))
