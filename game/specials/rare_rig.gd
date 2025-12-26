extends Node3D
## The bodies of the rare enemies, made in blender/xuan/rare.py, and how they move. The rules are in
## rare.gd; nothing here decides anything. "Chassis" takes the camera tilt from pilot.register_foe.

const FORGED := preload("res://specials/rare.glb")
const PAINT := preload("res://specials/rare.gdshader")
const Crowd := preload("res://foes/crowd.gd")
const NODES := {"奶奶": "Granny", "熙": "Herald", "区": "Imp", "雨": "Cloud", "鸡": "Chick"}
static var POLE := Vector3(-0.36, 0.44, -0.82).normalized() # The pole of the umbrella, as in rare.py.
static var CHEEK := Quaternion(Vector3(-1.65, -0.15, 1.10).normalized(), Vector3(0.45, 0.72, 1.60).normalized()) # The free arm of 雨 at rest: the hand near the cheek.
static var CLAW := Quaternion(Vector3(-1.65, -0.15, 1.10).normalized(), Vector3(-1.05, 0.95, 1.40).normalized())
static var VEIL := Quaternion(Vector3(-1.65, -0.15, 1.10).normalized(), Vector3(0.80, 1.05, 1.60).normalized()) # The arm of 雨 before her face.
const CHANGE := 0.3 # Seconds in which the make-up of 雨 goes from one stage to the next.
const LOOP := Vector3(0.0, -1.33, 1.07) # The front of the strap of 鸡, as the piece has it.
const FALL := 1.1 # Seconds from the last hit until nothing is left.

static var _kinds := {} # Character -> {"pivot": height, "pieces": [[name, mesh, place, notes]]}
static var _skin: ShaderMaterial

var glyph := ""
var gaze := Vector3.ZERO ## Where the player is, for eyes that look at him.
var clock := 0.0 ## Seconds since the form or its attack began, set by rare.gd.
var wear := 0.0 ## Share of its hit points that is gone.
var _chassis := Node3D.new()
var _body := Node3D.new() # Everything that leans with the character.
var _ground := Node3D.new() # What stays upright.
var _parts := {}
var _homes := {}
var _age := 0.0
var _beat := 0.0 # Phase of the steps.
var _hit := 0.0 # 1 when hit, then falling to 0.
var _shy := 0.0 # 1 when 雨 has been hit, then slowly falling to 0.
var _down := -1.0 # Seconds since it was beaten.
var _last := Vector3.ZERO
var _way := Vector3.ZERO # Smoothed velocity.
var _swing := Vector2.ZERO # A weight on a string: angle and speed.
var _stages := {} # Piece of 雨 -> the numbers of lit lamps at which it is there.
var _stage := 4 # The lamps that are lit, and the stage that is shown; the change takes a moment.
var _shown := 4
var _change := 0.0
var _ruin := 0.0 # 0 perfect, 1 the last stage.
var _flakes: Array[Node3D] = [] # Of the wool of 鸡, when it is beaten.
var _flying := {} # After bursting: piece -> [speed, spin].


static func _pieces(text: String) -> Dictionary:
	if _kinds.is_empty():
		_skin = ShaderMaterial.new()
		_skin.shader = PAINT
		var crate := FORGED.instantiate()
		for kind: String in NODES:
			var form: Node3D = crate.find_child(NODES[kind], true, false)
			var list := []
			for part: MeshInstance3D in form.find_children("*", "MeshInstance3D", true, false):
				var mesh := part.mesh
				part.mesh = null # Or all pieces of all five take a place among the instance variables, and a browser has 64.
				mesh.surface_set_material(0, _skin)
				list.append([part.name.trim_prefix(NODES[kind] + "_"), mesh, part.position, part.get_meta("extras", {})])
			_kinds[kind] = {"pivot": float(form.get_meta("extras").pivot), "pieces": list}
		crate.free()
	return _kinds[text]


## One piece of a body, for effects that go with it.
static func mesh_of(text: String, id: String) -> Mesh:
	return _pieces(text).pieces.filter(func(piece: Array) -> bool: return piece[0] == id)[0][1]


