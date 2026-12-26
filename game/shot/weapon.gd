extends Node3D
## Immediate XZ hit resolution. Tracers and sparks are cosmetic only.

signal impact(point: Vector3, piercing: bool)
signal discharged(piercing: bool)

const RANGE := 16.0
const HALF_WIDTH := 0.55
const CYAN := Color(0.05, 0.78, 1.0)
const GOLD := Color(1.0, 0.48, 0.035)
const MUZZLE := Vector3.UP * 1.25
const HIT_HEIGHT := Vector3.UP * 0.8

@export var damage := 1
var _upgraded := false
var _shots := 0
var _beam := BoxMesh.new()
var _cyan := _light(CYAN, 2.8)
var _gold := _light(GOLD, 4.0)
var _core := _light(Color(0.95, 1.0, 1.0), 2.1)
var _ribbon := PlaneMesh.new()
var _cyan_glow := _glow(CYAN)
var _gold_glow := _glow(GOLD)


func _ready() -> void:
	_ribbon.size = Vector2.ONE


func _glow(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shot/flare.gdshader")
	m.set_shader_parameter("tint", color)
	return m


func upgrade() -> void:
	if _upgraded:
		return
	_upgraded = true
	_shots = 0


func shoot(origin: Vector3, direction: Vector3) -> void:
	var aim := Vector3(direction.x, 0.0, direction.z).normalized()
	if aim == Vector3.ZERO:
		return
	_shots += 1
	var piercing := _upgraded and _shots % 3 == 0
	discharged.emit(piercing)
	var hits_left := 3 if piercing else 1
	var targets: Array[Node3D] = []
	var side := aim.cross(Vector3.UP)
	origin.y = 0.0
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.is_queued_for_deletion() or not mob.has_method(&"take_hit"):
			continue
		var offset: Vector3 = mob.global_position - origin
		var along := offset.dot(aim)
		if along < 0.0 or along > RANGE or absf(offset.dot(side)) > HALF_WIDTH:
			continue
		targets.append(mob)
	targets.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.dot(aim) < b.global_position.dot(aim)
	)

	var end := origin + aim * RANGE
	var light := _gold if piercing else _cyan
	for target in targets:
		# A prior hit can remove several enemies synchronously.
		if not is_instance_valid(target) or target.is_queued_for_deletion() or not target.is_in_group(&"mobs"):
			continue
		var point := target.global_position
		point.y = 0.0
		target.call(&"take_hit", damage)
		_sparks(point + HIT_HEIGHT, light, piercing)
		impact.emit(point + HIT_HEIGHT, piercing)
		hits_left -= 1
		if hits_left == 0:
			end = point
			break
	_trace(origin + MUZZLE, end + HIT_HEIGHT, light, piercing)


func _light(color: Color, strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = strength
	return m


func _streak(point: Vector3, axis: Vector3, width: float, length: float,
		light: Material) -> MeshInstance3D:
	var shaft := MeshInstance3D.new()
	shaft.mesh = _beam
	shaft.material_override = light
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)
	var up := Vector3.RIGHT if absf(axis.y) > 0.99 else Vector3.UP
	shaft.global_transform = Transform3D(Basis.looking_at(axis, up), point)
	shaft.scale = Vector3(width, width, length)
	return shaft


func _trace(from: Vector3, to: Vector3, light: Material, piercing: bool) -> void:
	var axis := (to - from).normalized()
	var length := from.distance_to(to)
	var lifetime := 0.21 if piercing else 0.14
	var width := 0.135 if piercing else 0.068
	var beam := _streak((from + to) / 2.0, axis, width * 11.0, length,
			_gold_glow if piercing else _cyan_glow)
	beam.mesh = _ribbon
	var fade := beam.create_tween()
	fade.tween_property(beam, "scale", Vector3(0.001, 0.001, length), lifetime)
	fade.tween_callback(beam.queue_free)

	# A bright core races down the beam independently of the damage tick.
	var core_length := minf(length * 0.6, 1.9)
	var core := _streak(from + axis * core_length * 0.5, axis, width * 1.22, core_length, _core)
	var travel := core.create_tween()
	travel.tween_property(core, "global_position", to - axis * core_length * 0.5, 0.064)
	travel.tween_callback(core.queue_free)


func _sparks(point: Vector3, light: Material, piercing: bool) -> void:
	if piercing:
		var flash := OmniLight3D.new()
		flash.light_color = GOLD
		flash.light_energy = 4.2
		flash.omni_range = 3.0
		add_child(flash)
		flash.global_position = point + Vector3.UP * 0.35
		var pulse := flash.create_tween()
		pulse.tween_property(flash, "light_energy", 0.0, 0.19)
		pulse.tween_callback(flash.queue_free)
	var count := 9 if piercing else 5
	var radius := 0.95 if piercing else 0.66
	for i in count:
		var angle := TAU * i / count + _shots
		var axis := Vector3(sin(angle), sin(angle * 3.0) + 0.32, cos(angle)).normalized()
		var spark := _streak(point, axis, 0.049, 0.3, _core if i % 3 == 0 else light)
		var tween := spark.create_tween()
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "global_position", point + axis * radius, 0.18)
		tween.parallel().tween_property(spark, "scale", Vector3.ONE * 0.002, 0.18)
		tween.tween_callback(spark.queue_free)
