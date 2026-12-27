extends Node3D
## The bodies of the rare enemies and how they move. 奶奶, 熙, 区 and 雨 are made in blender/bone/rare.py: their
## strokes are their limbs. 鸡 is a plush toy from blender/xuan/rare.py. The rules are in rare.gd; nothing here
## decides anything. "Chassis" takes the camera tilt from pilot.register_foe.

const PLUSH := preload("res://specials/rare.glb")
const WOOL := preload("res://specials/rare.gdshader")
const GUESTS := preload("res://bone/guests.glb")
const Paint := preload("res://bone/guest_paint.gd")
const Crowd := preload("res://foes/crowd.gd")
const NODES := {"奶奶": "Granny", "熙": "Herald", "区": "Imp", "雨": "Cloud", "鸡": "Chick"}
const LOOP := Vector3(0.0, -1.33, 1.07) # The front of the strap of 鸡, as the piece has it.
const FALL := 1.1 # Seconds from the last hit until nothing is left.

static var _kinds := {} # Character -> {"pivot": height, "pieces": [[name, mesh, place, notes]]}

var glyph := ""
var gaze := Vector3.ZERO ## Where the player is, for eyes that look at him.
var clock := 0.0 ## Seconds since the form or its attack began, set by rare.gd.
var wear := 0.0 ## Share of its hit points that is gone.
var ruin := 0.0 ## The make-up of 雨: 0 perfect, 1 one eye runs, 2 both and a crack, 3 the mask breaks.
var _chassis := Node3D.new()
var _body := Node3D.new() # Everything that leans with the character.
var _ground := Node3D.new() # What stays upright.
var _parts := {}
var _homes := {}
var _skins: Array[ShaderMaterial] = [] # A guest has materials of its own.
var _lamps := {} # Number -> the material of what shines with it.
var _face: ShaderMaterial
var _lit := 4.0 # Lamps that shine now, on their way to _goal.
var _goal := 4.0
var _age := 0.0
var _beat := 0.0 # Phase of the steps.
var _hit := 0.0 # 1 when hit, then falling to 0.
var _shy := 0.0 # 1 when 雨 has been hit, then slowly falling to 0.
var _down := -1.0 # Seconds since it was beaten.
var _last := Vector3.ZERO
var _way := Vector3.ZERO # Smoothed velocity.
var _swing := Vector2.ZERO # A weight on a string: angle and speed.
var _flakes: Array[Node3D] = [] # Of the wool of 鸡, when it is beaten.
var _flying := {} # After bursting: piece -> [speed, spin].


static func _pieces(text: String) -> Dictionary:
	if _kinds.is_empty():
		var wool := ShaderMaterial.new()
		wool.shader = WOOL
		for kind: String in NODES:
			var crate: Node = (PLUSH if kind == "鸡" else GUESTS).instantiate()
			var form: Node3D = crate.find_child(NODES[kind], true, false)
			var list := []
			for part: MeshInstance3D in form.find_children("*", "MeshInstance3D", true, false):
				var mesh := part.mesh
				part.mesh = null # Or all pieces of all five take a place among the instance variables, and a browser has 64.
				mesh.surface_set_material(0, wool if kind == "鸡" else null)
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
	var looks := {}
	for piece: Array in kind.pieces:
		for id: String in _names(piece):
			var view := MeshInstance3D.new()
			view.name = id
			view.mesh = piece[1]
			if text == "鸡":
				Crowd.set_apart(view)
			else:
				view.material_override = _coat(piece[3], looks)
			view.visible = not piece[3].has("hide") and piece[3].get("when", "") != "0"
			_parts[id] = view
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


# Lacquer, a painted face, or a lamp that can go out on its own.
func _coat(notes: Dictionary, looks: Dictionary) -> ShaderMaterial:
	var look: String = notes.get("paint", notes.get("look", glyph))
	var key := look + str(notes.get("lamp", ""))
	if not looks.has(key):
		looks[key] = Paint.mask(look) if notes.has("paint") else Paint.skin(look)
		_skins.append(looks[key])
		if notes.has("paint"):
			_face = looks[key]
		if notes.has("lamp"):
			_lamps[int(notes.lamp)] = looks[key]
	return looks[key]


# A piece with `copies` is there several times: Blade0, Blade1 ...
static func _names(piece: Array) -> Array:
	var copies := int(piece[3].get("copies", 0))
	return range(copies).map(func(i: int) -> String: return piece[0] + str(i)) if copies else [piece[0]]


func _ready() -> void:
	_last = global_position


