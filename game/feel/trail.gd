extends MeshInstance3D
## A short trail of light behind the thrusters while the mech runs. Mechs without any leave it at their heels.
## Standing still the points fall together and nothing is left to see.

const LENGTH := 14 # The same in the shader.
const STEP := 0.026 # Seconds between two points: the trail is a third of a second long.
const HEELS: Array[Vector3] = [Vector3(-0.7, 0.3, 0.1), Vector3(0.7, 0.3, 0.1)]
const FULL := 6.0 # Metres per second.

var _app: Node
var _skin := ShaderMaterial.new()
var _points := PackedVector3Array()
var _chassis: Node3D
var _jets: Array[MeshInstance3D] = []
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
		_skin.set_shader_parameter(&"power", _power * 0.6)


## Another mech, another place to begin: the old trail is cut.
func _board(chassis: Node3D) -> void:
	_chassis = chassis
	_power = 0.0
	_jets.clear()
	for part: Node in chassis.find_children("Jet*", "MeshInstance3D", true, false):
		if part.mesh and _jets.size() < 2:
			_jets.append(part)
	var tint: Color = _app.pilot._lights.albedo_color.srgb_to_linear()
	_skin.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	for ribbon in 2:
		var start := _start(ribbon)
		for i in LENGTH:
			_points[ribbon * LENGTH + i] = start


func _start(ribbon: int) -> Vector3:
	if _jets.size() == 2 and is_instance_valid(_jets[ribbon]):
		return _jets[ribbon].global_transform * _jets[ribbon].mesh.get_aabb().get_center()
	return _app.pilot.global_position + HEELS[ribbon]
