extends RefCounted
## What a card or an item would change, as "before → after", from the same rules that the fight uses.

const Say := preload("res://tongue/say.gd")
const Catalog := preload("res://items/catalog.gd")
const SHARES := ["crit", "blast", "burst", "dodge", "token", "lure", "charge", "core_guard", "luck"]


## For one card of level/track.gd.
static func card(face: Dictionary, siege: Node) -> String:
	var kind: Dictionary = siege.track.CARDS.get(face.id, {})
	if kind.is_empty():
		return ""
	var now: Dictionary = siege._forge.worth()
	var then: Dictionary = siege._forge.worth({kind.stat: kind.amount})
	match kind.stat:
		"damage": return Say.of("伤害 ") + _pair(now.damage, then.damage, 2)
		"interval": return Say.of("射速 ") + _pair(1.0 / now.interval, 1.0 / then.interval, 1) + Say.of(" / 秒")
		"speed": return Say.of("移速 ") + _pace(siege, now, then)
		"magnet": return Say.of("吸附 ") + _pair(now.magnet, then.magnet, 1) + Say.of(" 米")
		"heal": return Say.of("耐久 ") + _filled(siege._run.hp, kind.amount, siege._run.max_hp)
		"core_heal": return Say.of("核心 ") + _filled(siege.keep.hp, kind.amount, siege.keep.max_hp)
		"charge":
			var had: float = siege._forge._item("charge") + siege._forge._bonus("charge")
			return Say.of("攒气 ") + _share(had, had + kind.amount)
		"edict": return Say.put("天令 %d → %d", [siege.edict.charges, siege.edict.charges + int(kind.amount)])
	return ""


## For one item of the shop: a text for each line of Catalog.lines(), "" where there is nothing to compare:
## from zero the line itself says it all.
static func goods(id: String, siege: Node) -> Array[String]:
	var result: Array[String] = []
	if not Catalog.ITEMS.has(id):
		return result
	var stats: Dictionary = Catalog.ITEMS[id].get("stats", {})
	for key: String in stats:
		var text := _stat(key, stats, siege)
		result.append("" if text.begins_with("0 ") or text.begins_with("0% ") else text)
	return result


static func _stat(key: String, stats: Dictionary, siege: Node) -> String:
	var bag: RefCounted = siege.bag
	var run: CanvasLayer = siege._run
	var now: Dictionary = siege._forge.worth()
	var then: Dictionary = siege._forge.worth({}, stats)
	var had: float = bag.stat(key)
	var gets: float = had + stats[key]
	# Tokens give parts of a point, which count when they are whole.
	var whole := int(gets) - int(had)
	match key:
		"damage": return _pair(now.damage, then.damage, 2)
		"rate": return _pair(1.0 / now.interval, 1.0 / then.interval, 1)
		"speed": return _pace(siege, now, then)
		"magnet": return _pair(now.magnet, then.magnet, 1)
		"pierce": return _pair(now.pierce, then.pierce)
		"fate":
			var odds: float = siege._forge.Wheel.odds(siege._forge.touch.fate)
			return _share(odds * (1.0 + had), odds * (1.0 + gets)) if odds > 0.0 else ""
		"max_hp": return _pair(run.max_hp, maxi(1, run.max_hp + whole))
		"core_max": return _pair(siege.keep.max_hp, siege.keep.max_hp + whole)
		"heal": return _filled(run.hp, whole, run.max_hp)
		"core_heal": return _filled(siege.keep.hp, whole, siege.keep.max_hp)
		"life": return _pair(run.lives, run.lives + whole)
		"edict": return _pair(siege.edict.charges, siege.edict.charges + whole)
		"wing": return _pair(siege.wings.size(), mini(siege.MAX_WINGS, int(gets)))
		"wing_damage": return _pair(1 + int(had), 1 + int(gets))
	return _share(had, gets) if key in SHARES else _pair(int(had), int(gets))


static func _pace(siege: Node, now: Dictionary, then: Dictionary) -> String:
	var base: float = siege._forge._speed
	return _share(now.speed / base - 1.0, then.speed / base - 1.0)


static func _filled(now: int, gain: int, most: int) -> String:
	return Say.of("已满") if now >= most else _pair(now, mini(most, now + gain))


static func _share(now: float, then: float) -> String:
	return ("%d%% → %d%%" % [roundi(now * 100.0), roundi(then * 100.0)]).replace("-", "−")


## With one more digit where the two would look the same.
static func _pair(now: float, then: float, digits := 0) -> String:
	var a := String.num(now, digits).pad_decimals(digits)
	var b := String.num(then, digits).pad_decimals(digits)
	return "%s → %s" % [a, b] if a != b or is_equal_approx(now, then) or digits > 2 else _pair(now, then, digits + 1)
