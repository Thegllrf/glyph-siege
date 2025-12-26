extends Node3D
## The body of the general: how it stands, opens its armour for a blow, sheds plates and comes apart.

const Armour := preload("res://boss/armour.gd")
const Plating := preload("res://giant/plating.gd")
const Shard := preload("res://boss/shard.gd")
enum Pose { STAND, ORDER, CHECK, WAVE, SHIFT }
const MIDDLE := Vector3(0, 2.75, 0)
const EDGE := 14.0
const KNEEL := 0.85
const PILLAR := 11.0
## Colour and strength of the inner light per stage, then for the fall.
const EMBER := [Color(1.0, 0.30, 0.08), Color(1.0, 0.36, 0.09), Color(1.0, 0.44, 0.12), Color(1.0, 0.60, 0.25)]
const GLOW := [1.0, 1.25, 1.5]
## Where a flag is planted, how far it leans, and the stage in which it falls (3: stands to the end).
const FLAGS := [[-0.5, 19.0, 3], [0.5, -19.0, 3], [-0.8, 48.0, 1], [0.8, -48.0, 2]]

var stage := 0
var shards: Array[Shard] = []
## Falling parts keep clear of this place.
var hub := Vector3.INF
var hub_radius := 1.7
var strokes: Array[MeshInstance3D] = []
var plates: Array[MeshInstance3D] = []
## Helmet, shoulders and limbs.
var trunk: Array[MeshInstance3D] = []
var _limbs := {}  # Piece -> what Plating knows about it.
var _body := Node3D.new()
var _ring := MeshInstance3D.new()
var _skin := ShaderMaterial.new()
var _silk := ShaderMaterial.new()
var _face := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _sparks := CPUParticles3D.new()
var _blast := CPUParticles3D.new()
var _pillar := MeshInstance3D.new()
var _fire := ShaderMaterial.new()
var _clock := 0.0
var _flash := 0.0
var _spin := 0.0
var _dice := RandomNumberGenerator.new()


func _init() -> void:
	name = "Chassis"
	rotation.x = deg_to_rad(-9.0)
	add_child(_body)
	_skin.shader = preload("res://giant/plating.gdshader")
	_silk.shader = preload("res://boss/armour.gdshader")
	for part in Plating.parts("general"):
		if part.role == "ring":
			_ring.mesh = part.mesh
			continue
		var piece := _piece(part.mesh, part.at, part.stage)
		piece.set_meta(&"side", part.side)
		if part.has("pivot"):
			_limbs[piece] = part
		(plates if part.stage else trunk if part.role else strokes).append(piece)
	for data: Array in FLAGS:
		var flag := _piece(Armour.flag(-1 if data[0] < 0.0 else 1), Vector3(data[0], 3.5, -0.95), data[2])
		flag.basis = Basis(Vector3.BACK, deg_to_rad(data[1])) * Armour.UPRIGHT
		flag.material_override = _silk
		plates.append(flag)
	_ring.material_override = _skin
	_ring.position = MIDDLE + Vector3(0, 0.2, -0.6)
	_ring.layers = 2
	_body.add_child(_ring)
	# The dark face of the piece, on which the character is easy to read.
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * Armour.RING * 2.0
	_face.shader = preload("res://boss/face.gdshader")
	var back := MeshInstance3D.new()
	back.mesh = disc
	back.material_override = _face
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	back.position.y = -0.05
	_ring.add_child(back)
	# It lights the board. On its own armour it would drown the character.
	_light.light_cull_mask = 1
	_light.omni_range = 9.0
	_light.position = Vector3(0, 1.8, 1.6)
	_body.add_child(_light)
	_make_sparks()
	var column := CylinderMesh.new()
	column.top_radius = 1.0
	column.bottom_radius = 1.0
	column.height = PILLAR
	column.radial_segments = 24
	column.rings = 0
	column.cap_top = false
	column.cap_bottom = false
	_fire.shader = preload("res://boss/flame.gdshader")
	_fire.set_shader_parameter("rise", PILLAR)
	_pillar.mesh = column
	_pillar.material_override = _fire
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pillar.top_level = true
	_pillar.hide()
	add_child(_pillar)


