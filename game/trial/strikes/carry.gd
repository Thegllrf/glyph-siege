extends Node3D
## What the mech carries: a weapon of an element changes the whole machine from the second it is taken. The jade stays, but
## gold lines and light take the colour, parts of the element grow on it, and around it moves what the blow is made of:
## swords behind its back, rocks in the air, thorns at its feet, a cloak of fire, bands of water. Every normal shot throws the
## same thing. Two weapons share the places between them. Only the picture, no damage.

const Paint := preload("res://bone/paint.gd")
const Spots := preload("res://growth/spots.gd")
const Growth := preload("res://growth/growth.gd")
const Factory := preload("res://glyph/factory.gd")
const Elements := preload("res://phases/elements.gd")
const Stage := preload("res://fx/stage.gd")
const Blows := preload("res://trial/strikes/blows.gd")
const Shapes := preload("res://trial/strikes/shapes.gd")
const Writing := preload("res://trial/strikes/writing.gd")
const NAMES := {"金": "metal", "木": "wood", "水": "water", "火": "fire", "土": "earth"}
const TALL := {"車": 4.4, "馬": 3.8, "炮": 4.8, "象": 4.4} # Where the character stands behind it.
const SIZE := {"車": 1.0, "馬": 0.95, "炮": 1.12, "象": 1.10} # Of what goes around each mech.
const LARGE := [1.35, 1.35, 1.7] # The parts on the machine, for each level.
const LONGER := [1.10, 1.18, 1.28] # Its own weapon.
const COME := 0.30 # Seconds in which a part grows,
const APART := 0.045 # and between two of them.
const DYE := 0.45 # Seconds in which the light changes its colour.
const CUES := {"金": ["guard", 0.8], "木": ["arm_arrow", 0.6], "水": ["slash", 0.55], "火": ["boom", 0.95], "土": ["stamp", 0.75]}

var app: Node3D
var art: Blows
var worn := {} # Element -> level.
var _order: Array[String] = [] # In which they came.
var _hosts := {} # Element -> the bodies around the mech.
var _nodes := {}
var _feet := {}
var _paints: Array[ShaderMaterial] = []
var _skins := {}
var _shapes := {}
var _parts := {} # Place -> [part, transform, time at which it comes]
var _since := 99.0 # The last change.
var _cast := {} # Element -> seconds since its last blow.
var _hits: Array[Vector3] = []
var _dice := RandomNumberGenerator.new()


func setup(scene: Node3D, blows: Blows) -> void:
	app = scene
	art = blows
	top_level = true
	_dice.seed = 11
	for element: String in NAMES:
		var solid: bool = element in ["金", "木", "土"]
		var mesh: Mesh = {"金": Shapes.sword, "木": Shapes.thorn, "土": Shapes.rock, "水": Shapes.sheet.bind(48, 2), "火": Shapes.sheet.bind(2, 7)}[element].call()
		var host := art.pool(mesh, Blows.SOLID if solid else Blows.VEIL, 16, 0 if solid else 2, self)
		host.visible = false
		_hosts[element] = host
		_cast[element] = 9.0
	_survey()
	app.weapon.impact.connect(func(point: Vector3, _piercing: bool) -> void: _hits.append(point))
	app.pilot.fire.connect(_shot) # After the scene itself, so the hits of this shot are known.


## Where each part of the machine sits at rest, as in growth/growth.gd.
func _survey() -> void:
	var armor: Node3D = app.chassis.get_node("Chassis/Armor")
	_nodes["Armor"] = armor
	for part: Node3D in armor.find_children("*", "Node3D", true, false):
		_nodes[String(part.name)] = part
	var model: Node3D = Factory.CHESS[app.mech].instantiate()
	for part: Node3D in model.find_children("*", "Node3D", true, false):
		var above := part.get_parent_node_3d()
		_feet[String(part.name)] = part.position + (_feet.get(String(above.name), Vector3.ZERO) if above else Vector3.ZERO)
	model.free()
	_paints.assign(app.chassis.drive.paints)
	var gear := Growth.GEAR.instantiate()
	for part: MeshInstance3D in gear.find_children("*", "MeshInstance3D", true, false):
		_shapes[String(part.name)] = part.mesh
	gear.free()
	for element: String in NAMES: # A growth is lacquered as its element, the rest of it as our machines.
		var skin := Paint.skin(NAMES[element])
		for key: String in Growth.OURS:
			skin.set_shader_parameter(key, Paint.LOOKS.jade[key])
		skin.set_shader_parameter(&"fill", 0.25)
		_skins[element] = skin


