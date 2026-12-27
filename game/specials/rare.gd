extends Node3D
## All dangerous events advance on the physics clock. Tweens only draw effects.
signal destroyed
signal escaped
signal contact
signal changed(glyph: String)
signal cue(id: String)

const Factory := preload("res://glyph/factory.gd")
const Rig := preload("res://specials/rare_rig.gd")
const MAX_AGE := 14.0
const WATER := Color(0.07, 0.72, 1.0)
const FLAME := Color(1.0, 0.34, 0.045)
const GOLD := Color(1.0, 0.78, 0.17)
const ROUGE := Color(1.0, 0.30, 0.56) # Red and orange on the ground mean danger.
const HP := {"奶奶": 3, "熙": 5, "区": 2, "雨": 4, "鸡": 2}
const RAIN_RADIUS := 1.05
const HOP_RADIUS := 1.15
const DROP_TIME := 0.26 # A drop is seen for so long before it hits the ground.

static var _haze: StandardMaterial3D
static var _clear: ShaderMaterial # Of the falling drops.
static var _cone_mesh: ArrayMesh
static var _disc_mesh: ArrayMesh

var alive := false
var glyph := ""
var current_hp: int:
	get: return _hp
var max_hp: int:
	get: return HP.get(glyph, 0)
var guarded: bool:
	get: return alive and _clock < _protection and (glyph not in ["熙", "雨"] or _hp == 1)
var _target: Node3D
var _model: Node3D
var _hp := 0
var pecking := false ## While 鸡 lands on the player and hits.
var _age := 0.0
var _clock := 0.0
var _protection := 0.0
var _direction := Vector3.ZERO
var _origin := Vector3.ZERO
var _destination := Vector3.ZERO
var _step := 0
var _rings: Array[MeshInstance3D] = []
var _spark: MeshInstance3D
var _beam: MeshInstance3D
var _pool: MeshInstance3D
var _drop: MeshInstance3D


static func _static_init() -> void:
	if DisplayServer.get_name() != "headless":
		_prepare.call_deferred()


# Draws a body and the effects once, too small to see, as soon as there is a camera. Otherwise the shaders would
# be built when the first rare enemy arrives, and the game would stand still for that long.
static func _prepare() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	while tree and not tree.root.get_camera_3d():
		await tree.process_frame
	var stand := Node3D.new()
	tree.root.get_camera_3d().add_child(stand)
	stand.position.z = -6.0
	var pieces := [Rig.new("鸡")]
	for paint: Material in [_flat(GOLD), _faded(_flat(GOLD)), _water(), null]:
		var fx := MeshInstance3D.new()
		fx.mesh = SphereMesh.new() if paint else _cone()
		fx.material_override = paint
		fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pieces.append(fx)
	for body: Node3D in pieces:
		stand.add_child(body)
		body.scale = Vector3.ONE * 0.002
	for i in 4:
		await tree.process_frame
	if is_instance_valid(stand):
		stand.queue_free()


func deploy(text: String, target: Node3D) -> void:
	assert(text in HP)
	_target = target
	_age = 0.0
	alive = true
	set_physics_process(true)
	add_to_group(&"mobs")
	global_position = _bounded(global_position)
	_enter_form(text)