func _piece(mesh: Mesh, at: Vector3, from: int) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _skin
	piece.basis = Armour.UPRIGHT
	piece.position = at
	piece.layers = 2
	piece.set_meta(&"home", at)
	piece.set_meta(&"stage", from)
	_body.add_child(piece)
	return piece


## Embers that rise from the open armour, and the burst at the end.
func _make_sparks() -> void:
	_emit(_sparks, 44, 1.2, 2.4, Vector2(0.4, 1.6), 60.0)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(2.2, 2.4, 0.5)
	_emit(_blast, 90, 1.5, -9.0, Vector2(4.0, 13.0), 85.0)
	_blast.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_blast.emission_sphere_radius = 1.4
	_blast.scale_amount_max = 2.4
	_blast.one_shot = true
	_blast.explosiveness = 0.96


func _emit(jet: CPUParticles3D, amount: int, life: float, pull: float, speed: Vector2, spread: float) -> void:
	var fleck := BoxMesh.new()
	fleck.size = Vector3(0.05, 0.12, 0.05)
	var hot := ShaderMaterial.new()
	hot.shader = preload("res://boss/fleck.gdshader")
	fleck.material = hot
	jet.mesh = fleck
	jet.amount = amount
	jet.lifetime = life
	jet.gravity = Vector3(0, pull, 0)
	jet.direction = Vector3.UP
	jet.spread = spread
	jet.initial_velocity_min = speed.x
	jet.initial_velocity_max = speed.y
	jet.scale_amount_min = 0.6
	jet.scale_amount_max = 1.3
	jet.local_coords = false
	jet.emitting = false
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.position = MIDDLE
	_body.add_child(jet)


func wound() -> void:
	_flash = 1.0


## The next stage: its plates come off and the light changes.
func shed() -> void:
	stage += 1
	_sparks.emitting = true
	_sparks.speed_scale = 0.6 + 0.3 * stage
	for plate in plates.duplicate():
		if plate.get_meta(&"stage") == stage:
			plates.erase(plate)
			_throw(plate, _dice.randf_range(0.0, 0.22), 2.6, _dice.randf_range(1.5, 4.0), 1.6)