func wear(element: String, level: int) -> void:
	worn[element] = level
	if not element in _order:
		_order.append(element)
	_since = 0.0
	app.weapon.dyes = _order.map(func(one: String) -> int: return Elements.GLYPHS.find(one))
	_surround(element, level)
	_grow()
	_announce(element, level)


## The machine throws its own great blow: what it carries flares up.
func cast(element: String) -> void:
	_cast[element] = 0.0


# ---- Around the mech ----

func _surround(element: String, level: int) -> void:
	var host: Stage.Pool = _hosts[element]
	var size: float = SIZE[app.mech]
	host.multimesh.visible_instance_count = 0
	var bodies: Array[Array] = [] # kind, size, power, aim, at
	match element:
		"金":
			var count: int = [5, 7, 9][level - 1]
			for i in count:
				var x := (i - (count - 1) * 0.5) / (count - 1) * 2.0
				bodies.append([Blows.CARRIED, [2.6, 2.9, 3.3][level - 1] * size * (1.0 - 0.15 * absf(x)), 0.0, Vector3(0.95 * size, 1.5 * size, PI * 0.5 - x * [0.95, 1.10, 1.25][level - 1])])
		"土":
			var count: int = [4, 6, 8][level - 1]
			for i in count:
				bodies.append([Blows.CARRIED, [1.05, 1.15, 1.30][level - 1] * size * (1.0 if i % 2 else 0.72), 1.0, Vector3(2.55 * size, (1.45 if i % 2 else 1.2) * size, TAU * i / count)])
		"木":
			var count: int = [9, 12, 15][level - 1]
			for i in count:
				var angle := PI * 0.5 + lerpf(0.75, TAU - 0.75, float(i) / (count - 1)) # Open in front, where the character is read.
				bodies.append([Blows.CARRIED, [2.0, 2.3, 2.6][level - 1] * size, 2.0, Vector3(1.75 * size, [0.95, 1.1, 1.25][level - 1] * (1.0 if i % 2 else 0.7), angle)])
		"火":
			var count: int = [7, 9, 11][level - 1]
			for i in count:
				var x := (i - (count - 1) * 0.5) / (count - 1) * 2.0
				var angle := x * 1.75
				bodies.append([Blows.TORCH, [0.62, 0.70, 0.80][level - 1] * size, 0.0, Vector3(0, [2.6, 3.2, 3.9][level - 1] * size * (1.0 - 0.45 * absf(x)), 0),
					Vector3(sin(angle) * 1.6, 1.0 - 0.8 * absf(x), -cos(angle) * 1.1) * size])
		"水":
			for i in level + 1:
				bodies.append([Blows.RIBBON, (1.75 + 0.18 * i) * size, 0.62 + 0.08 * level, Vector3(0.34 if i % 2 else -0.30, (0.95 + 0.35 * i) * size, 1.4 * i), Vector3.ZERO])
	host.multimesh.visible_instance_count = bodies.size()
	host._next = 0
	for i in bodies.size():
		var body := bodies[i]
		art.put(host, body[0], body[4] if body.size() > 4 else Vector3.ZERO, body[1], 4.0, element, body[2], body[3], 0.12 + 0.03 * i, TAU * i / (level + 1) if element == "水" else -1.0)


# ---- On the mech ----

func _level() -> int:
	return clampi(worn.values().max(), 1, 3)


## The places for the elements on the machine, dealt out to all the weapons in turn.
func _grow() -> void:
	var places: Array[Array] = []
	for list: Array in Spots.GROWN[app.mech]:
		for spot: Array in list:
			if String(spot[1]).ends_with("*"):
				for side: String in ["R", "L"]:
					var one := spot.duplicate()
					one[1] = String(spot[1]).trim_suffix("*") + side
					if not _nodes.has(one[1]):
						one[1] = String(spot[1]).trim_suffix("*")
					places.append(one + [side == "L"])
			else:
				places.append(spot + [false])
	for place: Array in _parts.values():
		place[0].queue_free()
	_parts.clear()
	var large: float = LARGE[_level() - 1]
	for i in places.size():
		var element := _order[i % _order.size()]
		_parts[i] = [_put(places[i], element, large), null, 0.06 + APART * i]
		_parts[i][1] = _parts[i][0].transform
		_parts[i][0].scale = Vector3.ONE * 0.001


