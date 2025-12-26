extends Node
## Changes the pilot between the mechs. They are built once and only shown and hidden later.

signal changed(glyph: String)

const GLYPHS := ["車", "馬", "炮", "象"]
const COOLDOWN := 1.5
const FOLD := 0.13
const UNFOLD := 0.19
const Strokes := preload("res://swap/strokes.gd")

var glyph := ""
var chassis: Node3D
## Seconds until the next change is possible.
var cooldown := 0.0

var _mechs := {}
var _leaving: Mech
var _age := FOLD + UNFOLD


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_priority = 1 # The mech places its own moving parts first.


func setup(pilot: Node3D, factory: Script, start: String) -> void:
	for text in GLYPHS:
		var unit: Node3D = factory.make(text)
		pilot.add_child(unit)
		_mechs[text] = Mech.new(text, unit)
		_mechs[text].show(text == start)
	glyph = start
	chassis = _mechs[start].unit


## Replaces the mech in use by the one that the main scene has already built.
func adopt(built: Node3D) -> void:
	if built == chassis:
		return
	chassis.free()
	chassis = built
	_mechs[glyph] = Mech.new(glyph, built)


func swap(next: String) -> bool:
	if not is_instance_valid(chassis) or next == glyph or not _mechs.has(next) or cooldown > 0.0:
		return false
	if not is_inside_tree() or get_tree().paused:
		return false
	var from: Mech = _mechs[glyph]
	var to: Mech = _mechs[next]
	to.mount.rotation.x = from.mount.rotation.x
	# A mech that is still folding keeps folding, only its successor changes.
	if not _leaving:
		_leaving = from
		_age = 0.0
	cooldown = COOLDOWN
	glyph = next
	chassis = to.unit
	changed.emit(glyph)
	return true


func cycle(step: int) -> bool:
	return swap(GLYPHS[posmod(GLYPHS.find(glyph) + step, GLYPHS.size())])


func empower() -> void:
	for mech: Mech in _mechs.values():
		mech.unit.call(&"empower")


func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)


func _process(delta: float) -> void:
	if _age >= FOLD + UNFOLD or not is_instance_valid(chassis):
		return
	_age += delta
	var mech: Mech = _mechs[glyph]
	if _leaving:
		if _age < FOLD:
			_leaving.mount.rotation.x = mech.mount.rotation.x
			_leaving.pose(1.0 - _age / FOLD)
			return
		mech.take_over(_leaving)
		_leaving = null
	if _age < FOLD + UNFOLD:
		mech.pose((_age - FOLD) / UNFOLD)
	else:
		mech.settle()


class Mech:
	const LAG := 0.45
	const PACKED := 0.42
	var unit: Node3D
	var mount: Node3D
	var armor: MeshInstance3D
	var hub: Vector3
	var strokes: Array[MeshInstance3D] = []
	var places: Array[Vector3] = [] ## Where the strokes rest.
	var limbs: Array[Node3D] = []
	var hinges: Array[Vector3] = [] ## Where the limbs rest.
	var loose := false ## The strokes are cut copies that only the change shows.

	func _init(text: String, model: Node3D) -> void:
		unit = model
		mount = unit.get_node("Chassis")
		armor = mount.get_node("Armor")
		hub = armor.get_node("Iris").position
		hub.z = 0.0
		strokes = Strokes.own(armor)
		loose = strokes.is_empty()
		for part in armor.get_children():
			if part is Node3D and part.name != "Iris" and not part in strokes:
				limbs.append(part)
				hinges.append(part.position)
		if loose:
			_cut(text)
		for stroke in strokes:
			places.append(stroke.position if loose else unit.drive.places.get(stroke, stroke.position))

	func _cut(text: String) -> void:
		var skins := {}
		for s in armor.mesh.get_surface_count():
			skins[armor.mesh.surface_get_material(s)] = armor.get_active_material(s)
		for mesh: ArrayMesh in Strokes.cut(text, armor.mesh):
			var stroke := MeshInstance3D.new()
			stroke.mesh = mesh
			for s in mesh.get_surface_count():
				stroke.set_surface_override_material(s, skins[mesh.surface_get_material(s)])
			stroke.hide()
			armor.add_child(stroke)
			strokes.append(stroke)

	func show(on: bool) -> void:
		unit.visible = on
		unit.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

	func take_over(old: Mech) -> void:
		old.settle()
		old.show(false)
		show(true)
		mount.set(&"phase", old.mount.get(&"phase"))
		unit.drive.deployment = old.unit.drive.deployment
		unit.call(&"recoil", Vector3.ZERO) # Only the flash of the reactor.

	## 0: every stroke is folded into the reactor, 1: complete. Follows the writing order.
	func pose(amount: float) -> void:
		_fold(true)
		_draw_armor(false)
		var last := strokes.size() - 1
		for i in strokes.size():
			var open := smoothstep(0.0, 1.0, amount * (1.0 + LAG) - LAG * i / last)
			var pivot := strokes[i].mesh.get_aabb().get_center()
			var turn := Basis(Vector3.BACK, (1.0 - open) * PI * 0.6).scaled(Vector3.ONE * lerpf(PACKED, 1.0, open))
			strokes[i].transform = _level(strokes[i], open) * Transform3D(turn, hub.lerp(places[i] + pivot, open) - turn * pivot)
			strokes[i].show()
		var spread := smoothstep(0.0, 1.0, amount)
		for i in limbs.size():
			limbs[i].scale = Vector3.ONE * lerpf(PACKED, 1.0, spread)
			# The drive of a one-piece model moves its limbs every frame.
			limbs[i].position = hub.lerp(limbs[i].position if loose else hinges[i], spread)
		# The reactors of the mechs are not at the same place. Meet in the middle.
		unit.position = -(armor.position + hub * armor.scale) * (1.0 - spread)

	# The dots of 馬 stand on its legs and do not lean with the plate.
	func _level(stroke: MeshInstance3D, open: float) -> Transform3D:
		return Transform3D.IDENTITY if loose else Transform3D.IDENTITY.interpolate_with(unit.drive.level_of(stroke), open)

	# Hides the armour without its moving parts. Not with "layers": in Godot 4.5.2 a change
	# of the layers next to an OmniLight3D crashes the renderer.
	func _draw_armor(on: bool) -> void:
		RenderingServer.instance_set_visible(armor.get_instance(), on)

	# The rig of a machine with its own strokes leaves them alone during the change.
	func _fold(on: bool) -> void:
		if not loose:
			unit.drive.folding = on

	func settle() -> void:
		_fold(false)
		_draw_armor(true)
		for i in strokes.size():
			strokes[i].transform = _level(strokes[i], 1.0) * Transform3D(Basis.IDENTITY, places[i])
			strokes[i].visible = not loose
		for i in limbs.size():
			limbs[i].scale = Vector3.ONE
			if not loose:
				limbs[i].position = hinges[i]
		unit.position = Vector3.ZERO
