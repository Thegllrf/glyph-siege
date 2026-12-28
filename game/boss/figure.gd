extends Node3D
## The body of the general: how it stands, opens its armour for a blow, sheds plates and comes apart.
## Its pieces are the strokes of 將, see blender/bone/general.py: 爿 holds the glaive, 寸 has the great sword at its belt.

const Paint := preload("res://bone/paint.gd")
const Plating := preload("res://giant/plating.gd")
const Shard := preload("res://boss/shard.gd")
enum Pose { STAND, ORDER, CHECK, WAVE, SHIFT }
const MIDDLE := Vector3(0, 2.75, 0)
const Board := preload("res://wave/board.gd")
const KNEEL := 0.85
const PILLAR := 11.0
## Its lacquer has more gold than that of its army.
const RANK := {"cut": Color("f0b03c"), "second": Color("8a1408"), "flank": Color("4a0806"), "reach": 6.0}
## Colour and strength of the inner light per stage, then for the fall.
const EMBER := [Color("ff5a14"), Color("ff6a1a"), Color("ff7d22"), Color("ff9a40")]
const GLOW := [1.0, 1.2, 1.45]

var stage := 0
var shards: Array[Shard] = []
## Falling parts keep clear of this place.
var hub := Vector3.INF
var hub_radius := 1.7
var strokes: Array[MeshInstance3D] = []
var plates: Array[MeshInstance3D] = []
var _limbs := {}  # Piece -> what Plating knows about it.
var _standard: MeshInstance3D  # The longest stroke. It falls last.
var _body := Node3D.new()
var _skin := Paint.skin("cinnabar")
var _light := OmniLight3D.new()
var _sparks := CPUParticles3D.new()
var _blast := CPUParticles3D.new()
var _pillar := MeshInstance3D.new()
var _fire := ShaderMaterial.new()
var _clock := 0.0
var _flash := 0.0
var _dice := RandomNumberGenerator.new()


func _init() -> void:
	name = "Chassis"
	rotation.x = deg_to_rad(-9.0)
	add_child(_body)
	for key: String in RANK:
		_skin.set_shader_parameter(key, RANK[key])
	for part in Plating.parts("general"):
		var piece := MeshInstance3D.new()
		piece.mesh = part.mesh
		piece.material_override = _skin
		piece.basis = Plating.UPRIGHT
		piece.position = part.at
		piece.layers = 2
		piece.set_meta(&"home", part.at)
		piece.set_meta(&"stage", part.stage)
		piece.set_meta(&"side", part.side)
		_body.add_child(piece)
		if part.has("pivot"):
			_limbs[piece] = part
		(plates if part.stage else strokes).append(piece)
		if not _standard or part.mesh.get_aabb().size.z > _standard.get_aabb().size.z:
			_standard = piece
	# The heart lights the board. On its own armour it would drown the character.
	_light.light_cull_mask = 1
	_light.omni_range = 9.0
	_light.position = Vector3(0, 1.6, 1.8)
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
			_limbs.erase(plate)
			_throw(plate, _dice.randf_range(0.0, 0.22), 2.6, _dice.randf_range(1.5, 4.0), 1.6)