func _put(spot: Array, element: String, large: float) -> MeshInstance3D:
	var up: Vector3 = spot[3].normalized()
	var out: Vector3 = (spot[4] as Vector3).slide(up).normalized()
	var place := Transform3D(Basis(up.cross(out) * signf(spot[5]), up, out).scaled_local(Vector3.ONE * absf(spot[5]) * large), spot[2])
	if spot[6]:
		place = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO) * place
	place.origin -= _feet[spot[1]]
	var part := MeshInstance3D.new()
	part.mesh = _shapes["%s_%d" % [NAMES[element], spot[0]]]
	part.material_override = _skins[element]
	part.transform = place
	part.layers = _nodes["Armor"].layers
	_nodes[spot[1]].add_child(part)
	return part


## The second in which it happens: the character behind the machine, a pillar of light, a ring, and the machine jumps.
func _announce(element: String, level: int) -> void:
	var here: Vector3 = app.pilot.global_position * Vector3(1, 0, 1)
	var size: float = SIZE[app.mech] * (1.0 + 0.15 * level)
	art.put(art.boards, Blows.WORD, here + Vector3(0, TALL[app.mech] + 0.3 * level, -1.6), 2.1 * size, 0.95, element, Writing.ORDER.find(element), Vector3.UP * 2.1 * size, 0.04)
	art.column(here, element, 1.6 * size, 4.6, 0.55)
	art.shock(here, 4.2 * size, element, 0.06)
	art.stage.dye = Elements.GLYPHS.find(element) + 1
	for i in 4:
		var angle := TAU * i / 4.0 + 0.4
		art.stage.spray(Stage.GOLD, here + Vector3(cos(angle), 0.6, sin(angle)), 9.0, 0.5, 12, Vector3(cos(angle), 1.4, sin(angle)))
	art.stage.dye = 0
	art.light(here, element, 6.0, 9.0, 0.5, 0.0)
	app.arena.pulse(Blows.TINT[element])
	app.shake.kick(0.45)
	app.sfx.cue("swap", 0.9)
	app.sfx.cue(CUES[element][0], CUES[element][1])


func _process(delta: float) -> void:
	if worn.is_empty():
		return
	_since += delta
	var here: Vector3 = app.pilot.global_position * Vector3(1, 0, 1)
	for element: String in _order:
		_cast[element] += delta
		var host: Stage.Pool = _hosts[element]
		host.visible = app.chassis.is_visible_in_tree()
		host.skin.set_shader_parameter(&"now", art.now)
		host.skin.set_shader_parameter(&"mech", here)
		host.skin.set_shader_parameter(&"cast", _cast[element])
	for place: Array in _parts.values():
		var x := clampf((_since - place[2]) / COME, 0.0, 1.0) - 1.0
		var grown := 1.0 + x * x * (2.9 * x + 1.9) # Out beyond its size and back.
		place[0].transform = (place[1] as Transform3D).scaled_local(Vector3.ONE * maxf(0.001, grown))
	if _since < 1.0:
		var hop := sin(clampf(_since / 0.42, 0.0, 1.0) * PI)
		app.chassis.scale = Vector3(1.0 - 0.06 * hop, 1.0 + 0.24 * hop, 1.0 - 0.06 * hop)
		var longer: float = lerpf(1.0, LONGER[_level() - 1], smoothstep(0.1, 0.4, _since))
		for name: String in Spots.WEAPON[app.mech]:
			_nodes[name].scale = Vector3.ONE * longer
		_tint(smoothstep(0.0, DYE, _since))
	for skin: ShaderMaterial in _skins.values(): # The parts breathe and flash with the machine.
		for key: StringName in [&"heat", &"strike"]:
			skin.set_shader_parameter(key, _paints[0].get_shader_parameter(key))


## Two elements: the first is in the body, the last one in the strokes.
func _tint(amount: float) -> void:
	for i in _paints.size():
		var element: String = NAMES[_order[-1] if i == 1 else _order[0]]
		Paint.tint(_paints[i], "jade", element, element, 0.0, amount if _order.size() == 1 or i == 1 else 1.0)


# ---- The normal shots ----

