extends Node3D
## A towering 死 that walks to the quarry and strikes it until it is brought down.
## Everything advances on the physics clock, so a pause holds the strike and the rubble.
## "Chassis" takes the camera tilt from pilot.register_foe like any other glyph.

signal destroyed
signal contact
signal toppled(at: Vector3)

const Plating := preload("res://giant/plating.gd")
const HEALTH := 40
const SPEED := 0.9
## Half width of the body for a shot line. A shot only at its centre feels wrong.
const GIRTH := 1.5
const WARNING := 1.1
const STRIKE_EVERY := 3.0
const MARK_RADIUS := 2.5
const QUARRY_RADIUS := 1.7
## Half extents of the feet: how close it comes from the side and from the front.
const FOOT := Vector2(1.6, 0.55)
const RUBBLE := 1.25
const EDGE := 14.0

enum Phase { IDLE, WALK, REST, WARN, FALL, RUBBLE, GONE }

var alive := false
var max_hp := HEALTH
var hp := HEALTH
var _phase := Phase.IDLE
var quarry: Node3D
var _clock := 0.0
var _remain := 0.0
var _since_blow := 9.0
var _stride := 0.0
var _gait := 0.0
var _flash := 0.0
var _heading := Vector3.BACK
var _stage := 0
var _striking := false
var _mount := Node3D.new()
var _body := Node3D.new()
var _skin := ShaderMaterial.new()
var _mark: MeshInstance3D
var _strokes: Array[MeshInstance3D] = []
var _plates: Array[MeshInstance3D] = []
var _limbs := {}  # Piece -> what Plating knows about it.
var _rubble: Array[Debris] = []
var _dice := RandomNumberGenerator.new()


func _init() -> void:
	_mount.name = "Chassis"
	_mount.rotation.x = deg_to_rad(-9.0)
	add_child(_mount)
	_mount.add_child(_body)
	_skin = preload("res://art2b/skins.gd").metal("death").duplicate()
	for part in Plating.parts():
		var piece := MeshInstance3D.new()
		piece.mesh = part.mesh
		piece.set_surface_override_material(0, _skin)
		if piece.mesh.get_surface_count() > 1:
			piece.set_surface_override_material(1, preload("res://art2b/skins.gd").marks())
		piece.basis = Plating.UPRIGHT
		piece.position = part.at
		piece.set_meta(&"stage", part.stage)
		_body.add_child(piece)
		piece.set_meta(&"role", part.role)
		if part.has("pivot"):
			_limbs[piece] = part
		if part.stage:
			_plates.append(piece)
		else:
			_strokes.append(piece)
	var dust := preload("res://art2b/dust.gd").cloud(16, 2.1, Vector3(2.4, .15, .9), .5, 2.6)
	dust.position = Vector3(-.4, .2, .5)
	add_child(dust)
	var eye := OmniLight3D.new()
	eye.light_color = Color("ff8a3c")
	eye.light_energy = 2.2
	eye.omni_range = 4.5
	eye.position = Vector3(0, 5.7, 2.4)
	_body.add_child(eye)
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * MARK_RADIUS * 2.0
	_mark = _overlay(ground, preload("res://giant/mark.gdshader"), self)
	_mark.top_level = true
	_mark.hide()


func _overlay(mesh: Mesh, shader: Shader, host: Node3D) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	var skin := ShaderMaterial.new()
	skin.shader = shader
	view.mesh = mesh
	view.material_override = skin
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(view)
	return view


func deploy(target: Node3D) -> void:
	quarry = target
	hp = max_hp
	alive = true
	_phase = Phase.WALK
	add_to_group(&"mobs")
	_pose(0.0)


func take_hit(amount: int) -> void:
	if not alive or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	_flash = 1.0
	if hp == 0:
		_collapse()
		return
	var stage := 2 if hp * 3 <= max_hp else (1 if hp * 3 <= max_hp * 2 else 0)
	while _stage < stage:
		_stage += 1
		for plate in _plates.duplicate():
			if plate.get_meta(&"stage") == _stage:
				_plates.erase(plate)
				_drop(plate, _dice.randf_range(0.0, 0.16), 2.2)


