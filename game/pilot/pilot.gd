extends Node3D
## The root remains on the XZ ground plane. The glyph never rotates with aim.

signal fire(origin: Vector3, direction: Vector3)

const Board := preload("res://wave/board.gd")
const TARGET_RANGE := 16.0
const NEAR := Vector3(0,5.48,12.2)
const OVERHEAD := Vector3(0,16.8,16.6)
var _pivot := Vector3.ZERO
var _blend := 0.0
var wide := false
var perch := 1.0 # How much farther away the view from above is.
var haste := 7.4 # How fast the view changes. specials/peck.gd raises it for a moment.
var _seal := ShaderMaterial.new()
var _mount: Node3D
var _rig: Node3D
var _clock := 0.0
var _foes: Array[Node3D] = []
const Aim := preload("res://aim/aim.gd")
const CYAN := Color(0.03, 0.76, 1.0)
const GOLD := Color(1.0, 0.51, 0.065)

@export var fire_interval := 0.36
@export var move_speed := 7.2
var gait := 1.0 # 象 is slower than the others.
## Aimed by hand it fires so much faster: no hand finds the next enemy as quickly as the automatic. 炮 and 象
## hit many at once and do without.
var quick := 1.0
## How far away the nearest enemy may be for the next shot.
var reach := func() -> float: return TARGET_RANGE
## Where a shot aimed by hand really goes: from the place, and the direction the player points in.
var guide := func(_origin: Vector3, way: Vector3) -> Vector3: return way

@onready var _camera: Camera3D = $Camera
var _cooldown := 0.0
var _hand := Vector3.FORWARD # Where the player points, and where the shot goes.
var _way := Vector3.FORWARD
var tint := CYAN # Of the mech.
var _aim := Node3D.new()
var _lights := StandardMaterial3D.new()
var _exhaust: Array[GPUParticles3D] = []


func _ready() -> void:
	Aim.rest()
	_make_indicators()
	_pivot = global_position
	_camera.far = 175.
	_place_camera()


func configure_view(glyph: String, rig: Node3D, drill: bool) -> void:
	_rig = rig
	_mount = rig.get_node("Chassis")
	tint = {"車": Color("50deff"), "馬": Color("ffc366"), "炮": Color("ff7141"), "象": Color("7ed957")}[glyph]
	gait = 0.9 if glyph == "象" else 1.0
	quick = {"車": 1.25, "馬": 1.4}.get(glyph, 1.0)
	_lights.albedo_color = tint
	_lights.emission = tint
	_seal.set_shader_parameter("tint", tint)
	wide = drill
	_blend = 1.0 if drill else 0.0
	_place_camera()


func register_foe(model: Node3D) -> void:
	var mount: Node3D = model.get_node("Chassis")
	_foes.append(mount)
	mount.tree_exiting.connect(_foes.erase.bind(mount), CONNECT_ONE_SHOT)
	mount.rotation.x = deg_to_rad(lerpf(-9.,-32.,_blend))


func switch_view() -> void:
	wide = not wide


func _physics_process(delta: float) -> void:
	var motion := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var previous := global_position
	_move(motion, delta)
	var moving := not previous.is_equal_approx(global_position)
	for jet in _exhaust:
		jet.emitting = moving
	_target_and_fire(delta)
	_follow(delta)


# In step with the movement, or the mech trembles on screens above 60 Hz.
func _follow(delta: float) -> void:
	_clock += delta
	_seal.set_shader_parameter("elapsed",_clock)
	_pivot = _pivot.lerp(global_position, 1.0 - exp(-11.0 * delta))
	var old := _blend
	_blend = lerpf(_blend, float(wide), 1.0 - exp(-haste * delta))
	if absf(float(wide)-_blend)<.001:
		_blend = float(wide)
	if old != _blend:
		for foe in _foes:
			foe.rotation.x = deg_to_rad(lerpf(-9.,-32.,_blend))
	_place_camera()


func _place_camera() -> void:
	_camera.global_position = _pivot + NEAR.lerp(OVERHEAD * perch, _blend)
	_camera.rotation.x = deg_to_rad(lerpf(-11.,-44.,_blend))
	_camera.fov = lerpf(48.,40.,_blend)
	if _mount:
		_mount.rotation.x = deg_to_rad(lerpf(-9.,-32.,_blend))