## `t` runs from 0 to 1 while a blow is announced. `since` counts from the last one.
func pose(delta: float, kind: Pose, t: float, since: float, heading: Vector3, stride: float, gait: float) -> void:
	_clock += delta
	_flash = move_toward(_flash, 0.0, delta * 7.0)
	var slam := smoothstep(0.86, 1.0, t)
	var after := 1.0 - smoothstep(0.10, 0.9, since)
	var lean := 0.0
	var lift := 0.0
	var gate := 0.0
	var spread := 0.0
	var bloom := 1.0
	var raise := -0.75 * after
	var chop := 1.0 * after
	var heat := after if t <= 0.0 else t
	match kind:
		Pose.STAND:
			lean = 0.30 * after
			spread = 0.03 * after
		Pose.ORDER:
			lean = lerpf(-0.26 * smoothstep(0.0, 0.6, t), 0.36, slam)
			lift = 0.95 * smoothstep(0.15, 0.75, t) * (1.0 - slam * slam)
			spread = 0.045 * smoothstep(0.1, 0.8, t) * (1.0 - slam)
			raise = lerpf(-1.3 * smoothstep(0.0, 0.6, t), -0.75, slam)
			chop = lerpf(-0.45 * smoothstep(0.0, 0.6, t), 1.0, slam)
		Pose.CHECK:
			# The two halves of the character slide apart like a gate.
			gate = 0.55 * smoothstep(0.0, 0.45, t) * (1.0 - slam)
			lean = 0.12 * slam
			raise = lerpf(0.5 * smoothstep(0.0, 0.45, t), -0.75, slam)
			chop = lerpf(-0.45 * smoothstep(0.0, 0.45, t), 1.0, slam)
		Pose.WAVE:
			spread = 0.20 * smoothstep(0.0, 0.7, t) * (1.0 - slam)
			lift = 0.55 * smoothstep(0.0, 0.7, t) * (1.0 - slam * slam)
			bloom = 1.0 + 0.16 * smoothstep(0.0, 0.8, t) * (1.0 - slam)
			raise = lerpf(-2.5 * smoothstep(0.0, 0.7, t), -0.75, slam)
			chop = slam
		Pose.SHIFT:
			lean = -0.22 * sin(PI * t)
			spread = 0.16 * sin(PI * t)
			lift = 0.35 * sin(PI * t)
	# Less when it leans sideways, so that the character stays upright.
	lean *= lerpf(1.0, 0.5, absf(heading.x))
	var roll := sin(stride) * 0.06 * gait
	var turn := cos(stride) * 0.12 * gait + 0.03 * sin(_clock * 1.3)
	var shake := (0.045 * _flash + 0.02 * heat) * sin(_clock * 71.0)
	_body.basis = Basis(Vector3.UP.cross(heading), lean) * Basis(Vector3.UP, turn) * Basis(Vector3.BACK, roll)
	_body.position = Vector3(shake, lift + absf(sin(roll)) * 2.2, 0)
	_open(spread, gate)
	Plating.march(_limbs, stride, gait, raise, chop, gate + 3.0 * spread)
	_spin += delta * (0.35 + 0.35 * stage + 5.0 * heat * float(kind == Pose.WAVE or kind == Pose.SHIFT))
	_ring.basis = (Basis(Vector3.BACK, -_spin) * Armour.UPRIGHT).scaled(Vector3.ONE * bloom)
	_burn(EMBER[stage], GLOW[stage] * (1.0 + 0.5 * heat) + _flash * 0.8, 1.1 + 0.7 * stage + 2.4 * heat * heat)


func _open(spread: float, gate: float) -> void:
	for i in strokes.size():
		var home: Vector3 = strokes[i].get_meta(&"home")
		strokes[i].position = home + (home - MIDDLE) * spread + Vector3.RIGHT * (-gate if i < Armour.LEFT else gate)
	for plate in plates:
		var home: Vector3 = plate.get_meta(&"home")
		plate.position = home + (home - MIDDLE) * spread * 1.1 + Vector3.RIGHT * signf(home.x + 0.6) * gate
	for piece in trunk:
		var home: Vector3 = piece.get_meta(&"home")
		piece.position = home + (home - MIDDLE) * spread + Vector3.RIGHT * piece.get_meta(&"side") * gate


func _burn(ember: Color, heat: float, light: float) -> void:
	for skin: ShaderMaterial in [_skin, _silk]:
		skin.set_shader_parameter("ember", ember)
		skin.set_shader_parameter("heat", heat)
		skin.set_shader_parameter("flash", _flash)
		skin.set_shader_parameter("clock", _clock)
	_face.set_shader_parameter("ember", ember)
	_face.set_shader_parameter("heat", heat)
	_face.set_shader_parameter("rage", 0.5 * stage)
	_face.set_shader_parameter("clock", _clock)
	_light.light_color = ember.lerp(Color(1.0, 0.6, 0.3), 0.35)
	_light.light_energy = light


## The first part of the fall, `t` from 0 to 1: it sinks down and the light breaks out.
func kneel(delta: float, t: float) -> void:
	_clock += delta
	_flash = t * t * t * 0.35
	_spin += delta * (1.0 + 14.0 * t)
	var down := smoothstep(0.0, 0.4, t)
	_body.basis = Basis(Vector3.RIGHT, 0.20 * down) * Basis(Vector3.BACK, 0.10 * down)
	_body.position = Vector3((0.03 + 0.09 * t) * sin(_clock * 83.0), -0.28 * down + 1.1 * t * t * t, 0)
	_open(0.05 * down + 0.22 * t * t, 0.0)
	Plating.march(_limbs, 0.0, 0.0, -0.4 * down, 0.3 * down, 0.15 * down)
	_ring.basis = (Basis(Vector3.BACK, -_spin) * Armour.UPRIGHT).scaled(Vector3.ONE * (1.0 + 0.10 * t * t))
	_burn(EMBER[2].lerp(EMBER[3], t), 2.5 + 3.0 * t * t, 3.0 + 9.0 * t * t)