## Every shot also throws what the machine carries, each weapon in its turn, in the way of the mech: 車 sweeps, 馬 thrusts,
## 炮 lobs and 象 stamps all around itself.
func _shot(origin: Vector3, direction: Vector3) -> void:
	var hits := _hits.duplicate()
	_hits.clear()
	if worn.is_empty():
		return
	var element := _order[app.weapon._shots % _order.size()]
	var level: int = clampi(worn[element], 1, 3)
	var size := 0.85 + 0.2 * level
	var from := origin * Vector3(1, 0, 1)
	var way := (direction * Vector3(1, 0, 1)).normalized()
	var far: float = app.weapon.span
	match app.mech:
		"車":
			if element == "水": # One wave as wide as the cut.
				_ray(element, from + way * 0.6, way * far, (1.5 + 0.35 * level) / 0.7, 0.0)
				return
			var half := level if element == "金" else 1 # Fire on every enemy would hide them all.
			for i in range(-half, half + 1):
				_ray(element, from + way * 0.8, way.rotated(Vector3.UP, i * (0.24 if element == "金" else 0.33)) * far * (1.0 - 0.06 * absi(i)), size, 0.012 * absi(i))
		"馬":
			var side := way.cross(Vector3.UP) * 0.55
			for i in level:
				_ray(element, from + way * 0.9 + side * (i - (level - 1) * 0.5) * 1.4, way * (far + 0.8), size * 1.25, 0.02 * i)
		"炮":
			var goal := from + way * far
			if hits:
				goal = hits[0] * Vector3(1, 0, 1)
			if goal.distance_to(from) > 3.0: # It must not cover the machine.
				_shell(element, from + way * 1.6, goal, size * 1.2)
			var rays := 5 if element == "火" else 4 + 2 * level # Flames are wide: more of them hide whom they hit.
			for i in rays:
				_ray(element, goal, way.rotated(Vector3.UP, TAU * i / rays) * (1.6 + 0.35 * level), size * (0.68 if element == "火" else 0.9), 0.17)
		"象":
			var count := 5 + 2 * level
			for i in count:
				var out := way.rotated(Vector3.UP, TAU * i / count)
				_ray(element, from + out * 1.1, out * (app.weapon.reach() - 0.6), size * 1.1, 0.0)


## One throw of the element along `way`.
func _ray(element: String, at: Vector3, way: Vector3, size: float, late: float) -> void:
	var far := way.length()
	var ahead := way / maxf(far, 0.01)
	match element:
		"金":
			art.throw(art.swords, element, at + Vector3.UP * 0.9, way, 1.55 * size, maxf(far / 34.0, 0.09), 0.0, false, late)
		"水":
			art.ripple(at, 0.70 * size, way, late)
		"火":
			var count := clampi(roundi(far / 1.3), 2, 6)
			for i in count:
				var x := (i + 0.5) / count
				art.flame(at + way * x, 0.58 * size * (0.8 + 0.5 * x), 1.75 * size * (0.8 + 0.6 * x), 0.25, late + 0.13 * x, ahead * 2.5)
		"木":
			var count := clampi(roundi(far / 1.1), 2, 7)
			for i in count: # Spears that break out of the ground one after the other, higher and higher.
				var x := (i + 0.6) / count
				art.thorn(at + way * x, 1.7 * size, 2.3 * size * (0.6 + 0.6 * x), ahead * 0.30 + Vector3(_dice.randf_range(-0.12, 0.12), 1.0, _dice.randf_range(-0.12, 0.12)), 0.42, late + 0.12 * x, art.spikes)
		"土":
			art.throw(art.rocks, element, at + Vector3.UP * 0.5 * size, way, 0.95 * size, maxf(far / 22.0, 0.12), 0.5, true, late)
			art.chip(at + way, 0.22 * size, ahead * 4.0 + Vector3.UP * 5.0, 0.4, late + maxf(far / 22.0, 0.12))


## The shell of 炮 is made of it.
func _shell(element: String, at: Vector3, goal: Vector3, size: float) -> void:
	var way := goal - at
	var bow := 0.8 + way.length() * 0.10
	var from := at + Vector3.UP * 1.2
	way.y -= 0.8
	match element:
		"金": art.throw(art.swords, element, from, way, 2.6 * size, 0.17, bow)
		"木": art.throw(art.thorns, element, from, way, 2.2 * size, 0.17, bow)
		"水":
			for i in 4:
				art.throw(art.rocks, element, from + Vector3(_dice.randf_range(-0.4, 0.4), 0, _dice.randf_range(-0.4, 0.4)), way, 0.6 * size, 0.17, bow, true, 0.012 * i)
		_: art.throw(art.rocks, element, from, way, 1.15 * size, 0.17, bow, true)