## `t` runs from 0 to 1 while a blow is announced. `since` counts from the last one. `heading` is where the blow goes:
## the glaive falls to its left and in front, the great sword cuts to its right.
func pose(delta: float, kind: Pose, t: float, since: float, heading: Vector3, stride: float, gait: float) -> void:
	_clock += delta
	_flash = move_toward(_flash, 0.0, delta * 7.0)
	var slam := smoothstep(0.86, 1.0, t)
	var after := 1.0 - smoothstep(0.10, 0.9, since)
	var left := heading.x < 0.35
	var lean := 0.0
	var lift := 0.0
	var gate := 0.0
	var spread := 0.0
	var chop := 1.15 * after * float(left)
	var cut := after * float(not left)
	var flare := 0.25 * after
	var heat := after if t <= 0.0 else t
	match kind:
		Pose.STAND:
			lean = 0.30 * after
			spread = 0.03 * after
		Pose.ORDER:
			var back := smoothstep(0.0, 0.6, t)
			lean = lerpf(-0.17 * back, 0.36, slam)
			lift = 0.65 * smoothstep(0.15, 0.75, t) * (1.0 - slam * slam)
			spread = 0.045 * smoothstep(0.1, 0.8, t) * (1.0 - slam)
			chop = lerpf(-0.42 * back, 1.15, slam) if left else -0.12 * back * (1.0 - slam)
			cut = lerpf(-0.35 * back, 1.0, slam) * float(not left)
			flare = lerpf(0.35 * back, 0.25, slam)
		Pose.CHECK:
			# The two halves of the character slide apart like a gate, then both weapons fall.
			gate = 0.55 * smoothstep(0.0, 0.45, t) * (1.0 - slam)
			lean = 0.12 * slam
			chop = lerpf(-0.40 * smoothstep(0.0, 0.45, t), 1.15 * float(left), slam)
			cut = lerpf(-0.30 * smoothstep(0.0, 0.45, t), float(not left), slam)
			flare = 0.3 * smoothstep(0.0, 0.45, t)
		Pose.WAVE:
			spread = 0.13 * smoothstep(0.0, 0.7, t) * (1.0 - slam)
			lift = 0.5 * smoothstep(0.0, 0.7, t) * (1.0 - slam * slam)
			chop = lerpf(-0.5 * smoothstep(0.0, 0.7, t), 1.15 * float(left), slam)
			cut = float(not left) * slam
			flare = 0.75 * smoothstep(0.0, 0.8, t) * (1.0 - 0.6 * slam)
		Pose.SHIFT:
			lean = -0.12 * sin(PI * t)
			spread = 0.12 * sin(PI * t)
			lift = 0.2 * sin(PI * t)
			flare = 0.8 * sin(PI * t)
	# Less when it leans sideways, so that the character stays upright.
	lean *= lerpf(1.0, 0.5, absf(heading.x))
	var roll := sin(stride) * 0.06 * gait
	var turn := cos(stride) * 0.12 * gait + 0.03 * sin(_clock * 1.3)
	var shake := (0.045 * _flash + 0.02 * heat) * sin(_clock * 71.0)
	_body.basis = Basis(Vector3.UP.cross(heading), lean) * Basis(Vector3.UP, turn) * Basis(Vector3.BACK, roll)
	_body.position = Vector3(shake, lift + absf(sin(roll)) * 2.2, 0)
	_open(spread, gate)
	_march(stride, gait, 0.0, spread, gate)
	_wield(chop, cut, flare + 0.12 * gait, heading, spread, gate)
	_burn(EMBER[stage], GLOW[stage] * (1.0 + 0.5 * heat) + _flash * 0.5, 1.1 + 0.7 * stage + 2.4 * heat * heat)
	_skin.set_shader_parameter("strike", heat * heat * 0.6)


## Every piece moves away from the middle by `spread`, and the two halves apart by `gate`.
func _open(spread: float, gate: float) -> void:
	for piece in strokes + plates:
		if not _limbs.has(piece):
			var home: Vector3 = piece.get_meta(&"home")
			piece.position = home + _apart(home, piece.get_meta(&"side"), spread, gate)


## A limb and its armour move with their joint.
func _apart(home: Vector3, side: float, spread: float, gate: float) -> Vector3:
	return (home - MIDDLE) * spread + Vector3.RIGHT * side * gate


## 爿 takes a step, then 寸. `kneel` bends all the knees.
func _march(stride: float, gait: float, kneel_: float, spread: float, gate: float) -> void:
	for piece: MeshInstance3D in _limbs:
		var part: Dictionary = _limbs[piece]
		if part.role == "leg":
			var up := maxf(0.0, sin(stride) * part.side) * gait
			Plating.fold(piece, part, 0.06 * gait + 0.34 * up + 0.62 * kneel_)
			Plating.bend(piece, part, 0.24 * cos(stride) * part.side * gait - 0.30 * kneel_, _apart(part.pivot, part.side, spread, gate) + Vector3.UP * 0.22 * up)


