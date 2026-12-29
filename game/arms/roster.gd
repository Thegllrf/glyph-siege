extends RefCounted
## What each second weapon does at its three levels. The cards and the weapons read the same numbers.

const Say := preload("res://tongue/say.gd")
const SLOTS := 2 ## Different ones that a mech carries at the same time.
const LEVELS := 3
## `share` is the part of the mech's own damage that one hit does.
const ARMS := {
	"bolt": {"strikes": [1, 1, 4], "chain": [0, 3, 3], "radius": [1.7, 1.8, 1.9], "period": [3.0, 2.9, 2.8], "share": [1.8, 1.8, 1.8]},
	"moon": {"blades": [1, 2, 4], "radius": [2.5, 2.8, 3.2], "share": [1.5, 1.5, 1.5]},
	"arrow": {"arrows": [3, 5, 8], "reach": [12.0, 13.0, 14.0], "period": [2.5, 2.4, 2.3], "share": [1.5, 1.5, 1.5]},
}
## First what it is for, then what a level changes.
const USE := {"bolt": "自动劈向最密的一群", "moon": "绕着机甲转，近身就割", "arrow": "专射最硬的敌人"}
const CHANGES := {
	"bolt": [["strikes", "落雷 %s 道"], ["chain", "每道连锁 %s 敌"], ["period", "每 %s 秒一次"]],
	"moon": [["blades", "月牙 %s 枚"], ["radius", "半径 %s 米"]],
	"arrow": [["arrows", "一轮 %s 支箭"], ["period", "每 %s 秒一轮"]],
}
const NATURE := "吃伤害加成，不吃射速"


## The card of the next level after `count`: "落雷 1 → 4 道".
static func lines(id: String, count: int) -> Array[Dictionary]:
	var level := mini(count, LEVELS - 1)
	var texts := [Say.of(USE[id])]
	for change: Array in CHANGES[id]:
		var values: Array = ARMS[id][change[0]]
		var after := _number(values[level])
		if count == 0 or level < count: # New, or there is nothing left to gain.
			if values[level]:
				texts.append(Say.put(change[1], after))
		elif values[level] != values[level - 1]:
			texts.append(Say.put(change[1], "%s → %s" % [_number(values[level - 1]), after]))
	if count == 0:
		texts.append(Say.of(NATURE))
	var result: Array[Dictionary] = []
	for text: String in texts.slice(0, 4):
		result.append({"text": text, "good": true})
	return result


## What a weapon that was bought `count` times does now.
static func state(id: String, count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for change: Array in CHANGES[id]:
		var value: float = ARMS[id][change[0]][clampi(count, 1, LEVELS) - 1]
		if value:
			result.append({"text": Say.put(change[1], _number(value)), "good": true})
	return result


static func _number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value
