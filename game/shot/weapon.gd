extends Node3D
## Immediate XZ hit resolution. Tracers and sparks are cosmetic only.

signal impact(point: Vector3, piercing: bool)
signal discharged(piercing: bool)

const RANGE := 16.0
const HALF_WIDTH := 0.55
const WIDE_BEAM := 0.6
## Closer hits do not explode, so the cannon cannot clear a ring of enemies
## around a player who stands still.
const MIN_BLAST := 2.75
const CYAN := Color(0.05, 0.78, 1.0)
const GOLD := Color(1.0, 0.48, 0.035)
const PLASMA := Color(0.46, 0.21, 1.0)
const EMBER := Color(1.0, 0.071, 0.015)
const MUZZLE := Vector3.UP * 1.25
const HIT_HEIGHT := Vector3.UP * 0.8

@export var damage := 1
var _glyph := "弓"
var _upgraded := false
var _shots := 0
var _beam := BoxMesh.new()
var _cyan := _light(CYAN, 2.8)
var _gold := _light(GOLD, 4.0)
var _core := _light(Color(0.95, 1.0, 1.0), 2.1)
var _ribbon := PlaneMesh.new()
var _cyan_glow := _glow(CYAN)
var _gold_glow := _glow(GOLD)
var _laser_glow := _glow(PLASMA)
var _fire_glow := _glow(EMBER)
var _violet := _light(PLASMA, 4.2)
var _red := _light(EMBER, 4.0)


func _ready() -> void:
	_ribbon.size = Vector2.ONE


func _glow(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shot/flare.gdshader")
	m.set_shader_parameter("tint", color)
	return m


func configure(glyph: String) -> void:
	_glyph = glyph if glyph in ["光", "火"] else "弓"
	_upgraded = false
	_shots = 0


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
	# Evolution may occur synchronously in take_hit. Resolve this entire shot
	# with the loadout that fired it.
	var powered := _upgraded
	var laser := _glyph == "光"
	var cannon := _glyph == "火"
	var piercing := laser or (not cannon and powered and _shots % 3 == 0)
	discharged.emit(piercing)
	var hits_left := 3 if piercing else 1
	var half_width := HALF_WIDTH
	if laser:
		hits_left = 4 if powered else 2
		half_width = WIDE_BEAM if powered else HALF_WIDTH
	var targets: Array[Node3D] = []
	var side := aim.cross(Vector3.UP)
	origin.y = 0.0
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.is_queued_for_deletion() or not mob.has_method(&"take_hit"):
			continue
		var offset: Vector3 = mob.global_position - origin
		var along := offset.dot(aim)
		if along < 0.0 or along > RANGE or absf(offset.dot(side)) > half_width:
			continue
		targets.append(mob)
	targets.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.dot(aim) < b.global_position.dot(aim)
	)

	var end := origin + aim * RANGE
	var light := _gold if piercing else _cyan
	if laser:
		light = _violet
	elif cannon:
		light = _red
	for target in targets:
		# A prior hit can remove several enemies synchronously.
		if not is_instance_valid(target) or target.is_queued_for_deletion() or not target.is_in_group(&"mobs"):
			continue
		var point := target.global_position
		point.y = 0.0
		var direct_id := target.get_instance_id()
		target.call(&"take_hit", damage)
		_sparks(point + HIT_HEIGHT, light, piercing)
		impact.emit(point + HIT_HEIGHT, piercing)
		if cannon and point.distance_to(origin) >= MIN_BLAST:
			_blast(point, direct_id, powered)
		hits_left -= 1
		if hits_left == 0:
			end = origin + aim * (point - origin).dot(aim) if laser else point
			break
	_trace(origin + MUZZLE, end + HIT_HEIGHT, piercing, powered)


func _blast(center: Vector3, direct_id: int, powered: bool) -> void:
	var radius := 3.25 if powered else 2.25
	var remaining := 7 if powered else 4
	var nearby: Array[Node3D] = []
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.get_instance_id() == direct_id or not mob.has_method(&"take_hit"):
			continue
		if _distance_sq(center, mob) <= radius * radius:
			nearby.append(mob)
	nearby.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return _distance_sq(center, a) < _distance_sq(center, b)
	)
	for victim in nearby:
		if not is_instance_valid(victim) or victim.is_queued_for_deletion() or not victim.is_in_group(&"mobs"):
			continue
		var point := victim.global_position + HIT_HEIGHT
		victim.call(&"take_hit", damage)
		impact.emit(point, false)
		_sparks(point, _gold, false)
		remaining -= 1
		if remaining == 0:
			break
	_shockwave(center, radius, _red, 0.27)
	_shockwave(center, radius * 0.84, _gold, 0.21)
	_flash(center + HIT_HEIGHT, EMBER)


func _distance_sq(center: Vector3, target: Node3D) -> float:
	var offset := target.global_position - center
	return offset.x * offset.x + offset.z * offset.z


func _shockwave(point: Vector3, radius: float, light: Material, duration: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.outer_radius = 1.0
	torus.inner_radius = 0.95
	torus.rings = 48
	torus.ring_segments = 5
	ring.mesh = torus
	ring.material_override = light
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_position = point + Vector3.UP * 0.09
	ring.scale = Vector3.ONE * 0.15
	var expand := ring.create_tween()
	expand.tween_property(ring, "scale", Vector3(radius, 0.1, radius), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	expand.parallel().tween_property(ring, "transparency", 1.0, duration)
	expand.tween_callback(ring.queue_free)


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


func _trace(from: Vector3, to: Vector3, piercing: bool, powered: bool) -> void:
	var axis := (to - from).normalized()
	var length := from.distance_to(to)
	var lifetime := 0.21 if piercing else 0.14
	var width := 0.135 if piercing else 0.068
	var glow := _gold_glow if piercing else _cyan_glow
	if _glyph == "光":
		width = 0.28 if powered else 0.15
		glow = _laser_glow
		var filament := _streak((from + to) / 2.0, axis, width * 0.38, length, _cyan)
		var pulse := filament.create_tween()
		pulse.tween_property(filament, "scale", Vector3(0.001, 0.001, length), 0.115)
		pulse.tween_callback(filament.queue_free)
	elif _glyph == "火":
		width = 0.19
		glow = _fire_glow
	var beam := _streak((from + to) / 2.0, axis, width * 11.0, length, glow)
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


func _flash(point: Vector3, tint: Color) -> void:
	var flash := OmniLight3D.new()
	flash.light_color = tint
	flash.light_energy = 4.2
	flash.omni_range = 3.0
	add_child(flash)
	flash.global_position = point + Vector3.UP * 0.35
	var pulse := flash.create_tween()
	pulse.tween_property(flash, "light_energy", 0.0, 0.19)
	pulse.tween_callback(flash.queue_free)


func _sparks(point: Vector3, light: Material, piercing: bool) -> void:
	if piercing:
		_flash(point, PLASMA if _glyph == "光" else GOLD)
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
