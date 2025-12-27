extends Node
## Shows on the mechs what the player has: each group of items adds parts in three steps, the 命格 gives
## material, light and what grows on them. Looks only. All four mechs wear the same things.

const Looks := preload("res://growth/looks.gd")
const Spots := preload("res://growth/spots.gd")
const Factory := preload("res://glyph/factory.gd")
const Wheel := preload("res://five/wheel.gd")
const Body := preload("res://swap/body.gd")
const GEAR := preload("res://growth/gear.glb")
const SPROUTS := ["metal", "wood", "water", "fire", "earth"]
const NONE := {"kind": Wheel.NONE, "strong": false, "lead": -1, "second": -1}
const RING := [0, 2, 1, 3, 4] # 金 feeds 水 feeds 木 feeds 火 feeds 土 feeds 金.
const Paint := preload("res://bone/paint.gd")
const FLIGHT := 0.26 # Seconds of a part from the hatch to its place.
const SPREAD := 0.42 # Between the first and the last one.
const JOLT := 0.1
const CLIMB := 9.0 # Metres a second at which the new material rises.
const PAUSE := 5.0 # In a fight the look follows the tokens at most this often.

signal growing()

var steps := Looks.steps([])
var fate := NONE

var _shapes := {} # Meshes by name.
var _steel: StandardMaterial3D # Of all parts.
var _mechs := {}
var _rack: Node
var _bag: RefCounted
var _due := false
var _rest := 0.0
var _loose: Array[Loose] = [] # Parts on their way.
var _clock := 0.0
var _front := 9.0
var _samples: Array[Node3D] = []
var _warm := 0.25 # Seconds in which they are drawn.
var _bare: Array[Mech] = [] # Hidden ones that do not wear the last changes yet. One a frame.


## A part that comes out of the hatch.
class Loose:
	var part: MeshInstance3D
	var home: Transform3D
	var start: Vector3
	var leave := 0.0
	var landed := false


class Mech:
	var glyph: String
	var body: Body
	var unit: Node3D
	var nodes := {}
	var feet := {} # Where each node sits in the model.
	var worn := {} # The parts by their place in the lists.
	var homes := {} # The transform of each part.
	var folded := false
	var plain := {} # The materials of the body without an element.
	var skins: Array[ShaderMaterial] = []
	var paints: Array[ShaderMaterial] = [] # Of a machine in lacquer: all but the strokes, then the strokes.


func _init() -> void:
	process_priority = 2 # After the rack and the machines.


func setup(rack: Node, bag: RefCounted) -> void:
	_rack = rack
	_bag = bag
	var gear := GEAR.instantiate()
	for part: MeshInstance3D in gear.find_children("*", "MeshInstance3D", true, false):
		_shapes[String(part.name)] = part.mesh
		_steel = part.mesh.surface_get_material(0)
	gear.free()
	_steel = _steel.duplicate()
	_steel.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM # As in arena.gd: the strokes do not shine through it.
	_steel.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	_steel.stencil_reference = 2
	var bodies: Dictionary = rack.bodies()
	for glyph: String in bodies:
		_mechs[glyph] = _survey(glyph, bodies[glyph])
	bag.changed.connect(func() -> void: _due = true)
	rack.changed.connect(func(_glyph: String) -> void: _settle())
	rack.joined.connect(_join)
	_due = not bag.owned().is_empty() # In the browser this may be in the middle of a game.
	_rehearse()


func _join(glyph: String) -> void:
	_mechs[glyph] = _survey(glyph, _rack.bodies()[glyph])
	_dress(_mechs[glyph])


# Everything is drawn once below the ground, so that the first change does not wait for the graphics card.
func _rehearse() -> void:
	var mech: Mech = _mechs[_rack.glyph]
	for skin: Material in [_steel, mech.skins[0], mech.skins[1]]:
		var sample := MeshInstance3D.new()
		sample.mesh = _shapes.plate
		sample.material_override = skin
		sample.position.y = -2.0
		mech.unit.add_child(sample)
		_samples.append(sample)