func _init(text: String) -> void:
	glyph = text
	name = "Glyph_" + text
	_beat = randf_range(0.0, TAU) # The strokes of glyph/factory.gd draw one number too: the seeds keep their games.
	var kind := _pieces(text)
	_chassis.name = "Chassis"
	_chassis.position.y = kind.pivot
	_chassis.rotation.x = deg_to_rad(-27.0)
	add_child(_chassis)
	_chassis.add_child(_body)
	add_child(_ground)
	for piece: Array in kind.pieces:
		for id: String in _names(piece):
			var view := MeshInstance3D.new()
			view.name = id
			view.mesh = piece[1]
			Crowd.set_apart(view)
			_parts[id] = view
			var when: String = str(piece[3].get("when", ""))
			if when:
				_stages[view] = when
				view.visible = "4" in when
	for piece: Array in kind.pieces:
		var on: String = piece[3].get("on", "")
		var above: Node3D = _parts[on] if on else (_body if piece[3].get("lean", 0) else _ground)
		var origin := Vector3.ZERO
		if on:
			origin = kind.pieces.filter(func(other: Array) -> bool: return other[0] == on)[0][2]
		elif piece[3].get("lean", 0):
			origin.y = kind.pivot
		for id: String in _names(piece):
			_homes[id] = piece[2] - origin
			_parts[id].position = _homes[id]
			above.add_child(_parts[id])


# A piece with `copies` is there several times: Blade0, Blade1 ...
static func _names(piece: Array) -> Array:
	var copies := int(piece[3].get("copies", 0))
	return range(copies).map(func(i: int) -> String: return piece[0] + str(i)) if copies else [piece[0]]


func _ready() -> void:
	_last = global_position


func set_lamps(count: float) -> void:
	_tell(&"lamps", count)
	if _stages and count >= 1.0 and int(count) != _stage:
		_stage = int(count)
		_change = CHANGE


## A hit that it survives.
func hurt() -> void:
	_hit = 1.0
	_shy = 1.0
	_swing.y += 7.0


## Beaten or escaped: the last movement. Afterwards the body removes itself.
func leave(beaten: bool) -> void:
	_down = 0.0
	if not beaten:
		_down = FALL * 0.62
	elif glyph == "鸡":
		for i in 9:
			var flake := MeshInstance3D.new()
			flake.mesh = mesh_of("鸡", "Fluff")
			flake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_ground.add_child(flake)
			_flakes.append(flake)


## The armour is blown off: every piece flies its own way. Afterwards the body removes itself.
func burst() -> void:
	_down = 0.0
	_tell(&"flash", 1.0)
	var middle := global_position + Vector3.UP * 0.9
	for id: String in _parts:
		var piece := _part(id)
		if not piece.visible or id.begins_with("Flame"):
			piece.hide()
			continue
		var place := piece.global_transform
		var box := piece.get_aabb()
		var out := place * box.get_center() - middle
		out.z = absf(out.z) * 0.6 - 0.4 # More to the sides than at the camera.
		var share := float(id.hash() % 100) / 100.0
		piece.top_level = true
		piece.global_transform = place
		_flying[piece] = [out.normalized() * (3.6 + 2.2 * share) + Vector3.UP * (1.7 + 1.5 * share), Vector3(share - 0.5, 1.0 - share, 0.3).normalized() * (4.0 + 4.0 * share), box.get_center()]


func _fly(delta: float) -> void:
	var rest := 1.0 - smoothstep(FALL * 0.45, FALL * 0.95, _down)
	_tell(&"flash", maxf(0.0, 1.0 - _down * 5.0))
	for piece: MeshInstance3D in _flying:
		var way: Array = _flying[piece]
		way[0].y -= 13.0 * delta
		var centre: Vector3 = piece.global_transform * (way[2] as Vector3)
		var turn := Basis(way[1].normalized(), way[1].length() * delta) if way[1].length() > 0.01 else Basis.IDENTITY
		var next: Vector3 = centre + way[0] * delta
		if next.y < 0.22 and way[0].y < 0.0: # It lands, bounces once more and slides.
			next.y = 0.22
			way[0] = Vector3(way[0].x * 0.5, -way[0].y * 0.3, way[0].z * 0.5)
			way[1] *= 0.5
		piece.global_basis = turn * piece.global_basis.orthonormalized().scaled_local(Vector3.ONE * maxf(rest, 0.01))
		piece.global_position = next - piece.global_basis * (way[2] as Vector3)


func _tell(what: StringName, value: float) -> void:
	for view: MeshInstance3D in _parts.values():
		Crowd.tell(view, what, value)


