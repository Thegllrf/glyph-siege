extends RefCounted

const Ranks := preload("res://glyph/ranks.gd")

# The source GLBs retain individual mechanical parts for editing. Battle units
# share one mesh per glyph with one surface per material, not one per part.
const SOURCES := {
	"弓": preload("res://glyph/models/bow.glb"),
	"引": preload("res://glyph/models/draw.glb"),
	"口": preload("res://glyph/models/maw.glb"),
	"尸": preload("res://glyph/models/husk.glb"),
	"死": preload("res://glyph/models/reaper.glb"),
}
const CHESS := {
	"車": preload("res://glyph/models/chariot.glb"),
	"馬": preload("res://glyph/models/horse.glb"),
	"炮": preload("res://glyph/models/cannon.glb"),
	"象": preload("res://glyph/models/elephant.glb"),
}
const HEIGHT := {
	"車": 2.36, "馬": 2.28, "炮": 2.25, "象": 2.25, "尸": 1.36, "死": 1.86,
	"弓": 2.00, "引": 2.00, "口": 1.25, "刀": 1.47, "光": 2.00, "甲": 1.75,
	"金": 1.62, "木": 1.50, "水": 1.50, "火": 1.50, "土": 1.40, "炎": 2.05, "森": 2.05,
	"奶奶": 1.80, "熙": 2.40, "区": 1.60, "雨": 2.40, "鸡": 1.60,
}
const PLAYERS := ["車", "馬", "炮", "象", "弓", "引", "光"]
const LARGE := ["甲", "死", "炎", "森"]
const LAMPS := {
	"熙": [Vector2(-1.44, -1.32), Vector2(-0.47, -1.32), Vector2(0.47, -1.32), Vector2(1.44, -1.32)],
	"雨": [Vector2(-0.72, 0.29), Vector2(0.72, 0.29), Vector2(-0.72, -0.64), Vector2(0.72, -0.64)],
}
const RARE_COLORS := {
	# Body, edge, emissive strip
	"奶奶": ["FFE39B", "C46E12", "FFB52E"],
	"熙": ["FFDA74", "E84291", "FF6BAF"],
	"区": ["E5FF68", "579624", "B6FD16"],
	"雨": ["9DEAFF", "2457DF", "14B5FF"],
	"鸡": ["FFEE89", "FA9919", "FFE84B"],
}
const ELEMENT_COLORS := {
	# Body, emissive strip
	"金": ["D9A315", "FFDC4A"],
	"木": ["1F9E4C", "4DFF7E"],
	"水": ["1C74D8", "3FC4FF"],
	"火": ["E0381A", "FF7A1E"],
	"土": ["9A5A2C", "F0A35C"],
	"炎": ["F0441A", "FFC23A"],
	"森": ["128A45", "B4FF4A"],
}
# Machines with limbs: height of the written character in the model, and the gap below the feet.
const WRITTEN := {"車": 4.77, "馬": 4.6, "炮": 4.25, "象": 4.85}
const GAP := {"車": 0.3, "馬": 0.1, "炮": 0.0, "象": 0.0}
static var _meshes: Dictionary = {}
static var _wing: ArrayMesh
static var _shadow: CylinderMesh

static func make(text: String) -> Node3D:
	if not HEIGHT.has(text):
		push_warning("Unrecognized glyph %s, using 口" % text)
		text = "口"
	var chess := CHESS.has(text)
	var ranked := Ranks.has(text)
	if not chess and not ranked and not _meshes.has(text):
		var source: Node3D
		if text == "刀":
			source = _blade()
		elif text in ["光", "甲"] or RARE_COLORS.has(text):
			source = _mechanical(text)
		elif ELEMENT_COLORS.has(text):
			source = _elemental(text)
		else:
			source = SOURCES[text].instantiate() as Node3D
		_meshes[text] = _batch(source)
		source.free()
	var player := text in PLAYERS
	var anchor: Node3D
	if chess:
		anchor = ChessRig.new()
	else:
		anchor = LampRig.new() if LAMPS.has(text) else Node3D.new()
	anchor.name = "Glyph_" + text
	var mount := Hover.new()
	mount.name = "Chassis"
	mount.altitude = 1.25 if player else (1.06 if text == "甲" else 0.80)
	if RARE_COLORS.has(text) or ELEMENT_COLORS.has(text) or text in ["尸", "死"]:
		mount.altitude = HEIGHT[text] * 0.5 + 0.18
	mount.phase = 0.0 if player else randf_range(0.0, TAU)
	mount.position.y = mount.altitude
	mount.rotation.x = deg_to_rad(-27.0)
	anchor.add_child(mount)
	var body: MeshInstance3D
	if chess:
		var model := (CHESS[text] as PackedScene).instantiate()
		var chassis := model.get_node("Chassis")
		body = chassis.get_node("Armor")
		for part in chassis.find_children("*", "Node3D"):
			part.owner = null
		for moving in chassis.get_children():
			if moving != body:
				moving.reparent(body, false)
		chassis.remove_child(body)
		model.free()
	else:
		body = MeshInstance3D.new()
		body.name = "Armor"
		body.mesh = Ranks.mesh(text, HEIGHT[text]) if ranked else _meshes[text]
	if body.has_node("Stroke_1"):
		# HEIGHT is the height of the character. Head, legs and weapons reach beyond it.
		var factor: float = HEIGHT[text] / WRITTEN[text]
		body.scale = Vector3.ONE * factor
		mount.altitude = GAP[text] - _sole(body) * factor
		mount.position.y = mount.altitude
		mount.sway = 0.0 if text in ["炮", "象"] else 1.0
	elif not ranked: # That mesh is in metres and centred already.
		var bounds := body.mesh.get_aabb()
		var factor: float = HEIGHT[text] / bounds.size.y
		body.scale = Vector3.ONE * factor
		body.position = -bounds.get_center() * factor
	if not player:
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shadow := _make_shadow()
		if text in LARGE:
			shadow.scale = Vector3(1.52, 1.0, 1.52)
		elif text == "奶奶":
			shadow.scale = Vector3(2.8, 1.0, 1.2)
		elif LAMPS.has(text):
			shadow.scale = Vector3(1.9, 1.0, 1.9)
		anchor.add_child(shadow)
	mount.add_child(body)
	if anchor is ChessRig:
		anchor.install(body, text)
	elif anchor is LampRig:
		anchor.install(body, text)
	elif text == "鸡":
		for side in [-1, 1]:
			var wing := Wing.new()
			wing.name = "WingL" if side < 0 else "WingR"
			wing.mesh = _wing
			wing.side = side
			wing.position = Vector3(-1.24 if side < 0 else 1.43, 0.24, -0.04)
			wing.scale.x = side
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(wing)
			wing._process(0.0)
	return anchor