## Leaves at once and without `destroyed`, also while the tree is paused.
func retire() -> void:
	if _phase == Phase.GONE:
		return
	_stand_down()
	_phase = Phase.GONE
	set_physics_process(false)
	var leave := create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	leave.tween_property(self, "scale", Vector3.ONE * 0.015, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for debris in _rubble:
		leave.tween_property(debris.node, "position:y", -1.4, 0.25)
	leave.chain().tween_callback(queue_free)


## True only while `contact` is emitted, for a point inside the marked area.
func strikes(point: Vector3) -> bool:
	return _striking and _flat(point - _mark.global_position).length() <= MARK_RADIUS


func _stand_down() -> void:
	alive = false
	_striking = false
	if is_in_group(&"mobs"):
		remove_from_group(&"mobs")
	_mark.hide()


func _physics_process(delta: float) -> void:
	_clock += delta
	_remain -= delta
	for debris in _rubble.duplicate():
		if not debris.advance(delta):
			_rubble.erase(debris)
			debris.node.queue_free()
	if _phase == Phase.FALL or _phase == Phase.RUBBLE:
		_skin.set_shader_parameter("heat", maxf(0.03, 1.8 - _clock * 1.7))
		if _phase == Phase.FALL and _remain <= 0.0:
			_phase = Phase.RUBBLE
			toppled.emit(global_position)
		elif _rubble.is_empty():
			_phase = Phase.GONE
			queue_free()
		return
	if not alive:
		return
	_act(delta)
	if alive:
		_pose(delta)


func _act(delta: float) -> void:
	if not is_instance_valid(quarry):
		_phase = Phase.IDLE
		_gait = move_toward(_gait, 0.0, delta * 3.0)
		_mark.hide()
		return
	var reach: float = _radius()
	var offset := _flat(quarry.global_position - global_position)
	var gap := offset.length() - reach
	if not offset.is_zero_approx():
		_heading = offset.normalized()
	gap -= absf(_heading.x) * FOOT.x + absf(_heading.z) * FOOT.y
	match _phase:
		Phase.WALK:
			_gait = move_toward(_gait, 1.0, delta * 2.0)
			_stride += delta * 3.8
			# It rocks from foot to foot and gains ground while one foot is up.
			var pace := SPEED * (1.0 - 0.8 * cos(_stride * 2.0))
			global_position += _heading * clampf(gap, 0.0, pace * delta)
			global_position = Vector3(clampf(global_position.x, -EDGE, EDGE), 0.0, clampf(global_position.z, -EDGE, EDGE))
			if gap <= 0.01:
				_phase = Phase.REST
				_remain = 0.45
		Phase.REST:
			_gait = move_toward(_gait, 0.0, delta * 3.0)
			if gap > 0.4:
				_phase = Phase.WALK
			elif _remain <= 0.0:
				_phase = Phase.WARN
				_remain = WARNING
				_mark.global_position = quarry.global_position - _heading * reach
				_mark.global_position.y = 0.06
				_mark.show()
		Phase.WARN:
			if _remain <= 0.0:
				_phase = Phase.REST
				_remain = STRIKE_EVERY - WARNING
				_since_blow = 0.0
				if _flat(quarry.global_position - _mark.global_position).length() <= MARK_RADIUS + reach:
					_striking = true
					contact.emit()
					_striking = false


func _pose(delta: float) -> void:
	_since_blow += delta
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	var lean := 0.0
	var lift := 0.0
	var heat := 0.0
	var raise := 0.0
	if _phase == Phase.WARN:
		var t := clampf(1.0 - _remain / WARNING, 0.0, 1.0)
		var slam := smoothstep(0.88, 1.0, t)
		heat = t
		lean = lerpf(-0.24 * smoothstep(0.0, 0.6, t), 0.40, slam)
		lift = 0.75 * smoothstep(0.2, 0.8, t) * (1.0 - slam * slam)
		raise = lerpf(-2.5 * smoothstep(0.0, 0.65, t), -0.75, slam)
	else:
		var recovery := 1.0 - smoothstep(0.12, 1.0, _since_blow)
		lean = 0.40 * recovery
		heat = recovery
		raise = -0.75 * recovery
	var roll := sin(_stride) * 0.085 * _gait
	var turn := cos(_stride) * 0.10 * _gait
	var shake := (0.05 * _flash + 0.018 * heat) * sin(_clock * 71.0)
	var grown := minf(1.0, _clock / 0.5)
	grown = 1.0 - pow(1.0 - grown, 3.0) * 0.98
	_body.basis = (Basis(Vector3.UP.cross(_heading), lean) * Basis(Vector3.UP, turn) * Basis(Vector3.BACK, roll)).scaled(Vector3.ONE * grown)
	# Keep the lower foot on the board while the body rocks.
	_body.position = Vector3(shake, lift + absf(sin(roll)) * 1.9, 0)
	Plating.march(_limbs, _stride, _gait, raise * .55, -raise * .5)
	_skin.set_shader_parameter("heat", 1.0 + heat * 0.8 + _flash * 1.2)
	_skin.set_shader_parameter("clock", _clock)
	_mark.material_override.set_shader_parameter("progress",
		1.0 - _remain / WARNING if _phase == Phase.WARN else 1.0 + _since_blow / 0.35)
	if _phase != Phase.WARN and _since_blow > 0.35:
		_mark.hide()


func _collapse() -> void:
	_stand_down()
	_phase = Phase.FALL
	_clock = 0.0
	for piece in _strokes + _plates:
		var release := 0.12 + piece.position.y * 0.05 + _dice.randf_range(0.0, 0.18)
		_drop(piece, release, 3.2 + _dice.randf_range(0.0, 0.3))
	_plates.clear()
	# The crossbar comes down last and heaviest.
	_remain = 0.0
	for debris in _rubble:
		if debris.node == _strokes[0] or debris.node == _strokes[1]:
			_remain = maxf(_remain, debris.fall - debris.clock)
	destroyed.emit()


## Both times count from now: when the part lets go and when it starts to sink.
func _drop(piece: MeshInstance3D, after: float, sink: float) -> void:
	piece.top_level = true
	var half := piece.get_aabb().size * 0.5
	var spread := Vector3(half.x, 0, half.z).length()
	# A long or thick part lies flat: no rubble stands higher than the small enemies.
	var tilt := clampf((RUBBLE - half.y * 2.0) / (half.z * 2.0), 0.0, 0.2)
	var settled := Basis(Vector3.UP, _dice.randf_range(-1.0, 1.0)) * Basis(Vector3.RIGHT, _dice.randf_range(-tilt, tilt))
	if _dice.randf() < 0.35:
		settled *= Basis(Vector3.RIGHT, PI)
	# Places are those of its middle, which is not its origin for a limb.
	var middle := _flat(settled * piece.get_aabb().get_center())
	var from := piece.global_position
	var spot := global_position + _flat(from - global_position) * 1.1 + middle
	spot += Vector3(_dice.randf_range(-0.3, 0.3), 0, _dice.randf_range(-0.5, 0.5) * (1.0 + from.y * 0.5))
	if piece.get_meta(&"role") == "trunk":
		spot.z -= 1.7  # The body falls backwards, it would hide the broken character.
	if is_instance_valid(quarry):
		var clear := _radius() + spread
		var apart := _flat(spot - quarry.global_position)
		if apart.length() < clear:
			spot = _flat(quarry.global_position) + (apart.normalized() if apart else -_heading) * clear
	var bound := EDGE - spread
	spot = Vector3(clampf(spot.x, -bound, bound), 0, clampf(spot.z, -bound, bound)) - middle
	var tumble := Vector3(_dice.randf_range(-0.4, 0.4), 0, signf(_dice.randf() - 0.5) * _dice.randf_range(0.4, 0.9))
	_rubble.append(Debris.new(piece, after, sink, spot, settled, tumble))


func _radius() -> float:
	var own: Variant = quarry.get(&"RADIUS")
	return own if own != null else QUARRY_RADIUS


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## One falling part on a fixed path: it drops, turns flat, lies still and sinks.
class Debris:
	const GRAVITY := 9.8
	const BOUNCE := 0.28
	const SINK_TIME := 0.9
	var node: MeshInstance3D
	var clock: float
	var fall: float
	var _box: AABB
	var _start: Vector3
	var _turn: Quaternion
	var _spot: Vector3
	var _flat: Quaternion
	var _sink_at: float
	var _tumble: Vector3

	func _init(piece: MeshInstance3D, after: float, sink: float, spot: Vector3, settled: Basis, tumble: Vector3) -> void:
		node = piece
		clock = -after
		_sink_at = sink - after
		_tumble = tumble
		_box = piece.get_aabb()
		_start = piece.global_position
		_turn = piece.global_basis.get_rotation_quaternion()
		_spot = spot
		_flat = settled.get_rotation_quaternion()
		fall = sqrt(2.0 * maxf(0.05, _start.y - _height(settled)) / GRAVITY)

	## Height of the origin at which the lowest corner touches the board.
	func _height(turned: Basis) -> float:
		var half := _box.size * 0.5
		return absf(turned.x.y) * half.x + absf(turned.y.y) * half.y + absf(turned.z.y) * half.z - (turned * _box.get_center()).y

	func advance(delta: float) -> bool:
		clock += delta
		if clock <= 0.0:
			return true
		var t := minf(1.0, clock / (fall + BOUNCE * 0.5))
		var turned := Basis(_tumble.normalized(), _tumble.length() * sin(PI * t)) * Basis(_turn.slerp(_flat, smoothstep(0.0, 1.0, t)))
		var at := _start.lerp(_spot, t)
		at.y = maxf(_start.y - 0.5 * GRAVITY * clock * clock, _height(turned))
		if clock > fall:
			at.y += 0.12 * sin(PI * minf(1.0, (clock - fall) / BOUNCE))
		var sunk := (clock - _sink_at) / SINK_TIME
		if sunk > 0.0:
			at.y -= sunk * sunk * (_box.size.y + 0.6)
		node.global_transform = Transform3D(turned, at)
		return sunk < 1.0
