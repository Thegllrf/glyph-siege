extends Node3D
## 「砲」, the enemy artillery: keeps its distance, digs in and lobs shells onto a marked circle.
## The owner calls advance() on the physics clock, which also moves the shell, so a pause holds all of it.
## "Chassis" takes the camera tilt from pilot.register_foe like any other glyph.

signal destroyed
signal contact  # A shell lands on the player.
signal strike(amount: int)  # A shell lands on the core.
signal cue(id: String)  # A sound of audio/foes.gd.

const Mold := preload("res://gunner/mold.gd")
const Factory := preload("res://glyph/factory.gd")
const EDGE := 14.0
const STAND := 0.36  # How high the legs carry the plate.
const MARGIN := 1.0  # Where it digs in, the whole glyph stands on the board.
const CORE_ROOM := 2.6  # The core stands at the origin.
## Distance to the prey: where it wants to stand, and how far that may drift before it moves again.
const NEAR := 10.0
const FAR := 13.0
const HOLD_NEAR := 7.0
const HOLD_FAR := 17.0
const ROOM := 2.7  # Between two guns, a little more than the width of the glyph.
const PATIENCE := Vector2(3.0, 15.0)  # Before it takes any place in range, against a moving and a resting prey.
const ALARM := 5.0
const CALM := 7.0
const ESCAPE_SPEED := 1.5
const DIG_TIME := 0.5
const RAISE_TIME := 0.6
const RELOAD := Vector2(4.0, 5.0)
const LEAD := 0.5
const FLIGHT := 1.2
const FADE := 0.35
const RADIUS := 1.6
const APEX := 5.4
const CORE_DAMAGE := 2
## Between any two shots, and between the centres of two circles: 0.9 m stay free.
const SALVO_GAP := 0.35
const SPACING := RADIUS * 2.0 + 0.9
const CROWD := 9.0
const MAX_CIRCLES := 3

enum Phase { MARCH, DUG, FLEE }

var alive := false
var steering := Vector3.ZERO
var quarry: Node3D
var berth := Vector3.ZERO  # Place at the core, relative to its centre.
var element := ""
var _ring := 0.0
var _hp := 1
var _speed := 1.0
var _phase := Phase.MARCH
var _walked := 0.0
var _think := 0.0
var _spot := Vector3.ZERO
var _dig := 0.0
var _raise := 0.0
var _reload := 0.0
var _kick := 0.0
var _stride := 0.0
var _since_shot := 9.0
var _seen := Vector3.INF
var _drift := Vector3.ZERO  # Velocity of the player.
var _flight := -1.0  # Age of the shell, negative without one.
var _from := Vector3.ZERO
var _mark_at := Vector3.ZERO
var _body := MeshInstance3D.new()
var _barrel := MeshInstance3D.new()
var _shell := MeshInstance3D.new()
var _mark := MeshInstance3D.new()
var _skin := ShaderMaterial.new()


func _init() -> void:
	var mount := Node3D.new()
	mount.name = "Chassis"
	mount.rotation.x = deg_to_rad(-9.0)
	add_child(mount)
	mount.add_child(_body)
	_body.mesh = Mold.body()
	_body.add_child(_barrel)
	_barrel.mesh = Mold.barrel()
	var shadow := Factory._make_shadow()
	shadow.scale = Vector3(1.9, 1.0, 1.35)
	add_child(shadow)
	_shell.top_level = true
	add_child(_shell)
	_skin.shader = preload("res://gunner/mark.gdshader")
	_skin.render_priority = 1  # Above the seal under the player.
	_mark.mesh = Mold.ground(RADIUS)
	_mark.material_override = _skin
	_mark.top_level = true
	add_child(_mark)
	for view: MeshInstance3D in [_body, _barrel, _shell, _mark]:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clear_shell()
	_pose(0.0)


func deploy(speed: float, health: int) -> void:
	_speed = speed
	_hp = health
	alive = true
	_reload = randf_range(1.2, 2.6)
	add_to_group(&"mobs")
	add_to_group(&"gunners")
	scale = Vector3.ONE * 0.10
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shell the core instead of the player. The angle spreads several guns over its edge.
func besiege(core: Node3D, ring: float, angle: float) -> void:
	quarry = core
	_ring = ring
	berth = Vector3(cos(angle), 0, sin(angle)) * ring * 0.8


## A shell in the air goes with its gun.
func retire() -> void:
	alive = false
	for group in [&"mobs", &"gunners"]:
		if is_in_group(group):
			remove_from_group(group)
	_clear_shell()