class ChessRig extends Node3D:
	var drive: Drive
	## The side that fired last: 0 left, 1 right.
	var swinging: int:
		get:
			return drive.active

	func install(armor: MeshInstance3D, text: String) -> void:
		drive = Rig.new() if armor.has_node("Stroke_1") else Drive.new()
		drive.name = "Drive"
		drive.install(armor, text)
		armor.add_child(drive)

	func recoil(direction: Vector3) -> void:
		drive.recoil(direction)

	func empower() -> void:
		drive.empower()

	## Where the shot leaves the weapon: the tip of the blade or lance, the mouth of the gun.
	## Side 0 is left, 1 right, -1 the one that fired last. Right after recoil() the blade is in
	## the middle of its cut.
	func muzzle(side := -1) -> Vector3:
		return drive.muzzle(side)


# Keep the display rig self-contained when the hangar reparents Armor.
# Chassis owns the camera-facing tilt. The drive moves its children only.
class Drive extends Node:
	var hull: MeshInstance3D
	var rest: Vector3
	var model: String
	var iris: Node3D
	var center: Vector3
	var rails: Array[Node3D]
	var fins: Array[Node3D]
	var sockets: Array[Vector3]
	var hinges: Array[Vector3]
	var emitters: Array[StandardMaterial3D]
	var age := 0.0
	var charged := false
	var deployment := 0.0
	var kick := 0.0
	var direction := Vector3.ZERO
	var active := 0

	func install(armor: MeshInstance3D, text: String) -> void:
		hull = armor
		model = text
		rest = hull.position
		iris = hull.get_node("Iris")
		center = iris.position
		for suffix in ["L", "R"]:
			var rail := hull.get_node("Rail" + suffix) as Node3D
			var fin := hull.get_node("Fin" + suffix) as Node3D
			rails.append(rail)
			sockets.append(rail.position)
			fins.append(fin)
			hinges.append(fin.position)
		_power_up()
		_process(0.0)

	# Per-instance energy envelope, shared hard surfaces and geometry.
	func _power_up() -> void:
		var copies := {}
		var pieces := hull.find_children("*", "MeshInstance3D", true, false)
		pieces.append(hull)
		for part in pieces:
			for s in part.mesh.get_surface_count():
				var skin := part.mesh.surface_get_material(s) as StandardMaterial3D
				if skin and skin.emission_enabled:
					if not copies.has(skin):
						var current := skin.duplicate() as StandardMaterial3D
						copies[skin] = current
						emitters.append(current)
					part.set_surface_override_material(s, copies[skin])

	func recoil(aim: Vector3) -> void:
		direction = Vector3(aim.x, 0.0, aim.z).normalized()
		kick = 1.0
		active = 1 - active
		_process(0.0)

	func empower() -> void:
		charged = true

	func muzzle(side: int) -> Vector3:
		return rails[active if side < 0 else side].global_position

	func _process(delta: float) -> void:
		age += delta
		kick = move_toward(kick, 0.0, delta * (3.35 if model == "炮" else 5.9))
		if charged:
			deployment = minf(1.0, deployment + delta * 1.65)
		var recoil_force := kick * kick
		var slide := smoothstep(0.0, 0.67, deployment)
		var unfold := smoothstep(0.24, 1.0, deployment)
		var pulse := sin(deployment * PI)
		var force := 0.136 if model == "炮" else 0.073
		var mount := hull.get_parent() as Node3D
		var local_aim := mount.basis.inverse() * direction if mount else direction
		hull.position = rest - local_aim * force * recoil_force
		iris.rotation.z += delta * (0.61 + 2.5 * unfold + 8.2 * kick + 6.0 * pulse)
		iris.position = center + Vector3.BACK * (0.09 * unfold - 0.08 * recoil_force)
		iris.scale = Vector3.ONE * (1.0 + 0.11 * unfold + 0.13 * pulse + 0.07 * kick)
		for i in 2:
			var side := float(2 * i - 1)
			var fired := recoil_force if model != "馬" or active == i else 0.0
			var expansion := 0.25 * slide + 0.07 * pulse
			rails[i].position = sockets[i] + Vector3(
				side * (expansion + 0.075 * fired),
				(0.14 if model == "馬" else 0.04) * slide - 0.21 * fired,
				0.12 * slide - 0.10 * fired)
			rails[i].rotation.z = side * (-0.12 * unfold + 0.085 * fired)
			fins[i].position = hinges[i] + Vector3(side * 0.12, -0.09, 0.04) * slide
			fins[i].rotation.z = side * (0.08 + 0.86 * unfold + 0.23 * kick + 0.035 * sin(age * 3.5))
		var power := 2.92 + 0.26 * sin(age * 3.1) + 2.15 * slide + 4.8 * pulse + 4.5 * kick
		for glow in emitters:
			glow.emission_energy_multiplier = power

