extends Node3D
## The great blows of the short games: each hits everybody in a wide area and fills the picture. One for each element.
## The rules call `strike` for a character that stands or drives along; the mech can carry some of them itself, and then
## they come by themselves every few seconds. Damage and picture are both here, so that both games have the same ones.

const Words := preload("res://zaozi/words.gd")
const Numbers := preload("res://feel/numbers.gd")
const Board := preload("res://wave/board.gd")
const Blows := preload("res://trial/strikes/blows.gd")
const Carry := preload("res://trial/strikes/carry.gd")
const Bond := preload("res://trial/bond.gd")
const Say := preload("res://tongue/say.gd")
const WOUND := 0.62 # Turns the next one of a rain by the golden angle, so that they come down all over the place.
const FLING := 13.0 # Metres a second at which a survivor begins to slide.
## shape: ring = around `at`, lane = from `at` along `toward`, rain = on the densest crowd within `far`.
## reach: radius of a ring, half width of a lane, radius of each hit of a rain. hold: seconds that survivors stand still.
const LIST := {
	"火": {"name": "火海", "text": "身边烧成一片", "glyph": "焱", "shape": "ring", "reach": 5.5, "harm": 3, "every": 3.2},
	"水": {"name": "巨浪", "text": "往前推平一条路", "glyph": "淼", "shape": "lane", "reach": 3.0, "far": 15.0, "harm": 3, "push": 4.0, "every": 3.6},
	"木": {"name": "荆棘", "text": "困住一大片敌人", "glyph": "森", "shape": "ring", "reach": 6.5, "harm": 2, "hold": 1.6, "every": 4.0},
	"金": {"name": "万剑", "text": "剑雨砸向最密处", "glyph": "鑫", "shape": "rain", "reach": 4.0, "far": 13.0, "harm": 4, "every": 3.4},
	"土": {"name": "山崩", "text": "巨石砸开一圈", "glyph": "垚", "shape": "ring", "reach": 4.8, "harm": 4, "push": 3.0, "every": 4.2},
}

var app: Node3D
var worn := {} # Element -> {level, wait}: what the mech carries itself.
var power := 1.0 # Factor on all damage from here.
var art := Blows.new()
var gear := Carry.new() # What the mech shows of its weapons.
var _clock := 0.0
var _due: Array[Array] = [] # Blows on their way: when, enemy, damage, slide, hold, the way it goes.
var _wind := Wind.new()
var _slides: Array[Array] = [] # Enemy, way that is left, speed. The fallen ones slide too.
var _held := {} # Enemy -> [until when, where].


## Stands behind the one who is hit while he is hit: what breaks flies away from the one who struck, see fx/shatter.gd.
class Wind extends Node3D:
	var gun: Node3D # The mech. The light at its muzzle stays there.

	func muzzle() -> Vector3:
		return gun.muzzle() if is_instance_valid(gun) else Vector3.ZERO


func _ready() -> void:
	add_child(_wind)
	add_child(art)
	art.setup(app)
	add_child(gear)
	gear.setup(app, art)


## Gives how many enemies were hit. `size` is a factor on the area. The damage comes with the picture, at most half a second later.
func strike(element: String, at: Vector3, toward := Vector3.FORWARD, strength := 1.0, size := 1.0) -> int:
	var plan: Dictionary = LIST[element]
	var reach: float = plan.reach * size
	var far: float = plan.get("far", 0.0) * size
	var way := (toward * Vector3(1, 0, 1)).normalized()
	if way == Vector3.ZERO:
		way = Vector3.FORWARD
	at.y = 0.0
	var hits: Array = []
	match plan.shape:
		"ring": hits = near(at, reach)
		"lane":
			for mob: Node3D in near(at, far):
				var off := (mob.global_position - at) * Vector3(1, 0, 1)
				if off.dot(way) > -1.0 and absf(off.dot(way.cross(Vector3.UP))) < reach + _girth(mob):
					hits.append(mob)
		"rain":
			at = densest(at, plan.far, reach)
			hits = near(at, reach)
	var amount := maxi(1, roundi(plan.harm * strength * power))
	var targets: Array = []
	for i in hits.size():
		var mob: Node3D = hits[i]
		var off := (mob.global_position - at) * Vector3(1, 0, 1)
		var along: float = off.dot(way) if plan.shape == "lane" else off.length()
		var late := Blows.delay(element, along - _girth(mob), reach, fmod(i * WOUND, 1.0))
		var slide := Vector3.ZERO
		if plan.has("push") and not _girth(mob):
			slide = (way if plan.shape == "lane" else off.normalized()) * plan.push * sqrt(size)
		targets.append([mob.global_position * Vector3(1, 0, 1), late])
		_due.append([_clock + late, mob, amount, slide, 0.0 if _girth(mob) else plan.get("hold", 0.0), way if plan.shape == "lane" else off])
	art.blow(element, at, way, reach, far, targets)
	return hits.size()


## Something heavy came down here: a shadow, a ring, dust, a shake. No damage. `late`: seconds until it arrives, so long
## its shadow closes in.
func land(at: Vector3, reach: float, color: Color, late := 0.0) -> void:
	art.land(at, reach, color, late)


