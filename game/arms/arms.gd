extends Node3D
## 副武器: up to two second weapons that hover over the mech and fire by themselves. They come from the bag,
## a second purchase raises the level. This node owns them and what they share: hits, effects and models.
## Like the enemies it needs a parent at the world origin.

signal landed(target: Node3D, dealt: int) # After the hit, so the target may be down.
signal cue(id: String)

const Roster := preload("res://arms/roster.gd")
const Arm := preload("res://arms/arm.gd")
const KINDS := {"bolt": preload("res://arms/bolt.gd"), "moon": preload("res://arms/moon.gd"), "arrow": preload("res://arms/arrow.gd")}
const Stage := preload("res://fx/stage.gd")
const Numbers := preload("res://feel/numbers.gd")
const Wheel := preload("res://five/wheel.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
const Looks := preload("res://growth/looks.gd")
const FORGED := preload("res://bone/arms.glb")
const TOUCH := 0.35 # Share of the usual odds that a hit has the effect of the 命格.
const HEIGHT := Vector3.UP * 0.8
const WARM := 0.25 # Seconds at the start in which everything is drawn once, to build the pipelines.

var pilot: Node3D
var stage: Stage
var held: Array[Arm] = [] # In the order of purchase: the first hovers on the left.
var now := 0.0
var _weapon: Node3D
var _bag: RefCounted
var _rack: Node
var _touch: Node
var _skin := Looks.lacquer()
var _strikes: Stage.Pool
var _turn := 0
var _samples: Array[Node3D] = []

static var _shapes := {}


func setup(mech: Node3D, weapon: Node3D, bag: RefCounted, rack: Node, touch: Node) -> void:
	pilot = mech
	_weapon = weapon
	_bag = bag
	_rack = rack
	_touch = touch
	stage = Stage.of(self)
	_skin.set_shader_parameter(&"reach", 0.8) # The blades fly low, they do not darken towards the ground.
	_strikes = Stage.Pool.new(Stage._strip(), preload("res://arms/strike.gdshader"), 32, 3)
	_strikes.top_level = true
	add_child(_strikes)
	process_physics_priority = 5 # After the enemies have moved.
	bag.changed.connect(_refit)
	for id: String in KINDS: # Below the ground.
		var sample: Arm = KINDS[id].new()
		sample.rehearse(self)
		_samples.append(sample)
	_refit()


func _refit() -> void:
	for id: String in _bag.arms(): # In the order of purchase, also when a game that goes on brings two at once.
		var level: int = mini(_bag.count(id), Roster.LEVELS)
		var arm := find(id)
		if not arm:
			arm = KINDS[id].new()
			held.append(arm)
			add_child(arm)
			arm.setup(self, id, -1.0 if held.size() % 2 else 1.0)
		if arm.level != level:
			arm.grow(level)


func find(id: String) -> Arm:
	for arm in held:
		if arm.id == id:
			return arm
	return null


## True while the machine folds: there is nothing to hover over.
func hidden() -> bool:
	return is_instance_valid(_rack) and _rack.has_method(&"busy") and _rack.busy()


func glyph() -> String:
	return _rack.glyph if is_instance_valid(_rack) else "車"


## The machine in the axes of the pilot. It stands upright on the board.
func body() -> Transform3D:
	return _rack.chassis.transform if is_instance_valid(_rack) and is_instance_valid(_rack.chassis) else Transform3D.IDENTITY


## A stroke of the machine that is there now, null without one.
func stroke(label: String) -> Node3D:
	return _rack.chassis.find_child(label, true, false) as Node3D if is_instance_valid(_rack) and is_instance_valid(_rack.chassis) else null


func wears(part: Node3D) -> bool:
	return is_instance_valid(_rack) and is_instance_valid(_rack.chassis) and _rack.chassis.is_ancestor_of(part)


## Effects beside the mech are smaller, so that its character stays the brightest thing there.
func room(at: Vector3) -> float:
	return clampf(at.distance_to(pilot.global_position) / 5.0, 0.45, 1.0)


## A mesh of blender/bone/arms.py in the lacquer that all modules share.
func piece(label: String) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = shape(label)
	view.material_override = _skin
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view


func flock(label: String, count: int) -> MultiMeshInstance3D:
	var view := MultiMeshInstance3D.new()
	view.multimesh = MultiMesh.new()
	view.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	view.multimesh.mesh = shape(label)
	view.multimesh.instance_count = count
	view.multimesh.visible_instance_count = 0
	view.multimesh.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 14, 80))
	view.material_override = _skin
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view


