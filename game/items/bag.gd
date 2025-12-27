extends RefCounted
## The items bought in one run and the sums of their stats. Rules only: the caller applies them.

signal changed()

const Catalog := preload("res://items/catalog.gd")
## Lowest and highest sum of a stat; without an entry 0 and no upper end. The mech starts with 5
## health and the core with 60, so costs always leave 2 and 30.
const LIMITS := {
	"damage": [-0.4, INF],
	"rate": [-0.4, INF],
	"speed": [-0.3, 0.6],
	"crit": [0.0, 1.0],
	"burst": [0.0, 1.0],
	"blast": [0.0, 1.0],
	"dodge": [0.0, 0.6],
	"max_hp": [-3, INF],
	"core_max": [-30, INF],
	"core_guard": [0.0, 0.6],
	"wing": [0, 4],
	"lure": [0.0, 0.6],
}

## The element tokens that are held. What they give counts like items, but not towards the limits.
var wheel: RefCounted:
	set(value):
		wheel = value
		wheel.changed.connect(changed.emit)
## What the player has practised between the games (strokes/book.gd). It counts like the tokens.
var lasting := {}:
	set(value):
		lasting = value
		if value:
			changed.emit()
var _counts := {}
var _totals := {}


## Ignored for an unknown id and for a full item. For `heal`, `core_heal` and `edict` apply the
## difference that an `add` makes.
func add(id: String) -> void:
	if full(id):
		return
	_counts[id] = count(id) + 1
	var stats: Dictionary = Catalog.ITEMS[id].stats
	for key: String in stats:
		_totals[key] = _after(key, stats[key])
	changed.emit()


func count(id: String) -> int:
	return _counts.get(id, 0)


## The second weapons, in the order of the first purchase.
func arms() -> Array:
	return _counts.keys().filter(Catalog.is_arm)


func stat(key: String) -> float:
	return _totals.get(key, 0.0) + (wheel.stats().get(key, 0.0) if wheel else 0.0) + lasting.get(key, 0.0)


## In the order of the first purchase.
func owned() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _counts:
		var item: Dictionary = Catalog.ITEMS[id]
		result.append({"id": id, "glyph": item.glyph, "title": item.title, "tier": item.tier, "count": _counts[id]})
	return result


## True at the maximum number, and also when one more would push a stat past its limit: then a part
## of the text would not come true, or a cost would not be paid.
func full(id: String) -> bool:
	if not Catalog.ITEMS.has(id):
		return true
	var item: Dictionary = Catalog.ITEMS[id]
	if count(id) >= item.get("max", INF):
		return true
	if Catalog.is_arm(id) and count(id) == 0 and arms().size() >= Catalog.Roster.SLOTS:
		return true
	for key: String in item.stats:
		var limit: Array = LIMITS.get(key, [0, INF])
		var total := _after(key, item.stats[key])
		if total < limit[0] or total > limit[1]:
			return true
	return false


## Rounded, so that many small shares add up exactly.
func _after(key: String, change: float) -> float:
	return snappedf(_totals.get(key, 0.0) + change, 0.001)