func _survey(glyph: String, body: Body) -> Mech:
	var mech := Mech.new()
	var unit := body.unit
	mech.glyph = glyph
	mech.body = body
	mech.unit = unit
	var armor := unit.get_node("Chassis/Armor")
	mech.nodes["Armor"] = armor
	for part: Node3D in armor.find_children("*", "Node3D", true, false):
		mech.nodes[String(part.name)] = part
	var model: Node3D = Factory.CHESS[glyph].instantiate() # At rest, before anything has moved.
	for part: Node3D in model.find_children("*", "Node3D", true, false):
		var above := part.get_parent_node_3d()
		mech.feet[String(part.name)] = part.position + (mech.feet.get(String(above.name), Vector3.ZERO) if above else Vector3.ZERO)
	model.free()
	unit.drive.emitters.append(_steel)
	_prepare(mech)
	return mech


## Shows it at once.
func wear(items: Dictionary, element: Dictionary) -> void:
	steps = items
	fate = element
	for mech: Mech in _mechs.values():
		_dress(mech)


func _dress(mech: Mech) -> void:
	_paint(mech)
	var wanted := {}
	for group: String in steps:
		for step in int(steps[group]):
			_list(mech, wanted, group, step, Spots.ITEMS[mech.glyph][group][step])
	if fate.kind != Wheel.NONE:
		for level in 1 + int(fate.strong):
			var spots: Array = Spots.GROWN[mech.glyph][level]
			for i in spots.size():
				var spot: Array = spots[i].duplicate()
				spot[0] = _sprout(spot[0], i, false)
				_list(mech, wanted, "grown %s" % spot[0], level * 10 + i, [spot], _sprout(spots[i][0], i, true))
		if fate.kind == Wheel.WHOLE and Spots.RING.has(mech.glyph):
			_list(mech, wanted, "ring", 0, [Spots.RING[mech.glyph]])
	for key: String in mech.worn.keys():
		if not wanted.has(key):
			mech.homes.erase(mech.worn[key])
			mech.worn[key].queue_free()
			mech.worn.erase(key)
	for key: String in wanted:
		if not mech.worn.has(key):
			mech.worn[key] = _put(mech, wanted[key])
	for name: String in Spots.WEAPON[mech.glyph]:
		mech.nodes[name].scale = Vector3.ONE * Spots.LONGER[int(steps.power)]


# Which element grows at a place. 相生: the one that feeds is below. 相冲: one on each side.
func _sprout(size: int, i: int, left: bool) -> String:
	var element: int = fate.lead
	match fate.kind:
		Wheel.FLOW:
			var from: int = fate.lead if Wheel.FEEDS[fate.lead] == fate.second else fate.second
			element = Wheel.FEEDS[from] if i % 2 == 0 else from
		Wheel.CLASH:
			element = fate.second if left else fate.lead
		Wheel.WHOLE:
			element = [0, 1, 2, 3, 4][(2 * i + int(left)) % 5]
	return "%s_%d" % [SPROUTS[element], size]


func _list(mech: Mech, wanted: Dictionary, group: String, step: int, spots: Array, left := "") -> void:
	for i in spots.size():
		var spot: Array = spots[i]
		if String(spot[1]).ends_with("*"):
			for side: String in ["R", "L"]:
				var one := spot.duplicate()
				one[1] = String(spot[1]).trim_suffix("*") + side
				if not mech.nodes.has(one[1]):
					one[1] = String(spot[1]).trim_suffix("*")
				if side == "L" and left:
					one[0] = left
				one.append(side == "L")
				wanted["%s %d %d %s %s" % [group, step, i, side, one[0]]] = one
		else:
			wanted["%s %d %d %s" % [group, step, i, spot[0]]] = spot + [false]