static func shape(label: String) -> Mesh:
	if _shapes.is_empty():
		var crate := FORGED.instantiate()
		for part: MeshInstance3D in crate.find_children("*", "MeshInstance3D"):
			_shapes[String(part.name)] = part.mesh
		crate.free()
	return _shapes[label]


## Living enemies within `reach` of a place, giants by their edge.
func foes(center: Vector3, reach: float) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if mob is Node3D and not mob.is_queued_for_deletion() and mob.has_method(&"take_hit") and gap(center, mob) <= reach:
			found.append(mob)
	return found


## Metres on the board from a place to the edge of an enemy.
static func gap(center: Vector3, mob: Node3D) -> float:
	var at := mob.global_position
	return Vector2(at.x - center.x, at.z - center.z).length() - (mob.GIRTH if &"GIRTH" in mob else 0.0)


static func standing(mob: Variant) -> bool:
	return is_instance_valid(mob) and not mob.is_queued_for_deletion() and mob.is_in_group(&"mobs")


## One hit with `share` of the mech's damage. Critical hits, the countering element and the 命格 count as
## for its own weapon, the 命格 more rarely.
func hit(target: Node3D, share: float) -> void:
	var at := target.global_position * Vector3(1, 0, 1) + HEIGHT
	var amount := _whole(_weapon.damage * share)
	if _weapon.crit > 0.0 and randf() < _weapon.crit:
		amount *= 2
		stage.flare(Stage.CRITICAL, at, 1.1 * stage.room(&"mark"), 0.28, Vector3.ZERO)
	var kind: Variant = target.get(&"element")
	var mark := Numbers.PLAIN
	if kind and Wuxing.COUNTERS.get(_weapon.element) == kind:
		amount = _whole(amount * _weapon.edge * (1.0 + _weapon.counter))
		_weapon.countered.emit(at)
		mark = Numbers.COUNTER
	if amount <= 0:
		return
	Numbers.tell(target, amount, mark)
	target.take_hit(amount)
	landed.emit(target, amount)
	if is_instance_valid(_touch) and randf() < Wheel.odds(_touch.fate) * (1.0 + _touch.more) * TOUCH:
		_touch.touch(target, amount)


func power() -> float:
	return _weapon.damage


func _whole(amount: float) -> int:
	var least := floori(amount + 0.0001)
	return least + int(amount - least > 0.001 and randf() < amount - least)


## The colour of the next shot: 0 its own, 1 to 5 an element. As in shot/weapon.gd.
func dye() -> int:
	_turn += 1
	return _weapon.dyes[_turn % _weapon.dyes.size()] + 1 if _weapon.dyes else 0


## Lightning from one place to another. kind 0 falls from the sky, 1 jumps between enemies.
func strike(kind: int, from: Vector3, to: Vector3, half: float, life: float, tint := 0) -> void:
	_strikes.put(Vector3(half, now, life + Stage.DYE * tint), Vector3(kind, 0, stage.dice.randf()), to - from, from)


func _process(delta: float) -> void:
	now += delta
	_strikes.visible = now < _strikes.until or now < WARM
	if _strikes.visible:
		_strikes.skin.set_shader_parameter(&"now", now)
	if _samples and now >= WARM:
		for sample in _samples:
			sample.queue_free()
		_samples.clear()
