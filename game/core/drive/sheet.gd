extends RefCounted
## The rows of the stat sheet in the shop, read from the values that the fight really uses. Who draws them
## translates the names.
const Say := preload("res://tongue/say.gd")


static func rows(bag: RefCounted, run: CanvasLayer, forge: Node) -> Array:
	var weapon: Node3D = forge._weapon
	var pilot: Node3D = forge._pilot
	var result := []
	var add := func(title: String, value: String, change: float) -> void:
		result.append({"name": title, "value": value, "good": change >= 0.0})
	add.call("伤害", "%.2f" % weapon.damage, weapon.damage - 1.0)
	add.call("射速", Say.put("%.1f / 秒", 1.0 / pilot.fire_interval), forge._base_period - pilot.fire_interval)
	for row: Array in [["暴击率", "crit"], ["炮火范围", "blast"], ["击破引爆率", "burst"]]:
		add.call(row[0], _share(bag.stat(row[1])), bag.stat(row[1]))
	var odds: float = forge.Wheel.odds(forge.touch.fate) * (1.0 + forge.touch.more)
	add.call("命格触发率", "%d%%" % roundi(odds * 100.0), odds)
	add.call("穿透", "%+d" % weapon.pierce, weapon.pierce)
	add.call("移动速度", _share(pilot.move_speed / forge._speed - 1.0), pilot.move_speed - forge._speed)
	add.call("闪避", _share(run.dodge), run.dodge)
	add.call("吸附距离", Say.put("%.1f 米", forge._drops.magnet), forge._drops.magnet - forge._drops.MAGNET_RADIUS)
	for row: Array in [["每回合护盾", "shield"], ["每回合修复", "mend"]]:
		add.call(row[0], "%+d" % int(bag.stat(row[1])), bag.stat(row[1]))
	add.call("每回合收入", Say.put("%+d 文", int(bag.stat("income"))), bag.stat("income"))
	add.call("运气", _share(bag.stat("luck")), bag.stat("luck"))
	return result


static func _share(amount: float) -> String:
	return "%+d%%" % roundi(amount * 100.0)
