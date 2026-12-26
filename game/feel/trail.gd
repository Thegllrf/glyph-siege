extends MeshInstance3D
## Two short trails of light at the heels while the mech runs, one on each side of its way. Low above the
## ground, because at the height of the thrusters the mech itself hides them.

const LENGTH := 14 # The same in the shader.
const STEP := 0.042 # Seconds between two points: the trail is half a second long.
const HEIGHT := 0.22
const APART := 0.62 # From the middle of the mech.
const FULL := 6.0 # Metres per second.

var _app: Node
var _skin := ShaderMaterial.new()
var _points := PackedVector3Array()
var _chassis: Node3D
var _way := Vector3.ZERO
var _wait := 0.0
var _power := 0.0
var _last := Vector3.ZERO


func _init(app: Node) -> void:
	_app = app
	top_level = true
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(40, 6, 40))
	_skin.shader = preload("res://feel/trail.gdshader")
	_skin.render_priority = -6 # Under every warning.
	material_override = _skin
	_points.resize(2 * LENGTH)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ribbon in 2:
		for i in LENGTH - 1:
			for corner: Vector2i in [Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, -1), Vector2i(1, 1)]:
				tool.set_uv(Vector2(i + corner.x, corner.y))
				tool.set_uv2(Vector2(ribbon, 0))
				tool.add_vertex(Vector3.ZERO)
	mesh = tool.commit()


func _process(delta: float) -> void:
	if _app.chassis != _chassis:
		_board(_app.chassis)
	var here: Vector3 = _app.pilot.global_position
	var speed := here.distance_to(_last) / maxf(delta, 0.001)
	if speed > 1.0:
		_way = _way.lerp((here - _last).normalized(), 1.0 - exp(-14.0 * delta))
	_last = here
	if speed > 40.0: # Put somewhere else, not run there.
		_board(_chassis)
		speed = 0.0
	_power = move_toward(_power, clampf((speed - 1.5) / (FULL - 1.5), 0.0, 1.0), 5.0 * delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = maxf(_wait + STEP, 0.0)
		for i in range(2 * LENGTH - 1, 0, -1):
			if i != LENGTH:
				_points[i] = _points[i - 1]
	for ribbon in 2:
		_points[ribbon * LENGTH] = _start(ribbon)
	visible = _power > 0.01
	if visible:
		_skin.set_shader_parameter(&"points", _points)
		_skin.set_shader_parameter(&"power", _power * 0.95)


## Another mech, another place to begin: the old trail is cut.
func _board(chassis: Node3D) -> void:
	_chassis = chassis
	_power = 0.0
	var tint: Color = _app.pilot._lights.albedo_color.srgb_to_linear()
	_skin.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	for ribbon in 2:
		var start := _start(ribbon)
		for i in LENGTH:
			_points[ribbon * LENGTH + i] = start


func _start(ribbon: int) -> Vector3:
	var side := Vector3(-_way.z, 0.0, _way.x) * APART * (2 * ribbon - 1)
	return _app.pilot.global_position + side + Vector3.UP * HEIGHT