func _enter_form(text: String) -> void:
	_clear_form()
	glyph = text
	_hp = HP[text]
	_clock = 0.0
	_step = 0
	_origin = global_position
	_protection = 0.0
	_model = Rig.new(text) if text in Rig.NODES else Factory.make(text)
	add_child(_model)
	if _target.has_method(&"register_foe"):
		_target.register_foe(_model) # Only tilts the body with the camera.
	_model.scale = Vector3.ONE * 0.22
	_model.create_tween().tween_property(_model, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	match text:
		"奶奶":
			_protection = 0.65
			_direction = (_target.global_position - global_position).normalized()
			if _direction.is_zero_approx():
				_direction = Vector3.RIGHT
		"熙":
			_lamps(0)
			_protection = 2.85
			for i in 0 if _model is Rig else 3: # Its machine has a fan of blades instead.
				var rim := _ring(Vector3.UP * 1.30, 1.42 + i * 0.17, FLAME, false)
				rim.rotation.x = PI * 0.5 - 0.42
				rim.position.z = -0.42 - i * 0.12
				_rings.append(rim)
			_beam = _glow(_cone())
			_pool = _glow(_disc())
			_show_off()
		"雨":
			_lamps(4)
			_protection = 2.35
			_warn_rain()
		"区":
			_protection = 1.6
			_direction = Vector3(1 if _origin.x <= 0 else -1, 0, 1 if _origin.z <= 0 else -1)
		"鸡":
			_protection = 1.85


func _clear_form() -> void:
	_rings.clear()
	_drop = null
	for child in get_children():
		remove_child(child)
		child.queue_free()


func retire() -> void:
	alive = false
	set_physics_process(false)
	if is_in_group(&"mobs"):
		remove_from_group(&"mobs")
	_clear_form()


func _finish(killed: bool) -> void:
	if _model is Rig: # The body stays a second longer than the enemy.
		_model.reparent(get_parent())
		_model.leave(killed)
	retire()
	if killed:
		destroyed.emit()
	else:
		escaped.emit()
	queue_free()


func take_hit(amount: int) -> void:
	if not alive or amount <= 0 or guarded:
		return
	var shell := glyph in ["熙", "雨"]
	# Hold the last plate until the first attack has played. A final shot
	# then breaks it immediately, even if another volley is in progress.
	var floor_hp := 1 if _clock < _protection else 0
	_hp = maxi(floor_hp, _hp - amount)
	if glyph == "雨":
		_lamps(_hp)
		if _hp > 0:
			_smear()
	if _hp > 0:
		if _model is Rig:
			_model.hurt()
		_model.scale = Vector3.ONE * 1.11
		_model.create_tween().tween_property(_model, "scale", Vector3.ONE, 0.1)
	elif shell:
		var hot := glyph == "熙"
		if _model is Rig: # The armour flies off on its own.
			_model.reparent(get_parent())
			_model.burst()
		_enter_form("区" if hot else "鸡")
		_burst(ROUGE if hot else WATER)
		cue.emit("boom")
		changed.emit(glyph)
	else:
		_finish(true)


func _lamps(count: int) -> void:
	if _model.has_method("set_lamps"):
		_model.call("set_lamps", count)


func _bounded(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -14, 14), 0.0, clampf(p.z, -14, 14))


func _physics_process(delta: float) -> void:
	if not alive or get_tree().paused:
		return
	_age += delta
	_clock += delta
	if _age >= MAX_AGE or not is_instance_valid(_target):
		_finish(false)
		return
	var player := _target.global_position
	player.y = 0
	if _model is Rig:
		_model.gaze = player
		_model.clock = _clock
		_model.wear = 1.0 - float(_hp) / max_hp
	match glyph:
		"奶奶":
			var away := global_position - player
			var evade := away.normalized() * 2.6 if away.length() < 3.9 else Vector3.ZERO
			if away.length() < 3.9:
				evade += _direction.cross(Vector3.UP) * 2.0
			var next := global_position + (_direction * 3.1 + evade) * delta
			if _bounded(next) != next:
				if _age > 4.0:
					_finish(false)
					return
				_direction = -global_position.normalized()
			global_position = _bounded(next)
			_model.rotation.z = 0.1 * sin(_clock * 7.0)
		"熙":
			_charge(player)
		"雨":
			_rain(player)
		"区":
			_escape_frame(delta)
		"鸡":
			_hops(player)


func _charge(player: Vector3) -> void:
	if _step == 0:
		var charge := minf(_clock / 2.0, 1.0)
		_lamps(mini(4, 1 + int(_clock / 0.42)))
		for i in _rings.size():
			_rings[i].scale = Vector3.ONE * clampf(charge * 2.3 - i * 0.32, 0.04, 1.0)
		_show_off()
		if _clock < 2.0:
			return
		_step = 1
		_beam.hide()
		_pool.hide()
		for rim in _rings:
			rim.hide()
		_destination = global_position + (player - global_position).limit_length(2.7)
		_spark = _orb(FLAME, 0.085)
		_origin = _model.muzzle() if _model is Rig else global_position + Vector3.UP * 1.3
	if _step == 1:
		var t := clampf((_clock - 2.0) / 0.8, 0.0, 1.0)
		_spark.global_position = _origin.lerp(_destination, t) + Vector3.UP * 0.42 * sin(PI * t)
		if t >= 1.0:
			_step = 2
			_spark.queue_free()
			cue.emit("spark")


# The spotlight wanders over the board, finds 熙 and stays on it. Not a real lamp: that would make the
# compatibility renderer build every shader in view a second time.
func _show_off() -> void:
	var found := smoothstep(0.0, 1.0, _clock / 1.4)
	var spot := global_position + Vector3(cos(_clock * 3.4), 0.0, sin(_clock * 3.4)) * 3.4 * (1.0 - found) + Vector3.UP * 0.06
	var from := global_position + Vector3(0.0, 7.5, -2.0)
	_pool.global_position = spot
	_pool.scale = Vector3.ONE * lerpf(1.2, 1.9, found)
	_beam.global_transform = Transform3D(Basis.looking_at(spot - from), from)
	_beam.scale = Vector3(_pool.scale.x, _pool.scale.x, from.distance_to(spot))


func _glow(mesh: Mesh) -> MeshInstance3D:
	var fx := MeshInstance3D.new()
	fx.mesh = mesh
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.top_level = true
	add_child(fx)
	return fx


