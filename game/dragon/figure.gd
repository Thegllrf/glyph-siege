extends Node3D
## The dragon that is its character, blender/bone/dragon.py: 立 is the head that looks for its prey, 月 the jaw with
## the furnace, the right half the coil of the body with its fins. Behind it follows the tail, chain.gd.
## Named "Chassis", so the pilot tilts it towards the camera.

const Plating := preload("res://giant/plating.gd")
const Paint := preload("res://bone/paint.gd")
const Shard := preload("res://boss/shard.gd")
const Chain := preload("res://dragon/chain.gd")
const FLOAT := 0.2
const EDGE := 14.0
## Its size in the high view, where the head would leave the picture otherwise.
const ABOVE := 0.9
## The head turns no further, or the character would fall apart.
const TURN := 0.22
## The fire of the breath leaves between the two bars of 月.
const MOUTH := Vector3(-1.48, 1.9, 1.5)
## More gold and more fire than the small ones have, and more light on top, or it is lost on the dark board.
const DRESS := {&"face": Color("b4170c"), &"candy": Color("680d08"), &"fill": 0.64, &"cut": Color("f2a440"), &"second": Color("7d1408"), &"heart": Color("ff8a2c"), &"power": 2.2, &"coat": 0.7, &"reach": 3.0}
const PILLAR := 12.0
## The first part of the fall, in which the links blow up one by one.
const WRITHE := 1.6
## Colour and strength of the inner light per stage, then for the fall.
const EMBER := [Color(1.0, 0.30, 0.08), Color(1.0, 0.36, 0.09), Color(1.0, 0.44, 0.12), Color(1.0, 0.60, 0.25)]
const GLOW := [0.9, 1.1, 1.3]
## How worn the lacquer is and how bright the seams in it are, per stage.
const WEAR := [0.35, 0.5, 0.65]
const SEAM := [1.0, 1.8, 2.8]

var stage := 0
var chain := Chain.new()
var shards: Array[Shard] = []
## Falling parts keep clear of this place.
var hub := Vector3.INF
var strokes: Array[MeshInstance3D] = []
## Armour over the strokes. It comes off with every stage.
var plates: Array[MeshInstance3D] = []
var _limbs := {}  # Piece that moves -> what Plating knows about it.
var _body := Node3D.new()
var _skin: ShaderMaterial = Paint.skin("cinnabar")
var _core: ShaderMaterial = Paint.skin("cinnabar") # Flares by itself when the mouth opens.
var _light := OmniLight3D.new()
var _sparks := CPUParticles3D.new()
var _blast := CPUParticles3D.new()
var _pillar := MeshInstance3D.new()
var _fire := ShaderMaterial.new()
var _mouth := Vector3.ZERO
var _gape := 0.0
var _cut := 0
var _clock := 0.0
var _flash := 0.0
var _yaw := 0.0
var _bank := 0.0
var _slump := 0.0
var _size := 1.0
var _dice := RandomNumberGenerator.new()


func _init() -> void:
	name = "Chassis"
	rotation.x = deg_to_rad(-9.0)
	add_child(_body)
	for part in Plating.parts("dragon"):
		var piece := MeshInstance3D.new()
		piece.mesh = part.mesh
		piece.material_override = _core if part.role == "core" else _skin
		piece.basis = Plating.UPRIGHT
		piece.position = part.at
		piece.layers = 2
		piece.set_meta(&"stage", part.stage)
		_body.add_child(piece)
		if part.role:
			_limbs[piece] = part
		(plates if part.stage else strokes).append(piece)
	for skin: ShaderMaterial in [_skin, _core, chain.skin]:
		for key: StringName in DRESS:
			skin.set_shader_parameter(key, DRESS[key])
	chain.skin.set_shader_parameter(&"reach", 1.4) # It hangs lower.
	_age()
	_light.light_cull_mask = 1
	_light.omni_range = 6.5
	_light.position = Vector3(-1.0, 1.8, 1.6)
	_body.add_child(_light)
	add_child(chain)
	_emit(_sparks, 40, 1.2, 2.4, Vector2(0.4, 1.6), 60.0)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(2.0, 2.0, 0.5)
	_emit(_blast, 90, 1.5, -9.0, Vector2(4.0, 13.0), 85.0)
	_blast.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_blast.emission_sphere_radius = 1.4
	_blast.scale_amount_max = 2.4
	_blast.one_shot = true
	_blast.explosiveness = 0.96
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
	jet.position = Vector3(0, 2.8, 0)
	_body.add_child(jet)


func hit() -> void:
	_flash = 1.0


## Where the fire comes out.
func mouth() -> Vector3:
	return _mouth


func _age() -> void:
	for skin: ShaderMaterial in [_skin, _core, chain.skin]:
		skin.set_shader_parameter(&"wear", WEAR[stage])
		skin.set_shader_parameter(&"seam", SEAM[stage])