# Machines with limbs. Everything is found by its name: legs and arms trail behind the
# movement, weapons follow the aim, the armour opens with the blend shape of its parts.
class Rig extends Drive:
	const TOP_SPEED := 7.2
	const WEAPON := {"馬": 0, "炮": 1} # The side of the weapon. 車 changes sides with every shot.
	const REACH := 1.05 # Half of a cut, in radians.
	const TURRET := 0.7 # How far the gun on the shoulder turns.
	const THRUST := {"馬": 0.35, "炮": 0.75}
	# The front legs of 象: upper arm, forearm and sole of the right one, lifted and on the ground.
	const LIFTED: Array[Vector3] = [Vector3(0.96, -0.78, -0.46), Vector3(-0.04, -0.76, 1.80), Vector3(0.04, -0.52, 0.86)]
	const PLANTED: Array[Vector3] = [Vector3(0.45, -1.60, 0.05), Vector3(0.15, -2.80, 0.50), Vector3.DOWN]
	const STRETCH := 0.3 # The right leg is modelled lifted and is too short for the ground.
	static var _tips := {}
	var limbs := {}
	var plates: Array[MeshInstance3D] = []
	var jets: Array[MeshInstance3D] = []
	var spikes: Array[Vector3] = [] ## The way of each flame.
	var tips: Array # For each weapon: its tip, its tip when open, the direction of its width.
	var raised: Array[float] = [0.0, 1.0] # The front feet of 象. At rest the right one is up.
	var folding := false ## The swap moves the strokes.
	var flow := Vector2.ZERO
	var turning := 0.0
	var stride := 0.0
	var beat := 0.4 # Seconds between two shots.
	var quiet := 9.0 # Seconds since the last shot.
	var since: Array[float] = [9.0, 9.0]
	var aims: Array[Vector3] = [Vector3.BACK, Vector3.BACK]
	var _last := Vector3.INF
	var _opened := {}

	func install(armor: MeshInstance3D, text: String) -> void:
		hull = armor
		model = text
		rest = hull.position
		iris = hull.get_node("Iris")
		center = iris.position
		active = WEAPON.get(text, 0)
		for part: MeshInstance3D in hull.find_children("*", "MeshInstance3D", true, false):
			if part.name.begins_with("Jet"):
				jets.append(part)
				spikes.append(part.mesh.get_aabb().get_center().normalized())
			else:
				limbs[String(part.name)] = part
			if part.get_blend_shape_count():
				plates.append(part)
		for suffix in ["L", "R"]:
			rails.append(limbs["Rail" + suffix])
			fins.append(limbs["Fin" + suffix])
		for i in 2:
			sockets.append(rails[i].position)
			hinges.append(fins[i].position)
		if not _tips.has(text):
			_tips[text] = [_tip(rails[0]), _tip(rails[1])]
		tips = _tips[text]
		_power_up()
		_process(0.0)

	# The point farthest from the hand, and the direction of the widest part around that axis.
	static func _tip(weapon: MeshInstance3D) -> Array[Vector3]:
		var points: PackedVector3Array = weapon.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var at := 0
		for i in points.size():
			if points[i].length_squared() > points[at].length_squared():
				at = i
		var axis := points[at].normalized()
		var wide := Vector3.ZERO
		for point in points:
			var off := point.slide(axis)
			if off.length_squared() > wide.length_squared():
				wide = off
		var open := points[at]
		var shapes: Array = weapon.mesh.surface_get_blend_shape_arrays(0)
		if shapes:
			open = shapes[0][Mesh.ARRAY_VERTEX][at]
			if (weapon.mesh as ArrayMesh).blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE:
				open += points[at]
		return [points[at], open, wide.normalized()]

	func muzzle(side: int) -> Vector3:
		var i: int = WEAPON.get(model, active if side < 0 else side)
		return rails[i].to_global(tips[i][0].lerp(tips[i][1], smoothstep(0.0, 1.0, deployment)))

	func recoil(aim: Vector3) -> void:
		direction = Vector3(aim.x, 0.0, aim.z).normalized()
		kick = 1.0
		if direction:
			active = WEAPON.get(model, 1 - active)
			if model == "象":
				active = int(raised[1] >= raised[0])
			beat = lerpf(beat, clampf(quiet, 0.05, 0.8 if model == "象" else 0.5), 0.6)
			aims[active] = direction
			quiet = 0.0
			since[active] = 0.0
		_process(0.0)

	func _process(delta: float) -> void:
		age += delta
		quiet += delta
		for i in 2:
			since[i] += delta
		kick = move_toward(kick, 0.0, delta * (3.35 if model == "炮" else 5.0))
		if charged:
			deployment = minf(1.0, deployment + delta * 1.65)
		_feel(delta)
		var open := smoothstep(0.0, 1.0, deployment)
		var pulse := sin(deployment * PI)
		var force := kick * kick
		var mount := hull.get_parent() as Node3D
		var frame := mount.basis if mount else Basis.IDENTITY
		var aim := frame.inverse() * direction
		# A swordsman steps into the cut, a gun is pushed back.
		hull.position = rest + aim * (-0.136 if model == "炮" else (0.06 if model == "車" else -0.06)) * force
		if model == "象":
			hull.position = rest + Vector3.DOWN * 0.16 * force
		hull.rotation = Vector3(0.13 * flow.y, 0.0, -0.13 * flow.x)
		if model == "象":
			hull.rotation += Vector3(0.10, 0.0, 0.10 * (1 - 2 * active)) * force
		iris.rotation.z += delta * (0.61 + 2.5 * open + 8.2 * kick + 6.0 * pulse)
		_walk(frame.get_euler().x, delta)
		if model == "象":
			_pound(delta, force)
		else:
			_fight(frame, open, force)
		for plate in plates:
			var amount := maxf(open, 0.75 * turning) if plate in fins else open
			if _opened.get(plate, 0.0) != amount:
				_opened[plate] = amount
				plate.set_blend_shape_value(0, amount)
		var burn := 0.07 * sin(age * 31.0) + 0.55 * flow.length() + 0.5 * kick + 0.25 * open - 0.25
		for i in 0 if folding else jets.size():
			var way := spikes[i]
			jets[i].basis = Basis(Vector3.RIGHT + way * way.x * burn, Vector3.UP + way * way.y * burn,
				Vector3.BACK + way * way.z * burn)
		var power := 1.4 + 0.12 * sin(age * 3.1) + 0.4 * open + 2.5 * pulse + 0.8 * kick
		for glow in emitters:
			glow.emission_energy_multiplier = power

	# The movement of the unit on the ground, from -1 to 1, and how sharply it changes.
	func _feel(delta: float) -> void:
		var unit := hull.get_parent_node_3d()
		if delta <= 0.0 or not unit or not unit.is_inside_tree():
			return
		var at := unit.global_position
		var step := at - _last
		_last = at
		var now := Vector2(step.x, step.z) / (delta * TOP_SPEED)
		if not now.length() < 2.0: # Also the first frame.
			return
		var before := flow
		flow = flow.lerp(now, 1.0 - exp(-8.0 * delta))
		var swing := minf(1.0, (flow - before).length() / delta * 0.28)
		turning = maxf(swing, turning * exp(-3.2 * delta))

	func _walk(tilt: float, delta: float) -> void:
		var speed := minf(1.0, flow.length())
		# The view tilts the machine, the legs stay below it. A hovering one shows them more.
		var upright := (-0.2 if model == "車" else -0.5) * tilt
		stride += delta * 11.0 * speed
		for i in 2:
			var side := float(2 * i - 1)
			var suffix := "R" if i else "L"
			var sway := sin(age * 1.7 + i * 1.9)
			if model in ["炮", "象"]:
				var step := side * sin(stride) * speed
				_turn("Leg" + suffix, Vector3(upright + 0.32 * step * flow.y, 0.0, -0.32 * step * flow.x))
				_turn("Shin" + suffix, Vector3(0.30 * maxf(0.0, step), 0.0, 0.0))
			else:
				_turn("Leg" + suffix, Vector3(upright + 0.30 * flow.y + 0.10 * speed + 0.03 * sway, 0.0, -0.26 * flow.x))
				_turn("Shin" + suffix, Vector3(0.28 * speed + 0.04 * sway, 0.0, -0.10 * flow.x))
				fins[i].rotation.z = side * (0.02 * sway + 0.05 * turning) - 0.10 * flow.x
			_turn("Arm" + suffix, Vector3(0.16 * flow.y + 0.03 * sway, 0.0, -0.14 * flow.x))
			_turn("Fore" + suffix, Vector3(0.10 * flow.y, 0.0, 0.05 * side * sway))
		if model == "馬" and not folding:
			# The four dots gallop, one after the other.
			for i in 4:
				var step := sin(stride + i * 1.7) * speed
				_turn("Stroke_%d" % (7 + i), Vector3(0.22 * step * flow.y, 0.0, -0.22 * step * flow.x))
				_turn("Shin_%d" % (7 + i), Vector3(upright + 0.35 * speed * (0.5 + 0.5 * cos(stride + i * 1.7)), 0.0, 0.0))
		_turn("Head", Vector3(-0.10 * flow.y, 0.18 * flow.x, 0.10 * flow.x))

	func _turn(limb: String, angles: Vector3) -> void:
		if limbs.has(limb):
			limbs[limb].rotation = angles

	func _fight(frame: Basis, open: float, force: float) -> void:
		if model == "炮":
			var barrel: Vector3 = tips[1][0].normalized()
			var way := (frame * Basis(hull.quaternion)).inverse() * aims[1]
			way = barrel.slerp(way, minf(1.0, TURRET / maxf(0.01, barrel.angle_to(way))))
			way.y = maxf(way.y, 0.25)
			var hold := 1.0 - smoothstep(1.0, 1.8, quiet)
			rails[1].quaternion = Quaternion.IDENTITY.slerp(Quaternion(barrel, way.normalized()), hold)
			rails[1].position = sockets[1] - rails[1].quaternion * barrel * THRUST[model] * force
			return
		var twist := 0.0
		for i in 2:
			if WEAPON.get(model, i) != i:
				continue
			var side := float(2 * i - 1)
			var stroke := _stroke(i) if model == "車" else Vector2(1.0 - smoothstep(0.6, 1.2, quiet), 0.0)
			twist -= side * stroke.x * (0.14 * stroke.y + 0.05)
			_reach(i, side, stroke, frame, open)
			if model == "馬":
				rails[i].position = sockets[i] - rails[i].quaternion * tips[i][0].normalized() * THRUST[model] * force
		hull.rotation.y = twist

	# 象 pounds with its front feet in turn: one comes down with the shot, the other is drawn up.
	func _pound(delta: float, force: float) -> void:
		var idle := quiet > 1.8 * beat
		for i in 2:
			var side := float(2 * i - 1)
			var suffix := "R" if i else "L"
			var goal := float(i) if idle else float(i != active and quiet > 0.2 * beat)
			raised[i] = move_toward(raised[i], goal, delta * (18.0 if goal < raised[i] and not idle else 2.4 / beat))
			var amount := smoothstep(0.0, 1.0, 1.0 - raised[i] if i else raised[i])
			var arm: Node3D = limbs["Arm" + suffix]
			var fore: Node3D = limbs["Fore" + suffix]
			var from: Array[Vector3] = [fore.position, sockets[i], LIFTED[2] if i else Vector3.DOWN]
			var turned := Quaternion.IDENTITY
			var parts: Array[Node3D] = [arm, fore, rails[i]]
			for k in 3:
				var way := (PLANTED if i else LIFTED)[k] * Vector3(side, 1.0, 1.0)
				var turn := Quaternion(from[k].normalized(), (turned.inverse() * way).normalized())
				turned *= turn
				parts[k].quaternion *= Quaternion.IDENTITY.slerp(turn, amount)
			rails[i].position = sockets[i] + sockets[i].normalized() * STRETCH * amount * i
			fins[i].rotation = Vector3(0.0, side * (0.05 * sin(age * 1.7 + i) + 0.35 * force + 0.25 * turning), 0.0)

	# How far an arm has left its rest, and where in the cut it is, from -1 to 1. The shot
	# falls on the middle of the cut: 0.03 at once, the end after a tenth of a second. The arm
	# goes back the same way, not through the body, and is drawn again after two beats, when
	# its next shot is due. Fast fire turns into an even weave of both blades.
	func _stroke(i: int) -> Vector2:
		var time := since[i]
		var turn := 2.0 * beat
		var length := minf(0.14, 0.3 * turn)
		var back := smoothstep(1.2 * length, 0.62 * turn, time)
		var ready := smoothstep(0.62 * turn, 0.97 * turn, time)
		var at := 1.0 - 2.0 * pow(maxf(0.0, 0.75 * (1.0 - time / length)), 2.5)
		at = lerpf(at, -1.0, smoothstep(0.0, 0.7, back))
		var weave := smoothstep(0.15, 0.10, beat)
		at = lerpf(at, 0.65 * sin(TAU * minf(time / turn, 1.0)), weave)
		var out := lerpf(maxf(1.0 - smoothstep(0.5, 1.0, back), ready), 1.0, weave)
		return Vector2(out * (1.0 - smoothstep(turn + 0.15, turn + 0.6, time)), at)

	# Turns shoulder, elbow and wrist until the weapon points into the stroke.
	func _reach(i: int, side: float, stroke: Vector2, frame: Basis, open: float) -> void:
		var suffix := "R" if i else "L"
		var arm: Node3D = limbs["Arm" + suffix]
		var fore: Node3D = limbs["Fore" + suffix]
		var local := (frame * Basis(hull.quaternion)).inverse()
		var aim := local * aims[i]
		var inside := -aim.x * side
		if model == "車":
			# A cut to the other side passes in front of the body, wherever the enemy stands.
			aim.z = lerpf(aim.z, maxf(aim.z, 0.87), smoothstep(0.1, 0.45, inside))
			aim.x = maxf(aim.x * side, -0.5) * side
			aim = aim.normalized()
		# In front from the outside to the inside and downwards, beside the body straight down.
		var level := 0.85 * smoothstep(-0.2, 0.5, aim.z)
		var cut := (level * side * aim.cross(local.y) - (1.0 - 0.5 * level) * local.y).slide(aim).normalized()
		var angle := stroke.y * (REACH + 0.32 * open)
		var way := aim * cos(angle) + cut * sin(angle)
		# A lance goes above the head to reach the other side, or it would hide the character.
		var above := smoothstep(0.0, 0.3, inside) if model == "馬" else 0.0
		inside = -way.x * side
		if model == "車" and inside > 0.6:
			way = Vector3(-0.6 * side, way.y, way.z + inside - 0.6)
		way = way.normalized()
		var axis: Vector3 = tips[i][0].normalized()
		var flat: Vector3 = tips[i][2]
		var edge := (cut * cos(angle) - aim * sin(angle)).slide(way).normalized()
		if cut.dot(flat) < 0.0:
			edge = -edge
		var bend := Vector3(side * 0.35, -0.25, 0.1)
		var upper := arm.quaternion
		var lower := upper * fore.quaternion
		var turned := Basis(edge, way, edge.cross(way)) * Basis(flat, axis, flat.cross(axis)).transposed()
		var blade := turned.get_rotation_quaternion()
		blade = lower.slerp(blade, stroke.x)
		var high := Vector3(side * 0.1, 1.0, -0.15).normalized()
		var hand := (way + 0.3 * bend).normalized().slerp(high, above)
		var elbow := (way + bend).normalized().slerp(high, above)
		lower = lower.slerp(Quaternion(sockets[i].normalized(), hand), stroke.x)
		upper = upper.slerp(Quaternion(fore.position.normalized(), elbow), stroke.x)
		arm.quaternion = upper
		fore.quaternion = upper.inverse() * lower
		rails[i].quaternion = lower.inverse() * blade
		if limbs.has("Pad" + suffix):
			limbs["Pad" + suffix].quaternion = Quaternion.IDENTITY.slerp(upper, 0.3)

