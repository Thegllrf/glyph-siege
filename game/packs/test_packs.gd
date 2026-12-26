extends SceneTree
## godot --headless --path game -s res://packs/test_packs.gd
## Plays the page of the browser: the packs come one by one, late, or not at first.

const Packs := preload("res://packs/packs.gd")
const EMPTY := "user://test_packs.pck"

var _checks := 0
var _failures := 0


class Page extends RefCounted:
	var wanted := []
	var taken := []

	func want(name: String) -> void:
		wanted.append(name)

	func take(name: String) -> String:
		taken.append(name)
		return EMPTY

	func again(_name: String) -> void:
		pass


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, what: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		push_error(what)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	for name: String in Packs.LIST:
		for file: String in Packs.LIST[name]:
			_check(ResourceLoader.exists("res://" + file), "%s: %s is there" % [name, file])
	_check(Packs.has("馬") and Packs.words("馬") == "" and not Packs.open(), "outside the browser nothing is missing")
	_check(Packs.for_round(3) == ["rare"] and Packs.for_round(10) == ["boss"] and Packs.for_round(15) == ["boss"] and Packs.for_round(4).is_empty(), "what a round needs")
	var packer := PCKPacker.new()
	packer.pck_start(EMPTY)
	packer.flush()
	var page := Page.new()
	Packs.page = page
	Packs.expect(["gear", "馬", "炮", "象", "boss"])
	change_scene_to_file("res://core/main.tscn")
	await _frames(4)
	var app: Node = current_scene
	_check(app.arena._rack.bodies().keys() == ["車"], "the title begins with one mech")
	Packs._move("馬", 0.43)
	_check(Packs.words("馬") == "下载中 43%", "the card says how far it is")
	app._select_chassis("馬")
	_check(app.selected == "車" and page.wanted == ["馬"], "a missing mech cannot be chosen, but it comes next")
	Packs._land("馬")
	await _frames(20)
	_check(app.arena._rack.bodies().has("馬") and page.taken == ["馬"], "then it joins")
	app._select_chassis("馬")
	_check(app.selected == "馬", "and can be chosen")
	app.start(app.SIEGE)
	await _frames(4)
	_check(app.rack.bodies().keys() == ["車", "馬"] or app.rack.bodies().keys() == ["馬", "車"], "the game begins with those that are there")
	Packs._land("炮")
	Packs._land("gear")
	app.siege.bag.add("whetstone")
	await _frames(20)
	_check(page.taken == ["馬"], "nothing is put in during a round")
	app._intermission(1)
	await _frames(40)
	_check(app.rack.bodies().has("炮") and not app.growth._shapes.is_empty() and app.growth._mechs.has("炮"), "it is in the break")
	app.siege.step = app.siege.Step.FIGHT
	app.run.held = 4
	Packs._fail()
	app._next_round()
	_check(app.packs.holding() and app.mode == app.Mode.PREP and paused and page.wanted[-1] == "boss", "a round waits for what it needs")
	app._action("pause")
	_check(app.mode == app.Mode.PREP, "no pause while it waits")
	await _frames(20)
	_check(app.mode == app.Mode.PREP and app.packs._plate.visible and app.packs._plate._trouble, "it says that the connection is broken")
	Packs._land("boss")
	await _frames(20)
	_check(app.mode == app.Mode.RUNNING and not paused and not app.packs._plate.visible, "and goes on by itself")
	Packs._shares.clear()
	Packs.page = null
	DirAccess.remove_absolute(EMPTY)
	unload_current_scene()
	await _frames(4)
	print("Packs: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)
