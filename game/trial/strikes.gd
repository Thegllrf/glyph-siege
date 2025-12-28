extends Node3D
## The great blows of the short games: each hits everybody in a wide area and fills the picture. One for each element.
## The rules call `strike` for a character that stands or drives along; the mech can carry some of them itself, and then
## they come by themselves every few seconds. Damage and picture are both here, so that both games have the same ones.

const Words := preload("res://zaozi/words.gd")
const Numbers := preload("res://feel/numbers.gd")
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


## Gives how many enemies were hit. `size` is a factor on the area.
func strike(element: String, at: Vector3, toward := Vector3.FORWARD, strength := 1.0, size := 1.0) -> int:
	var plan: Dictionary = LIST[element]
	var hits: Array = []
	match plan.shape:
		"ring": hits = near(at, plan.reach * size)
		"lane":
			var way := (toward * Vector3(1, 0, 1)).normalized()
			for mob in near(at, plan.far * size):
				var off: Vector3 = (mob.global_position - at) * Vector3(1, 0, 1)
				if off.dot(way) > -1.0 and absf(off.dot(way.cross(Vector3.UP))) < plan.reach * size:
					hits.append(mob)
		"rain":
			at = densest(at, plan.far, plan.reach * size)
			hits = near(at, plan.reach * size)
	_show(element, at, toward, size)
	harm(hits, maxi(1, roundi(plan.harm * strength * power)))
	return hits.size()


## Something heavy came down here: a ring, dust, a shake. No damage.
func land(_at: Vector3, _reach: float, _color: Color) -> void:
	app.shake.kick(0.6)


## The mech carries it from now on, or carries a stronger one.
func arm(element: String) -> void:
	if worn.has(element):
		worn[element].level += 1
	else:
		worn[element] = {"level": 1, "wait": 0.6}


## Cards for `count` weapons, new ones first.
func cards(count: int) -> Array:
	var all: Array = LIST.keys()
	all.shuffle()
	all.sort_custom(func(a: String, b: String) -> bool: return int(worn.has(a)) < int(worn.has(b)))
	return all.slice(0, count).map(func(element: String) -> Dictionary:
		var plan: Dictionary = LIST[element]
		return {"kind": "weapon", "glyph": plan.glyph, "name": plan.name + (" %d 级" % (worn[element].level + 1) if worn.has(element) else ""),
			"text": plan.text, "color": Words.color(element), "take": arm.bind(element)})


func _physics_process(delta: float) -> void:
	if app.run.finished:
		return
	for element: String in worn:
		var mine: Dictionary = worn[element]
		mine.wait -= delta
		if mine.wait <= 0.0:
			var foe: Node3D = closest(app.pilot.global_position, 9.0)
			if foe:
				mine.wait = LIST[element].every
				strike(element, app.pilot.global_position, foe.global_position - app.pilot.global_position, 1.0 + 0.6 * (mine.level - 1), 1.0 + 0.15 * (mine.level - 1))


func near(at: Vector3, reach: float) -> Array:
	return get_tree().get_nodes_in_group(&"mobs").filter(func(mob: Node) -> bool:
		if not mob is Node3D or mob.is_queued_for_deletion():
			return false
		var off: Vector3 = mob.global_position - at
		return Vector2(off.x, off.z).length() <= reach + (mob.GIRTH if &"GIRTH" in mob else 0.0))


func closest(at: Vector3, reach: float) -> Node3D:
	var best: Node3D
	for mob: Node3D in near(at, reach):
		if not best or mob.global_position.distance_squared_to(at) < best.global_position.distance_squared_to(at):
			best = mob
	return best


## Where the most of them stand together.
func densest(at: Vector3, far: float, reach: float) -> Vector3:
	var best := at
	var most := 0
	for mob: Node3D in near(at, far):
		var count := near(mob.global_position, reach).size()
		if count > most:
			most = count
			best = mob.global_position * Vector3(1, 0, 1)
	return best


func harm(mobs: Array, amount: int) -> void:
	for mob: Variant in mobs:
		if is_instance_valid(mob) and mob.is_in_group(&"mobs"):
			Numbers.tell(mob, amount)
			mob.take_hit(amount)


## The picture of a blow.
func _show(_element: String, _at: Vector3, _toward: Vector3, size: float) -> void:
	app.shake.kick(0.35 * size)
