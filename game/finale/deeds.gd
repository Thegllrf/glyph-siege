extends Node
## What is worth telling about the rare guests: how many 雨 became a 鸡, how often 奶奶 blew up. It counts one siege,
## and when that is over it adds it to all the others on this computer. A child of the arena.
## The ten rounds bring each guest once, so the report shows both numbers.

const Slot := preload("res://last/slot.gd")
const Strip := preload("res://finale/deeds_strip.gd")
const FILE := "deeds.json"
const VERSION := 1
## In the order of the report. The glyph and its colour are those of who it is about.
const LIST: Array[Dictionary] = [
	{"id": "chick", "says": "雨变成鸡", "unit": "只", "glyph": "雨", "tint": Color("65d8ff")},
	{"id": "granny", "says": "打爆奶奶", "unit": "次", "glyph": "奶", "tint": Color("ffd36a")},
	{"id": "imp", "says": "熙炸出区", "unit": "个", "glyph": "熙", "tint": Color("ff8fbc")},
	{"id": "pecked", "says": "鸡双视角", "unit": "次", "glyph": "鸡", "tint": Color("ffdd80")},
]

static var slot := Slot.new(FILE, VERSION, fits)

var counts := {} # Id -> how often in this siege. In the save of a break, see last/state.gd.
var _added := {} # What of it is in the sum already: the endless rounds come after the first report.
var _app: Node


func setup(app: Node) -> void:
	_app = app
	app.waves.rare_arrived.connect(func(unit: Node3D, _glyph: String, _number: int) -> void: unit.changed.connect(_change))
	app.waves.rare_left.connect(_leave)
	app.peck.pecked.connect(_count.bind("pecked"))
	app.run.ended.connect(_end)


static func fits(state: Dictionary) -> bool:
	return state.values().all(func(count: Variant) -> bool: return count is int and count >= 0)


## The lines of the report: [entry of LIST, in this siege, in all]. None as long as nothing of it ever happened.
func rows() -> Array:
	var all := slot.look()
	var result := LIST.map(func(deed: Dictionary) -> Array:
		var here: int = counts.get(deed.id, 0)
		return [deed, here, maxi(here, all.get(deed.id, 0))])
	return result if result.any(func(row: Array) -> bool: return row[2] > 0) else []


func _change(glyph: String) -> void:
	_count("chick" if glyph == "鸡" else "imp")


func _leave(glyph: String, killed: bool, _at: Vector3) -> void:
	if glyph == "奶奶" and killed:
		_count("granny")


func _count(id: String) -> void:
	counts[id] = counts.get(id, 0) + 1


func _end(_won: bool) -> void:
	var all := slot.look().duplicate()
	for id: String in counts:
		all[id] = all.get(id, 0) + counts[id] - _added.get(id, 0)
	_added = counts.duplicate()
	slot.keep(all)
	var told := rows()
	if told:
		Strip.new(told).lay(get_tree())