## The mech carries it from now on, or carries a stronger one.
func arm(element: String) -> void:
	if worn.has(element):
		worn[element].level += 1
	else:
		worn[element] = {"level": 1, "wait": 0.6}
	gear.wear(element, mini(3, worn[element].level))


## Cards for `count` weapons, new ones first.
func cards(count: int) -> Array:
	var all: Array = LIST.keys()
	all.shuffle()
	all.sort_custom(func(a: String, b: String) -> bool: return int(worn.has(a)) < int(worn.has(b)))
	return all.slice(0, count).map(func(element: String) -> Dictionary:
		var plan: Dictionary = LIST[element]
		return {"kind": "weapon", "glyph": plan.glyph, "name": Say.put("%s %d 级", [plan.name, worn[element].level + 1]) if worn.has(element) else plan.name,
			"text": plan.text, "color": Words.color(element), "take": arm.bind(element)})


func _physics_process(delta: float) -> void:
	_clock += delta
	_move(delta)
	if app.run.finished:
		_due.clear()
		return
	_hit()
	for element: String in worn:
		var mine: Dictionary = worn[element]
		mine.wait -= delta
		if mine.wait <= 0.0:
			var foe: Node3D = closest(app.pilot.global_position, 9.0)
			if foe:
				mine.wait = LIST[element].every
				gear.cast(element)
				strike(element, app.pilot.global_position, foe.global_position - app.pilot.global_position, 1.0 + 0.6 * (mine.level - 1), 1.0 + 0.15 * (mine.level - 1))


## What has arrived. The order of the calls is the order of the hits.
func _hit() -> void:
	for blow: Array in _due.duplicate():
		if blow[0] > _clock:
			continue
		_due.erase(blow)
		var mob: Variant = blow[1]
		if not is_instance_valid(mob) or not mob.is_in_group(&"mobs"):
			continue
		if blow[3]:
			_slides.append([mob, blow[3], FLING])
		_wind.global_position = mob.global_position - blow[5]
		_wind.gun = art.stage.gunner
		art.stage.gunner = _wind
		harm([mob], blow[2])
		art.stage.gunner = _wind.gun
		if blow[4] > 0.0 and is_instance_valid(mob) and mob.is_in_group(&"mobs"):
			_held[mob] = [_clock + blow[4], mob.position]


func _move(delta: float) -> void:
	for slide: Array in _slides:
		var mob: Variant = slide[0]
		if not is_instance_valid(mob):
			slide[1] = Vector3.ZERO
			continue
		var left: float = slide[1].length()
		var pace := maxf(2.0, slide[2] * sqrt(left / 4.0)) # Fast at first, then it comes to rest.
		var step: Vector3 = slide[1].normalized() * minf(left, pace * delta)
		slide[1] = slide[1] - step if left - step.length() > 0.02 else Vector3.ZERO
		var to: Vector3 = mob.position + step
		mob.position = Vector3(clampf(to.x, -Board.edge, Board.edge), to.y, clampf(to.z, -Board.edge, Board.edge))
		if _held.has(mob):
			_held[mob][1] = mob.position
	_slides = _slides.filter(func(slide: Array) -> bool: return slide[1] != Vector3.ZERO)
	for mob: Variant in _held.keys():
		if not is_instance_valid(mob) or not mob.is_in_group(&"mobs") or _held[mob][0] <= _clock:
			_held.erase(mob)
			if is_instance_valid(mob) and mob.is_in_group(&"mobs"):
				Bond.free_(mob)
		else:
			mob.position = _held[mob][1] # The enemies have moved before this node.
			Bond.tie(mob, Bond.GREEN)


func near(at: Vector3, reach: float) -> Array:
	var found: Array = []
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if mob is Node3D and not mob.is_queued_for_deletion():
			var there: Vector3 = mob.global_position
			if Vector2(there.x - at.x, there.z - at.z).length() <= reach + _girth(mob):
				found.append(mob)
	return found


func closest(at: Vector3, reach: float) -> Node3D:
	var best: Node3D
	for mob: Node3D in near(at, reach):
		if not best or mob.global_position.distance_squared_to(at) < best.global_position.distance_squared_to(at):
			best = mob
	return best


## Where the most of them stand together.
func densest(at: Vector3, far: float, reach: float) -> Vector3:
	var places := PackedVector2Array()
	var rooms := PackedFloat32Array()
	var sources := PackedVector2Array()
	for mob: Node3D in near(at, far + reach):
		var there := Vector2(mob.global_position.x, mob.global_position.z)
		places.append(there)
		rooms.append(pow(reach + _girth(mob), 2.0))
		if there.distance_to(Vector2(at.x, at.z)) <= far + _girth(mob):
			sources.append(there)
	var best := Vector2(at.x, at.z)
	var most := 0
	for source in sources:
		var count := 0
		for i in places.size():
			count += int(source.distance_squared_to(places[i]) <= rooms[i])
		if count > most:
			most = count
			best = source
	return Vector3(best.x, 0.0 if most else at.y, best.y)


func harm(mobs: Array, amount: int) -> void:
	for mob: Variant in mobs:
		if is_instance_valid(mob) and mob.is_in_group(&"mobs"):
			Numbers.tell(mob, amount)
			mob.take_hit(amount)


## Half the width of a giant. Nothing throws or holds one.
static func _girth(mob: Node3D) -> float:
	return mob.GIRTH if &"GIRTH" in mob else 0.0
