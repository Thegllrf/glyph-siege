extends RefCounted
## What the mechs show of the things that the player has. Rules only: groups of items and their steps.
## The 命格 comes from five/wheel.gd as it is.

const Catalog := preload("res://items/catalog.gd")
## Each group is one kind of part. An item belongs to the group of the first stat that it improves.
const GROUPS := {
	"power": ["damage", "crit", "pierce"],
	"rate": ["rate"],
	"blast": ["blast", "burst"],
	"guard": ["max_hp", "shield", "mend", "life"],
	"swift": ["speed", "dodge"],
	"wing": ["wing", "wing_damage"],
}
const STEPS := [1, 3, 5] ## Items of one group for each step.


## "" for items that do not change the machine, such as money and the core.
static func group(id: String) -> String:
	var stats: Dictionary = Catalog.ITEMS[id].stats
	for stat: String in stats:
		if stats[stat] > 0:
			for name: String in GROUPS:
				if stat in GROUPS[name]:
					return name
	return ""


## The step of each group, 0 to 3, from the list that bag.gd gives.
static func steps(owned: Array) -> Dictionary:
	var counts := {}
	for item: Dictionary in owned:
		var name := group(item.id)
		counts[name] = counts.get(name, 0) + item.count
	var result := {}
	for name: String in GROUPS:
		result[name] = STEPS.filter(func(least: int) -> bool: return counts.get(name, 0) >= least).size()
	return result
