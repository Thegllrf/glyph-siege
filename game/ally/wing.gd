extends Node3D
## The wingman 卒 stays near the pilot or circles the core, and shoots by itself.
## It cannot be hit. Like the enemies, it needs a parent at the world origin.

signal shot(from: Vector3, to: Vector3)

const Pawn := preload("res://ally/pawn.gd")
const Numbers := preload("res://feel/numbers.gd")
const EDGE := 14.0
const CORNER := Vector3(EDGE, 0, EDGE)
const RANGE := 9.0
const PERIOD := 1.0
const TOP_SPEED := 11.0
const ORBIT := 4.5
const ORBIT_SPEED := 2.4
# Free space to the pilot, to the core and to other wingmen.
const PILOT_ROOM := 1.5
const KEEP_ROOM := 2.6
const PEER_ROOM := 1.4
const SLIDE := .13 # Per step, when something is in the way.
# The gun turns around this place of the body, its mouth is so far in front of it.
const SHOULDER := Vector3(.62, 1.74, -.18)
const MOUTH := .76
const RECOIL := .26
const LOOK_AHEAD := .3 # Seconds before a shot in which it takes aim.
const HIT_HEIGHT := Vector3.UP * .8
const STREAK := .14

## False: near the pilot. True: around the core.
var guard := false
var damage := 1
var _pilot: Node3D
var _keep: Node3D
var _velocity := Vector3.ZERO
var _before := Vector3.ZERO
var _drawn := Vector3.ZERO
var _home := Vector3.ZERO
var _drift := 0.0
var _side := -1.0
var _angle := 0.0
var _place := 0
var _cooldown := PERIOD * .5
var _age := 0.0
var _rig := Node3D.new()
var _mount := Node3D.new()
var _body := Pawn.piece("pawn")
var _gun := Pawn.piece("lance")
var _flash := Pawn.piece("flash")
var _light := OmniLight3D.new()
var _aim := Vector3.BACK
var _sight := Vector3.BACK
var _kick := 0.0
var _beat := 0.0
var _streak := MeshInstance3D.new()
var _glow := 0.0
var _from: Vector3
var _to: Vector3


func _init() -> void:
	add_to_group(&"wings")
	add_child(_rig)
	_mount.name = "Chassis"
	_rig.add_child(_mount)
	_mount.add_child(_body)
	var ring := MeshInstance3D.new()
	ring.mesh = Pawn.ring()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(ring)
	_rig.add_child(_gun)
	_flash.position = Vector3(0, .03, MOUTH)
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.hide()
	_gun.add_child(_flash)
	_light.light_color = Pawn.PALE
	_light.omni_range = 3.5
	_light.position = _flash.position
	_light.hide()
	_gun.add_child(_light)
	var bolt := BoxMesh.new()
	bolt.size = Vector3(.045,.045,1)
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Pawn.PALE
	bolt.material = light
	_streak.mesh = bolt
	_streak.top_level = true
	_streak.hide()
	_streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_streak)