# The round is over: disappear without counting as a kill, even while the game pauses.
func withdraw() -> void:
	retire()
	var sink := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	sink.tween_property(self, "scale", Vector3.ONE * 0.015, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sink.tween_callback(queue_free)


func take_hit(amount: int) -> void:
	if not alive or amount <= 0:
		return
	_hp -= amount
	if _hp > 0:
		scale = Vector3.ONE * 1.16
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.11)
		return
	retire()
	var collapse := create_tween().set_parallel()
	collapse.tween_property(self, "scale", Vector3.ONE * 0.015, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	collapse.tween_property(self, "rotation:z", 0.7, 0.13)
	collapse.chain().tween_callback(queue_free)
	destroyed.emit()


## It aims at the quarry itself, so the way point in target is not needed.
func advance(delta: float, target: Vector3, player := target) -> void:
	if not alive:
		return
	_since_shot += delta
	_kick = move_toward(_kick, 0.0, delta * 2.4)
	if _seen.is_finite() and delta > 0.0:
		_drift = _drift.lerp(((player - _seen) / delta).limit_length(12.0), 1.0 - exp(-20.0 * delta))
	_seen = player
	var prey := quarry.global_position if is_instance_valid(quarry) else player
	_walk(delta, prey, player)
	_serve_gun(delta, player)
	_pose(delta)
	# Last, because a receiver of the signals may remove this unit.
	if _flight >= 0.0:
		_fly(delta, player)


func _walk(delta: float, prey: Vector3, player: Vector3) -> void:
	var away := _flat(position - player)
	if away.length() < (CALM if _phase == Phase.FLEE else ALARM):
		_phase = Phase.FLEE
		_dig = 0.0
		_step(away, minf(_speed, ESCAPE_SPEED), delta)
		return
	var gap := _flat(position - prey).length()
	var fits := gap >= HOLD_NEAR and gap <= HOLD_FAR
	if _phase == Phase.DUG:
		_dig = minf(1.0, _dig + delta / DIG_TIME)
		# It fires what is loaded before it moves.
		if fits or _raise > 0.0:
			return
	if _phase != Phase.MARCH:
		_phase = Phase.MARCH
		_walked = 0.0
		_think = 0.0
	_dig = 0.0
	_walked += delta
	_think -= delta
	if _think <= 0.0:
		_think = 0.2
		var moving := _ring == 0.0 and _drift.length() > 2.0
		if gap >= NEAR and gap <= FAR and not _is_taken(position) or fits and _walked > (PATIENCE.x if moving else PATIENCE.y):
			_phase = Phase.DUG
			return
		_spot = _find_spot(prey)
	_step(_spot - position, _speed, delta, steering.limit_length(1.8))


## The place at a good distance that is the shortest way around the prey.
func _find_spot(prey: Vector3) -> Vector3:
	var bearing := _flat(position - prey)
	bearing = bearing.normalized() if bearing.length_squared() > 0.01 else Vector3.BACK
	for i in 19:
		var turn := deg_to_rad(20.0) * ((i + 1) / 2) * (1 if i % 2 else -1)
		var spot := _flat(prey) + bearing.rotated(Vector3.UP, turn) * (NEAR + FAR) * 0.5
		if maxf(absf(spot.x), absf(spot.z)) <= EDGE - MARGIN and spot.length() > CORE_ROOM + 0.6 and not _is_taken(spot):
			return spot
	return position


func _is_taken(at: Vector3) -> bool:
	for other in get_tree().get_nodes_in_group(&"gunners"):
		if other != self and other._phase == Phase.DUG and at.distance_squared_to(other.position) < ROOM * ROOM:
			return true
	return false


func _step(course: Vector3, speed: float, delta: float, push := Vector3.ZERO) -> void:
	_stride += delta * (4.0 + speed * 3.0)
	position += (_flat(course).normalized() * speed + push) * delta
	position.x = clampf(position.x, -EDGE, EDGE)
	position.z = clampf(position.z, -EDGE, EDGE)
	# The core is in the way: slide around it.
	var here := _flat(position)
	if here.length() < CORE_ROOM:
		here = here if here.length_squared() > 0.01 else Vector3.BACK
		here = here.normalized().rotated(Vector3.UP, delta * 0.6) * CORE_ROOM
		position = Vector3(here.x, position.y, here.z)


func _serve_gun(delta: float, player: Vector3) -> void:
	_reload -= delta
	var ready := _phase == Phase.DUG and _dig >= 1.0 and _reload <= RAISE_TIME
	_raise = move_toward(_raise, float(ready), delta / RAISE_TIME)
	if not ready or _raise < 1.0 or _reload > 0.0:
		return
	var at := _aim(player)
	if _is_free(at):
		_launch(at)
	else:
		_reload = 0.1


func _aim(player: Vector3) -> Vector3:
	var at := player + _drift * LEAD
	if _ring > 0.0 and is_instance_valid(quarry):
		at = quarry.global_position + berth.normalized() * _ring
	return Vector3(clampf(at.x, -14.0, 14.0), 0.0, clampf(at.z, -14.0, 14.0))


## Shots never coincide, and there is always a way out between the circles.
func _is_free(at: Vector3) -> bool:
	var near := 0
	for other in get_tree().get_nodes_in_group(&"gunners"):
		if other._since_shot < SALVO_GAP:
			return false
		if other._flight < 0.0 or other._flight >= FLIGHT:
			continue
		var gap: float = at.distance_to(other._mark_at)
		if gap < SPACING:
			return false
		near += int(gap < CROWD)
	return near < MAX_CIRCLES


func _launch(at: Vector3) -> void:
	_reload = randf_range(RELOAD.x, RELOAD.y)
	_since_shot = 0.0
	_kick = 1.0
	_flight = 0.0
	_from = _barrel.global_transform * (Vector3.UP * Mold.BARREL_LENGTH)
	_mark_at = at
	_mark.global_position = at + Vector3.UP * 0.07
	_mark.show()
	_shell.mesh = Mold.shell()
	_shell.show()
	_place_shell(0.0)
	_skin.set_shader_parameter(&"progress", 0.0)
	cue.emit("gun_shot")


func _fly(delta: float, player: Vector3) -> void:
	var before := _flight
	_flight += delta
	if before < FLIGHT * 0.5 and _flight >= FLIGHT * 0.5:
		cue.emit("gun_whistle")
	if _flight < FLIGHT:
		_place_shell(_flight / FLIGHT)
		_skin.set_shader_parameter(&"progress", _flight / FLIGHT)
		return
	var fade := (_flight - FLIGHT) / FADE
	if before < FLIGHT:
		_shell.mesh = Mold.plume()
	elif fade >= 1.0:
		_clear_shell()
		return
	_skin.set_shader_parameter(&"progress", 1.0 + fade)
	var wide := 0.5 + 0.9 * sqrt(fade)
	_shell.global_transform = Transform3D(Basis.from_scale(Vector3(wide, 1.5 * sin(PI * (0.25 + 0.75 * fade)) + 0.01, wide)), _mark_at)
	if before < FLIGHT:
		cue.emit("gun_impact")
		var hits := _flat(player - _mark_at).length() <= RADIUS
		if _ring > 0.0 and is_instance_valid(quarry) and _flat(quarry.global_position - _mark_at).length() <= RADIUS + _ring:
			strike.emit(CORE_DAMAGE)
		if hits and alive:
			contact.emit()


func _place_shell(t: float) -> void:
	var at := _from.lerp(_mark_at, t)
	at.y += 4.0 * APEX * t * (1.0 - t)
	var ahead := _mark_at - _from
	ahead.y += 4.0 * APEX * (1.0 - 2.0 * t)
	ahead = ahead.normalized()
	var side := ahead.cross(Vector3.BACK if absf(ahead.y) > 0.9 else Vector3.UP).normalized()
	_shell.global_transform = Transform3D(Basis(side, ahead, side.cross(ahead)), at)


func _clear_shell() -> void:
	_flight = -1.0
	_mark.hide()
	_shell.hide()


## Rocks on its legs while it walks. Dug in, it kneels on its spade and the barrel rises out of the 勹.
func _pose(delta: float) -> void:
	var settle := smoothstep(0.0, 1.0, _dig)
	var recoil := _kick * _kick
	_body.position.y = (STAND + absf(sin(_stride)) * 0.08) * (1.0 - settle) - 0.05 * recoil
	_body.rotation.z = sin(_stride) * 0.05 * (1.0 - settle)
	_body.set_instance_shader_parameter(&"pace", 1.0 - settle)
	_body.scale.y = 1.0 - 0.07 * recoil
	var up := smoothstep(0.0, 1.0, _raise)
	var aim := _flat((_mark_at if _flight >= 0.0 else _seen) - position).limit_length(12.0) if _seen.is_finite() else Vector3.ZERO
	_barrel.rotation = Vector3(lerpf(0.15, 0.03 * aim.z, up), 0, lerpf(Mold.REST_LEAN, -0.03 * aim.x, up))
	_barrel.position = Mold.PIVOT + _barrel.basis.y * (0.34 * up - 0.34 * recoil)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
