extends SceneTree
## godot --headless --path game -s res://bazaar/intel/test_intel.gd
const Intel := preload("res://bazaar/intel/rounds.gd")
const Schedule := preload("res://round/schedule.gd")
const Director := preload("res://wave/director.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
const LENGTHS := {
	"glyph": [1, 1], "title": [4, 6], "threat": [2, 7],
	"tell": [1, 19], "tactic": [1, 19], "secondary": [1, 19],
}
var failures := 0


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _initialize() -> void:
	var count := Schedule.count()
	_check(Intel.PAGES.size() == count, "One intel page per round")
	_check(Director.ROUNDS.size() == count, "Wave plans and clock agree")
	for number in range(1, count + 1):
		var entry := Intel.page(number)
		for field: String in LENGTHS:
			var value: Variant = entry.get(field)
			var bounds: Array = LENGTHS[field]
			_check(value is String and not value.strip_edges().is_empty() and not value.contains("\n")
				and value.length() >= bounds[0] and value.length() <= bounds[1], "Round %d: %s" % [number, field])
	_check(Intel.page(-1) == Intel.page(1) and Intel.page(count + 1) == Intel.page(count), "Clamp page numbers")
	var copy := Intel.page(1)
	copy.clear()
	_check(not Intel.page(1).is_empty(), "Reading a page cannot change the next reader's data")
	var plans := Director.ROUNDS
	if plans.size() >= 10:
		_check(plans[0].knives == 0 and plans[1].knives > 0 and Intel.page(2).glyph == "刀", "刀 in round 2")
		_check(plans[1].kin == 0 and plans[2].kin > 0 and Intel.page(3).glyph in Wuxing.ELEMENTS, "Elements in round 3")
		_check(plans[3].elites > 0 and "pincer" in plans[3].forms, "Elites and flanking in round 4")
		_check(plans[4].crests.any(func(group: Dictionary) -> bool: return group.has("ring")), "Ring in round 5")
		_check(plans[5].lanes == 2, "Two fronts in round 6")
		_check(plans[6].crests.any(func(group: Dictionary) -> bool: return group.has("knives")), "Knife rush in round 7")
		_check(plans[7].kin > 0 and 8 in Director.RARE_ROUNDS, "Elements and rare encounter in round 8")
		_check(plans[8].crests.any(func(group: Dictionary) -> bool: return group.has_all(["front", "ring"])),
			"Simultaneous siege and encirclement in round 9")
		_check(Intel.page(count).glyph == "將", "Final boss")
	_check(Wuxing.is_countering("金", Wuxing.element_of("森")) and Wuxing.is_countering("水", Wuxing.element_of("炎")),
		"Advice on elite counters")
	print("Intel: %d pages, %d failures" % [count, failures])
	quit(int(failures > 0))
