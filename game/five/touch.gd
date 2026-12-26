extends Node3D
## What the 命格 does to enemies that the mech hits. 单行 and 相冲 have the effect of the leading
## element, 相生 has one of its own that joins both, and 混元 has all five in turn.

signal mended(amount: int)

const Wheel := preload("res://five/wheel.gd")
const Elements := preload("res://phases/elements.gd")
const Stage := preload("res://fx/stage.gd")
const Numbers := preload("res://feel/numbers.gd")
const JUMP := 4.5
const COLD := 1.2
const FLAME := 1.8
const WIDE_FLAME := 2.6
const FLAME_DELAY := 0.35
const SHOVE := 1.8
const SHOVE_TIME := 0.18
const PATCH := 1.8 # Radius of a group that freezes together.
const HITS_FOR_REPAIR := 6
const EDGE := 14.0
const HEIGHT := Vector3.UP * 0.8

var fate := Wheel.read([0, 0, 0, 0, 0])
var more := 0.0 # Added share of the odds, from items.
var _weapon: Node3D
var _pilot: Node3D
var _frozen := {} # Enemy: place and seconds left.
var _shoved := {} # Enemy: speed and seconds left.
var _flames: Array[Dictionary] = []
var _sap := 0
var _turn := 0


func setup(weapon: Node3D, pilot: Node3D) -> void:
	_weapon = weapon
	_pilot = pilot
	process_physics_priority = 10 # After the enemies have moved.
	weapon.landed.connect(_landed)


func _landed(target: Node3D, dealt: int) -> void:
	if randf() < Wheel.odds(fate) * (1.0 + more):
		touch(target, dealt)


func touch(target: Node3D, dealt: int) -> void:
	var at := _ground(target)
	match fate.kind:
		Wheel.SINGLE, Wheel.CLASH:
			_single(fate.lead, target, at, dealt)
		Wheel.WHOLE:
			_turn = (_turn + 1) % 5
			_single(_turn, target, at, dealt)
		Wheel.FLOW:
			_mark(fate.lead, at)
			match Wheel.source(fate):
				0: # 寒锋: jumps and freezes both.
					_freeze(target)
					for next in _jump(target, at, dealt, 1):
						_freeze(next)
				1: # 薪火: the fire feeds the core.
					_burn(at, FLAME, true)
				2: # 春汛: freezes a group and repairs.
					for mob in _near(at, PATCH):
						_freeze(mob)
					_mend()
				3: # 熔岩: a wide fire that throws back.
					_burn(at, WIDE_FLAME, false, true)
				4: # 开山: throws back and jumps to three.
					_push(target)
					_jump(target, at, dealt, 3)


## The great strike brings the elements of the 命格 to everyone in reach, 混元 all five.
func wave(center: Vector3, radius: float) -> void:
	var elements: Array = [fate.lead, fate.second].filter(func(index: int) -> bool: return index >= 0)
	if fate.kind == Wheel.WHOLE:
		elements = range(5)
	if elements:
		for i in 10: # Two rings of seals in the colours of the elements.
			var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 0.5 * (i / 5)) / 5.0) * radius * (0.35 if i < 5 else 0.7)
			var tint: Color = Elements.COLORS[elements[i % elements.size()]].srgb_to_linear()
			_stage().flare(Stage.COUNTER, center + out + HEIGHT, 1.9, 0.9, Vector3(tint.r, tint.g, tint.b), 0.0, 0.05 * i)
	for i in elements.size():
		var index: int = elements[i]
		_stage().pulse(center + Vector3.UP * 1.2, Elements.COLORS[index], 5.0, radius * 1.6, 0.4, 0.08 * i)
		if index == 3:
			_burn(center, radius)
			continue
		for mob in _near(center, radius):
			match index:
				1: _mend()
				2: _freeze(mob)
				4: _push(mob)
				0: _hit(mob, maxi(1, int(_weapon.damage)))


func clear() -> void:
	_frozen.clear()
	_shoved.clear()
	_flames.clear()


func _single(index: int, target: Node3D, at: Vector3, dealt: int) -> void:
	_mark(index, at)
	match index:
		0: _jump(target, at, dealt, 1)
		1: _mend()
		2: _freeze(target)
		3: _burn(at, FLAME)
		4: _push(target)


