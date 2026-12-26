extends "res://arms/arm.gd"
## 月, the wheel of crescents: blades that circle the mech and cut whoever comes close.

const PACE := 8.5 # Metres a second along the circle.
const EDGE := 0.62 # Half of a blade.
const REST := 0.55 # Seconds until the same enemy can be cut again.
const HIGH := 0.62 # Below the character, above the warnings.

var _angle := 0.0
var _drawn := 0.0
var _cuts := {} # Enemy: when it can be cut again.
var _clock := 0.0
var _spread := 0.0 # The circle opens from the middle.
var _blades: MultiMeshInstance3D
var _trail := MeshInstance3D.new()
var _air := ShaderMaterial.new()
var _tint := 0
var _skip := false


func _label(at: int) -> String:
	return "moon_%d" % at


func _prepare() -> void:
	_blades = arms.flock("blade", 4)
	_air.shader = preload("res://arms/trail.gdshader")
	_air.render_priority = -3 # Below every warning.
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.6 # In radii.
	_trail.mesh = plane
	_trail.material_override = _air
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	add_child(_blades)


func _refit() -> void:
	_spread = 0.0
	_blades.multimesh.visible_instance_count = stats.blades


func _physics_process(delta: float) -> void:
	_clock += delta
	_spread = move_toward(_spread, 1.0, delta * 2.5)
	var before := _angle
	_angle = fposmod(_angle + PACE / stats.radius * delta, TAU)
	_drawn = before
	_skip = not _skip # A blade moves a quarter of a metre in two ticks, so every second one is enough.
	if _skip or _spread < 1.0 or arms.hidden():
		return
	var center: Vector3 = arms.pilot.global_position * Vector3(1, 0, 1)
	var cut := false
	for mob: Node3D in arms.foes(center, stats.radius + EDGE):
		if _cuts.get(mob.get_instance_id(), 0.0) > _clock or not arms.standing(mob):
			continue
		for i in stats.blades:
			if arms.gap(center + _spot(_angle, i), mob) <= EDGE + 0.2:
				_cuts[mob.get_instance_id()] = _clock + REST
				_cut(mob, center)
				cut = true
				break
	if cut:
		kick = maxf(kick, 0.4)
		arms.cue.emit("arm_moon")
	if _cuts.size() > 200:
		for key: int in _cuts.keys():
			if _cuts[key] < _clock:
				_cuts.erase(key)


func _spot(angle: float, blade: int) -> Vector3:
	var turn: float = angle + TAU * blade / stats.blades
	return Vector3(sin(turn), 0, cos(turn)) * stats.radius


func _cut(mob: Node3D, center: Vector3) -> void:
	var stage: Stage = arms.stage
	var at := mob.global_position * Vector3(1, 0, 1)
	var way := (at - center).cross(Vector3.DOWN).normalized() # Where the blade is going.
	_tint = arms.dye()
	stage.dye = _tint
	stage.flare(Stage.SLASH, at + Vector3.UP * 0.8, 0.7 * stage.room(&"moon"), 0.14, way)
	stage.spray(Stage.JADE, at + Vector3.UP * 0.7, 6.0, 0.25, 4, way + Vector3.UP * 0.4)
	stage.dye = 0
	arms.hit(mob, stats.share)


func _pose(_delta: float) -> void:
	var shown: bool = not arms.hidden()
	_blades.visible = shown
	_trail.visible = shown
	if not shown:
		return
	var center: Vector3 = arms.pilot.global_position * Vector3(1, 0, 1)
	var angle := lerp_angle(_drawn, _angle, Engine.get_physics_interpolation_fraction())
	var open := 1.0 - pow(1.0 - _spread, 3.0)
	for i in stats.blades:
		var spot := _spot(angle, i) * open
		var turn: float = angle + TAU * i / stats.blades
		# The front horn leads, the plane leans a little so that the camera sees the face.
		var form := Basis(Vector3.UP, turn + 0.75) * Basis(Vector3.RIGHT, 0.10)
		_blades.multimesh.set_instance_transform(i, Transform3D(form.scaled(Vector3.ONE * maxf(0.05, open)), center + spot + Vector3.UP * HIGH))
	_trail.position = center + Vector3.UP * (HIGH - 0.03)
	_trail.scale = Vector3.ONE * maxf(0.05, stats.radius * open)
	_air.set_shader_parameter(&"heading", angle)
	_air.set_shader_parameter(&"blades", float(stats.blades))
	_air.set_shader_parameter(&"wide", 0.42 / stats.radius)
	_air.set_shader_parameter(&"element", 0 if _tint == 4 else _tint) # Red near the ground only means danger.