# Folded on reveal, two quick beats, then park the blades clear of 又 and 鸟.
class Wing extends MeshInstance3D:
	var side: float
	var age := 0.0

	func _process(delta: float) -> void:
		age = minf(0.5, age + delta)
		var wave := cos(age * 4.0 * TAU)
		rotation.z = side * (-0.58 - 0.77 * wave * (1.0 - age * 2.0))
		if age >= 0.5:
			set_process(false)

# The shared armor keeps all four dark sockets. Only these indicators change
# when a single enemy takes damage or winds up its attack.
class LampRig extends Node3D:
	var lamps: Array[MeshInstance3D] = []

	func install(body: MeshInstance3D, text: String) -> void:
		var lens := CylinderMesh.new()
		lens.height = 0.055
		lens.top_radius = 0.153
		lens.bottom_radius = 0.17
		lens.radial_segments = 8
		lens.rings = 1
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color("FF9925") if text == "熙" else Color("36DFFF")
		glass.emission_enabled = true
		glass.emission = glass.albedo_color
		glass.emission_energy_multiplier = 5.0
		lens.material = glass
		for point in LAMPS[text]:
			var light := MeshInstance3D.new()
			light.name = "Lamp%d" % lamps.size()
			light.mesh = lens
			light.position = Vector3(point.x, point.y, 0.388)
			light.rotation.x = PI * 0.5
			light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(light)
			lamps.append(light)

	func set_lamps(count: int) -> void:
		for i in lamps.size():
			lamps[i].visible = i < count