func _move(motion: Vector2, delta: float) -> void:
	var travel := motion.limit_length() * move_speed * gait * delta
	global_position = Vector3(
		clampf(global_position.x + travel.x, -Board.edge, Board.edge),
		0.0,
		clampf(global_position.z + travel.y, -Board.edge, Board.edge)
	)


func _target_and_fire(delta: float) -> void:
	_cooldown -= delta
	if Aim.manual:
		_by_hand()
		return
	var nearest_sq := TARGET_RANGE * TARGET_RANGE
	var direction := Vector3.ZERO
	var girth := 0.0
	var here := global_position
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.is_queued_for_deletion():
			continue
		var offset: Vector3 = mob.global_position - here
		offset.y = 0.0
		var distance_sq := offset.length_squared()
		if distance_sq > nearest_sq:
			continue
		nearest_sq = distance_sq
		direction = offset if distance_sq > 0.0 else Vector3.FORWARD
		girth = mob.GIRTH if &"GIRTH" in mob else 0.0

	if is_instance_valid(_rig) and _rig.has_method(&"track"):
		_rig.track(direction)
	_aim.visible = direction != Vector3.ZERO
	if not _aim.visible:
		_cooldown = maxf(0.0, _cooldown)
		return
	_aim.rotation.y = atan2(-direction.x, -direction.z)
	if sqrt(nearest_sq) > reach.call() + girth:
		_cooldown = maxf(0.0, _cooldown)
		return
	if _cooldown <= 0.0:
		_cooldown = maxf(0.0, _cooldown + fire_interval)
		fire.emit(global_position, direction.normalized())


## Aiming by hand: the player gives the direction and holds the trigger, whether an enemy is there or not.
func _by_hand() -> void:
	if Aim.hand:
		_hand = Vector3(Aim.hand.x, 0.0, Aim.hand.y).normalized()
	_way = guide.call(global_position, _hand)
	if is_instance_valid(_rig) and _rig.has_method(&"track"):
		_rig.track(_way * (1.0 if Aim.trigger else 9.0), true) # 象 lifts its foot for what is close.
	_aim.visible = true
	_aim.rotation.y = atan2(-_way.x, -_way.z)
	if not Aim.trigger:
		_cooldown = maxf(0.0, _cooldown)
	elif _cooldown <= 0.0:
		_cooldown = maxf(0.0, _cooldown + fire_interval / quick)
		fire.emit(global_position, _way)


## Where the shot aimed by hand goes.
func aimed() -> Vector3:
	return _way


func set_evolved() -> void:
	_seal.set_shader_parameter("boost",1.)
	_lights.albedo_color = GOLD
	_lights.emission = GOLD


func _make_indicators() -> void:
	_lights.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lights.albedo_color = CYAN
	_lights.emission_enabled = true
	_lights.emission = CYAN
	_lights.emission_energy_multiplier = 1.5
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.48,3.48)
	_seal.shader = preload("res://pilot/seal.gdshader")
	_seal.set_shader_parameter("tint",CYAN)
	plane.material = _seal
	var halo := MeshInstance3D.new()
	halo.name = "Seal"
	halo.mesh = plane
	halo.position.y = .042
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)

	_aim.visible = false
	add_child(_aim)
	var chevron := BoxMesh.new()
	chevron.size = Vector3(0.068, 0.045, 0.36)
	chevron.material = _lights
	var fleck := BoxMesh.new()
	fleck.size = Vector3(0.055, 0.055, 0.055)
	fleck.material = _lights
	for side in [-1.0, 1.0]:
		var marker := MeshInstance3D.new()
		marker.mesh = chevron
		marker.position = Vector3(side * 0.119, 0.063, -1.33)
		marker.rotation.y = side * PI / 4.0
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aim.add_child(marker)
		# World-space motes persist behind the chassis as it changes direction.
		var plume := ParticleProcessMaterial.new()
		plume.gravity = Vector3(0.0, -1.6, 0.0)
		plume.scale_min = 0.45
		plume.scale_max = 1.1
		var jet := GPUParticles3D.new()
		jet.position = Vector3(side * 0.35, 0.25, 0.0)
		jet.amount = 13
		jet.lifetime = 0.32
		jet.local_coords = false
		jet.emitting = false
		jet.process_material = plume
		jet.draw_pass_1 = fleck
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(jet)
		_exhaust.append(jet)