## `chop` is the angle by which the glaive falls towards the blow, `cut` runs to 1 while the sword swings there.
func _wield(chop: float, cut: float, flare: float, heading: Vector3, spread: float, gate: float) -> void:
	var around := clampf(atan2(-heading.z, heading.x), -1.45, 0.1) # Further back it would cut its own leg.
	for piece: MeshInstance3D in _limbs:
		var part: Dictionary = _limbs[piece]
		var shift := _apart(part.pivot, part.side, spread, gate)
		match part.role:
			"glaive":
				_swing(piece, part, Basis(Vector3.UP.cross(heading).normalized(), chop), shift)
			"sword":
				# It lifts its tip, then points at the blow.
				_swing(piece, part, Basis(Vector3.UP, around * maxf(0.0, cut)) * Basis(Vector3.BACK, -0.30 * cut if cut > 0.0 else -0.7 * cut), shift)
			"tail":
				Plating.bend(piece, part, flare * (0.7 + 0.3 * absf(sin(part.pivot.y * 7.0))) + 0.035 * sin(_clock * 2.1 + part.pivot.y * 3.0), shift)


func _swing(piece: MeshInstance3D, part: Dictionary, turn: Basis, shift: Vector3) -> void:
	piece.transform = Transform3D(turn * Plating.UPRIGHT, part.pivot + turn * (part.at - part.pivot) + shift)


func _burn(ember: Color, heat: float, light: float) -> void:
	_skin.set_shader_parameter("light", ember)
	# Above one it grows slowly: too much light would turn the strokes yellow, and gold is the player's.
	_skin.set_shader_parameter("heat", minf(heat, sqrt(heat)))
	_skin.set_shader_parameter("flash", _flash * 0.7)
	_light.light_color = ember.lerp(Color(1.0, 0.6, 0.3), 0.35)
	_light.light_energy = light


## The first part of the fall, `t` from 0 to 1: it sinks down and the light breaks out.
func kneel(delta: float, t: float) -> void:
	_clock += delta
	_flash = t * t * t * 0.35
	var down := smoothstep(0.0, 0.4, t)
	_body.basis = Basis(Vector3.RIGHT, 0.20 * down) * Basis(Vector3.BACK, 0.10 * down)
	_body.position = Vector3((0.03 + 0.09 * t) * sin(_clock * 83.0), -0.28 * down + 1.1 * t * t * t, 0)
	var spread := 0.05 * down + 0.22 * t * t
	_open(spread, 0.0)
	_march(0.0, 0.0, down, spread, 0.0)
	_wield(0.35 * down, 0.0, 0.5 * t, Vector3.BACK, spread, 0.0)
	_burn(EMBER[2].lerp(EMBER[3], t), 2.5 + 3.0 * t * t, 3.0 + 9.0 * t * t)


## The second part: every stroke flies off, and the standard falls flat.
func burst() -> void:
	_flash = 1.0
	_pillar.global_position = global_position + Vector3.UP * PILLAR * 0.5
	_pillar.show()
	_sparks.emitting = false
	_blast.emitting = true
	_limbs.clear()
	for piece in strokes + plates:
		if piece != _standard:
			_throw(piece, _dice.randf_range(0.0, 0.10), 1.85 + _dice.randf_range(0.0, 0.2), _dice.randf_range(3.0, 7.0), 2.6)
	plates.clear()
	_drop(_standard, 0.05, 2.0, global_position, Basis(Vector3.UP, _dice.randf_range(-1.0, 1.0)), 2.5, Vector3(0.3, 0, 0.25))


## True once the standard lies on the board.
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
	if _limbs.has(piece):
		Plating.fold(piece, _limbs[piece], 0.0)
	# The place it will cover, relative to its origin, which is not its middle for a limb.
	var box := Transform3D(settled) * piece.get_aabb()
	var middle := box.get_center()
	if hub.is_finite():
		var apart := Vector3(spot.x + middle.x - hub.x, 0, spot.z + middle.z - hub.z)
		var clear := hub_radius + maxf(box.size.x, box.size.z) * 0.5
		if apart.length() < clear:
			spot = hub - middle + (apart.normalized() if apart else Vector3.FORWARD) * clear
	spot = Vector3(clampf(spot.x, -Board.edge - box.position.x, Board.edge - box.end.x), 0, clampf(spot.z, -Board.edge - box.position.z, Board.edge - box.end.z))
	shards.append(Shard.new(piece, after, sink, spot, settled, up, tumble))