class Hover extends Node3D:
	var altitude: float
	var phase: float
	var sway := 1.0
	func _process(delta: float) -> void:
		phase += delta * 3.9
		position.y = altitude + sin(phase) * 0.046 * sway
		rotation.z = cos(phase * 0.5) * 0.025 * sway

static func _batch(source: Node3D) -> ArrayMesh:
	var groups := {}
	for item in source.find_children("*", "MeshInstance3D", true, false):
		var part := item as MeshInstance3D
		var xform := part.transform
		var parent := part.get_parent()
		while parent and parent != source:
			if parent is Node3D:
				xform = parent.transform * xform
			parent = parent.get_parent()
		for s in part.mesh.get_surface_count():
			var metal := part.get_active_material(s) as StandardMaterial3D
			if not groups.has(metal):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				if metal:
					var skin := metal.duplicate() as StandardMaterial3D
					if skin.emission_enabled:
						skin.emission_energy_multiplier = 3.45
					st.set_material(skin)
				groups[metal] = st
			groups[metal].append_from(part.mesh, s, xform)
	var merged := ArrayMesh.new()
	for st in groups.values():
		st.commit(merged)
	return merged

# The lowest point of the feet in the coordinates of the model.
static func _sole(body: Node3D) -> float:
	var lowest := 0.0
	for shin: MeshInstance3D in body.find_children("Shin*", "MeshInstance3D", true, false):
		lowest = minf(lowest, shin.get_parent().position.y + shin.position.y + shin.mesh.get_aabb().position.y)
	return lowest

static func _make_shadow() -> MeshInstance3D:
	if not _shadow:
		_shadow = CylinderMesh.new()
		_shadow.top_radius = 0.48
		_shadow.bottom_radius = 0.48
		_shadow.radial_segments = 16
		_shadow.height = 0.008
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.005, 0.01, 0.022, 0.50)
		_shadow.material = m
	var shadow := MeshInstance3D.new()
	shadow.mesh = _shadow
	shadow.name = "Skirt"
	shadow.position.y = 0.026
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shadow

static func _blade() -> Node3D:
	var root := Node3D.new()
	var dark := _material("273144")
	var trim := _material("F05729")
	var edge := _material("FFBB48", true)
	# 横折钩 and 撇. The diagonal's foot extends left of the horizontal bar.
	var points := [
		Vector2(-0.97, 1.02), Vector2(0.99, 1.02),
		Vector2(0.79, -1.06), Vector2(0.29, -0.85),
		Vector2(-0.10, 0.93), Vector2(-0.36, -0.16), Vector2(-1.16, -1.06)
	]
	for i in [0, 1, 2, 4, 5]:
		var difference: Vector2 = points[i+1] - points[i]
		var mid: Vector2 = (points[i+1] + points[i]) * 0.5
		_segment(root, mid, difference, dark, 0.45, 0.45, 0.0)
		_segment(root, mid, difference, trim, 0.32, 0.11, 0.24)
		_segment(root, mid, difference, edge, 0.078, 0.04, 0.315)
	for i in [1, 2, 4, 5]:
		_segment(root, points[i], Vector2(0.285, 0), dark, 0.41, 0.20, 0.32)
		_segment(root, points[i], Vector2(0.05, 0), edge, 0.14, 0.045, 0.43)
	return root