## The next stage: armour of the front and the armour of half the links come off.
func shed() -> void:
	stage += 1
	_age()
	_sparks.emitting = true
	for plate in plates.duplicate():
		if plate.get_meta(&"stage") == stage:
			plates.erase(plate)
			_throw(plate, _dice.randf_range(0.0, 0.22), 2.6, _dice.randf_range(1.5, 4.0), 1.6)
	for i in range(stage % 2, Chain.COUNT, 2):
		var scale_plate := chain.strip(i)
		if i % 4 < 2:
			_throw(scale_plate, _dice.randf_range(0.0, 0.3), 2.4, _dice.randf_range(1.0, 3.0), 1.4)
		else:
			scale_plate.queue_free()


func place() -> Transform3D:
	return _body.global_transform


## drift: its speed over the board. rise: metres above its usual height. look: where its prey is.
func pose(delta: float, drift: Vector3, rise: float, jaw: float, heat: float, look: Vector3) -> void:
	_clock += delta
	_flash = move_toward(_flash, 0.0, delta * 7.0)
	var ease := 1.0 - exp(-6.0 * delta)
	_bank = lerpf(_bank, clampf(-drift.x * 0.016, -0.24, 0.24), ease)
	var shake := (0.05 * _flash + 0.02 * heat) * sin(_clock * 71.0)
	_body.basis = Basis(Vector3.BACK, _bank + 0.025 * sin(_clock * 1.1)) * Basis(Vector3.UP, 0.05 * sin(_clock * 0.8))
	_body.position = Vector3(shake, FLOAT + rise + 0.16 * sin(_clock * 1.7), 0)
	_size = lerpf(1.0, ABOVE, clampf(inverse_lerp(-9.0, -32.0, rotation_degrees.x), 0.0, 1.0))
	# Stunned it hangs to one side and its head sinks.
	_slump = lerpf(_slump, maxf(0.0, -heat), ease)
	_body.basis = Basis(Vector3.BACK, -0.24 * _slump) * _body.basis * Basis.from_scale(Vector3.ONE * _size)
	var away := look - global_position
	_yaw = lerp_angle(_yaw, clampf(atan2(away.x, maxf(away.z, 0.1)) * 0.4, -TURN, TURN), ease * 0.6)
	_gape = lerpf(_gape, jaw, 1.0 - exp(-12.0 * delta))
	var turn := Basis(Vector3.UP, _yaw + 0.05 * sin(_clock * 0.9)) * Basis(Vector3.RIGHT, 0.02 - 0.10 * _gape + 0.22 * _slump + 0.03 * sin(_clock * 1.4))
	for piece: MeshInstance3D in _limbs:
		_move(piece, _limbs[piece], turn)
	_mouth = _body.global_transform * MOUTH
	_burn(EMBER[stage], GLOW[stage] * (1.0 + 0.3 * heat) + _flash * 0.8, 1.2 + 0.6 * stage + 2.4 * maxf(0.0, heat))


## The head throws itself back when it roars, the claws spread, the bars of 月 part and the fins stand up.
func _move(piece: MeshInstance3D, part: Dictionary, skull: Basis) -> void:
	match part.role:
		"head":
			piece.transform = Transform3D(skull * Plating.UPRIGHT, part.pivot + skull * (part.at - part.pivot) + Vector3.UP * 0.22 * _gape)
		"claw":
			var beat := sin(_clock * 1.7 + part.side)
			Plating.bend(piece, part, 0.05 * beat - 0.34 * _gape, Vector3(part.side * 0.10 * _gape, 0, 0))
		"bar":
			piece.position = part.at + Vector3(0, part.side * (0.24 * _gape + 0.02 * sin(_clock * 2.3)), -0.12 * _gape)
		"core":
			piece.basis = Plating.UPRIGHT.scaled(Vector3.ONE * (1.0 + 0.22 * _gape + 0.02 * sin(_clock * 5.0)))
			_core.set_shader_parameter(&"own_act", Vector4(0.4 * _gape, 0, 0, 0))
		"fin":
			var turn := Basis(Vector3.BACK, 0.05 * sin(_clock * 2.2 - part.side * 0.9) + 0.07 * _gape) * Basis(Vector3.UP, 0.10 * sin(_clock * 2.2 - part.side * 0.9) - 0.25 * _gape)
			piece.transform = Transform3D(turn * Plating.UPRIGHT, part.pivot + turn * (part.at - part.pivot))