# Light that only adds to what is behind it and is strongest where the vertex colour says so.
static func _light(corners: Array) -> ArrayMesh:
	if not _haze:
		_haze = StandardMaterial3D.new()
		_haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_haze.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_haze.cull_mode = BaseMaterial3D.CULL_DISABLED
		_haze.vertex_color_use_as_albedo = true
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Array in corners:
		tool.set_color(Color(GOLD, corner[1]))
		tool.add_vertex(corner[0])
	tool.set_material(_haze)
	return tool.commit()


# From the origin along -Z, one long and one wide at its end.
static func _cone() -> ArrayMesh:
	if not _cone_mesh:
		var corners := []
		for i in 28:
			for j: int in [i, i + 1]:
				corners.append([Vector3(cos(TAU * j / 28.0), sin(TAU * j / 28.0), -1.0), 0.0])
			corners.append([Vector3.ZERO, 0.13])
		_cone_mesh = _light(corners)
	return _cone_mesh


static func _disc() -> ArrayMesh:
	if not _disc_mesh:
		var corners := []
		for i in 28:
			var a := Vector3(cos(TAU * i / 28.0), 0.0, sin(TAU * i / 28.0))
			var b := Vector3(cos(TAU * (i + 1) / 28.0), 0.0, sin(TAU * (i + 1) / 28.0))
			corners += [[Vector3.ZERO, 0.34], [a * 0.8, 0.26], [b * 0.8, 0.26], [a * 0.8, 0.26], [a, 0.0], [b, 0.0], [a * 0.8, 0.26], [b, 0.0], [b * 0.8, 0.26]]
		_disc_mesh = _light(corners)
	return _disc_mesh


func _warn_rain() -> void:
	var center := _target.global_position
	var sx := 1.0 if center.x <= 0.0 else -1.0
	var sz := 1.0 if center.z <= 0.0 else -1.0
	for offset in [Vector3.ZERO, Vector3(sx, 0, 0), Vector3(0, 0, sz), Vector3(sx, 0, sz)]:
		var point := _bounded(center + offset * 2.45)
		_rings.append(_ring(point + Vector3.UP * 0.075, RAIN_RADIUS, WATER))
	cue.emit("rain")


func _rain(player: Vector3) -> void:
	if _clock >= 3.8:
		_clock = 0.0
		_protection = 0.0
		_step = 0
		_rings.clear()
		_warn_rain()
	if _step >= 4:
		return
	var left := 1.05 + 0.4 * _step - _clock
	var rim := _rings[_step]
	rim.scale.y = 1.0 + 3.0 * clampf(1.0 - left * 3.0, 0, 1)
	if left > 0.0:
		_fall_drop(rim.global_position, left / DROP_TIME)
		return
	if _drop:
		_drop.queue_free()
		_drop = null
	var point := rim.global_position
	point.y = 0
	_step += 1
	rim.queue_free()
	_splash(point)
	if player.distance_to(point) <= RAIN_RADIUS:
		contact.emit()


# `share` runs from 1, high above the mark, to 0 on the ground.
func _fall_drop(point: Vector3, share: float) -> void:
	if share > 1.0:
		return
	if not _drop:
		_drop = _effect(Rig.mesh_of("雨", "Drop"), WATER)
		_drop.scale = Vector3(1.7, 2.3, 1.7)
		_drop.material_override = _water()
	_drop.global_position = Vector3(point.x, 0.4 + 6.0 * share, point.z)


# A low crown of water, so that the field stays in view.
func _splash(point: Vector3) -> void:
	var crown := _ring(point + Vector3.UP * 0.1, RAIN_RADIUS * 0.45, WATER)
	_faded(crown.material_override)
	var wave := crown.create_tween()
	wave.tween_property(crown, "scale", Vector3(2.2, 0.2, 2.2), 0.24).from(Vector3(0.5, 5.0, 0.5))
	wave.tween_callback(crown.queue_free)
	for i in 6:
		var bead := _orb(WATER, 0.10)
		_faded(bead.material_override)
		var a := TAU * i / 6.0 + 0.3
		var out := Vector3(cos(a), 0.0, sin(a)) * RAIN_RADIUS
		var arc := func(t: float) -> void:
			bead.global_position = point + out * (0.25 + 0.75 * t) + Vector3.UP * (0.1 + 2.6 * t * (1.0 - t))
			bead.scale = Vector3.ONE * (1.0 - 0.8 * t)
		arc.call(0.0)
		var flight := bead.create_tween()
		flight.tween_method(arc, 0.0, 1.0, 0.30)
		flight.tween_callback(bead.queue_free)


