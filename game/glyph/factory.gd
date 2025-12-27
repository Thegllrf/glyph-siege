extends RefCounted

const Ranks := preload("res://glyph/ranks.gd")
const Paint := preload("res://bone/paint.gd")

# The source GLBs retain individual mechanical parts for editing. Battle units
# share one mesh per glyph with one surface per material, not one per part.
const SOURCES := {
	"弓": preload("res://glyph/models/bow.glb"),
	"引": preload("res://glyph/models/draw.glb"),
}
const CHESS := {
	"車": preload("res://bone/chariot.glb"),
	"馬": preload("res://bone/horse.glb"),
	"炮": preload("res://bone/cannon.glb"),
	"象": preload("res://bone/elephant.glb"),
}
## The machines in lacquer, docs/BONE.md: the strokes are the machine, so nothing leans with the view. For each stroke
## the way it moves when the joints open, at a blow and for good when the machine has grown. Empty: they stay shut.
const LACQUER := {
	"車": [Vector3(0, 0.12, -0.10), Vector3(-0.16, 0, 0), Vector3(0.16, 0, 0), Vector3.ZERO, Vector3(0, -0.05, 0.08), Vector3(0, -0.06, 0.14), Vector3(0, 0.02, 0.34)],
	"馬": [Vector3(-0.07, 0.03, 0.03), Vector3(0, 0.08, -0.03), Vector3(0.02, 0.03, -0.03), Vector3(0.02, -0.02, -0.03), Vector3(0.03, 0.06, 0.08), Vector3(0, -0.04, 0.03)],
	"炮": [Vector3(-0.14, 0.03, 0), Vector3(0.05, 0.10, -0.02), Vector3(-0.05, 0, 0.12), Vector3(0.05, 0, 0.14), Vector3(-0.03, 0.14, -0.04), Vector3(0.14, 0.05, -0.02), Vector3(0, 0.02, -0.06), Vector3(0, -0.04, -0.06), Vector3(0.03, 0, 0.10)],
	"象": [Vector3(-0.08, 0.18, -0.08), Vector3(0.08, 0.16, -0.08), Vector3(-0.14, 0, 0), Vector3(0.10, 0.06, 0), Vector3.ZERO, Vector3(0, -0.06, 0.04), Vector3(-0.10, 0.02, 0.10), Vector3.ZERO, Vector3(-0.12, 0, 0.14), Vector3.ZERO, Vector3(0.12, 0.05, 0.14), Vector3.ZERO],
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
# Machines with limbs: height of the written character in the model, and the gap below the feet. 象 is the heavy one: its
# character is 5.7 high, so it stands 2.9 m tall.
const WRITTEN := {"車": 4.2, "馬": 5.1, "炮": 4.40, "象": 4.35}
const GAP := {"車": 0.0, "馬": 0.0, "炮": 0.0, "象": 0.0}
static var _meshes: Dictionary = {}
static var _wing: ArrayMesh
static var _shadow: CylinderMesh
static var _bottoms := {}

static func make(text: String) -> Node3D:
	if not HEIGHT.has(text):
		push_warning("Unrecognized glyph %s, using 口" % text)
		text = "口"
	var chess := CHESS.has(text)
	var ranked := Ranks.has(text)
	if not chess and not ranked and not _meshes.has(text):
		var source: Node3D
		if text == "光" or RARE_COLORS.has(text):
			source = _mechanical(text)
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
	var mount: Node3D = Ranks.mount(text) if ranked else Hover.new()
	mount.name = "Chassis"
	mount.altitude = 1.25 if player else 0.80
	if RARE_COLORS.has(text) or ELEMENT_COLORS.has(text) or text in ["尸", "死"]:
		mount.altitude = HEIGHT[text] * 0.5 + 0.18
	if ranked and Ranks.mesh(text).has_meta(&"ground"):
		mount.altitude = Ranks.mesh(text).get_meta(&"ground")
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
		body.mesh = Ranks.mesh(text) if ranked else _meshes[text]
	if body.has_node("Stroke_1"):
		# HEIGHT is the height of the character. Head, legs and weapons reach beyond it.
		var factor: float = HEIGHT[text] / WRITTEN[text]
		var grounded := body.has_node("Cart")
		body.scale = Vector3.ONE * factor
		mount.altitude = (0.0 if grounded else GAP[text]) - _sole(body) * factor
		mount.position.y = mount.altitude
		mount.sway = 0.0 if grounded else 1.0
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

	## The cut of the blade that fired last: its hand, where the blade points in the middle and which way it goes there.
	## Empty without swords. Only for the picture.
	func swing() -> Array[Vector3]:
		return drive.swing()

	## Where the next target stands, seen from the machine. Zero without one.
	## by_hand: the player aims. The gun follows without a delay, also while it fires.
	func track(direction: Vector3, by_hand := false) -> void:
		drive.seek = direction
		drive.by_hand = by_hand

	func empower() -> void:
		drive.empower()

	## The next shot is a strong one: 象 rears up for it.
	func brace(strong: bool) -> void:
		drive.braced = strong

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
	var paints: Array[ShaderMaterial] = [] ## Of a machine in lacquer.
	var age := 0.0
	var charged := false
	var deployment := 0.0
	var kick := 0.0
	var direction := Vector3.ZERO
	var seek := Vector3.ZERO
	var by_hand := false
	var active := 0
	var braced := false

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
		if LACQUER.has(model):
			paints = Paint.dress(hull.get_parent_node_3d(), "jade")
			Paint.lamp(iris, Vector3(0, 0.3, 0.2), Color("5dffe0"), 2.0, 2.4)
			return
		var copies := {}
		var pieces := hull.find_children("*", "MeshInstance3D", true, false)
		pieces.append(hull)
		for part in pieces:
			for s in part.mesh.get_surface_count():
				var skin := part.mesh.surface_get_material(s) as StandardMaterial3D
				if skin and skin.emission_enabled:
					var key := [skin, part.name.begins_with("Stroke")] # The arena marks the strokes for the shots.
					if not copies.has(key):
						var current := skin.duplicate() as StandardMaterial3D
						copies[key] = current
						emitters.append(current)
					part.set_surface_override_material(s, copies[key])

	func swing() -> Array[Vector3]:
		return []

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
#
# A machine with depth has a node "Cart". What hangs on it stays level and in its place, only the
# plate with the character leans with the view, about the pivot of the cart. Below the cart, or
# anywhere else: "Wheel..." rolls, "Track..." moves its links by one with its blend shape. The gun of
# 馬 and 炮 is a turret: the parent of its Rail turns about Y, the Rail tilts.
class Rig extends Drive:
	const TOP_SPEED := 7.2
	const WEAPON := {"馬": 0, "炮": 1} # The side of the weapon. 車 changes sides with every shot.
	const REACH := 1.05 # Half of a cut, in radians.
	const INWARD := 0.2 # How far fast cuts go back over the aim.
	const TURRET := 0.7 # How far the gun on the shoulder turns.
	const THRUST := {"馬": 0.35, "炮": 0.35}
	const MIDDLE := 1.7 # Shots leave from here in a change: the mount of a machine that stands on its origin is at its feet.
	static var _tips := {}
	var limbs := {}
	var plates: Array[MeshInstance3D] = []
	var jets: Array[MeshInstance3D] = []
	var spikes: Array[Vector3] = [] ## The way of each flame.
	var tips: Array # For each weapon: its tip, its tip when open, the direction of its width.
	var packed := false ## The weapon is folded up for a change. Shots leave from the middle.
	var flow := Vector2.ZERO
	var turning := 0.0
	var stride := 0.0
	var beat := 0.4 # Seconds between two shots.
	var quiet := 9.0 # Seconds since the last shot.
	var since: Array[float] = [9.0, 9.0]
	var aims: Array[Vector3] = [Vector3.BACK, Vector3.BACK]
	var ways: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] # Of 車: where each blade points in the middle of its cut,
	var cuts: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] # and which way it goes there.
	# The cart.
	const AXLE := {"車": Vector3(1.0, -0.06, 0.20)} # Of the right wheel.
	const STEER := 0.16
	const HOLD := {"馬": 0.23, "炮": 0.11} # Seconds, as long as the flashes in volley.gd.
	const LIFT := {"馬": Vector2(0.04, 0.35), "炮": Vector2(0.16, 0.82)} # The gun looks away, or over the character to the camera.
	const MANE := 0.12 # To the left the gun of 馬 passes the trunk, below the bars: how high.
	const ACROSS := Vector3(0.305, 0.0, 0.952) # 馬 gallops to the left and a little to the camera. Its legs swing about this.
	# The four dots are its legs, in the order in which the feet strike: hind, hind, fore, fore. When it is due in a leap, how
	# far the leg is from upright where it stands, how far it swings, how far the knee folds: forward under the belly, or back.
	const GALLOP := {"10": [0.0, 0.20, 0.58, -1.0], "9": [0.75, 0.12, 0.58, -1.0], "8": [2.9, -0.32, 0.64, 1.45], "7": [3.65, -0.52, 0.70, 1.45]}
	const ROCK := 0.085 # How far the body pitches in every leap.
	# 象 walks on four legs, in the order in which the feet leave the ground. The forelegs are strokes.
	const LEGS := [["LegL", "ShinL", "FootL"], ["Stroke_10", "ForeL", "RailL"], ["LegR", "ShinR", "FootR"], ["Stroke_12", "ForeR", "RailR"]]
	const SKULL := ["Stroke_1", "Stroke_2", "Stroke_3", "Stroke_4", "Stroke_5", "Stroke_6", "Stroke_7", "Stroke_8", "Stroke_9", "Stroke_11", "FinL", "FinR", "BackL", "BackR"]
	const NECK := Vector3(0.0, 2.8, -1.0)
	const PACE := 7.0 # Of its steps, in radians a second.
	const ALERT := 5.0 # An enemy closer than this, in metres, makes it ready to stamp.
	const STEP := Vector2(0.50, 0.50) # How far and how high a foot goes.
	const STAMP: Array[Vector3] = [Vector3(-0.35, 0.92, 0.60), Vector3(0.35, 0.92, 0.60)] # Where a lifted forefoot is: up and towards the player, so that from above the stroke still falls.
	const REAR := 0.30 # How far it rears up on its hind legs for a strong stamp, in radians.
	const PAWS: Array[Vector3] = [Vector3(-0.15, 0.95, 0.3), Vector3(0.15, 0.95, 0.3)] # How much farther its forefeet are then.
	var bones := [] # For each leg: its three parts, the hip, the two bones and the axis of the knee.
	var raised: Array[float] = [0.0, 0.0] # The forefeet of 象.
	var trumpet := 0.0 # How high its trunk is.
	var rock := Vector2.ZERO
	var rear := 0.0
	var rump := Vector3.ZERO # Between the hips of its hind legs.
	var cart: Node3D
	var hinge: Vector3
	var turret := false
	var wheels: Array[MeshInstance3D] = []
	var tracks := {} # Each one with the length of its links.
	var places := {} # The strokes of 馬 that belong to the body, or the head of 象, and where they rest.
	var homes := {} # Where the strokes of a machine in lacquer rest.
	var travel := 0.0 # In the units of the model.
	var gear := 1.0
	var steer := 0.0
	var heading := 0.0 # Of the turret, 0 looks to the camera.
	var lift := 0.0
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
		cart = limbs.get("Cart")
		if cart:
			_install_cart()
		_power_up()
		_process(0.0)

	func _install_cart() -> void:
		hinge = cart.position
		turret = WEAPON.has(model)
		if turret:
			var barrel: Vector3 = tips[active][0].normalized()
			heading = atan2(barrel.x, barrel.z)
			lift = asin(barrel.y)
		for part: String in limbs:
			if part.begins_with("Wheel"):
				wheels.append(limbs[part])
			elif part.begins_with("Track"):
				plates.erase(limbs[part])
				tracks[limbs[part]] = _link(limbs[part].mesh)
			elif model == "馬" and GALLOP.has(part.trim_prefix("Stroke_")):
				places[limbs[part]] = limbs[part].position
		if model == "炮":
			for spade in fins:
				plates.erase(spade)
		if limbs.has("FootL"):
			for names: Array in LEGS:
				var parts: Array = names.map(func(part: String) -> Node3D: return limbs[part])
				var thigh: Vector3 = parts[1].position
				var shin: Vector3 = parts[2].position
				bones.append([parts, parts[0].position, thigh, shin, thigh.cross(shin).normalized()])
			rump = (bones[0][1] + bones[2][1]) * 0.5
			for part: String in SKULL:
				places[limbs[part]] = limbs[part].position

	# The blend shape moves every link to the place of the next one.
	static func _link(track: ArrayMesh) -> float:
		var points: PackedVector3Array = track.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var moved: PackedVector3Array = track.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
		var length := 0.0
		for i in points.size():
			length = maxf(length, moved[i].distance_to(points[i] if track.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED else Vector3.ZERO))
		return length

	# The middle of the points farthest from the hand, a tip or the rim of a mouth, and the direction of
	# the widest part around that axis.
	static func _tip(weapon: MeshInstance3D) -> Array[Vector3]:
		var points: PackedVector3Array = weapon.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var opened := points
		var shapes: Array = weapon.mesh.surface_get_blend_shape_arrays(0)
		if shapes:
			opened = shapes[0][Mesh.ARRAY_VERTEX]
		var reach := 0.0
		for point in points:
			reach = maxf(reach, point.length())
		var rim := {} # Each corner once.
		for i in points.size():
			if points[i].length() > reach - 0.02:
				rim[points[i]] = opened[i]
		var tip := Vector3.ZERO
		var open := Vector3.ZERO
		for point: Vector3 in rim:
			tip += point / rim.size()
			open += rim[point] / rim.size()
		if shapes and (weapon.mesh as ArrayMesh).blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE:
			open += tip
		var axis := tip.normalized()
		var wide := Vector3.ZERO
		for point in points:
			var off := point.slide(axis)
			if off.length_squared() > wide.length_squared():
				wide = off
		return [tip, open, wide.normalized()]

	func muzzle(side: int) -> Vector3:
		if packed:
			var mount := hull.get_parent_node_3d()
			return mount.get_parent_node_3d().get_parent_node_3d().global_position + Vector3.UP * (MIDDLE if LACQUER.has(model) else mount.position.y) + direction * 0.4
		var i: int = WEAPON.get(model, active if side < 0 else side)
		return rails[i].to_global(tips[i][0].lerp(tips[i][1], smoothstep(0.0, 1.0, deployment)))

	func swing() -> Array[Vector3]:
		if packed or cuts[active] == Vector3.ZERO:
			return []
		return [rails[active].global_position, ways[active], cuts[active]]

	func recoil(aim: Vector3) -> void:
		direction = Vector3(aim.x, 0.0, aim.z).normalized()
		kick = 1.0
		if direction:
			active = WEAPON.get(model, 1 - active)
			if model == "象":
				active = int(raised[1] >= raised[0])
			beat = lerpf(beat, clampf(quiet, 0.05, 0.42 if model == "象" else 0.5), 0.6)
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
		hull.rotation = Vector3(0.13 * flow.y, 0.0, -0.13 * flow.x)
		if bones:
			_pound(delta, open, force)
			rock = _rock(force)
			hull.rotation += Vector3(-rock.y, 0.0, rock.x - 0.5 * REAR * rear)
		if paints: # It stands as its cart does.
			var lean := _sway() if bones else Basis.from_euler(Vector3(0.05 * flow.y - 0.05 * force, 0.0, -0.09 * flow.x))
			if model == "馬": # Down with the forelegs, up over the hind legs.
				lean *= Basis(ACROSS.normalized(), ROCK * minf(1.0, flow.length()) * cos(stride - 2.0))
			hull.quaternion = (frame.inverse() * Basis(Vector3.UP, steer) * lean).get_rotation_quaternion()
		iris.rotation.z += delta * (0.61 + 2.5 * open + 8.2 * kick + 6.0 * pulse)
		if cart:
			_roll(delta)
			if not turret and not bones:
				_fight(frame, open, force)
			_level(frame, force)
			if turret:
				_aim(delta, force)
		else:
			_walk(frame.get_euler().x, delta)
			_fight(frame, open, force)
		for plate in plates:
			var amount := maxf(open, 0.75 * turning) if plate in fins else open
			if _opened.get(plate, 0.0) != amount:
				_opened[plate] = amount
				plate.set_blend_shape_value(0, amount)
		var burn := 0.07 * sin(age * 31.0) + 0.55 * flow.length() + 0.5 * kick + 0.25 * open - 0.25
		for i in jets.size():
			var way := spikes[i]
			jets[i].basis = Basis(Vector3.RIGHT + way * way.x * burn, Vector3.UP + way * way.y * burn,
				Vector3.BACK + way * way.z * burn)
		var power := 1.4 + 0.12 * sin(age * 3.1) + 0.4 * open + 2.5 * pulse + 0.8 * kick
		for glow in emitters:
			glow.emission_energy_multiplier = power
		if paints:
			_split(maxf(0.8 * open, force))
			for paint in paints:
				paint.set_shader_parameter(&"heat", power / 1.4)
				paint.set_shader_parameter(&"strike", force)

	# The strokes come apart at their joints and the light between them shows.
	func _split(wide: float) -> void:
		var ways: Array = LACQUER[model]
		for i in ways.size():
			var stroke: Node3D = limbs["Stroke_%d" % (i + 1)]
			if not homes.has(stroke):
				homes[stroke] = stroke.position
			# Those that gallop have been put in their place already.
			stroke.position = (stroke.position if places.has(stroke) else homes[stroke]) + ways[i] * wide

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
			if model == "炮":
				var step := side * sin(stride) * speed
				_turn("Leg" + suffix, Vector3(upright + 0.32 * step * flow.y, 0.0, -0.32 * step * flow.x))
				_turn("Shin" + suffix, Vector3(0.30 * maxf(0.0, step), 0.0, 0.0))
			else:
				_turn("Leg" + suffix, Vector3(upright + 0.30 * flow.y + 0.10 * speed + 0.03 * sway, 0.0, -0.26 * flow.x))
				_turn("Shin" + suffix, Vector3(0.28 * speed + 0.04 * sway, 0.0, -0.10 * flow.x))
				fins[i].rotation.z = side * (0.02 * sway + 0.05 * turning) - 0.10 * flow.x
			_turn("Arm" + suffix, Vector3(0.16 * flow.y + 0.03 * sway, 0.0, -0.14 * flow.x))
			_turn("Fore" + suffix, Vector3(0.10 * flow.y, 0.0, 0.05 * side * sway))
		if model == "馬":
			# The four dots gallop, one after the other.
			for i in 4:
				var step := sin(stride + i * 1.7) * speed
				_turn("Stroke_%d" % (7 + i), Vector3(0.22 * step * flow.y, 0.0, -0.22 * step * flow.x))
				_turn("Shin_%d" % (7 + i), Vector3(upright + 0.35 * speed * (0.5 + 0.5 * cos(stride + i * 1.7)), 0.0, 0.0))
		_turn("Head", Vector3(-0.10 * flow.y, 0.18 * flow.x, 0.10 * flow.x))

	func _roll(delta: float) -> void:
		var speed := minf(1.0, flow.length())
		if absf(flow.y) > 0.15: # To the side it keeps the gear.
			gear = signf(flow.y)
		travel += gear * speed * TOP_SPEED * delta / hull.scale.x
		steer = lerpf(steer, STEER * gear * flow.x, 1.0 - exp(-6.0 * delta))
		stride += delta * (PACE if model == "象" else 11.0) * speed * (-1.0 if model == "馬" and flow.x > 0.25 else 1.0) # 馬 backs to the right.
		if bones:
			return
		for wheel in wheels:
			var axle: Vector3 = AXLE.get(model, Vector3.RIGHT)
			if String(wheel.name).ends_with("L"):
				axle *= Vector3(1.0, -1.0, -1.0)
			wheel.quaternion = Quaternion(axle.normalized(), wrapf(travel / (wheel.mesh.get_aabb().size.y * 0.5), 0.0, TAU))
		for track: MeshInstance3D in tracks:
			track.set_blend_shape_value(0, fposmod(travel / tracks[track], 1.0))
		if model == "炮": # The spades rest on the board, lift for the drive and bite at every shot.
			for spade in fins:
				if spade.get_blend_shape_count():
					spade.set_blend_shape_value(0, minf(1.0, 0.7 * (1.0 - smoothstep(0.1, 0.4, speed)) + kick * kick))
			return
		if model == "馬":
			_gallop(speed)
			return
		for i in 2:
			var suffix := "R" if i else "L"
			var sway := sin(age * 1.7 + i * 1.9)
			_turn("Arm" + suffix, Vector3(0.16 * flow.y + 0.03 * sway, 0.0, -0.14 * flow.x))
			_turn("Fore" + suffix, Vector3(0.10 * flow.y, 0.0, 0.05 * (2 * i - 1) * sway))
			fins[i].rotation.z = (2 * i - 1) * (0.02 * sway + 0.05 * turning) - 0.10 * flow.x
		_turn("Head", Vector3(-0.10 * flow.y, 0.18 * flow.x, 0.0))

	# 馬: the dots swing from the hips and fold at the knees. At rest it paws with the forefoot that is up. The head nods
	# against the leap, the ears lie back in a run and at a shot, the mane waves.
	func _gallop(speed: float) -> void:
		var paw := pow(maxf(0.0, sin(age * 0.8)), 12.0) * (1.0 - speed)
		for number: String in GALLOP:
			var leg: Array = GALLOP[number]
			var phase: float = stride - leg[0]
			var hip: float = speed * (leg[2] * sin(phase) - leg[1])
			var knee: float = speed * leg[3] * maxf(0.0, -cos(phase))
			if number == "7":
				hip += 0.05 * (1.0 - speed) * sin(age * 1.7) - 0.14 * paw
				knee += 0.55 * paw * (0.5 + 0.5 * sin(age * 9.0))
			var top: Node3D = limbs["Stroke_" + number]
			top.transform = Transform3D(Basis(ACROSS.normalized(), hip), places[top])
			_swing("Shin_" + number, knee)
		_swing("Head", 0.05 * sin(age * 1.3) - 0.16 * speed * cos(stride - 2.3) - 0.12 * speed + 0.10 * paw)
		for i in 2:
			var flick := pow(maxf(0.0, sin(age * (0.9 + 0.3 * i) + i * 2.0)), 24.0)
			fins[i].quaternion = Quaternion(ACROSS.normalized(), -0.45 * maxf(speed, kick * kick) - 0.25 * flick)
		for i in 3:
			var lock: Node3D = limbs["Stroke_%d" % (i + 2)]
			lock.rotation.z = 0.004 * sin(age * 1.6 - i * 0.7) + 0.02 * speed * sin(stride - 0.8 * i) # Level, or the character is lost.

	func _swing(limb: String, angle: float) -> void:
		if limbs.has(limb):
			limbs[limb].quaternion = Quaternion(ACROSS.normalized(), angle)

	# The plate leans about the hinge. The cart stays where it stands, whatever the view does.
	func _level(frame: Basis, force: float) -> void:
		var pivot := hinge * hull.scale
		var push := direction * (-0.136 if model == "炮" else (0.06 if model == "車" else -0.06)) * force
		var sway := Basis.IDENTITY # Of 象, and how far its body has moved, in the units of the model.
		var dip := Vector3.ZERO
		if model == "馬":
			push.y = 0.12 * minf(1.0, flow.length()) * maxf(0.0, cos(stride - 5.0)) # All four feet are in the air after the forelegs.
		elif model == "象": # Heavy: it sinks after each step and under each blow, and never leaves the ground.
			var speed := minf(1.0, flow.length())
			dip = Vector3.DOWN * (0.28 * force + 0.11 * speed * (0.5 + 0.5 * sin(2.0 * stride)))
			sway = _sway()
			dip += (rump - Basis(Vector3.RIGHT, -REAR * rear) * rump) # It rises over its hind legs.
			push = Basis(Vector3.UP, steer) * dip * hull.scale.x
		var leaning := Basis(hull.quaternion)
		hull.position = rest + frame.inverse() * (pivot + push) - leaning * pivot
		var stand := Basis(Vector3.UP, steer)
		if bones:
			stand *= sway
			_stand(Transform3D(sway, dip).affine_inverse())
		if turret and direction:
			stand = Basis(direction.cross(Vector3.UP), 0.02 * force) * stand
		cart.quaternion = ((frame * leaning).inverse() * stand).get_rotation_quaternion()

	# The turret looks at the target while the shot leaves and burns, then it follows the next one.
	func _aim(delta: float, force: float) -> void:
		var gun := rails[active]
		var yoke := gun.get_parent_node_3d()
		var barrel: Vector3 = tips[active][0].normalized()
		var home := atan2(barrel.x, barrel.z)
		var way := direction if quiet < HOLD[model] and not by_hand or not seek else seek
		var goal := home
		var high := asin(barrel.y)
		if way and (seek or quiet < 1.8):
			goal = atan2(way.x, way.z)
			high = lerpf(LIFT[model].x, LIFT[model].y, smoothstep(0.0, 0.8, cos(goal)))
			if model == "馬":
				high = maxf(high, MANE * smoothstep(0.2, 0.8, -sin(goal)))
		var step := 1.0 if quiet == 0.0 else 1.0 - exp((-80.0 if by_hand else -14.0) * delta)
		heading = lerp_angle(heading, goal, step)
		lift = lerpf(lift, high, step)
		var local := _frame_above(yoke).inverse() * Vector3(sin(heading) * cos(lift), sin(lift), cos(heading) * cos(lift))
		yoke.rotation.y = atan2(local.x, local.z) - home
		gun.quaternion = Quaternion(barrel.cross(Vector3.UP).normalized(), asin(local.y) - asin(barrel.y))
		gun.position = sockets[active] - gun.quaternion * barrel * THRUST[model] * force

	# How the parents of a part are turned against the ground.
	func _frame_above(part: Node3D) -> Basis:
		var turned := Basis.IDENTITY
		var above := part.get_parent_node_3d()
		while above != hull:
			turned = Basis(above.quaternion) * turned
			above = above.get_parent_node_3d()
		var mount := hull.get_parent_node_3d()
		return mount.basis * Basis(hull.quaternion) * turned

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
		if not paints:
			hull.rotation.y = twist

	# 象 pounds with its forefeet in turn. One comes down with the shot, then the other is drawn up and
	# with it the trunk. Without an enemy close by it stands or walks on all four.
	func _pound(delta: float, open: float, force: float) -> void:
		var idle := quiet > 1.8 * beat
		var ready := seek != Vector3.ZERO and seek.length() < ALERT
		var both := braced and (not idle or flow.length() < 0.4)
		for i in 2:
			var goal := 0.0
			if (i != active or both) and (ready or not idle) and quiet > 0.2 * beat:
				goal = 1.0
			raised[i] = move_toward(raised[i], goal, delta * (18.0 if goal < raised[i] and not idle else (4.0 if idle else 2.4 / beat)))
		var up := smoothstep(0.0, 1.0, maxf(raised[0], raised[1]))
		rear = smoothstep(0.0, 1.0, minf(raised[0], raised[1])) * lerpf(0.7, 1.0, smoothstep(0.12, 0.35, beat)) # Lower in fast fire.
		trumpet = lerpf(trumpet, up, 1.0 - exp(-delta * (14.0 if up > trumpet else 22.0)))
		var speed := minf(1.0, flow.length())
		var slow := sin(age * 1.3)
		var lash := 0.05 * slow + 0.10 * speed * sin(stride)
		# The head nods and looks around, and with it goes all that hangs on it. The trunk swings, is drawn up a little
		# when it is ready and thrown up high for a strong stamp. At the shot the ears clap.
		var nod := Transform3D(Basis.from_euler(Vector3(0.05 * flow.y - 0.05 * trumpet - 0.10 * rear + 0.10 * force, 0.12 * flow.x, 0.03 * speed * sin(stride))), NECK).translated_local(-NECK)
		for part: Node3D in places:
			var own := Basis.IDENTITY
			if part in fins:
				var side := 2 * fins.find(part) - 1
				own = Basis(Vector3.UP, -side * (0.05 + 0.05 * sin(age * 1.7 + side) + 0.08 * speed * sin(stride + side) + 0.35 * force + 0.25 * turning + 0.25 * rear + 0.15 * open))
			elif part.name == &"Stroke_8":
				own = Basis.from_euler(Vector3(0.03 * slow - 0.08 * trumpet - 0.75 * rear + 0.08 * force, 0.0, lash))
			part.transform = nod * Transform3D(own, places[part])
		for i in 2: # The body hangs on the crest and does not nod with it.
			var crest: Node3D = limbs["Stroke_%d" % (i + 1)]
			limbs["BackL" if i == 0 else "BackR"].transform = crest.transform.affine_inverse() * Transform3D(Basis.IDENTITY, places[crest])
		_turn("Trunk_2", Vector3(0.05 * sin(age * 1.3 - 0.5) - 0.18 * trumpet - 0.50 * rear + 0.12 * force, 0.0, 1.3 * lash))
		_turn("Trunk_3", Vector3(0.06 * sin(age * 1.3 - 0.9) - (0.42 + 0.1 * open) * trumpet - 0.35 * rear, 0.0, 1.3 * lash))
		_turn("Tail", Vector3(0.06 * slow, 0.0, 0.10 * sin(age * 1.9) + 0.16 * speed * sin(stride)))

	func _sway() -> Basis:
		return Basis(Vector3.BACK, rock.x) * Basis(Vector3.RIGHT, -rock.y)

	# How the body of 象 rolls and pitches: over the feet that stand, up before the blow, down with it.
	func _rock(force: float) -> Vector2:
		var roll := 0.045 * minf(1.0, flow.length()) * sin(stride) + 0.05 * force * (1 - 2 * active) + 0.03 * (raised[1] - raised[0])
		return Vector2(roll, (0.05 if charged else 0.03) * trumpet - 0.05 * force + REAR * rear)

	# Four legs with their feet on the ground, whatever the body above does.
	func _stand(body: Transform3D) -> void:
		var speed := minf(1.0, flow.length())
		var way := Basis(Vector3.UP, -steer) * Vector3(flow.x, 0.0, flow.y).limit_length()
		for i in bones.size():
			var parts: Array = bones[i][0]
			var hip: Vector3 = bones[i][1]
			var thigh: Vector3 = bones[i][2]
			var shin: Vector3 = bones[i][3]
			var knee: Vector3 = bones[i][4]
			var phase: float = stride - i * PI * 0.5
			var step := -way * STEP.x * cos(phase) + Vector3.UP * STEP.y * speed * maxf(0.0, sin(phase))
			if i % 2:
				step = step.lerp(STAMP[i / 2] + PAWS[i / 2] * rear, smoothstep(0.0, 1.0, raised[i / 2]))
			var leg: Vector3 = body * (hip + thigh + shin + step) - hip
			var a := thigh.length()
			var b := shin.length()
			var length := clampf(leg.length(), absf(a - b) + 0.05, (a + b) * 0.9995)
			var bend := acos(clampf((length * length - a * a - b * b) / (2.0 * a * b), -1.0, 1.0)) - thigh.angle_to(shin)
			var fold := Quaternion(knee, bend)
			var swing := Quaternion((thigh + fold * shin).normalized(), leg.normalized())
			parts[0].quaternion = swing
			parts[1].quaternion = fold
			parts[2].quaternion = (swing * fold).inverse() * body.basis.get_rotation_quaternion()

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
		var swing := sin(TAU * minf(time / turn, 1.0))
		at = lerpf(at, (0.65 if swing > 0.0 else INWARD) * swing, weave) # Outside of the strokes.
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
			# The strokes stay clear: a cut to the front passes beside them, one far to the other side over them.
			aim.x = maxf(aim.x * side, 0.15) * side
			aim = aim.lerp(Vector3(-0.5 * side, 0.85, 0.1), smoothstep(0.42, 0.7, inside)).normalized()
		# In front to the outside and downwards, beside the body straight down.
		var level := 0.85 * smoothstep(-0.2, 0.5, aim.z)
		var cut := (level * (-side if model == "車" else side) * aim.cross(local.y) - (1.0 - 0.5 * level) * local.y).slide(aim).normalized()
		if model == "車":
			ways[i] = local.inverse() * aim
			cuts[i] = local.inverse() * cut
		var angle := stroke.y * (REACH + 0.32 * open)
		var way := aim * cos(angle) + cut * sin(angle)
		# A lance goes above the head to reach the other side, or it would hide the character.
		var above := smoothstep(0.0, 0.3, inside) if model == "馬" else 0.0
		inside = -way.x * side
		if model == "車": # The further inside and to the front, the higher.
			way.x = maxf(way.x * side, -0.6) * side
			way.y = maxf(way.y, lerpf(way.y, maxf(way.z, 0.0) + 0.45, smoothstep(0.0, 0.4, inside)))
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

# The lowest point of the feet, wheels or tracks in the coordinates of the model.
static func _sole(body: Node3D) -> float:
	var lowest := 0.0
	for kind in ["Shin*", "Foot*", "Wheel*", "Track*"]:
		for foot: MeshInstance3D in body.find_children(kind, "MeshInstance3D", true, false):
			var low := _bottom(foot.mesh) if body.has_node("Cart") else foot.mesh.get_aabb().position.y
			var above: Node3D = foot
			while above != body:
				low += above.position.y
				above = above.get_parent_node_3d()
			lowest = minf(lowest, low)
	return lowest

# Of the closed part. Its box also holds the open one.
static func _bottom(mesh: Mesh) -> float:
	if not _bottoms.has(mesh):
		var lowest := INF
		for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			lowest = minf(lowest, point.y)
		_bottoms[mesh] = lowest
	return _bottoms[mesh]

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
