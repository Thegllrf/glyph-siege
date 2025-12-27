extends SceneTree
## A run of 造字 that is written after everything done in the shop, thrown away and taken up again is the same run.
## godot --headless --path game -s res://zaozi/tests/test_zaozi_last.gd

const Run := preload("res://zaozi/run.gd")
const Bot := preload("res://zaozi/tests/bot.gd")
const Tally := preload("res://strokes/tally.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	_test.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func again(run: Run) -> Run:
	Run.slot.keep(run.pack().merged({"deeds": {}}))
	Run.slot._loaded = false
	return Run.unpack(Run.slot.look())


func _test() -> void:
	check(not Run.Slot.open(), "a script never touches the file of the player")
	Run.slot.keep({"number": 1})
	check(Run.slot.look().is_empty() and Run.told() == "", "nothing is kept then")
	var temp := DirAccess.create_temp("zaozi")
	Run.Slot.folder = temp.get_current_dir()
	_same_runs()
	_strange()
	await _pages(temp)
	for name in temp.get_files():
		temp.remove(name)
	print("%s: %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(mini(failures, 1))


func _same_runs() -> void:
	for start in 4:
		var whole := Run.new(start + 1)
		var parts := Run.new(start + 1)
		while true:
			Bot.new().shop(whole)
			whole.lock(start)
			parts = again(parts)
			Bot.new().shop(parts)
			parts = again(parts)
			parts.lock(start)
			parts = again(parts)
			check(var_to_str(whole.pack()) == var_to_str(parts.pack()), "the same shop, run %d round %d" % [start, whole.number])
			check(var_to_str(whole.fight()) == var_to_str(parts.fight()), "the same fight, run %d round %d" % [start, whole.number])
			if whole.is_over():
				break
			whole.next()
			parts.next()


func _strange() -> void:
	var run := Run.new(3)
	Bot.new().shop(run)
	var state := run.pack().merged({"deeds": {}})
	check(Run.fits(state), "a good one")
	for change: Dictionary in [{"cells": PackedStringArray()}, {"rival": "nothing"}, {"wins": 10}, {"losses": 5}, {"offers": []}, {"bench": PackedStringArray(["弓", "", "", "", "", ""])}]:
		check(not Run.fits(state.merged(change, true)), "does not fit: %s" % change)
	state.erase("dice")
	check(not Run.fits(state), "something is missing")


func _open(path: String) -> Node:
	change_scene_to_file(path)
	for i in 6:
		await process_frame
	return current_scene


func _pages(temp: DirAccess) -> void:
	Run.slot.drop()
	check(temp.get_files().is_empty(), "nothing is left of it")
	var app := await _open("res://core/main.tscn")
	check(Run.told() == "", "the title offers a new one")
	app = await _open("res://zaozi/zaozi.tscn")
	check(temp.file_exists("zaozi_run.json"), "kept from the first shop on")
	Bot.new().shop(app.game)
	app.shop.press("fight")
	app.duel.finished.emit()
	Bot.new().shop(app.game)
	app.game.lock(4)
	var mine := var_to_str(app.game.pack())
	var deeds := var_to_str(app.deeds)
	check(app.game.number == 2 and app.deeds.size() > 0, "in the second shop")
	app.shop.press("fight") # The page is closed in the fight.
	Run.slot._loaded = false
	app = await _open("res://core/main.tscn")
	check(Run.told().begins_with("第 2 回合"), "the title says how far")
	app = await _open("res://zaozi/zaozi.tscn")
	check(app.shop.visible and var_to_str(app.game.pack()) == mine and var_to_str(app.deeds) == deeds, "the shop before the fight")
	app.shop.press("leave")
	app.ask.press("go")
	for i in 6:
		await process_frame
	check(current_scene.name == "Main" and Run.told() != "", "it waits on the title")
	app = await _open("res://zaozi/zaozi.tscn")
	app.shop.press("leave")
	app.ask.press("new")
	check(app.shop.visible and app.game.number == 1 and Run.slot.look().number == 1 and app.deeds.is_empty(), "a new one instead")
	app.game.wins = Run.WINS - 1
	app.game.losses = 0
	app._keep()
	app.game.wins = Run.WINS
	var before := Tally.Book.earned
	app._after()
	check(app.finish.visible and Tally.Book.earned > before and Run.slot.look().is_empty() and temp.get_files().is_empty(), "over: paid and gone")
	app = await _open("res://core/main.tscn")