# The make-up of 雨 flies: drops of blue and pink paint from her face.
func _smear() -> void:
	var face := global_position + Vector3(0.0, 3.2, 0.7)
	for i in 10:
		var bead := _orb(ROUGE if i % 2 else WATER, 0.09)
		_faded(bead.material_override)
		var a := TAU * i / 10.0 + 0.2
		var out := Vector3(cos(a) * 1.5, 0.9 + 0.5 * sin(a), 0.5 + 0.3 * sin(a * 2.0))
		var arc := func(t: float) -> void:
			bead.global_position = face + out * t * 1.2 + Vector3.DOWN * 3.4 * t * t
			bead.scale = Vector3(1.0, 1.0 + 1.6 * t, 1.0) * (1.15 - 0.85 * t)
		arc.call(0.0)
		var flight := bead.create_tween()
		flight.tween_method(arc, 0.0, 1.0, 0.45)
		flight.tween_callback(bead.queue_free)


func _escape_frame(delta: float) -> void:
	# Three tight turns followed by an escape through the open flank.
	const PATH := [Vector3.ZERO, Vector3.FORWARD, Vector3(-1, 0, -1), Vector3.LEFT]
	if _clock < 1.5:
		var segment := _clock / 0.5
		var index := int(segment)
		var offset: Vector3 = PATH[index].lerp(PATH[index + 1], segment - index)
		global_position = _bounded(_origin - offset * _direction * 3.0)
		_model.rotation.z = 0.18 * sin(segment * PI)
	else:
		var next := global_position + Vector3(_direction.x, 0, _direction.z * 0.65) * 4.3 * delta
		if next != _bounded(next):
			_finish(false)
			return
		global_position = next


func _hops(player: Vector3) -> void:
	if _clock < 0.32:
		var dx := -1.0 if _origin.x > -13.0 else 1.0
		global_position = _origin + Vector3.RIGHT * dx * sin(PI * _clock / 0.32) * 0.85
		_model.rotation.z = -0.2 * sin(PI * _clock / 0.32)
		return
	if _clock > 2.65:
		_clock = 0.0
		_protection = 0.0
		_origin = global_position
		_step = 0
		return
	if _step >= 2:
		return
	var phase := _clock - 0.32 - _step * 0.75
	if _rings.is_empty():
		_origin = global_position
		_destination = _bounded(_origin + (player - _origin).limit_length(4.0))
		_rings.append(_ring(_destination + Vector3.UP * 0.07, HOP_RADIUS, WATER))
		cue.emit("jump")
	var t := clampf((phase - 0.34) / 0.41, 0, 1)
	global_position = _origin.lerp(_destination, t)
	_model.position.y = 1.45 * sin(PI * t)
	_model.rotation.z = 0.21 * sin(TAU * t)
	if t >= 1.0:
		_step += 1
		_rings.pop_back().queue_free()
		if player.distance_to(_destination) <= HOP_RADIUS:
			pecking = true
			contact.emit()
			pecking = false


static func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	return mat


static func _water() -> ShaderMaterial:
	if not _clear:
		_clear = ShaderMaterial.new()
		_clear.shader = preload("res://specials/water.gdshader")
	return _clear


# Whatever comes close to the camera dissolves instead of covering the picture.
static func _faded(mat: StandardMaterial3D) -> StandardMaterial3D:
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	mat.distance_fade_min_distance = 3.0
	mat.distance_fade_max_distance = 6.5
	return mat


func _effect(mesh: Mesh, color: Color, world := true) -> MeshInstance3D:
	var fx := MeshInstance3D.new()
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.mesh = mesh
	fx.material_override = _flat(color)
	fx.top_level = world
	add_child(fx)
	return fx


func _ring(point: Vector3, radius: float, color: Color, world := true) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.05
	mesh.outer_radius = radius
	mesh.rings = 48
	mesh.ring_segments = 5
	var fx := _effect(mesh, color, world)
	fx.position = point
	return fx


func _orb(color: Color, radius: float) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	return _effect(mesh, color)


func _burst(color: Color) -> void:
	var origin := global_position + Vector3.UP
	var rim := _ring(global_position + Vector3.UP * 0.09, 1.0, color)
	var wave := rim.create_tween()
	wave.tween_property(rim, "scale", Vector3(2.35, 0.01, 2.35), 0.29)
	wave.tween_callback(rim.queue_free)
	for i in 4:
		var shard := _orb(color, 0.15)
		shard.global_position = origin
		var a := PI * 0.5 * i + 0.45
		var end := origin + Vector3(cos(a) * 2.1, 0.55, sin(a) * 2.1)
		var arc := shard.create_tween().set_parallel()
		arc.tween_property(shard, "global_position", end, 0.33)
		arc.tween_property(shard, "scale", Vector3.ONE * 0.01, 0.36)
		arc.chain().tween_callback(shard.queue_free)
