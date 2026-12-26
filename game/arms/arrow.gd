extends "res://arms/arm.gd"
## 箭, the arrow box: a volley that seeks out the toughest enemies in reach. Arrows that are not needed for
## the first one go to the next.

const FLIGHT := Vector2(0.26, 0.030) # Seconds at least, and for each metre.
const BEAT := 0.045 # Between two arrows of a volley.
const MOST := 24

var _wait := 1.2
var _quiver: Array[Dictionary] = []
var _shafts: MultiMeshInstance3D
var _tails: MultiMeshInstance3D
var _air := ShaderMaterial.new()


func _label(at: int) -> String:
	return "box_%d" % at


func _prepare() -> void:
	_shafts = arms.flock("arrow", MOST)
	_tails = arms.flock("arrow", MOST)
	_tails.multimesh.mesh = _tail()
	_air.shader = preload("res://arms/tail.gdshader")
	_air.render_priority = 2
	_tails.material_override = _air
	add_child(_shafts)
	add_child(_tails)


## Two crossed ribbons, one metre long, that end at the feathers.
static func _tail() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for across: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		for corner: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(0, -1), Vector2(1, 1), Vector2(1, -1)]:
			tool.set_uv(corner)
			tool.add_vertex(across * corner.y * 0.16 - Vector3.BACK * corner.x)
	return tool.commit()


func _physics_process(delta: float) -> void:
	for arrow: Dictionary in _quiver.duplicate():
		arrow.age += delta
		if arms.standing(arrow.target):
			arrow.to = arrow.target.global_position * Vector3(1, 0, 1) + Vector3.UP * (1.0 if not &"GIRTH" in arrow.target else 1.8)
		if arrow.age >= arrow.life:
			_quiver.erase(arrow)
			_land(arrow)
	_wait -= delta
	if _wait > 0.0:
		return
	var targets := _tough(stats.arrows)
	if targets.is_empty():
		_wait = 0.15
		return
	_wait = stats.period
	kick = 1.0
	arms.cue.emit("arm_arrow")
	var tint: int = arms.dye()
	for i in targets.size():
		var to: Vector3 = targets[i].global_position
		var fan := (i + 0.5) / targets.size() * 2.0 - 1.0
		_quiver.append({"target": targets[i], "from": mouth(), "to": to, "age": -BEAT * i, "tint": tint,
			"life": FLIGHT.x + FLIGHT.y * mouth().distance_to(to), "bow": Vector3(fan * 2.2, 1.5 - absf(fan) * 0.6, 0)})


## One target for each arrow: the enemy with the most health gets as many as it needs.
func _tough(count: int) -> Array[Node3D]:
	var center: Vector3 = arms.pilot.global_position
	var ranked := []
	for mob: Node3D in arms.foes(center, stats.reach):
		ranked.append([health(mob), arms.gap(center, mob), mob])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var each := maxf(1.0, arms.power() * stats.share)
	var targets: Array[Node3D] = []
	while targets.size() < count and ranked:
		for entry: Array in ranked:
			for i in ceili(entry[0] / each):
				if targets.size() < count:
					targets.append(entry[2])
	return targets


static func health(mob: Node3D) -> float:
	for key: StringName in [&"hp", &"current_hp", &"_hp"]:
		if key in mob:
			return maxf(1.0, mob.get(key))
	return 1.0


func _land(arrow: Dictionary) -> void:
	var stage: Stage = arms.stage
	var target: Variant = arrow.target
	if not arms.standing(target): # Whoever stands there now.
		var near: Array[Node3D] = arms.foes(arrow.to, 1.4)
		target = near[0] if near else null
	stage.dye = arrow.tint
	stage.flare(Stage.STAR, arrow.to, 0.7 * arms.room(arrow.to), 0.14, arrow.to - arrow.from)
	stage.spray(Stage.GOLD, arrow.to, 6.0, 0.25, 4, Vector3.UP)
	stage.dye = 0
	if target:
		arms.hit(target, stats.share)


func _pose(_delta: float) -> void:
	var shown := 0
	for arrow: Dictionary in _quiver:
		if arrow.age < 0.0 or shown == MOST:
			continue
		var t := clampf((arrow.age + Engine.get_physics_interpolation_fraction() / 60.0) / arrow.life, 0.0, 1.0)
		t = t * t * 0.45 + t * 0.55 # Falls faster than it rises.
		var a: Vector3 = arrow.from
		var b: Vector3 = arrow.from + arrow.bow
		var c: Vector3 = arrow.to + Vector3(arrow.bow.x * 0.35, 2.2, 0)
		var at := a.bezier_interpolate(b, c, arrow.to, t)
		var way := a.bezier_derivative(b, c, arrow.to, t)
		if way.length_squared() < 0.01:
			continue
		var form := Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.99 else Vector3.BACK, true), at)
		_shafts.multimesh.set_instance_transform(shown, form)
		_tails.multimesh.set_instance_transform(shown, form.translated_local(Vector3.BACK * -0.55).scaled_local(Vector3(1, 1, minf(1.6, at.distance_to(a) * 0.6))))
		shown += 1
	_shafts.multimesh.visible_instance_count = shown
	_tails.multimesh.visible_instance_count = shown
	_shafts.visible = shown > 0
	_tails.visible = shown > 0
	if _quiver:
		_air.set_shader_parameter(&"element", _quiver[0].tint)
