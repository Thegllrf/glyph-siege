extends RefCounted
## 永字八法: the eight strokes of 永 are the eight permanent upgrades. What each level costs and gives.
## Rules only, the state of the player is in book.gd. The gifts use the stat keys of the items, so the
## fight, the stat sheet and the pictures follow by themselves. They count in the ten rounds alone.

const Catalog := preload("res://items/catalog.gd")
const Say := preload("res://tongue/say.gd")
const MOST := 5
const COSTS := [12, 20, 32, 48, 72] # Of level 1 to 5, the same for every stroke.
const TONES := ["清", "淡", "重", "浓", "焦"] # 墨分五色: the tone of the ink at each level.
## In the order of writing, with the name that the old masters gave to each. `gives` is one entry per level.
const LIST := [
	{"id": "点", "way": "侧", "about": "点在要害，更容易暴击", "gives": [{"crit": 0.01}, {"crit": 0.01}, {"crit": 0.01}, {"crit": 0.01}, {"crit": 0.01}]},
	{"id": "横", "way": "勒", "about": "横要稳，核心更耐打", "gives": [{"core_max": 5}, {"core_max": 5}, {"core_max": 5}, {"core_max": 5}, {"core_max": 5}]},
	{"id": "竖", "way": "努", "about": "竖是脊梁，机体更结实", "gives": [{"max_hp": 1}, {"dodge": 0.01}, {"max_hp": 1}, {"dodge": 0.01}, {"max_hp": 1}]},
	{"id": "钩", "way": "趯", "about": "钩要跳起来，走得更快", "gives": [{"speed": 0.01}, {"speed": 0.01}, {"speed": 0.01}, {"speed": 0.01}, {"speed": 0.02}]},
	{"id": "提", "way": "策", "about": "提如策马，出手更快", "gives": [{"rate": 0.02}, {"rate": 0.01}, {"rate": 0.02}, {"rate": 0.01}, {"rate": 0.02}]},
	{"id": "长撇", "way": "掠", "about": "撇如刀掠，打得更重", "gives": [{"damage": 0.02}, {"damage": 0.01}, {"damage": 0.02}, {"damage": 0.01}, {"damage": 0.02}]},
	{"id": "短撇", "way": "啄", "about": "啄得准，字铺的货更好", "gives": [{"reroll": 1}, {"luck": 0.08}, {"luck": 0.08}, {"luck": 0.08}, {"luck": 0.08}]},
	{"id": "捺", "way": "磔", "about": "捺要放开，大招攒得更快", "gives": [{"charge": 0.05}, {"charge": 0.05}, {"charge": 0.05}, {"charge": 0.05}, {"charge": 0.05}]},
]
const WHOLE := 40 # All levels of all strokes.
## Shorter names for a small plate. The others are short already.
const BRIEF := {"max_hp": "耐久", "dodge": "闪避", "core_max": "核心耐久"}
## 永 with every stroke begins a game with one of three items of this tier.
const HAND := 3
const HAND_TIER := 1


static func ids() -> Array:
	return LIST.map(func(stroke: Dictionary) -> String: return stroke.id)


static func of(id: String) -> Dictionary:
	return LIST[ids().find(id)]


## What all levels up to this one cost together.
static func spent(level: int) -> int:
	return COSTS.slice(0, level).reduce(func(sum: int, cost: int) -> int: return sum + cost, 0)


## The sum of what one stroke gives at a level.
static func sum(id: String, level: int) -> Dictionary:
	var result := {}
	for gift: Dictionary in of(id).gives.slice(0, level):
		for key: String in gift:
			result[key] = snappedf(result.get(key, 0.0) + gift[key], 0.001)
	return result


## Between two gifts in one line.
static func comma() -> String:
	return "，" if Say.code in ["zh", "zh-Hant"] else "、" if Say.code == "ja" else ", "


## "伤害 +4%", for one level or for a sum. Empty without anything.
static func text(gift: Dictionary, brief := false) -> String:
	return comma().join(gift.keys().map(func(key: String) -> String:
		if key == "reroll": # One is all there is.
			return Say.of("免费换货" if brief else "字铺每次歇战免费换一批")
		return Say.of(BRIEF.get(key, Catalog.KEYS[key][0]) if brief else Catalog.KEYS[key][0]) + " " + Catalog.amount(key, gift[key])))


## Three different items for the beginning. The same generator state gives the same three.
static func hand(bag: RefCounted, chance: RandomNumberGenerator) -> Array:
	var pool := Catalog.ITEMS.keys().filter(func(id: String) -> bool:
		return Catalog.ITEMS[id].tier == HAND_TIER and not Catalog.is_arm(id) and not bag.full(id))
	var result := []
	while result.size() < HAND and pool:
		var id: String = pool.pop_at(chance.randi_range(0, pool.size() - 1))
		var item: Dictionary = Catalog.ITEMS[id]
		var lines := Catalog.lines(id).map(func(line: Dictionary) -> String: return line.text)
		result.append({"id": id, "glyph": item.glyph, "title": item.title, "enabled": true, "detail": lines[0],
			"status": comma().join(lines.slice(1)) if lines.size() > 1 else Say.of("整局有效")})
	return result
