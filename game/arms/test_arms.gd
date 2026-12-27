extends SceneTree
## godot --headless --fixed-fps 60 --path game -s res://arms/test_arms.gd
## The second weapons, first with dummies and then in the real siege.

const Arms := preload("res://arms/arms.gd")
const Arm := preload("res://arms/arm.gd")
const Factory := preload("res://glyph/factory.gd")
const Roster := preload("res://arms/roster.gd")
const Catalog := preload("res://items/catalog.gd")
const Bag := preload("res://items/bag.gd")
const Wheel := preload("res://five/wheel.gd")
const IDS := ["bolt", "moon", "arrow"]
var failures := 0
var arms: Arms
var bag: Bag
var weapon: Gun
var touch: Seal
var pilot: Node3D


class Gun extends Node3D:
	signal countered(point: Vector3)
	var damage := 10.0
	var crit := 0.0
	var element := ""
	var edge := 2.0
	var counter := 0.0
	var dyes := []


class Seal extends Node3D:
	var fate := Wheel.read([0, 0, 0, 0, 0])
	var more := 0.0
	var count := 0

	func touch(_target: Node3D, _dealt: int) -> void:
		count += 1


class Dummy extends Node3D:
	var hp := 1000
	var element := ""
	var hits: Array[int] = []

	func _init(at: Vector3, health := 1000) -> void:
		position = at
		hp = health
		add_to_group("mobs")

	func take_hit(amount: int) -> void:
		hits.append(amount)
		hp -= amount
		if hp <= 0:
			remove_from_group("mobs")
			queue_free()


class Titan extends Dummy:
	const GIRTH := 2.0


func _initialize() -> void:
	_run.call_deferred()


## The arm of every module grows out of a stroke: its joint lies on the surface, or a little inside.
func _joints() -> void:
	for glyph: String in Arm.SPOTS:
		var model: Node3D = Factory.CHESS[glyph].instantiate()
		for spot: Array in Arm.SPOTS[glyph]:
			var stroke := model.find_child(spot[2], true, false) as MeshInstance3D
			_check(stroke != null, "%s has no %s for the arm" % [glyph, spot[2]])
			if stroke:
				var nearest := INF
				var corners := stroke.mesh.get_faces()
				for i in range(0, corners.size(), 3):
					for part: Vector2 in [Vector2(0.33, 0.33), Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2(0.5, 0.5), Vector2(0.5, 0), Vector2(0, 0.5)]:
						var at := corners[i] + (corners[i + 1] - corners[i]) * part.x + (corners[i + 2] - corners[i]) * part.y
						nearest = minf(nearest, at.distance_to(spot[3]))
				_check(nearest < 0.2, "The arm of %s begins %.2f beside %s" % [glyph, nearest, spot[2]])
		model.free()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await physics_frame


## A new game with these enemies and one weapon.
func _field(id: String, level: int, mobs: Array) -> void:
	await _clear()
	bag = Bag.new()
	weapon = Gun.new()
	touch = Seal.new()
	pilot = Node3D.new()
	arms = Arms.new()
	for node: Node in [weapon, touch, pilot, arms] + mobs:
		root.add_child(node)
	arms.setup(pilot, weapon, bag, null, touch)
	for i in level:
		bag.add(id)


func _clear() -> void:
	for mob in get_nodes_in_group("mobs"):
		mob.free()
	for node: Node in [arms, pilot, touch, weapon]:
		if is_instance_valid(node):
			node.free()
	for stage in get_nodes_in_group("fx_stage"):
		stage.free()
	await process_frame


func _run() -> void:
	_cards()
	_joints()
	await _bolt()
	await _moon()
	await _arrow()
	await _hits()
	await _clear()
	await _siege()
	print("Second weapons: %d failures" % failures)
	quit(1 if failures else 0)


## What the card says is what the level does.
func _cards() -> void:
	var latin := RegEx.create_from_string("[A-Za-z]")
	_check(Roster.ARMS.keys() == IDS and Arms.KINDS.keys() == IDS, "The three weapons")
	for id: String in IDS:
		_check(Catalog.is_arm(id) and Catalog.ITEMS[id].max == Roster.LEVELS, "Item of " + id)
		for key: String in Roster.ARMS[id]:
			_check(Roster.ARMS[id][key].size() == Roster.LEVELS, "Levels of %s: %s" % [id, key])
		for level in Roster.LEVELS:
			var lines := Catalog.lines(id, level)
			_check(lines.size() >= 2 and lines.size() <= 4, "%s has %d lines" % [id, lines.size()])
			for line in lines:
				_check(line.keys() == ["text", "good"] and line.text.length() <= 15 and not latin.search(line.text), "Line: " + line.text)
			_check(lines.any(func(line: Dictionary) -> bool: return "→" in line.text) == (level > 0), "Before and after: %s %d" % [id, level])
	_check(Catalog.lines("bolt", 2)[1].text == "落雷 1 → 4 道" and Catalog.lines("moon", 0)[1].text == "月牙 1 枚", "Numbers of the cards")
	_check(Catalog.lines("bolt", 1).any(func(line: Dictionary) -> bool: return line.text == "每道连锁 0 → 3 敌"), "The chain is new")
	_check(Catalog.effect("bolt", 1).map(func(line: Dictionary) -> String: return line.text) == ["落雷 1 道", "每 3 秒一次"], "What an owned one does")
	_check(Catalog.effect("moon", 3)[0].text == "月牙 4 枚" and Catalog.effect("coin", 2) == Catalog.lines("coin"), "At its level")
	_check(Catalog.lines("arrow", 3).size() >= 2, "A full weapon still has a text")


func _crowd(at: Vector3, count: int) -> Array:
	return range(count).map(func(i: int) -> Dummy: return Dummy.new(at + Vector3(0.4 * (i % 3), 0, 0.4 * (i / 3))))