func _burn(ember: Color, heat: float, light: float) -> void:
	for skin: ShaderMaterial in [_skin, _core, chain.skin]:
		skin.set_shader_parameter(&"light", ember)
		skin.set_shader_parameter(&"heat", maxf(0.04, heat))
	for skin: ShaderMaterial in [_skin, _core]:
		skin.set_shader_parameter(&"flash", _flash * 0.5)
	_light.light_color = ember.lerp(Color(1.0, 0.6, 0.3), 0.35)
	_light.light_energy = light


## The first part of the fall, `t` from 0 to 1: it rears up while its body blows up from the tail to the neck.
func writhe(delta: float, t: float) -> void:
	pose(delta, Vector3(6.0 * sin(_clock * 7.0), 0, 0), 1.6 * smoothstep(0.0, 1.0, t), 1.0, 1.5 * t, global_position + Vector3(9.0 * sin(_clock * 5.0), 0, 5))
	_burn(EMBER[2].lerp(EMBER[3], t * 0.5), 1.4 + 0.8 * t * t, 3.0 + 8.0 * t * t)
	var gone := floori(clampf((t - 0.08) / 0.84, 0.0, 1.0) * Chain.COUNT)
	while _cut < gone:
		_cut += 1
		for piece in chain.cut(_cut):
			_throw(piece, 0.0, 1.4 + 0.2 * _dice.randf(), _dice.randf_range(2.0, 6.0), 1.8)
			_blast.global_position = piece.global_position
	_blast.emitting = true
	_blast.one_shot = false
	_blast.explosiveness = 0.2


## The second part: every stroke flies off.
func burst() -> void:
	_flash = 1.0
	chain.hide()
	_pillar.global_position = global_position + Vector3.UP * PILLAR * 0.5
	_pillar.show()
	_sparks.emitting = false
	_blast.position = Vector3(0, 2.8, 0)
	_blast.one_shot = true
	_blast.explosiveness = 0.96
	_blast.restart()
	for piece in strokes + plates:
		_throw(piece, _dice.randf_range(0.0, 0.10), 1.85 + _dice.randf_range(0.0, 0.2), _dice.randf_range(3.0, 7.0), 2.6)
	plates.clear()


## True once the last part lies on the board.
func fallen() -> bool:
	return not shards.any(func(shard: Shard) -> bool: return shard.clock < shard.fall)


func cool(delta: float, since: float) -> void:
	_clock += delta
	_flash = move_toward(_flash, 0.0, delta * 5.0)
	_pillar.visible = since < 0.7
	_pillar.scale = Vector3(1, 0, 1) * (0.9 + 2.6 * sqrt(since)) + Vector3.UP
	_fire.set_shader_parameter("clock", _clock)
	_fire.set_shader_parameter("strength", 0.7 * (1.0 - smoothstep(0.1, 0.7, since)))
	_burn(EMBER[3].lerp(EMBER[0], smoothstep(0.0, 1.0, since)), maxf(0.05, 3.0 * exp(-2.0 * since)), 14.0 * exp(-3.5 * since))


func advance(delta: float) -> void:
	for i in Chain.COUNT:
		chain.flash[i] = move_toward(chain.flash[i], 0.0, delta * 5.0)
	for shard in shards.duplicate():
		if not shard.advance(delta):
			shards.erase(shard)
			shard.node.queue_free()


func _throw(piece: MeshInstance3D, after: float, sink: float, up: float, far: float) -> void:
	_limbs.erase(piece)
	piece.top_level = true
	var from := piece.global_position - global_position
	var away := Vector3(from.x, 0, _dice.randf_range(-1.0, 1.0)) * _dice.randf_range(0.5, 1.0)
	var spot := global_position + away.limit_length(1.0) * far + Vector3(from.x, 0, 0) * 0.6
	var settled := Basis(Vector3.UP, _dice.randf_range(-1.2, 1.2)) * Basis(Vector3.RIGHT, _dice.randf_range(-0.2, 0.2))
	if _dice.randf() < 0.35:
		settled *= Basis(Vector3.RIGHT, PI)
	# The place that it will cover, relative to its origin.
	var box := Transform3D(settled) * piece.get_aabb()
	var middle := box.get_center()
	if hub.is_finite():
		var apart := Vector3(spot.x + middle.x - hub.x, 0, spot.z + middle.z - hub.z)
		var clear := 1.7 + maxf(box.size.x, box.size.z) * 0.5
		if apart.length() < clear:
			spot = hub - middle + (apart.normalized() if apart else Vector3.FORWARD) * clear
	spot = Vector3(clampf(spot.x, -EDGE - box.position.x, EDGE - box.end.x), 0, clampf(spot.z, -EDGE - box.position.z, EDGE - box.end.z))
	var tumble := Vector3(_dice.randf_range(-1.6, 1.6), _dice.randf_range(-0.8, 0.8), _dice.randf_range(-1.6, 1.6))
	shards.append(Shard.new(piece, after, sink, spot, settled, up, tumble))