func _process(delta: float) -> void:
	_age += delta
	var here := global_position
	if delta > 0.0:
		var speed := (here - _last) / delta
		speed.y = 0.0
		_way = _way.lerp(speed.limit_length(6.0), 1.0 - exp(-9.0 * delta))
	_last = here
	if _hit > 0.0:
		_hit = maxf(0.0, _hit - delta * 4.5)
		_tell(&"flash", _hit * _hit)
	if _down >= 0.0:
		_down += delta
		if _down >= FALL:
			queue_free()
			return
	if _flying:
		_fly(delta)
		return
	match glyph:
		"奶奶": _granny(delta)
		"熙": _herald(delta)
		"区": _imp(delta)
		"雨": _cloud(delta)
		"鸡": _chick(delta)
	if _down >= 0.0:
		_vanish()


func _part(id: String) -> MeshInstance3D:
	return _parts[id]


## A weight on a string, pushed by `force`.
func _dangle(force: float, delta: float) -> float:
	delta = minf(delta, 0.05)
	_swing.y += (force - _swing.x * 60.0 - _swing.y * 3.2) * delta
	_swing.x = clampf(_swing.x + _swing.y * delta, -1.1, 1.1)
	return _swing.x


## A foot swings under its hip in the direction of the walk and lifts on its way forward.
func _step(id: String, phase: float, reach: float, lift: float) -> void:
	var foot := _part(id)
	var force := clampf(_way.length() / 2.5, 0.0, 1.0)
	var swing := sin(phase) * reach * force
	var axis := Vector3.UP.cross(_way).normalized() if force > 0.02 else Vector3.RIGHT
	foot.basis = Basis(axis, swing) * Basis(Vector3.UP, clampf(_way.x * 0.28, -0.9, 0.9))
	foot.position = _homes[id] + Vector3.UP * maxf(0.0, cos(phase)) * lift * force


# Quick little steps. The stick taps on every second one, the purse swings, the trolley hops along.
func _granny(delta: float) -> void:
	var speed := _way.length()
	_beat += delta * (2.0 + speed * 5.6)
	var force := clampf(speed / 2.5, 0.0, 1.0)
	var sit := clampf(_down / 0.32, 0.0, 1.0)
	sit = sit * sit * (1.0 + 0.35 * sin(minf(_down, 0.7) * 14.0) * (1.0 - clampf(_down / 0.7, 0.0, 1.0))) if _down > 0.0 else 0.0
	_step("FootL", _beat, 0.42, 0.12)
	_step("FootR", _beat + PI, 0.42, 0.12)
	var bounce := absf(sin(_beat)) * 0.055 * force + sin(_age * 2.6) * 0.012 * (1.0 - force)
	_body.position = Vector3(sin(_beat) * 0.035 * force, bounce - 0.30 * sit, -0.12 * sit)
	_body.rotation = Vector3(0.05 * force + 0.10 * _hit - 0.16 * sit, 0.0, sin(_beat) * 0.045 * force - _way.x * 0.022)
	# She looks where the player is, and when he is close she shakes her head at him.
	var to := gaze - global_position
	var near := 1.0 - smoothstep(3.0, 5.0, to.length())
	var head := _part("Head")
	head.position = _homes.Head + Vector3.UP * (0.10 * _hit + 0.02 * sin(_beat + 0.8) * force)
	head.rotation = Vector3(0.06 + 0.10 * near - 0.12 * sit, clampf(to.x * 0.14, -0.55, 0.55) + sin(_age * 13.0) * 0.16 * near, -_body.rotation.z * 0.8 + sin(_age * 1.9) * 0.03)
	# The shawl of armour shrugs with every step.
	for side: String in ["ShawlL", "ShawlR"]:
		var e := -1.0 if side == "ShawlL" else 1.0
		_part(side).rotation.z = e * (0.035 * sin(_beat + e * 0.9) * force + 0.12 * _hit - 0.10 * sit)
	var weight := _dangle(-_way.x * 2.2 + sin(_beat * 0.5) * 9.0 * force, delta)
	_part("Purse").rotation = Vector3(0.10 * sin(_beat) * force, 0.0, weight)
	var tap := sin(_beat * 0.5)
	_part("Cane").rotation = Vector3(-0.32 * tap * force + 0.9 * sit, 0.0, 0.10 * _hit)
	_part("Cane").position.y = _homes.Cane.y + maxf(0.0, cos(_beat * 0.5)) * 0.10 * force + 0.26 * sit
	_part("Pull").rotation.x = 0.08 * sin(_beat * 0.5 + 0.6) * force
	var cart := _part("Trolley")
	var yaw := clampf(_way.x * 0.30, -1.0, 1.0) * (1.0 if _way.z >= 0.0 else -1.0)
	cart.rotation.y = lerp_angle(cart.rotation.y, yaw, 1.0 - exp(-6.0 * delta))
	cart.rotation.z = 0.05 * sin(_beat * 1.5) * force + 1.45 * smoothstep(0.05, 0.42, _down)
	cart.rotation.x = 0.10 * force * signf(_way.z + 0.01)
	cart.position.y = _homes.Trolley.y + absf(sin(_beat * 0.75)) * 0.05 * force
	for wheel: String in ["WheelL", "WheelR"]:
		_part(wheel).rotation.x += speed * delta / 0.15