func _sum(mobs: Array) -> int:
	return mobs.reduce(func(sum: int, mob: Dummy) -> int: return sum + mob.hits.size(), 0)


func _bolt() -> void:
	var group := _crowd(Vector3(6, 0, 0), 5)
	var single := Dummy.new(Vector3(-4, 0, 0))
	await _field("bolt", 1, group + [single])
	await _wait(1.5)
	_check(_sum(group) == 5 and single.hits.is_empty(), "One strike into the group, not %d and %d" % [_sum(group), single.hits.size()])
	_check(group[0].hits == [18], "Its share of the damage: %s" % [group[0].hits])
	group = _crowd(Vector3(4, 0, 0), 4)
	var others := [Dummy.new(Vector3(4, 0, 4)), Dummy.new(Vector3(4, 0, 7)), Dummy.new(Vector3(4, 0, 10)), Dummy.new(Vector3(4, 0, 13))]
	await _field("bolt", 2, group + others)
	await _wait(1.5)
	_check(_sum(group) == 4 and _sum(others) == 3 and others[3].hits.is_empty(), "It jumps to three more: %d, %d" % [_sum(group), _sum(others)])
	var groups := [_crowd(Vector3(7, 0, 0), 3), _crowd(Vector3(-7, 0, 0), 3), _crowd(Vector3(0, 0, 7), 3), _crowd(Vector3(0, 0, -7), 3)]
	await _field("bolt", 3, groups[0] + groups[1] + groups[2] + groups[3])
	await _wait(2.0)
	for each: Array in groups:
		_check(_sum(each) >= 3, "The storm reaches every group")
	await _field("bolt", 1, [Dummy.new(Vector3(13.5, 0, 0))])
	await _wait(1.5)
	_check(get_nodes_in_group("mobs")[0].hits.is_empty() and arms.find("bolt").kick == 0.0, "Out of reach")


func _moon() -> void:
	var counts := []
	for level: int in [1, 2, 3]:
		var near := Dummy.new(Vector3(Roster.ARMS.moon.radius[level - 1], 0, 0))
		var far := Dummy.new(Vector3(6, 0, 0))
		var inside := Titan.new(Vector3(-4.5, 0, 0))
		await _field("moon", level, [near, far, inside])
		await _wait(6.0)
		_check(near.hits.size() > 2 and far.hits.is_empty() and inside.hits.size() > 2, "Cuts at its circle: %d %d %d" % [near.hits.size(), far.hits.size(), inside.hits.size()])
		_check(near.hits.size() <= 6.0 / 0.55 + 1, "Not the same one twice at once: %d" % near.hits.size())
		counts.append(near.hits.size())
	_check(counts[1] > counts[0] and counts[2] > counts[1], "More blades, more cuts: %s" % [counts])


func _arrow() -> void:
	for level: int in [1, 3]:
		var weak := Dummy.new(Vector3(2, 0, 0), 5)
		var tough := Dummy.new(Vector3(9, 0, 0), 500)
		await _field("arrow", level, [weak, tough])
		await _wait(2.4)
		_check(tough.hits.size() == Roster.ARMS.arrow.arrows[level - 1] and is_instance_valid(weak) and weak.hits.is_empty(), "All arrows at the toughest: %d" % tough.hits.size())
	var line := range(5).map(func(i: int) -> Dummy: return Dummy.new(Vector3(3 + i, 0, 0), 15))
	await _field("arrow", 2, line)
	await _wait(2.4)
	_check(get_nodes_in_group("mobs").is_empty(), "One arrow each is enough, %d left" % get_nodes_in_group("mobs").size())


func _hits() -> void:
	var mob := Dummy.new(Vector3(5, 0, 0), 1000000)
	await _field("bolt", 0, [mob])
	arms.hit(mob, 0.25)
	arms.hit(mob, 0.25)
	_check(mob.hits.all(func(dealt: int) -> bool: return dealt in [2, 3]), "A share of a point is a chance: %s" % [mob.hits])
	weapon.crit = 1.0
	arms.hit(mob, 1.0)
	_check(mob.hits.back() == 20, "Critical")
	weapon.crit = 0.0
	weapon.element = "水"
	mob.element = "火"
	var marks := []
	weapon.countered.connect(func(point: Vector3) -> void: marks.append(point))
	arms.hit(mob, 1.0)
	_check(mob.hits.back() == 20 and marks.size() == 1, "The countering element")
	touch.fate = Wheel.read([0, 0, 0, 20, 0])
	for i in 4000:
		arms.hit(mob, 1.0)
	var odds := Wheel.odds(touch.fate) * Arms.TOUCH
	_check(odds > 0.0 and absf(touch.count / 4000.0 - odds) < 0.03, "The 命格 answers more rarely: %d of 4000" % touch.count)
	weapon.dyes = [3]
	_check(arms.dye() == 4, "In its colour")


func _siege() -> void:
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.selected = "炮"
	app.start(app.SIEGE)
	await _wait(0.5)
	_check(app.arms.held.is_empty(), "Nothing without a purchase")
	for id: String in ["moon", "bolt", "arrow", "moon", "moon", "moon", "bolt"]:
		app.siege.bag.add(id)
	_check(app.arms.held.size() == 2 and app.arms.find("moon").level == 3 and app.arms.find("bolt").level == 2 and not app.arms.find("arrow"), "Two of them, with their levels")
	var before: int = app.arms.find_children("*", "", true, false).size()
	await _wait(12.0)
	_check(app.arms.find_children("*", "", true, false).size() <= before, "No nodes are left behind")
	_check(app.run.kills > 0, "They fight")
	app.queue_free()
	await process_frame
	await process_frame