func setup(pilot: Node3D, keep: Node3D) -> void:
	if not is_inside_tree():
		ready.connect(setup.bind(pilot, keep), CONNECT_ONE_SHOT)
		return
	_pilot = pilot
	_keep = keep
	if pilot.has_method(&"register_foe"):
		pilot.register_foe(_rig) # Only tilts the body with the camera, like every other mech.
	_home = _flat(pilot)
	position = _goal(0.0)
	_before = position
	_drawn = position
	_rig.scale = Vector3.ONE * .1
	create_tween().tween_property(_rig, "scale", Vector3.ONE, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func retire() -> void:
	set_physics_process(false)
	_before = position
	remove_from_group(&"wings")
	var exit := create_tween().set_parallel()
	exit.tween_property(_rig, "scale", Vector3.ONE * .02, .3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	exit.chain().tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	_before = position
	if not is_instance_valid(_pilot):
		_velocity = Vector3.ZERO
		return
	_fly(delta)
	var before := _cooldown
	_cooldown -= delta
	if before > LOOK_AHEAD and _cooldown <= LOOK_AHEAD:
		var target := _nearest()
		if target:
			_look(target)
	if _cooldown <= 0.0:
		_shoot()


func _flat(node: Node3D) -> Vector3:
	return Vector3(node.global_position.x, 0, node.global_position.z)


func _guarding() -> bool:
	return guard and is_instance_valid(_keep)


func _goal(delta: float) -> Vector3:
	var row := get_tree().get_nodes_in_group(&"wings").filter(func(peer: Node) -> bool: return peer._guarding() == _guarding())
	_place = row.find(self)
	if _guarding():
		var core := _flat(_keep)
		if _place == 0:
			_angle += ORBIT_SPEED / ORBIT * delta
		else:
			_angle = row[0]._angle + TAU * _place / row.size()
		return core + Vector3(sin(_angle), 0, cos(_angle)) * ORBIT
	if is_instance_valid(_keep):
		var around := position - _flat(_keep)
		_angle = atan2(around.x, around.z) # Guarding starts at the nearest point.
	# Trail on the side the pilot comes from, or on the inner side at an edge.
	if absf(_drift) > 2.5:
		_side = -signf(_drift)
	var spot := Vector3(2.5 + 1.5*_place, 0, -.3 - .9*_place)
	if absf(_home.x + spot.x*_side) > EDGE:
		_side = -_side
	return (_home + Vector3(spot.x*_side, 0, spot.z)).clamp(-CORNER, CORNER)


func _fly(delta: float) -> void:
	var here := _flat(_pilot)
	_drift = lerpf(_drift, (here.x-_home.x)/delta, 1.0 - exp(-3.0*delta))
	_home = here
	var goal := _goal(delta)
	_velocity = _velocity.lerp(((goal-position) * 5.0).limit_length(TOP_SPEED), 1.0 - exp(-10.0*delta))
	position += _velocity * delta
	for peer: Node3D in get_tree().get_nodes_in_group(&"wings"):
		var gap := position - peer.position
		if peer != self and gap.length() < PEER_ROOM:
			position += (gap.normalized() if gap else Vector3.RIGHT) * (PEER_ROOM-gap.length()) * .2
	if is_instance_valid(_keep):
		_go_round(_flat(_keep), KEEP_ROOM + .8*_place, goal)
	_go_round(here, PILOT_ROOM + .8*_place, goal)
	position = position.clamp(-CORNER, CORNER)


# Stays outside the circle. When the goal is behind it, slides past on the inner side of the board.
func _go_round(center: Vector3, room: float, goal: Vector3) -> void:
	var away := position - center
	if away.length() >= room:
		return
	away = away.normalized() if away else Vector3.RIGHT
	if away.dot(goal-center) < 0.0:
		var aside := away.cross(Vector3.UP)
		away += aside * (SLIDE/room if aside.dot(goal-position-center) > 0.0 else -SLIDE/room)
	position = center + away.normalized() * room


func _nearest() -> Node3D:
	var target: Node3D
	var nearest := RANGE * RANGE
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.is_queued_for_deletion() or not mob.has_method(&"take_hit"):
			continue
		var distance := position.distance_squared_to(_flat(mob))
		if distance <= nearest:
			nearest = distance
			target = mob
	return target


func _look(target: Node3D) -> void:
	var way := _flat(target) - position
	if way.length_squared() > .01:
		_aim = way.normalized()


func _shoot() -> void:
	var target := _nearest()
	if not target:
		_cooldown = 0.0
		return
	_cooldown += PERIOD
	_look(target)
	_sight = _aim
	_kick = 1.0
	_from = _shoulder() + position + _aim * MOUTH
	_to = _flat(target) + HIT_HEIGHT
	_glow = STREAK
	Numbers.tell(target, damage)
	target.take_hit(damage) # May free any enemy, so nothing below touches the target.
	shot.emit(_from, _to)


# The body leans with the camera, the gun stays level.
func _shoulder() -> Vector3:
	return _mount.transform * SHOULDER


func _process(delta: float) -> void:
	# Physics runs at 60 Hz. Draw between its last two steps on faster screens, and round off sharp turns.
	var now := _before.lerp(position, Engine.get_physics_interpolation_fraction())
	_drawn = _drawn.lerp(now, 1.0 - exp(-24.0*delta))
	_rig.position = _drawn - position
	_age += delta
	var pace := clampf(_velocity.length() / 4.0, 0.0, 1.0)
	_beat += _velocity.length() * 2.6 * delta
	_body.set_instance_shader_parameter(&"beat", _beat)
	_body.set_instance_shader_parameter(&"pace", pace)
	_mount.position.y = .03 + sin(_age*3.6)*.02 + absf(sin(_beat))*.05*pace
	_mount.rotation.z = lerpf(_mount.rotation.z, _velocity.x*-.022, 1.0 - exp(-8.0*delta))
	_draw_gun(delta)
	_glow -= delta
	_streak.visible = _glow > 0.0
	if _streak.visible:
		var gone := 1.0 - _glow/STREAK
		var tail := _from.lerp(_to, gone*gone)
		var axis := _from.direction_to(_to)
		_streak.global_basis = Basis.looking_at(axis, Vector3.RIGHT if absf(axis.y) > .99 else Vector3.UP)
		_streak.global_position = (tail+_to) * .5
		_streak.scale = Vector3(1.0-gone, 1.0-gone, tail.distance_to(_to))


func _draw_gun(delta: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 4.5)
	var turn := lerp_angle(atan2(_sight.x, _sight.z), atan2(_aim.x, _aim.z), 1.0 - exp(-14.0*delta))
	_sight = Vector3(sin(turn), 0, cos(turn))
	var back := _kick * _kick
	_gun.basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -.28 * back)
	_gun.position = _shoulder() - _sight * RECOIL * back
	_mount.rotation.y = .10 * back * signf(_sight.z + .01)
	_gun.set_instance_shader_parameter(&"heat", back)
	var burst := maxf(0.0, _kick * 2.0 - 1.0)
	_flash.visible = burst > 0.0
	_flash.scale = Vector3.ONE * (.35 + .65*burst)
	_light.visible = burst > 0.0
	_light.light_energy = 2.2 * burst