static func _material(color: String, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.from_string(color, Color.WHITE)
	m.metallic = 0.46
	m.roughness = 0.34
	m.emission_enabled = glow
	m.emission = m.albedo_color
	return m

# Draw in the XY face plane. Each stroke has a rigid spine, two segmented
# armor strips, a recessed energy rail and exposed hinge bearings.
class Frame extends Node3D:
	var graphite: Material
	var steel: Material
	var enamel: Material
	var rim: Material
	var emitter: Material
	var center: Material

	func path(points: Array, width: float) -> void:
		for i in range(1, points.size()):
			stroke(points[i-1], points[i], width)

	func panel(p: Vector2, angle: float, length: float, width: float, z: float, depth: float, m: Material) -> void:
		var plate := BoxMesh.new()
		plate.size = Vector3(length, width, depth)
		plate.material = m
		var obj := MeshInstance3D.new()
		obj.mesh = plate
		obj.position = Vector3(p.x, p.y, z)
		obj.rotation.z = angle
		add_child(obj)

	func disc(p: Vector2, r: float, z: float, depth: float, m: Material) -> void:
		var cap := CylinderMesh.new()
		cap.radial_segments = 8
		cap.rings = 1
		cap.bottom_radius = r
		cap.top_radius = r * 0.91
		cap.height = depth
		cap.material = m
		var obj := MeshInstance3D.new()
		obj.mesh = cap
		obj.rotation.x = PI * 0.5
		obj.position = Vector3(p.x, p.y, z)
		add_child(obj)

	func bearing(p: Vector2, r: float, core := false) -> void:
		disc(p, r, 0.01, 0.56, graphite)
		disc(p, r * 0.99, 0.307, 0.065, steel)
		disc(p, r * 0.81, 0.35, 0.045, rim)
		disc(p, r * 0.61, 0.385, 0.04, graphite)
		disc(p, r * 0.42, 0.419, 0.038, emitter)
		if core:
			disc(p, r * 0.22, 0.45, 0.024, center)

	func stroke(a: Vector2, b: Vector2, width := 0.39) -> void:
		var axis := (b - a).normalized()
		var normal := Vector2(-axis.y, axis.x)
		var angle := axis.angle()
		var mid := (a + b) * 0.5
		var length := a.distance_to(b)
		panel(mid, angle, length, width, 0.0, 0.38, graphite)
		panel(mid, angle, length - 0.04, width * 0.96, 0.19, 0.055, steel)
		panel(mid, angle, length - 0.08, width * 0.75, 0.224, 0.035, graphite)
		panel(mid, angle, length - 0.10, width * 0.17, 0.251, 0.025, emitter)
		var count := maxi(1, roundi(length / 0.64))
		var span := (length - 0.04) / count
		for j in count:
			var p := a + axis * (0.02 + (j + 0.5) * span)
			panel(p + normal * width * 0.31, angle, span - 0.025, width * 0.32, 0.246, 0.085, enamel)
			panel(p - normal * width * 0.31, angle, span - 0.025, width * 0.30, 0.244, 0.08, rim)
			if span > 0.42:
				for k in [-1, 1]:
					var bolt: Vector2 = p + normal * width * 0.31 + axis * (k * 0.066)
					panel(bolt, angle - 0.42, 0.035, 0.092, 0.295, 0.015, graphite)
		for tip in [a, b]:
			disc(tip, width * 0.48, 0.0, 0.46, steel)
			disc(tip, width * 0.31, 0.247, 0.056, enamel)

	# Solid strip along a polyline, one half width per point, bevelled front edges.
	func ribbon(points: Array[Vector2], halves: Array[float], front: float, depth: float, m: Material) -> void:
		const BEVEL := 0.045
		var last := points.size() - 1
		var rings: Array[PackedVector3Array] = []
		for i in last + 1:
			var before := (points[maxi(i, 1)] - points[maxi(i, 1) - 1]).normalized()
			var after := (points[mini(i, last - 1) + 1] - points[mini(i, last - 1)]).normalized()
			var side := -(before + after).normalized().orthogonal()
			side /= -side.dot(before.orthogonal())
			var p := points[i]
			var top := p + (after if i == 0 else (-before if i == last else Vector2.ZERO)) * minf(BEVEL, halves[i])
			var wide := side * halves[i]
			var narrow := side * maxf(0.0, halves[i] - BEVEL)
			var ring := PackedVector3Array()
			for corner in [[p + wide, front - depth], [p + wide, front - BEVEL], [top + narrow, front],
					[top - narrow, front], [p - wide, front - BEVEL], [p - wide, front - depth]]:
				ring.append(Vector3(corner[0].x, corner[0].y, corner[1]))
			rings.append(ring)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in last:
			var a := rings[i]
			var b := rings[i + 1]
			for k in 6:
				_quad(tool, a[k], b[k], b[(k + 1) % 6], a[(k + 1) % 6])
		for cap in 2:
			var r := rings[cap * last]
			if cap:
				r.reverse()
			_quad(tool, r[0], r[1], r[4], r[5])
			_quad(tool, r[1], r[2], r[3], r[4])
		# _batch drops loose triangles once it appends an indexed mesh such as a disc.
		tool.index()
		tool.set_material(m)
		var obj := MeshInstance3D.new()
		obj.mesh = tool.commit()
		add_child(obj)

	func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		var normal := (c - a).cross(b - d).normalized()
		if normal.is_zero_approx():
			return
		tool.set_normal(normal)
		for v in [a, b, c, a, c, d]:
			tool.add_vertex(v)

	# One armoured pen stroke: dark hull, coloured plate, bright strip.
	func brush(points: Array, width: float, sharp := false) -> void:
		var count := points.size()
		var head: Vector2 = (points[1] - points[0]).normalized()
		var tail: Vector2 = (points[count - 1] - points[count - 2]).normalized()
		for layer in [[0.0, 0.20, 0.42, graphite], [width * 0.17, 0.28, 0.10, enamel], [width * 0.36, 0.32, 0.06, emitter]]:
			var inset: float = layer[0]
			var half := width * 0.5 - inset
			var end: Vector2 = points[count - 1] - tail * inset * (3.2 if sharp else 1.0)
			var path: Array[Vector2] = [points[0] + head * inset, points[0] + head * (inset + half * 0.45)]
			var halves: Array[float] = [half * 0.55, half]
			for i in range(1, count - 1):
				path.append(points[i])
				halves.append(half)
			path.append_array([end - tail * half * (3.0 if sharp else 0.45), end])
			halves.append_array([half, 0.0 if sharp else half * 0.55])
			ribbon(path, halves, layer[1], layer[2], layer[3])
		# Thin clamps cross the plate but not the strip. Short strokes have none:
		# from the high camera a gap there reads as two dots.
		for i in range(1, count):
			var run: Vector2 = points[i] - points[i - 1]
			if run.length() < 0.95:
				continue
			for t in ([0.2] if sharp and i == count - 1 else [0.25, 0.75]):
				panel(points[i - 1] + run * t, run.angle(), 0.055, width * 1.04, 0.10, 0.39, graphite)

	# Dark struts behind the plates tie the parts of an elite into one machine.
	func brace(a: Vector2, b: Vector2) -> void:
		panel((a + b) * 0.5, (b - a).angle(), a.distance_to(b), 0.17, -0.06, 0.22, graphite)

	# Black visor with two slanted slits, the mark of every element enemy.
	func visor(p: Vector2, r: float) -> void:
		disc(p, r, 0.03, 0.56, graphite)
		disc(p, r * 0.97, 0.33, 0.06, enamel)
		disc(p, r * 0.80, 0.37, 0.06, graphite)
		for side in [-1.0, 1.0]:
			ribbon([p + Vector2(side * 0.66, 0.24) * r, p + Vector2(side * 0.36, 0.06) * r, p + Vector2(side * 0.10, -0.22) * r],
				[0.03 * r, 0.16 * r, 0.04 * r], 0.43, 0.06, center)

static func _elemental(text: String) -> Node3D:
	var rig := Frame.new()
	var palette: Array = ELEMENT_COLORS[text]
	rig.graphite = _material("10141D")
	rig.enamel = _material(palette[0])
	rig.emitter = _material(palette[1], true)
	rig.emitter.emission *= 0.45
	rig.center = _material("FF2418", true)
	match text:
		"金":
			for side in [-1, 1]:
				rig.brush([Vector2(0, 1.52), Vector2(side * 0.60, 0.98), Vector2(side * 1.42, 0.55)], 0.32, true)
				rig.brush([Vector2(side * 0.72, -0.36), Vector2(side * 0.46, -0.90)], 0.26)
			rig.brush([Vector2(-0.64, 0.52), Vector2(0.64, 0.52)], 0.29)
			rig.brush([Vector2(-1.00, -0.08), Vector2(1.00, -0.08)], 0.29)
			rig.brush([Vector2(0, 0.52), Vector2(0, -1.20)], 0.31)
			rig.brush([Vector2(-1.32, -1.26), Vector2(1.32, -1.26)], 0.34)
			rig.visor(Vector2(0, -0.08), 0.31)
		"木":
			_tree(rig, Vector2.ZERO, Vector2.ONE, 0.42)
			rig.visor(Vector2(0, 0.52), 0.38)
		"森":
			_tree(rig, Vector2(0, 0.86), Vector2(1.18, 0.56), 0.29)
			for side in [-1, 1]:
				_tree(rig, Vector2(side * 0.84, -0.86), Vector2(0.62, 0.62), 0.28)
				rig.brace(Vector2(side * 1.30, 0.42), Vector2(side * 0.84, -0.12))
			rig.brace(Vector2(0, 0.30), Vector2(0, -0.54))
			rig.brace(Vector2(-0.70, -0.54), Vector2(0.70, -0.54))
			rig.visor(Vector2(0, 1.15), 0.29)
		"水":
			rig.brush([Vector2(0, 1.42), Vector2(0, -1.38)], 0.42)
			rig.brush([Vector2(0.05, -1.24), Vector2(-0.62, -0.98)], 0.32, true)
			rig.brush([Vector2(-1.24, 0.55), Vector2(-0.42, 0.55)], 0.36)
			rig.brush([Vector2(-0.52, 0.55), Vector2(-0.72, -0.12), Vector2(-1.36, -0.88)], 0.36, true)
			rig.brush([Vector2(1.12, 1.02), Vector2(0.18, 0.28)], 0.34)
			rig.brush([Vector2(0.16, 0.36), Vector2(0.62, -0.34), Vector2(1.42, -1.02)], 0.38, true)
			rig.visor(Vector2(0, 0.42), 0.38)
		"火":
			_flame(rig, Vector2.ZERO, Vector2.ONE, 0.42)
			rig.visor(Vector2(0, 0.02), 0.38)
		"炎":
			_flame(rig, Vector2(0, 0.86), Vector2(0.86, 0.60), 0.31)
			_flame(rig, Vector2(0, -0.86), Vector2(1.10, 0.62), 0.33)
			rig.brace(Vector2(0, 0.86), Vector2(0, -0.10))
			for side in [-1, 1]:
				rig.brace(Vector2(side * 0.80, 0.30), Vector2(side * 1.02, -0.60))
			rig.visor(Vector2(0, -0.85), 0.36)
		"土":
			rig.brush([Vector2(-0.96, 0.36), Vector2(0.96, 0.36)], 0.42)
			rig.brush([Vector2(0, 1.32), Vector2(0, -1.10)], 0.44)
			rig.brush([Vector2(-1.36, -1.16), Vector2(1.36, -1.16)], 0.48)
			rig.visor(Vector2(0, 0.36), 0.38)
	return rig

static func _tree(rig: Frame, o: Vector2, s: Vector2, width: float) -> void:
	for side in [-1, 1]:
		rig.brush([o + Vector2(side * 0.06, 0.48) * s, o + Vector2(side * 0.50, -0.26) * s, o + Vector2(side * 1.36, -1.06) * s], width * 0.92, true)
	rig.brush([o + Vector2(-1.22, 0.52) * s, o + Vector2(1.22, 0.52) * s], width)
	rig.brush([o + Vector2(0, 1.42) * s, o + Vector2(0, -1.42) * s], width)

static func _flame(rig: Frame, o: Vector2, s: Vector2, width: float) -> void:
	rig.brush([o + Vector2(-0.74, 0.86) * s, o + Vector2(-1.16, 0.06) * s], width * 0.95)
	rig.brush([o + Vector2(1.16, 0.94) * s, o + Vector2(0.62, 0.20) * s], width * 0.95)
	rig.brush([o + Vector2(0, 0.02) * s, o + Vector2(0.50, -0.70) * s, o + Vector2(1.40, -1.40) * s], width, true)
	rig.brush([o + Vector2(0, 1.44) * s, o + Vector2(0, -0.02) * s, o + Vector2(-0.50, -0.70) * s, o + Vector2(-1.40, -1.40) * s], width, true)

static func _mechanical(text: String) -> Node3D:
	var rig := Frame.new()
	rig.graphite = _material("111B30")
	rig.steel = _material("9CB3D2")
	rig.center = _material("FFFBE3", true)
	if RARE_COLORS.has(text):
		var palette: Array = RARE_COLORS[text]
		rig.enamel = _material(palette[0])
		rig.rim = _material(palette[1])
		rig.emitter = _material(palette[2], true)
	match text:
		"奶奶":
			_twin(rig)
		"熙":
			_radiance(rig)
		"区":
			_open_frame(rig)
		"雨":
			_rain(rig)
		"鸡":
			_chick(rig)
		"光":
			rig.enamel = _material("94ECFF")
			rig.rim = _material("7550EB")
			rig.emitter = _material("22D7FF", true)
			rig.stroke(Vector2(0, 1.43), Vector2(0, 0.15))
			for side in [-1, 1]:
				rig.stroke(Vector2(side * 1.02, 1.18), Vector2(side * 0.62, 0.61), 0.34)
			rig.stroke(Vector2(-1.29, 0.15), Vector2(1.29, 0.15))
			rig.stroke(Vector2(-0.46, 0.15), Vector2(-0.63, -0.80))
			rig.stroke(Vector2(-0.63, -0.80), Vector2(-1.28, -1.37))
			rig.stroke(Vector2(0.40, 0.15), Vector2(0.40, -1.26))
			rig.stroke(Vector2(0.40, -1.26), Vector2(1.28, -1.26))
			rig.stroke(Vector2(1.28, -1.26), Vector2(1.32, -0.79), 0.32)
			rig.bearing(Vector2(0, 0.15), 0.37, true)
			rig.bearing(Vector2(-0.63, -0.80), 0.22)
			rig.bearing(Vector2(0.40, -1.26), 0.22)
		"甲":
			rig.enamel = _material("AC4AE3")
			rig.rim = _material("EE2362")
			rig.emitter = _material("FF1681", true)
			for y in [1.34, 0.40, -0.54]:
				rig.stroke(Vector2(-1.16, y), Vector2(1.16, y), 0.38)
			rig.stroke(Vector2(0, 1.34), Vector2(0, -1.45), 0.415)
			for side in [-1, 1]:
				var x: float = side * 1.16
				rig.stroke(Vector2(x, 1.34), Vector2(x, -0.54), 0.46)
				rig.panel(Vector2(x + side * 0.25, 0.42), 0.0, 0.30, 1.58, 0.02, 0.49, rig.graphite)
				for i in [-1, 0, 1]:
					var p := Vector2(x + side * 0.25, 0.42 + i * 0.49)
					rig.panel(p, 0.15 * side, 0.29, 0.42, 0.26, 0.085, rig.enamel)
					rig.panel(p, 0.15 * side, 0.15, 0.06, 0.309, 0.02, rig.emitter)
				for y in [1.34, -0.54]:
					rig.bearing(Vector2(x, y), 0.285)
			rig.bearing(Vector2(0, 0.40), 0.37, true)
	return rig

static func _twin(rig: Frame) -> void:
	# Both 奶 faces share the same axle and purse. Leave an open seam to
	# distinguish the 女 arms of the second face from the first 乃.
	rig.panel(Vector2(0, 0.02), 0.0, 1.18, 0.13, -0.14, 0.13, rig.steel)
	for shift in [-1.58, 1.58]:
		var o := Vector2(shift, 0)
		rig.path([o + Vector2(-0.67, 1.44), o + Vector2(-1.18, -0.37),
			o + Vector2(-0.16, -1.10)], 0.264)
		rig.path([o + Vector2(-0.34, 0.74), o + Vector2(-0.63, -0.67),
			o + Vector2(-1.28, -1.31)], 0.24)
		rig.stroke(o + Vector2(-1.36, 0.48), o + Vector2(-0.01, 0.56), 0.24)
		rig.path([o + Vector2(0.04, 1.13), o + Vector2(1.15, 1.13),
			o + Vector2(0.86, 0.12), o + Vector2(1.33, 0.12),
			o + Vector2(1.14, -1.29), o + Vector2(0.74, -1.17)], 0.27)
		rig.path([o + Vector2(0.44, 1.13), o + Vector2(0.28, -0.51),
			o + Vector2(-0.02, -1.35)], 0.26)
		rig.bearing(o + Vector2(0.44, 1.13), 0.19, true)
		rig.bearing(o + Vector2(-1.18, -0.37), 0.155)
	# Offset hanging coin purse with twin clasp, round coin and square hole.
	rig.panel(Vector2(3.04, -0.36), -0.74, 0.95, 0.095, -0.01, 0.14, rig.steel)
	var purse := Vector2(3.43, -1.01)
	rig.disc(purse, 0.57, 0.00, 0.39, rig.rim)
	rig.disc(purse, 0.46, 0.21, 0.10, rig.enamel)
	rig.disc(purse, 0.32, 0.28, 0.06, rig.rim)
	rig.disc(purse, 0.23, 0.33, 0.05, rig.emitter)
	rig.panel(purse, 0.0, 0.15, 0.15, 0.37, 0.03, rig.graphite)
	rig.panel(purse + Vector2(0, 0.41), 0, 0.87, 0.14, 0.24, 0.13, rig.steel)
	for side in [-1, 1]:
		rig.disc(purse + Vector2(0.12 * side, 0.56), 0.115, 0.25, 0.16, rig.enamel)

static func _socket(rig: Frame, p: Vector2) -> void:
	rig.disc(p, 0.254, 0.09, 0.41, rig.steel)
	rig.disc(p, 0.219, 0.30, 0.047, rig.enamel)
	rig.disc(p, 0.174, 0.335, 0.046, rig.graphite)

static func _radiance(rig: Frame) -> void:
	# Upper 臣 and 巳 use narrow plating to keep their counters open.
	rig.stroke(Vector2(-1.98, 1.44), Vector2(-1.98, -0.49), 0.219)
	rig.path([Vector2(-0.14, 1.56), Vector2(-1.55, 1.56),
		Vector2(-1.55, -0.57), Vector2(-0.12, -0.57)], 0.228)
	rig.stroke(Vector2(-0.86, 1.56), Vector2(-0.86, 0.89), 0.216)
	rig.path([Vector2(-1.55, 0.89), Vector2(-0.24, 0.89),
		Vector2(-0.24, 0.14), Vector2(-1.55, 0.14)], 0.22)
	rig.stroke(Vector2(-0.86, 0.12), Vector2(-0.86, -0.57), 0.216)
	rig.path([Vector2(0.27, 1.50), Vector2(1.46, 1.50),
		Vector2(1.46, 0.57), Vector2(0.27, 0.57)], 0.266)
	rig.path([Vector2(0.27, 1.50), Vector2(0.27, -0.48),
		Vector2(1.62, -0.48), Vector2(1.67, 0.02)], 0.274)
	rig.bearing(Vector2(0.27, -0.48), 0.19, true)
	for point in LAMPS["熙"]:
		var tilt := -0.39 if point.x < -1 else 0.39
		rig.panel(point, tilt, 0.295, 0.61, 0.027, 0.25, rig.rim)
		rig.panel(point + Vector2(0.31 * sin(tilt), -0.26), tilt, 0.126, 0.28, 0.06, 0.13, rig.enamel)
		_socket(rig, point)

static func _open_frame(rig: Frame) -> void:
	rig.path([Vector2(1.32, 1.25), Vector2(-1.28, 1.25),
		Vector2(-1.28, -1.25), Vector2(1.35, -1.25)], 0.36)
	rig.stroke(Vector2(-0.67, 0.73), Vector2(1.00, -0.75), 0.29)
	rig.stroke(Vector2(0.88, 0.78), Vector2(-0.75, -0.79), 0.31)
	rig.bearing(Vector2(0.11, 0), 0.285, true)
	for y in [-1.25, 1.25]:
		rig.bearing(Vector2(-1.28, y), 0.225)

static func _rain(rig: Frame) -> void:
	rig.stroke(Vector2(-1.62, 1.58), Vector2(1.62, 1.58), 0.32)
	rig.path([Vector2(-1.47, -1.52), Vector2(-1.47, 0.88),
		Vector2(1.47, 0.88), Vector2(1.47, -1.52), Vector2(1.11, -1.41)], 0.299)
	rig.stroke(Vector2(0, 1.58), Vector2(0, -1.48), 0.274)
	rig.bearing(Vector2(0, 0.88), 0.223, true)
	for point in LAMPS["雨"]:
		rig.panel(point, -0.53, 0.68, 0.21, 0.11, 0.21, rig.rim)
		_socket(rig, point)

static func _chick(rig: Frame) -> void:
	# One 鸡 chassis. Short downfolded wing plates sit outside 又 and 鸟.
	rig.path([Vector2(-1.36, 0.83), Vector2(-0.26, 0.83),
		Vector2(-0.64, -0.46), Vector2(-1.39, -1.21)], 0.255)
	rig.stroke(Vector2(-1.27, 0.40), Vector2(-0.15, -1.03), 0.27)
	rig.path([Vector2(0.13, 0.96), Vector2(1.28, 0.96),
		Vector2(1.26, 0.06), Vector2(1.02, 0.13)], 0.228)
	rig.path([Vector2(0.13, 0.96), Vector2(0.13, -0.31), Vector2(1.46, -0.31),
		Vector2(1.35, -1.44), Vector2(0.94, -1.36)], 0.242)
	rig.stroke(Vector2(-0.10, -0.88), Vector2(0.91, -0.88), 0.24)
	rig.bearing(Vector2(0.66, 0.41), 0.218, true)
	rig.stroke(Vector2(0.42, 0.95), Vector2(0.72, 1.38), 0.25)
	var red := _material("A70909", true)
	for i in 3:
		rig.disc(Vector2(0.45 + 0.255 * i, 1.31 + (0.15 if i == 1 else 0.0)), 0.205, 0.18, 0.21, red)
	var feather := Frame.new()
	feather.panel(Vector2(0.4, 0.035), 0.08, 0.79, 0.18, -0.11, 0.18, rig.enamel)
	feather.panel(Vector2(0.33, -0.13), -0.14, 0.63, 0.15, -0.10, 0.18, rig.rim)
	feather.disc(Vector2.ZERO, 0.16, 0.0, 0.41, rig.rim)
	_wing = _batch(feather)
	feather.free()

static func _segment(host: Node3D, mid: Vector2, direction: Vector2, material: Material, width: float, depth: float, z: float) -> void:
	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(direction.length() + 0.10, width, depth)
	box.material = material
	beam.mesh = box
	beam.rotation.z = direction.angle()
	beam.position = Vector3(mid.x, mid.y, z)
	host.add_child(beam)
