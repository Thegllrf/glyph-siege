extends Node3D
## The root remains on the XZ ground plane. The glyph never rotates with aim.

signal fire(origin: Vector3, direction: Vector3)

const ARENA_LIMIT := 14.0
const TARGET_RANGE := 16.0
const CAMERA_BOOM := Vector3(0.0, 15.6, 17.5)
const CYAN := Color(0.03, 0.76, 1.0)
const GOLD := Color(1.0, 0.51, 0.065)

@export var fire_interval := 0.36
@export var move_speed := 7.2

@onready var _camera: Camera3D = $Camera
var _cooldown := 0.0
var _aim := Node3D.new()
var _lights := StandardMaterial3D.new()
var _exhaust: Array[GPUParticles3D] = []


func _ready() -> void:
	_camera.global_position = _focus() + CAMERA_BOOM
	_camera.look_at(_focus())
	_make_indicators()


func _physics_process(delta: float) -> void:
	var motion := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var previous := global_position
	_move(motion, delta)
	var moving := not previous.is_equal_approx(global_position)
	for jet in _exhaust:
		jet.emitting = moving
	_target_and_fire(delta)


func _process(delta: float) -> void:
	# Pull out gently at the perimeter to keep incoming lines of fire visible.
	var edge := maxf(absf(global_position.x), absf(global_position.z))
	var boom := CAMERA_BOOM * (1.0 + 0.17 * smoothstep(5.0, 13.0, edge))
	_camera.global_position = _camera.global_position.lerp(
		_focus() + boom, 1.0 - exp(-10.0 * delta)
	)


func _focus() -> Vector3:
	# Keep threats in frame at the edges, leaving room below for the HUD.
	return Vector3(clampf(global_position.x, -6.5, 6.5), 0.62,
		clampf(global_position.z, -7.25, 8.0))


func _move(motion: Vector2, delta: float) -> void:
	var travel := motion.limit_length() * move_speed * delta
	global_position = Vector3(
		clampf(global_position.x + travel.x, -ARENA_LIMIT, ARENA_LIMIT),
		0.0,
		clampf(global_position.z + travel.y, -ARENA_LIMIT, ARENA_LIMIT)
	)


func _target_and_fire(delta: float) -> void:
	_cooldown -= delta
	var nearest_sq := TARGET_RANGE * TARGET_RANGE
	var direction := Vector3.ZERO
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.is_queued_for_deletion():
			continue
		var offset: Vector3 = mob.global_position - global_position
		offset.y = 0.0
		var distance_sq := offset.length_squared()
		if distance_sq > nearest_sq:
			continue
		nearest_sq = distance_sq
		direction = offset if distance_sq > 0.0 else Vector3.FORWARD

	_aim.visible = direction != Vector3.ZERO
	if not _aim.visible:
		_cooldown = maxf(0.0, _cooldown)
		return
	_aim.rotation.y = atan2(-direction.x, -direction.z)
	if _cooldown <= 0.0:
		_cooldown = maxf(0.0, _cooldown + fire_interval)
		fire.emit(global_position, direction.normalized())


func set_evolved() -> void:
	_lights.albedo_color = GOLD
	_lights.emission = GOLD


func _make_indicators() -> void:
	_lights.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lights.albedo_color = CYAN
	_lights.emission_enabled = true
	_lights.emission = CYAN
	_lights.emission_energy_multiplier = 1.5
	var ring := TorusMesh.new()
	ring.inner_radius = 1.03
	ring.outer_radius = 1.065
	ring.rings = 64
	ring.ring_segments = 6
	ring.material = _lights
	var halo := MeshInstance3D.new()
	halo.mesh = ring
	halo.position.y = 0.045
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