## The second part: every stroke flies off, and the ring falls flat like a captured piece.
func burst() -> void:
	_flash = 1.0
	_pillar.global_position = global_position + Vector3.UP * PILLAR * 0.5
	_pillar.show()
	_sparks.emitting = false
	_blast.emitting = true
	for piece in strokes + trunk + plates:
		_throw(piece, _dice.randf_range(0.0, 0.10), 1.85 + _dice.randf_range(0.0, 0.2), _dice.randf_range(3.0, 7.0), 2.6)
	plates.clear()
	_ring.basis = _ring.basis.orthonormalized()
	_drop(_ring, 0.05, 2.0, global_position, Basis(Vector3.UP, _dice.randf_range(-1.0, 1.0)), 2.5, Vector3(0.3, 0, 0.25))


## True once the ring lies on the board.
func fallen() -> bool:
	return shards.is_empty() or shards.back().clock >= shards.back().fall


func cool(delta: float, since: float) -> void:
	_clock += delta
	_flash = move_toward(_flash, 0.0, delta * 5.0)
	_pillar.visible = since < 0.7
	_pillar.scale = Vector3(1, 0, 1) * (0.9 + 2.6 * sqrt(since)) + Vector3.UP
	_fire.set_shader_parameter("clock", _clock)
	_fire.set_shader_parameter("strength", 1.2 * (1.0 - smoothstep(0.1, 0.7, since)))
	_burn(EMBER[3].lerp(EMBER[0], smoothstep(0.0, 1.0, since)), maxf(0.05, 7.0 * exp(-2.0 * since)), 14.0 * exp(-3.5 * since))


func advance(delta: float) -> void:
	for shard in shards.duplicate():
		if not shard.advance(delta):
			shards.erase(shard)
			shard.node.queue_free()


func _throw(piece: MeshInstance3D, after: float, sink: float, up: float, far: float) -> void:
	var from := piece.global_position - global_position
	var away := Vector3(from.x, 0, _dice.randf_range(-1.0, 1.0)) * _dice.randf_range(0.5, 1.0)
	var spot := global_position + away.limit_length(1.0) * far + Vector3(from.x, 0, 0) * 0.6
	var settled := Basis(Vector3.UP, _dice.randf_range(-1.2, 1.2)) * Basis(Vector3.RIGHT, _dice.randf_range(-0.2, 0.2))
	if _dice.randf() < 0.35:
		settled *= Basis(Vector3.RIGHT, PI)
	_drop(piece, after, sink, spot, settled, up, Vector3(_dice.randf_range(-1.6, 1.6), _dice.randf_range(-0.8, 0.8), _dice.randf_range(-1.6, 1.6)))


func _drop(piece: MeshInstance3D, after: float, sink: float, spot: Vector3, settled: Basis, up: float, tumble: Vector3) -> void:
	piece.top_level = true
	# The place it will cover, relative to its origin, which is not its middle for a flag.
	var box := Transform3D(settled) * piece.get_aabb()
	var middle := box.get_center()
	if hub.is_finite():
		var apart := Vector3(spot.x + middle.x - hub.x, 0, spot.z + middle.z - hub.z)
		var clear := hub_radius + maxf(box.size.x, box.size.z) * 0.5
		if apart.length() < clear:
			spot = hub - middle + (apart.normalized() if apart else Vector3.FORWARD) * clear
	spot = Vector3(clampf(spot.x, -EDGE - box.position.x, EDGE - box.end.x), 0, clampf(spot.z, -EDGE - box.position.z, EDGE - box.end.z))
	shards.append(Shard.new(piece, after, sink, spot, settled, up, tumble))