## To the nearest others, with half of the damage. Returns who was hit.
func _jump(from: Node3D, at: Vector3, dealt: int, count: int) -> Array:
	var reached := _near(at, JUMP).filter(func(mob: Node3D) -> bool: return mob != from).slice(0, count)
	for mob: Node3D in reached:
		_stage().streak(Stage.DART, at + HEIGHT, _ground(mob) + HEIGHT, 0.2, 0.2)
		_mark(0, _ground(mob))
		_hit(mob, maxi(1, dealt / 2))
	return reached


func _hit(mob: Node3D, amount: int) -> void:
	Numbers.tell(mob, amount)
	mob.take_hit(amount)


func _mend() -> void:
	_sap += 1
	if _sap >= HITS_FOR_REPAIR:
		_sap = 0
		mended.emit(1)


func _freeze(mob: Node3D) -> void:
	if _standing(mob):
		_frozen[mob] = [mob.position, COLD]
		_mark(2, _ground(mob), COLD)


func _burn(at: Vector3, radius: float, feeds := false, throws := false) -> void:
	_flames.append({"at": at, "radius": radius, "left": FLAME_DELAY, "feeds": feeds, "throws": throws})


func _push(mob: Node3D) -> void:
	if _standing(mob):
		var away := _ground(mob) - _ground(_pilot)
		_shoved[mob] = [(away.normalized() if away else Vector3.RIGHT) * SHOVE / SHOVE_TIME, SHOVE_TIME]


func _physics_process(delta: float) -> void:
	for mob: Variant in _shoved.keys():
		var shove: Array = _shoved[mob]
		shove[1] -= delta
		if not is_instance_valid(mob) or not _standing(mob) or shove[1] <= 0.0:
			_shoved.erase(mob)
			continue
		var to: Vector3 = mob.position + shove[0] * delta
		mob.position = Vector3(clampf(to.x, -EDGE, EDGE), to.y, clampf(to.z, -EDGE, EDGE))
		if _frozen.has(mob):
			_frozen[mob][0] = mob.position
	for mob: Variant in _frozen.keys():
		var ice: Array = _frozen[mob]
		ice[1] -= delta
		if not is_instance_valid(mob) or not _standing(mob) or ice[1] <= 0.0:
			_frozen.erase(mob)
		else:
			mob.position = ice[0]
	for flame in _flames.duplicate():
		flame.left -= delta
		if flame.left <= 0.0:
			_flames.erase(flame)
			_flare_up(flame)


func _flare_up(flame: Dictionary) -> void:
	var stage := _stage()
	stage.decal(Stage.SCORCH, flame.at, flame.radius * 0.8, 0.6)
	stage.spray(Stage.EMBER, flame.at + HEIGHT * 0.5, minf(10.0, 4.0 + 2.0 * flame.radius), 0.35, 8, Vector3.UP)
	for mob: Node3D in _near(flame.at, flame.radius):
		_hit(mob, maxi(1, int(_weapon.damage / 2)))
		if flame.feeds:
			_mend()
		if flame.throws:
			_push(mob)


## Neither destroyed nor a giant.
func _standing(mob: Node3D) -> bool:
	return mob.is_in_group(&"mobs") and not &"GIRTH" in mob


## Living enemies in reach, the nearest first.
func _near(center: Vector3, radius: float) -> Array:
	var found := get_tree().get_nodes_in_group(&"mobs").filter(func(mob: Node) -> bool:
		return mob is Node3D and mob.has_method(&"take_hit") and _ground(mob).distance_to(center * Vector3(1, 0, 1)) <= radius)
	found.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return _ground(a).distance_squared_to(center) < _ground(b).distance_squared_to(center))
	return found


func _ground(body: Node3D) -> Vector3:
	return body.global_position * Vector3(1, 0, 1)


func _mark(index: int, at: Vector3, life := 0.4) -> void:
	var stage := _stage()
	var room: float = stage.room(&"touch")
	var tint: Color = Elements.COLORS[index].srgb_to_linear()
	stage.flare(Stage.COUNTER, at + HEIGHT, 1.1 * room, life, Vector3(tint.r, tint.g, tint.b))


func _stage() -> Stage:
	return Stage.of(get_parent())