# How far something is that starts at `from` and takes `long` seconds, from 0 to 1.
func _at(time: float, from: float, long: float) -> float:
	return smoothstep(0.0, 1.0, (time - from) / long)


# Overshoots its goal a little and swings back.
func _snap(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 + 2.4 * pow(x - 1.0, 3.0) + 1.4 * pow(x - 1.0, 2.0)


# Stands on the spot and gives a parade. The fan opens blade by blade, a boot stamps for every jet that lights
# up, the staff rises and points at the player - and out comes one spark. Then everything hangs its head.
func _herald(delta: float) -> void:
	var out := _at(clock, 2.75, 0.5) # The disappointment.
	var show := _at(clock, 0.1, 1.7) * (1.0 - out)
	var stamp := fposmod(clock, 0.42) / 0.42 if clock < 1.68 else 1.0
	var kick := sin(PI * clampf(stamp * 2.2, 0.0, 1.0))
	var side := 1.0 if int(clock / 0.42) % 2 else -1.0
	var land := exp(-9.0 * absf(stamp - 0.45)) * float(clock < 1.68)
	_body.position = Vector3(side * 0.05 * kick, 0.03 * sin(_age * 2.2) - 0.05 * land - 0.13 * out, 0.0)
	_body.rotation = Vector3(-0.09 * show + 0.11 * out + 0.12 * _hit, 0.0, side * 0.025 * kick)
	for id: String in ["FootL", "FootR"]:
		var mine := (id == "FootR") == (side > 0.0)
		_part(id).position = _homes[id] + Vector3.UP * (0.20 * kick if mine else 0.0)
		_part(id).rotation.x = -0.35 * kick if mine else 0.0
	for id: String in ["HalfL", "HalfR"]: # The seam gapes the more it has been hit.
		var e := -1.0 if id == "HalfL" else 1.0
		_part(id).position = _homes[id] + Vector3(e * (0.06 * wear + 0.07 * _hit), 0.0, 0.0)
		_part(id).rotation.z = -e * (0.035 * wear + 0.04 * _hit + 0.008 * sin(_age * 21.0) * wear)
	var look := sin(maxf(clock - 3.1, 0.0) * 2.4) * 0.6 * out # Did anybody see that?
	var to := gaze - global_position
	_part("Head").rotation = Vector3(-0.16 * show + 0.30 * out, lerpf(clampf(to.x * 0.10, -0.45, 0.45), look, out), 0.05 * sin(_age * 1.7))
	# The staff goes up with the jets, comes down like a gun and sags.
	var up := _at(clock, 1.25, 0.45) * (1.0 - _at(clock, 1.92, 0.10))
	var aim := _at(clock, 1.92, 0.10) * (1.0 - out)
	_part("ArmR").rotation = Vector3(-0.75 * up + 0.95 * aim + 0.22 * out, 0.0, 0.25 * up + 0.10 * _hit)
	_part("ArmR").position = _homes.ArmR + Vector3(0.0, 0.10 * up - 0.10 * out, 0.10 * aim)
	_part("ArmL").rotation = Vector3(0.0, 0.0, -0.10 * show + 0.16 * out - 0.10 * _hit)
	var ring := _snap(clock / 0.6) * (1.0 - 0.45 * out)
	_part("Halo").scale = Vector3.ONE * maxf(ring, 0.01)
	_part("Halo").rotation.z += delta * (0.5 + 2.6 * show) * (1.0 - out)
	for i in 9:
		var blade := _part("Blade%d" % i)
		var from := absf(i - 4.0)
		var open := _snap((clock - 0.12 - 0.15 * (4.0 - from)) / 0.55) * (1.0 - _snap((clock - 2.80 - 0.07 * from) / 0.45))
		var shut := (150.0 + 6.0 * i) if i > 4 else (-150.0 - 6.0 * (8 - i)) if i < 4 else 176.0
		blade.rotation.z = deg_to_rad(lerpf(shut, (i - 4.0) * 25.0, open)) * -1.0
		blade.scale = Vector3.ONE * lerpf(0.62, 1.16, open)
		blade.position = _homes["Blade%d" % i] + Vector3(0.0, 0.0, -0.012 * i)
	for i in 4:
		var flame := _part("Flame%d" % i)
		flame.position = Vector3([-2.02, -0.74, 0.42, 1.74][i] * 0.42, _homes["Flame%d" % i].y + (0.18 if i in [0, 3] else 0.16), _homes["Flame%d" % i].z)
		var lit := clampf((clock - 0.42 * i) * 6.0, 0.0, 1.0)
		var burn := lit * lerpf(1.0, 0.22, out) * (0.85 + 0.25 * sin(_age * 31.0 + i * 2.0))
		flame.scale = Vector3(lit, maxf(burn * (1.0 + 0.9 * show * float(clock > 1.5)), 0.01), lit).maxf(0.01)
		flame.visible = lit > 0.0
	_part("Spot").rotation = Vector3(0.45 * out, 0.10 * sin(_age * 2.0), 0.5 * out * (1.0 + 0.3 * sin(_age * 5.0)))
	if _down >= 0.0:
		_body.rotation.x -= 1.2 * _at(_down, 0.0, 0.4)


# Runs for its life: long steps, arms over its head, skidding round the corners.
func _imp(delta: float) -> void:
	var speed := _way.length()
	_beat += delta * (3.0 + speed * 3.6)
	var force := clampf(speed / 3.0, 0.0, 1.0)
	var fall := _at(_down, 0.0, 0.34)
	for side: String in ["L", "R"]:
		var phase := _beat + (PI if side == "R" else 0.0)
		_step("Foot" + side, phase, 0.95, 0.12)
		_part("Shin" + side).rotation.x = maxf(0.0, cos(phase)) * 0.95 * force + 0.5 * fall
		_part("Foot" + side).rotation.x -= 1.7 * fall
		_part("Foot" + side).position += Vector3(0.0, -0.30, 0.25) * fall
		var e := -1.0 if side == "L" else 1.0
		_part("Arm" + side).rotation = Vector3(sin(phase * 1.0) * 0.55 * force, 0.0, e * (0.10 + 0.14 * sin(_age * 17.0 + e) * force + 0.35 * fall))
	_body.position = Vector3(0.0, absf(sin(_beat)) * 0.09 * force + 0.02 * sin(_age * 9.0) - 0.42 * fall, 0.0)
	_body.rotation = Vector3(clampf(_way.z * 0.05, -0.22, 0.22) + 0.15 * _hit - 0.70 * fall, clampf(_way.x * 0.05, -0.25, 0.25), -_way.x * 0.045 + sin(_beat) * 0.05 * force)
	var to := gaze - global_position
	_part("Head").rotation = Vector3(0.10 + 0.2 * _hit, clampf(to.x * 0.16, -0.8, 0.8), sin(_age * 23.0) * 0.05 - _body.rotation.z * 0.7)
	_part("Head").position = _homes.Head + Vector3.UP * (absf(sin(_beat + 0.7)) * 0.05 * force + 0.12 * _hit)


# A dancer: the hips lead, the shoulders answer, the sleeves come after. Before each volley she looks away over
# her shoulder and back again; every drop is thrown by a turn of the umbrella. When hit she hides behind it.
func _cloud(delta: float) -> void:
	var kick := 0.0
	var since := 9.0 # Seconds since the last drop was thrown.
	var drop := _part("Drop")
	drop.visible = false
	for i in 4:
		var t := clock - (1.05 + 0.4 * i - 0.72)
		if t >= 0.0:
			since = t
			kick = maxf(kick, exp(-7.0 * t))
			if t < 0.36:
				drop.visible = true
				drop.position = _homes.Drop + Vector3.UP * t * 15.0
				drop.scale = Vector3(1.0 - t, 1.0 + 2.4 * t, 1.0 - t)
	if _change > 0.0:
		_change -= delta
		if _change <= CHANGE * 0.5 and _shown != _stage:
			_shown = _stage
			for piece: Node3D in _stages:
				piece.visible = str(_shown) in _stages[piece]
	_ruin = lerpf(_ruin, [1.0, 1.0, 0.42, 0.12, 0.0][_shown], 1.0 - exp(-12.0 * delta))
	var wild := smoothstep(0.5, 1.0, _ruin) # Only in the last stage: hunched, jerky, no manners.
	var jolt := sin(PI * clampf(_change / CHANGE, 0.0, 1.0))
	_shy = maxf(0.0, _shy - delta * 1.25)
	var hidden := smoothstep(0.0, 0.7, _shy)
	var shy := hidden * (1.0 - wild)
	var away := maxf(_at(clock, 0.0, 0.14) * (1.0 - _at(clock, 0.26, 0.12)), _at(clock, 3.2, 0.3))
	var thrust := maxf(away, hidden) * wild # The face comes forward instead.
	away *= 1.0 - wild
	var t := _age * 2.3
	var twitch := (clampf(sin(t * 1.9) * 7.0, -1.0, 1.0) + 0.25 * sin(_age * 31.0) * maxf(0.0, sin(_age * 4.3))) * wild
	var hip := sin(t) * (1.0 - wild) + twitch * 0.9
	# Her weight rests on one leg: that hip is out, the shoulder above it lower.
	_body.position = Vector3(hip * 0.07, absf(cos(t)) * 0.03 - 0.05 * shy - 0.20 * wild, 0.0)
	_body.rotation = Vector3(0.03 * kick + 0.05 * shy + 0.17 * wild + 0.10 * thrust, (0.12 + 0.10 * sin(t * 0.5) - 0.16 * away) * (1.0 - wild), -0.075 * (1.0 - 2.2 * wild) - hip * 0.045 - 0.04 * away + 0.10 * jolt)
	_part("Skirt").position = _homes.Skirt + Vector3(-0.13 - 0.05 * hip, 0.0, 0.0)
	_part("Skirt").rotation = Vector3(0.03 * sin(t * 2.0), 0.16 * sin(t - 0.4) + 0.25 * away + 0.3 * jolt, 0.17 * (1.0 - 1.6 * wild) + hip * 0.11 + 0.06 * away)
	for side: String in ["L", "R"]:
		var e := -1.0 if side == "L" else 1.0
		var half := _part("Half" + side)
		half.position = _homes["Half" + side] + Vector3(e * (0.05 * wear + 0.04 * _hit), 0.0, 0.0)
		half.rotation.z = -e * (0.02 * wear + 0.03 * _hit)
		var lift := maxf(0.0, hip * e)
		_part("Foot" + side).position = _homes["Foot" + side] + Vector3(hip * 0.05 + (0.14 if e > 0.0 else -0.02), lift * 0.07, 0.05 * lift + (0.20 if e > 0.0 else 0.0))
		_part("Foot" + side).rotation.x = -0.14 * lift
	# The glance, and a wink when the eyes come back.
	var to := gaze - global_position
	var head := _part("Head")
	head.position = _homes.Head + Vector3(-hip * 0.02, 0.05 * _hit + 0.12 * wild - 0.10 * thrust, 0.62 * wild + 0.70 * thrust)
	head.rotation = Vector3(0.05 + 0.14 * shy - 0.26 * wild - 0.15 * thrust, lerpf(clampf(to.x * 0.10, -0.45, 0.45), -0.85, away) + 0.5 * jolt, (-0.17 + 0.07 * sin(t - 0.5)) * (1.0 - _ruin) + 0.26 * away - 0.05 * shy + 0.14 * _ruin + 0.10 * twitch)
	var blink := maxf(_at(clock, 0.40, 0.07) * (1.0 - _at(clock, 0.52, 0.08)), 1.0 if fmod(_age, 2.7) < 0.10 else 0.0) * (1.0 - wild)
	_part("Lids").rotation.x = 0.55 * blink + 0.20 * shy
	Crowd.tell(_part("Face%d" % _shown), &"lamps", 0.0 if blink > 0.5 or wild > 0.5 and fmod(_age, 1.1) < 0.07 else 1.0)
	_part("Jaw").rotation.x = 0.10 + 0.32 * thrust + 0.10 * absf(sin(_age * 17.0)) * maxf(0.0, sin(_age * 2.9))
	# The headdress slips to one side, then over the other eye.
	_part("Crown").rotation = Vector3(0.10 * wild, 0.0, -0.42 * smoothstep(0.05, 0.42, _ruin) - 0.38 * wild + 0.05 * twitch)
	_part("Crown").position = _homes.Crown + Vector3(0.16 * smoothstep(0.05, 0.42, _ruin) + 0.34 * wild, 0.02 * _ruin, -0.10 * wild)
	for side: String in ["TassL", "TassR"]:
		_part(side).rotation = Vector3(0.10 * sin(t * 1.7), 0.0, 0.22 * sin(t - 1.1) - head.rotation.z - 0.25 * away * sin(_age * 9.0))
	# The umbrella turns all the time, whirls for every drop and dips in front of the face. Torn, it hangs down.
	_beat += delta * (0.8 * (1.0 - wild) + 15.0 * kick)
	var bow := 0.42 * shy + 0.07 * sin(t * 0.5 + 1.0) + 0.10 * twitch
	var umbrella := Basis(Vector3.RIGHT, bow) * Basis(Vector3.BACK, 0.07 * sin(t - 0.7) - 0.13 * _ruin - 0.42 * wild) * Basis(POLE, _beat)
	for id: String in ["Umbrella", "Torn"]:
		_part(id).basis = umbrella
		_part(id).position = _homes[id] + Vector3.UP * 0.06 * kick
	_part("ArmR").position = _homes.ArmR + Vector3.UP * 0.05 * kick
	# The free hand rests near the cheek; when she is hit it draws a sleeve across the face, up to the eyes.
	# In the last stage it is a claw.
	var arm := _part("ArmL")
	var throw := _at(clock, 0.15, 0.3) * (1.0 - _at(clock, 2.55, 0.5)) # Stretched out while the drops fly.
	arm.basis = Basis(CHEEK).slerp(Basis.IDENTITY, throw).slerp(Basis(VEIL), shy).slerp(Basis(CLAW), wild * (1.0 - 0.5 * throw)) * Basis(Vector3.BACK, 0.07 * sin(t - 0.4) - 0.45 * kick + 0.10 * twitch)
	for i in 4:
		var flick := exp(-2.6 * since) * sin(9.0 * since - 1.1 * i)
		for side: String in ["L", "R"]:
			var e := -1.0 if side == "L" else 1.0
			var share := 1.0 if side == "L" else 0.35
			var angle := (0.09 + 0.045 * i) * sin(t - 0.9 - 0.6 * i) + e * share * 0.55 * flick + 0.08 * twitch
			if side == "L":
				angle += (-0.62 if i == 0 else 0.13) * (1.0 - throw) # Off the character.
				angle = lerpf(angle, 1.62 if i == 0 else -0.04, shy)
			var hang := Basis(Vector3.BACK, angle) * Basis(Vector3.RIGHT, (0.05 + 0.03 * i) * sin(t * 1.3 - 0.7 * i))
			if i == 0: # The first plate hangs straight down, however the arm is held.
				hang = (_part("Arm" + side).basis.inverse() * Basis(Vector3.BACK, -_body.rotation.z) * hang).orthonormalized()
			_part("Slv%s%d" % [side, i]).basis = hang


# A ball of wool: it plops out, shakes itself until every strand flies, and hops, flat on the ground and long in
# the air. Then it leans back and strikes with its beak. Beaten it rolls over.
func _chick(delta: float) -> void:
	var hop := int((clock - 0.32) / 0.75) if clock >= 0.32 else -1
	var t := clock - 0.32 - 0.75 * hop
	var active := hop in [0, 1]
	var duck := _at(t, 0.0, 0.26) * (1.0 - _at(t, 0.32, 0.06)) if active else 0.0
	var air := clampf((t - 0.34) / 0.41, 0.0, 1.0) if active else 0.0
	var fly := sin(PI * air)
	var land := exp(-9.0 * t) * cos(t * 21.0) if hop in [1, 2] else 0.0 # Wobbles after a hop.
	var rest := float(hop >= 2) * _at(clock, 1.95, 0.15)
	var fall := _at(_down, 0.0, 0.40)
	var strike := sin(clock * 6.5) * rest
	var peck := pow(maxf(0.0, strike), 3.0)
	var back := pow(maxf(0.0, -strike), 2.0)
	var plop := exp(-6.0 * _age) * cos(_age * 17.0) # It was squeezed into a much narrower body.
	var shake := _at(_age, 0.30, 0.1) * (1.0 - _at(_age, 0.95, 0.3))
	_beat += delta * 5.0
	var tall := 1.0 - 0.30 * duck + 0.20 * fly - 0.36 * land + 0.30 * plop - 0.10 * _hit + 0.02 * sin(_beat) - 0.12 * fall
	_body.scale = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))
	_body.position = Vector3(0.0, (tall - 1.0) * _chassis.position.y * 0.95 - 0.25 * fall, 0.0)
	_body.rotation = Vector3(0.10 * duck - 0.16 * fly + 0.42 * peck - 0.34 * back + 0.10 * _hit, 0.16 * sin(_age * 38.0) * shake, 0.05 * sin(_beat * 0.5) + 0.16 * sin(_age * 33.0) * shake + 2.5 * fall)
	for i in _flakes.size(): # A puff of wool; the last two sink slowly.
		var a := TAU * i / _flakes.size() + 0.4
		var slow := i >= _flakes.size() - 2
		var out := 1.0 - exp(-(1.6 if slow else 4.0) * _down)
		_flakes[i].position = Vector3(cos(a) * out * 1.5 + 0.15 * sin(_age * 5.0 + i), 1.0 + out * (1.3 if slow else 0.5 + 0.5 * sin(a)) - (0.5 if slow else 0.9) * _down * _down, 0.6 + sin(a) * out * 0.7)
		_flakes[i].rotation = Vector3(_age * 2.0 + i, i, _age * 1.3)
		_flakes[i].scale = Vector3.ONE * (0.75 if slow else 0.5) * clampf((FALL - _down) * 4.0, 0.01, 1.0)
	var body := _part("Body")
	var puff := clampf(shake + 0.8 * _hit + 0.5 * maxf(0.0, land) + 0.9 * fall, 0.0, 1.0)
	body.set_instance_shader_parameter(&"fluff", puff)
	var tuft := _part("Tuft")
	tuft.set_instance_shader_parameter(&"fluff", puff * 0.6)
	tuft.rotation = Vector3(0.30 * fly - 0.45 * peck + 0.35 * back, 0.0, 0.26 * sin(_beat * 0.9) + 0.7 * sin(_age * 31.0) * shake)
	tuft.scale = Vector3(1.0, 1.0 - 0.35 * maxf(0.0, land) + 0.25 * fly, 1.0)
	var to := gaze - global_position
	_part("Head").position = _homes.Head + Vector3(clampf(to.x * 0.03, -0.10, 0.10), 0.0, 0.12 * peck)
	# The strap keeps to the ground however the ball leans. In a hop it hangs, then floats, and slaps the ground.
	var level := (-_chassis.rotation.x - _body.rotation.x) * (1.0 - fall)
	var lift := (0.10 - 0.42 * smoothstep(0.25, 0.75, air)) * minf(1.0, fly * 2.0) - 0.20 * maxf(0.0, sin(t * 21.0)) * exp(-7.0 * t) * float(hop in [1, 2])
	var strap := _part("Strap")
	strap.rotation = Vector3(level + lift, 0.0, 0.05 * sin(_beat * 0.7) + 0.12 * sin(_age * 30.0) * shake)
	for i in 2: # Not into the ground.
		var under := 0.13 - (strap.global_transform * LOOP).y
		strap.rotation.x -= maxf(0.0, under) / (LOOP.z * maxf(0.1, scale.x))
	for side: String in ["L", "R"]:
		var e := -1.0 if side == "L" else 1.0
		_part("Foot" + side).position = _homes["Foot" + side] + Vector3(0.05 * e * fly, -0.40 * fly - 0.10 * fall, 0.34 * fly)
		_part("Foot" + side).rotation.x = 0.7 * sin(_age * 26.0 + e * 1.5) * maxf(fly, fall)


# The last third of the fall: it folds up into nothing.
func _vanish() -> void:
	if _down > FALL * 0.62:
		var rest := 1.0 - smoothstep(FALL * 0.62, FALL, _down)
		scale = Vector3(rest, rest * rest, rest).maxf(0.01)
		_tell(&"flash", 1.0 - rest)