func _put(mech: Mech, spot: Array) -> MeshInstance3D:
	var up: Vector3 = spot[3].normalized()
	var out: Vector3 = (spot[4] as Vector3).slide(up).normalized()
	var side := up.cross(out)
	var size: float = absf(spot[5])
	var place := Transform3D(Basis(side * signf(spot[5]), up, out).scaled_local(Vector3.ONE * size), spot[2])
	if spot[6]:
		place = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO) * place
	place.origin -= mech.feet[spot[1]]
	var part := MeshInstance3D.new()
	part.mesh = _shapes[spot[0]]
	part.material_override = _steel
	part.transform = place
	var above: Node3D = mech.nodes[spot[1]]
	part.layers = mech.nodes["Armor"].layers
	above.add_child(part)
	mech.homes[part] = place
	return part


# While the machine changes, its parts come out last and go in first: folded up they would look out of the ground.
func _fold(mech: Mech) -> void:
	mech.folded = mech.body.moving
	var size := smoothstep(Body.WEAPONS.x, Body.WEAPONS.y, mech.body.amount) if mech.folded else 1.0
	for part: MeshInstance3D in mech.homes:
		part.transform = mech.homes[part].scaled_local(Vector3.ONE * maxf(0.001, size))


func _paint(mech: Mech) -> void:
	_tint(mech)
	if fate.kind == Wheel.NONE:
		for part: MeshInstance3D in mech.plain:
			part.set_surface_override_material(0, mech.plain[part])
		return
	for part: MeshInstance3D in mech.plain:
		part.set_surface_override_material(0, mech.skins[int(part.name.begins_with("Stroke"))])
	var from: int = fate.lead
	var to: int = fate.second
	if fate.kind == Wheel.FLOW and Wheel.FEEDS[from] != to:
		from = fate.second
		to = fate.lead
	for skin in mech.skins:
		skin.set_shader_parameter(&"kind", fate.kind)
		skin.set_shader_parameter(&"lead", maxi(0, from))
		skin.set_shader_parameter(&"second", maxi(0, to))
		skin.set_shader_parameter(&"depth", 1.0 if fate.strong else 0.6)


## A machine in lacquer keeps it, its gold and its light change. Two elements: one is in the strokes, the other in all
## the rest. 混元 runs through all five.
func _tint(mech: Mech) -> void:
	for i in mech.paints.size():
		var at := Vector2i(fate.lead, fate.lead)
		var blend := 0.0
		if fate.kind == Wheel.FLOW or fate.kind == Wheel.CLASH:
			at = Vector2i.ONE * int(fate.second if i else fate.lead)
		elif fate.kind == Wheel.WHOLE:
			var turn := fposmod(Time.get_ticks_msec() * 0.0001 + i * 0.4, 1.0) * 5.0
			at = Vector2i(RING[int(turn)], RING[(int(turn) + 1) % 5])
			blend = smoothstep(0.55, 1.0, fmod(turn, 1.0))
		var amount := 0.0 if fate.kind == Wheel.NONE else clampf(_front * 0.5, 0.0, 1.0) * (1.0 if fate.strong else 0.75)
		Paint.tint(mech.paints[i], "jade", SPROUTS[maxi(0, at.x)], SPROUTS[maxi(0, at.y)], blend, amount)


func _prepare(mech: Mech) -> void:
	mech.paints.assign(mech.unit.drive.paints)
	for path in ["res://growth/skin.gdshader", "res://growth/stroke.gdshader"]:
		var skin := ShaderMaterial.new()
		skin.shader = load(path)
		mech.skins.append(skin)
	for name: String in mech.nodes:
		var part := mech.nodes[name] as MeshInstance3D
		if not part or part.get_surface_override_material_count() != 1:
			continue
		var old := part.get_active_material(0) as StandardMaterial3D
		if not old:
			continue
		mech.plain[part] = part.get_surface_override_material(0)
		var skin := mech.skins[int(part.name.begins_with("Stroke"))]
		skin.set_shader_parameter(&"paint", old.albedo_texture)
		skin.set_shader_parameter(&"relief", old.normal_texture)
		skin.set_shader_parameter(&"surface", old.roughness_texture)
		skin.set_shader_parameter(&"lamps", old.emission_texture)