func set_lamps(count: float) -> void:
	if _goal != count and glyph == "熙" and count <= 1.0:
		_lit = 0.0 # It begins in the dark.
	_goal = count


## Where 熙 throws its spark from.
func muzzle() -> Vector3:
	return _part("Heart").global_position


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
	for skin in _skins:
		skin.set_shader_parameter(what, value)
	if glyph == "鸡":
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
	_lit = move_toward(_lit, _goal, delta * 7.0)
	for number: int in _lamps:
		if number < 5:
			_lamps[number].set_shader_parameter(&"heat", lerpf(0.10, 1.0, clampf(_lit - number + 1.0, 0.0, 1.0)))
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


# She waddles, bent and heavy: the skirt swings one way, the hip with her shoulders and her head the other. The cane
# thumps, the trolley rolls along at her other hand.
func _granny(delta: float) -> void:
	var speed := _way.length()
	_beat += delta * (2.0 + speed * 4.6)
	var force := clampf(speed / 2.5, 0.0, 1.0)
	var sit := clampf(_down / 0.32, 0.0, 1.0)
	sit = sit * sit * (1.0 + 0.35 * sin(minf(_down, 0.7) * 14.0) * (1.0 - clampf(_down / 0.7, 0.0, 1.0))) if _down > 0.0 else 0.0
	# She is deep: leaning towards the camera, the front of her hem would sink into the board.
	_body.position.y = sin(_age * 2.6) * 0.012 * (1.0 - force) + 0.02 - 0.55 * sin(_chassis.rotation.x)
	_body.rotation = Vector3(0.03 * force + 0.10 * _hit, 0.0, -_way.x * 0.015)
	for side: String in ["SideL", "SideR"]:
		var e := -1.0 if side == "SideL" else 1.0
		var phase := _beat + (0.0 if e < 0.0 else PI)
		var up := maxf(0.0, cos(phase)) * force
		_part(side).position = _homes[side] + Vector3(e * 0.12 * sit, 0.14 * up - 0.30 * sit, 0.10 * sin(phase) * force)
		_part(side).rotation = Vector3(-0.16 * sin(phase) * force, 0.0, 0.05 * sin(_beat) * force + e * (0.04 * up + 0.04 * _hit + 0.30 * sit)) # Beaten she does the splits.
	# She looks where the player is, and when he is close she shakes her head at him. Her head stays level while her shoulders roll.
	var to := gaze - global_position
	var near := 1.0 - smoothstep(3.0, 5.0, to.length())
	var head := _part("Head")
	head.position = _homes.Head + Vector3(0.0, 0.07 * _hit + 0.03 * absf(sin(_beat)) * force - 0.05 * sit, 0.10 * near)
	head.rotation = Vector3(0.05 + 0.08 * near + 0.16 * sit, clampf(to.x * 0.12, -0.42, 0.42) + sin(_age * 13.0) * 0.14 * near, -0.7 * _part("SideR").rotation.z + 0.05 * sin(_beat - 0.6) * force + sin(_age * 1.9) * 0.03)
	var thump := maxf(0.0, cos(_beat + 0.5))
	_part("Cane").rotation = Vector3(-0.22 * sin(_beat) * force + 0.3 * sit, 0.0, -_part("SideL").rotation.z + 0.08 * _hit + 0.45 * sit)
	_part("Cane").position = _homes.Cane + Vector3(0.0, 0.16 * thump * force, 0.0)
	# The trolley is on wheels: it rocks, jumps over every joint of the board, and tips over at the end.
	var weight := _dangle(-_way.x * 1.6 + sin(_beat * 0.5) * 7.0 * force, delta)
	var cart := _part("Trolley")
	cart.position = _homes.Trolley + Vector3(0.0, absf(sin(_beat * 0.75)) * 0.06 * force, 0.0)
	cart.rotation = Vector3(0.05 * sin(_beat * 1.5) * force, clampf(_way.x * 0.04, -0.14, 0.14), 0.10 * weight - 1.25 * smoothstep(0.05, 0.42, _down))
	_part("Leek").rotation = Vector3(0.12 * sin(_beat * 1.5 + 0.8) * force, 0.0, 0.10 * sin(_age * 2.1) - 0.4 * weight)
	_part("Fish").rotation = Vector3(0.0, 0.0, 0.05 * sin(_age * 2.7) + 0.22 * sin(_age * 26.0) * maxf(0.0, sin(_age * 1.6) - 0.7) / 0.3 - 0.3 * weight) # It is fresh.
	for wheel: String in ["WheelL", "WheelR"]:
		_part(wheel).rotation.x += speed * delta / 0.36


