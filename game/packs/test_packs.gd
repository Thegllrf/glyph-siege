extends SceneTree
## godot --headless --path game -s res://packs/test_packs.gd
## Plays the page of the browser: the packs come one by one, late, or not at first.

const Packs := preload("res://packs/packs.gd")
const Options := preload("res://setup/options.gd")
const Fields := preload("res://scene/fields.gd")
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
	Packs.lazy = ["炮"]
	_check(Packs.words("炮") == "点选下载", "a phone fetches a mech when it is chosen")
	Packs.want("炮")
	_check(Packs.words("炮").begins_with("下载中") and Packs.lazy.is_empty(), "and then says how far it is")
	page.wanted.clear()
	app._select_chassis("馬")
	_check(app.selected == "車" and page.wanted == ["馬"], "a missing mech cannot be chosen, but it comes next")
	app._select_chassis("車")
	_check(Packs.wish == "", "another choice takes the wish back")
	app._select_chassis("馬")
	Packs._land("馬")
	await _frames(20)
	_check(app.arena._rack.bodies().has("馬") and page.taken == ["馬"], "then it joins")
	_check(app.selected == "馬" and app.menu.selected == 1 and Packs.wish == "", "and is chosen by itself, because it was touched")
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
	await _frames(40)
	_check(app.mode == app.Mode.RUNNING and not paused and not app.packs._plate.visible, "and goes on by itself")
	app.mode = app.Mode.PREP
	Packs._land("象")
	for i in 6: # Mounted, but not handed out yet.
		if page.taken.has("象"):
			break
		app.packs._process(0.0)
	_check(not Packs.has("象") and app.packs._steps.size() > 0, "in the middle of the unpacking")
	app._reload(0)
	await _frames(30)
	app = current_scene
	_check(app.mode == app.Mode.TITLE and page.taken.count("象") == 1 and Packs.has("象") and app.arena._rack.bodies().has("象"), "who leaves in between gets it in the next scene")
	_check(Fields.mesh("res://packs/blank.tscn") == null, "a battlefield can be shown before its models are there")
	Packs.expect(["snow"])
	Options.tier = 1
	await _frames(4)
	_check(app.arena.field == 1 and Packs.for_start(app.SIEGE, "車") == ["車", "snow"], "the title shows the chosen difficulty at once")
	var rim: Node = app.arena._court.get_node("Rim")
	Packs._land("snow")
	await _frames(20)
	_check(app.arena.field == 1 and app.arena._court.get_node("Rim") != rim, "and builds it again when all of it is there")
	Packs.expect(["foundry"])
	Options.tier = 2
	app.start(app.SIEGE)
	_check(app.packs.holding() and app.mode == app.Mode.TITLE, "the title waits too")
	app.menu.setup.open()
	Packs._land("foundry")
	await _frames(20)
	_check(app.mode == app.Mode.TITLE and not app.packs.holding() and Packs.has("foundry"), "who opens the settings meanwhile calls it off")
	Options.tier = 0
	Packs._shares.clear()
	Packs.page = null
	DirAccess.remove_absolute(EMPTY)
	unload_current_scene()
	await _frames(4)
	print("Packs: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)