func _process(delta: float) -> void:
	_rest -= delta
	if _due and _rest <= 0.0 and not _rack.busy():
		_due = false
		_grow(Looks.steps(_bag.owned()), _bag.wheel.fate() if _bag.wheel else NONE)
	if _loose:
		_fly(delta)
	elif _bare:
		_dress(_bare.pop_back())
	for mech: Mech in _mechs.values():
		if mech.body.moving or mech.folded:
			_fold(mech)
	_warm -= delta
	if _samples and _warm < 0.0:
		for sample in _samples:
			sample.queue_free()
		_samples.clear()
	if fate.kind != Wheel.NONE:
		var rising := _front < 2.5
		_front = minf(9.0, _front + CLIMB * delta)
		var mech: Mech = _mechs[_rack.glyph]
		if rising or fate.kind == Wheel.WHOLE:
			_tint(mech)
		for skin in mech.skins:
			skin.set_shader_parameter(&"power", _steel.emission_energy_multiplier)
			skin.set_shader_parameter(&"front", _front)


# The same with the machine in use as a show: the new parts come out of the ground and lock one by one.
func _grow(items: Dictionary, element: Dictionary) -> void:
	if items == steps and element == fate:
		return
	_settle()
	_rest = PAUSE
	var mech: Mech = _mechs[_rack.glyph]
	var before := mech.worn.values()
	if element != fate:
		_front = -0.6
	steps = items
	fate = element
	_dress(mech)
	_bare.assign(_mechs.values().filter(func(other: Mech) -> bool: return other != mech))
	var unit := mech.unit.global_position
	for part: MeshInstance3D in mech.worn.values():
		if not part in before:
			var loose := Loose.new()
			loose.part = part
			loose.home = mech.homes[part]
			_loose.append(loose)
	# From below to the top.
	_loose.sort_custom(func(a: Loose, b: Loose) -> bool: return a.part.global_position.y < b.part.global_position.y)
	for i in _loose.size():
		var out := (_loose[i].part.global_position - unit).slide(Vector3.UP).normalized()
		_loose[i].start = unit + out * 1.2 + Vector3.DOWN * 0.8
		_loose[i].leave = 0.08 + SPREAD * i / maxf(6.0, _loose.size())
	_clock = 0.0
	if _loose:
		_rack.lift(_loose[-1].leave + 0.1)
		_fly(0.0)
	growing.emit()


func _fly(delta: float) -> void:
	_clock += delta
	var unit := (_mechs[_rack.glyph] as Mech).unit.global_position
	for loose: Loose in _loose.duplicate():
		var t := (_clock - loose.leave) / FLIGHT
		var above := loose.part.get_parent_node_3d().global_transform
		var goal := above * loose.home
		loose.part.visible = t > 0.0
		if t < 1.0:
			var way := clampf(t, 0.0, 1.0)
			way *= way * (2.2 - 1.2 * way)
			var out := (goal.origin - unit).slide(Vector3.UP).normalized()
			var bend := (loose.start + goal.origin) * 0.5 + out * 1.6
			var at := loose.start.lerp(bend, way).lerp(bend.lerp(goal.origin, way), way)
			var turn := Basis(Vector3.UP.cross(out).normalized() if out else Vector3.RIGHT, 2.6 * (1.0 - way))
			loose.part.global_transform = Transform3D(turn * goal.basis.scaled_local(Vector3.ONE * lerpf(0.45, 1.0, way)), at)
			continue
		if not loose.landed:
			loose.landed = true
			_rack.lock(goal.origin, (goal.origin - unit).normalized(), _loose.size() == 1)
		var jolt := maxf(0.0, 1.0 - (t - 1.0) * FLIGHT / JOLT)
		loose.part.transform = loose.home.scaled_local(Vector3.ONE * (1.0 + 0.3 * jolt * jolt))
		if jolt == 0.0:
			_loose.erase(loose)


# Everything into its place, for example when the player changes the machine.
func _settle() -> void:
	for loose in _loose:
		loose.part.transform = loose.home
		loose.part.show()
	_loose.clear()
	for mech in _bare:
		_dress(mech)
	_bare.clear()
	_front = 9.0
	for mech: Mech in _mechs.values():
		for skin in mech.skins:
			skin.set_shader_parameter(&"front", _front)