# How far something is that starts at `from` and takes `long` seconds, from 0 to 1.
func _at(time: float, from: float, long: float) -> float:
	return smoothstep(0.0, 1.0, (time - from) / long)


# Overshoots its goal a little and swings back.
func _snap(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 + 2.4 * pow(x - 1.0, 3.0) + 1.4 * pow(x - 1.0, 2.0)


# Floats on the spot and gives a parade. A burner lights up, it jumps a little higher; the halo grows, the rays
# open one after the other, the heart glares - and out comes one spark. Then everything hangs its head.
func _herald(delta: float) -> void:
	var out := _at(clock, 2.75, 0.5) # The disappointment.
	var show := _at(clock, 0.1, 1.7) * (1.0 - out)
	var stamp := fposmod(clock, 0.42) / 0.42 if clock < 1.68 else 1.0
	var kick := sin(PI * clampf(stamp * 1.6, 0.0, 1.0)) # The push of a burner that has just caught fire.
	var side := 1.0 if int(clock / 0.42) % 2 else -1.0
	_body.position = Vector3(0.0, 0.08 * _lit - 0.26 + 0.10 * kick + 0.05 * sin(_age * 2.2) - 0.16 * out, 0.0)
	_body.rotation = Vector3(-0.09 * show + 0.13 * out + 0.12 * _hit, 0.05 * sin(_age * 1.1), side * 0.035 * kick + 0.015 * sin(_age * 1.7))
	for id: String in ["HalfL", "HalfR"]: # The seam gapes the more it has been hit, and the shoulders rise like wings.
		var e := -1.0 if id == "HalfL" else 1.0
		_part(id).position = _homes[id] + Vector3(e * (0.05 * show + 0.10 * wear + 0.09 * _hit), 0.0, 0.0)
		_part(id).rotation.z = e * (0.05 * show - 0.07 * out) - e * (0.05 * wear + 0.05 * _hit + 0.008 * sin(_age * 21.0) * wear)
	_part("Heart").position = _homes.Heart + (_part("HalfL").position - _homes.HalfL)
	var glare := _at(clock, 1.35, 0.6) * (1.0 - _at(clock, 2.0, 0.25))
	_part("Heart").scale = Vector3.ONE * (1.0 + 0.22 * glare + 0.05 * sin(_age * 7.0))
	_lamps[5].set_shader_parameter(&"heat", 0.55 + 0.45 * show + 1.6 * glare - 0.35 * out)
	var look := sin(maxf(clock - 3.1, 0.0) * 2.4) * 0.6 * out # Did anybody see that?
	var to := gaze - global_position
	_part("Head").rotation = Vector3(-0.12 * show + 0.32 * out, lerpf(clampf(to.x * 0.10, -0.45, 0.45), look, out), 0.05 * sin(_age * 1.7))
	_part("Head").position = _homes.Head + Vector3.UP * (0.06 * kick - 0.07 * out)
	_face.set_shader_parameter(&"heat", 0.5 + 0.7 * show)
	_face.set_shader_parameter(&"blink", 0.55 * out)
	var ring := _snap(clock / 0.6) * (1.0 - 0.30 * out)
	_part("Halo").scale = Vector3.ONE * maxf(ring, 0.01)
	for i in 9:
		var blade := _part("Blade%d" % i)
		var from := absf(i - 4.0)
		var open := _snap((clock - 0.12 - 0.15 * (4.0 - from)) / 0.55) * (1.0 - 0.75 * _snap((clock - 2.80 - 0.07 * from) / 0.45))
		blade.rotation.z = deg_to_rad((i - 4.0) * lerpf(9.0, 25.0, open) + 2.5 * sin(_age * 1.3)) * -1.0
		blade.scale = Vector3(1.0, 1.0, 1.0) * lerpf(0.42, 1.04 + 0.05 * sin(_age * 3.0 + i * 2.0), open)
		blade.position = _homes["Blade%d" % i] + Vector3(0.0, 0.0, -0.012 * i)
	for i in 4:
		var flame := _part("Flame%d" % i)
		var lit := clampf(_lit - i, 0.0, 1.0)
		var burn := lit * lerpf(1.0, 0.35, out) * (0.85 + 0.25 * sin(_age * 31.0 + i * 2.0))
		flame.scale = Vector3(lit, burn * (1.0 + 0.3 * show * float(clock > 1.5)), lit).maxf(0.01)
		flame.visible = lit > 0.0
		_part("Dot%d" % i).rotation.z = 0.05 * sin(_age * 2.4 + i * 1.7)
	if _down >= 0.0:
		_body.rotation.x -= 1.2 * _at(_down, 0.0, 0.4)


# Runs for its life: long steps, hops, skids round the corners, and snaps its shears all the way.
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
		var snap := pow(absf(sin(_age * (4.0 + 9.0 * force))), 2.0) * (0.10 + 0.16 * force) + 0.5 * fall
		_part("Shear" + side).rotation.z = e * (snap + 0.12 * _hit)
	var to := gaze - global_position
	_body.position = Vector3(0.0, absf(sin(_beat)) * 0.11 * force + 0.02 * sin(_age * 9.0) + 0.12 * _hit - 0.50 * fall, 0.0)
	_body.rotation = Vector3(clampf(_way.z * 0.05, -0.22, 0.22) + 0.15 * _hit - 0.70 * fall, clampf(to.x * 0.06 + _way.x * 0.05, -0.45, 0.45), -_way.x * 0.05 + sin(_beat) * 0.07 * force + sin(_age * 23.0) * 0.012)


# A dancer: the hips lead, the shoulders answer, the sleeves come after. Before each volley she looks away over
# her shoulder and back again. She throws the four dots of her character: each flies up out of its place, a sleeve
# flicks after it, and her hat whirls half a turn. When hit she hides behind a sleeve, only her eyes look over it.
func _cloud(delta: float) -> void:
	var kick := 0.0
	var spin := 0.0
	var flick := [0.0, 0.0] # Left and right sleeve.
	for i in 4:
		var t := clock - (1.05 + 0.4 * i - 0.72)
		var dot := _part("Dot%d" % i)
		dot.position = _homes["Dot%d" % i] + Vector3(0.0, 0.05 * sin(_age * 1.9 + i * 1.3), 0.0)
		dot.rotation.z = 0.06 * sin(_age * 1.4 + i * 2.1)
		dot.scale = Vector3.ONE
		if t >= 0.0:
			kick = maxf(kick, exp(-7.0 * t))
			spin += PI * _at(t, 0.0, 0.55)
			flick[i % 2] += clampf(t / 0.12, 0.0, 1.0) * exp(-3.4 * maxf(0.0, t - 0.12))
			if t < 0.36:
				dot.position.y += 14.0 * t * t + 6.0 * t
				dot.scale = Vector3(1.0 - t, 1.0 + 1.6 * t, 1.0 - t)
			else: # A new one gathers.
				dot.scale = Vector3.ONE * maxf(0.01, _snap((t - 0.95) / 0.5) if t > 0.95 else 0.0)
	# The make-up runs down for a moment after each hit. At the end the mask breaks and shows its teeth.
	var goal := 4.0 - clampf(_goal, 1.0, 4.0)
	ruin = lerpf(ruin, goal, 1.0 - exp(-5.0 * delta))
	var broken := goal > 2.5 and ruin > 2.3
	_part("Face").visible = not broken
	for id: String in ["Fury", "Jaw", "Fangs"]:
		_part(id).visible = broken
	var wild := smoothstep(2.2, 2.9, ruin) # Only in the last stage: hunched, jerky, no manners.
	var jolt := sin(PI * clampf(absf(goal - ruin) * 1.2, 0.0, 1.0))
	_shy = maxf(0.0, _shy - delta * 1.25)
	var hidden := smoothstep(0.0, 0.7, _shy)
	var shy := hidden * (1.0 - wild)
	var away := maxf(_at(clock, 0.0, 0.14) * (1.0 - _at(clock, 0.26, 0.12)), _at(clock, 3.2, 0.3))
	var thrust := maxf(away, hidden) * wild # The face comes forward instead.
	away *= 1.0 - wild
	var t := _age * 2.3
	var twitch := (clampf(sin(t * 1.9) * 7.0, -1.0, 1.0) + 0.25 * sin(_age * 31.0) * maxf(0.0, sin(_age * 4.3))) * wild
	var hip := sin(t) * (1.0 - wild) + twitch * 0.8
	# Her weight rests on one leg: that hip is out, the shoulder above it lower.
	var pose := 0.055 + 0.045 * hip
	_body.position = Vector3(hip * 0.05, absf(cos(t)) * 0.03, 0.0)
	_body.rotation = Vector3(0.02 * kick, (0.10 * sin(t * 0.5) - 0.12 * away) * (1.0 - wild), 0.0)
	var bust := _part("Body")
	bust.position = _homes.Body + Vector3(0.09 * pose / 0.1, -0.05 * shy - 0.14 * wild, 0.0)
	bust.rotation = Vector3(0.05 * shy + 0.16 * wild + 0.10 * thrust, 0.0, -pose - 0.04 * away + 0.06 * jolt)
	_part("Skirt").position = _homes.Skirt + Vector3(0.09 * pose / 0.1, -0.05 * shy - 0.02 * wild, 0.0)
	_part("Skirt").rotation = Vector3(0.0, 0.14 * sin(t - 0.4) + 0.25 * away + 0.3 * jolt + 0.5 * kick, pose * 1.1)
	# What hangs behind her stays upright while the character leans.
	_part("Train").position = _homes.Train + Vector3(0.09 * pose / 0.1, 0.0, 0.0)
	_part("Train").rotation = Vector3(-_chassis.rotation.x + 0.04 * sin(t * 1.3), 0.10 * sin(t - 0.8), pose + 0.10 * sin(t - 0.9))
	_part("Tail").rotation = Vector3(-0.6 * _chassis.rotation.x, 0.0, 0.12 * sin(t - 1.3) - 0.3 * away)
	# The glance, and a wink when the eyes come back.
	var to := gaze - global_position
	var head := _part("Head")
	head.position = _homes.Head + Vector3(-hip * 0.02, 0.05 * _hit + 0.04 * wild - 0.10 * thrust, 0.30 * wild + 0.40 * thrust)
	head.rotation = Vector3(0.04 + 0.12 * shy - 0.20 * wild - 0.12 * thrust, lerpf(clampf(to.x * 0.10, -0.45, 0.45), -0.70, away) + 0.3 * jolt, (-0.13 + 0.06 * sin(t - 0.5)) * (1.0 - wild) + 0.20 * away + 0.10 * wild + 0.10 * twitch)
	var blink := maxf(_at(clock, 0.40, 0.07) * (1.0 - _at(clock, 0.52, 0.08)), 1.0 if fmod(_age, 2.7) < 0.10 else 0.0) * (1.0 - wild)
	_face.set_shader_parameter(&"ruin", ruin)
	_face.set_shader_parameter(&"blink", maxf(blink, 0.45 * shy))
	_face.set_shader_parameter(&"heat", 0.35 if wild > 0.5 and fmod(_age, 1.1) < 0.07 else 1.0)
	_part("Jaw").rotation.x = 0.16 + 0.40 * thrust + 0.12 * absf(sin(_age * 17.0)) * maxf(0.0, sin(_age * 2.9))
	for side: String in ["LockL", "LockR"]:
		_part(side).rotation = Vector3(0.08 * sin(t * 1.7), 0.0, 0.14 * sin(t - 1.1) - 0.5 * head.rotation.z)
	# The hat stays across the picture however she turns her head. In the last stage it has slipped and one eave hangs.
	var slip := 0.10 * smoothstep(0.5, 2.0, ruin) + 0.16 * wild
	_part("Crown").rotation = Vector3(0.10 * shy, spin - 0.8 * head.rotation.y + 0.06 * sin(t * 0.5), 0.0)
	_part("Crown").basis = Basis(Vector3.BACK, -slip - 0.6 * head.rotation.z + 0.05 * twitch) * _part("Crown").basis
	_part("Crown").position = _homes.Crown + Vector3(0.05 * wild, 0.05 * kick, 0.0)
	_part("BrimR").rotation = Vector3(0.0, 0.62 * wild, -0.58 * wild + 0.06 * twitch - 0.05 * sin(t - 0.8)) # Back, clear of her face.
	_part("BrimL").rotation.z = 0.05 * sin(t - 0.8) - 0.10 * wild
	# The sleeves. Each plate follows the one above it a little later.
	for side: String in ["L", "R"]:
		var e := -1.0 if side == "L" else 1.0
		var toss: float = flick[int(e > 0.0)]
		var veil := shy if side == "L" else 0.0
		var arm := _part("Arm" + side)
		arm.position = _homes["Arm" + side] + Vector3(0.0, 0.04 * toss, 0.42 * veil + 0.25 * wild)
		arm.rotation.z = lerpf(e * (0.04 + 0.05 * sin(t - 0.6) + 0.95 * toss + 0.38 * wild) - bust.rotation.z, 1.70, veil) + 0.10 * twitch
		for i in 3:
			var wave: float = (0.05 + 0.04 * i) * sin(t - 0.9 - 0.7 * i) + e * toss * [-0.25, 0.30, 0.50][i] - e * wild * [0.05, 0.42, 0.50][i]
			_part("Slv%s%d" % [side, i]).rotation = Vector3(0.05 * sin(t * 1.3 - 0.7 * i), 0.0, lerpf(wave, [0.10, -0.22, -0.40][i], veil))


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
