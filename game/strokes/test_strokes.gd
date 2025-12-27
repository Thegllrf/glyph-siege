extends SceneTree
## Prices, gifts, the save, what a game brings, and the fight with and without strokes.
## godot --headless --path game -s res://strokes/test_strokes.gd
const Strokes := preload("res://strokes/strokes.gd")
const Book := preload("res://strokes/book.gd")
const Tally := preload("res://strokes/tally.gd")
const Options := preload("res://setup/options.gd")
const Bag := preload("res://items/bag.gd")
const Stall := preload("res://items/stall.gd")
const Catalog := preload("res://items/catalog.gd")

var checks := 0
var failures := 0
var folder := ""


func _initialize() -> void:
	_test.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAILED ", label)


func put(text: String, ending := "") -> void:
	var file := FileAccess.open(folder.path_join(Book.FILE) + ending, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## As if the game was started, with this text in the file.
func start(text := "") -> void:
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	if text:
		put(text)
	again()


func again() -> void:
	Book._loaded = false
	Book.load_once()


func _test() -> void:
	Book.load_once()
	check(Book.folder == "" and Book.earned == 0 and Book.total() == 0 and Book.gifts().is_empty(), "a script never touches the file of the player")
	var temporary := DirAccess.create_temp("strokes")
	folder = temporary.get_current_dir()
	Book.folder = folder
	_table()
	_learning()
	_files()
	_ink()
	_shop()
	Book.folder = ""
	await _fight()
	print("Stroke checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)


func _table() -> void:
	check(Strokes.ids() == ["点", "横", "竖", "钩", "提", "长撇", "短撇", "捺"], "eight strokes in the order of writing")
	check(Strokes.WHOLE == Strokes.LIST.size() * Strokes.MOST and Strokes.TONES.size() == Strokes.MOST and Strokes.COSTS.size() == Strokes.MOST, "forty levels")
	for i in Strokes.MOST - 1:
		check(Strokes.COSTS[i + 1] > Strokes.COSTS[i], "later levels cost more")
	for stroke: Dictionary in Strokes.LIST:
		check(stroke.gives.size() == Strokes.MOST, stroke.id + " gives something at every level")
		for gift: Dictionary in stroke.gives:
			for key: String in gift:
				check(Catalog.KEYS.has(key) and gift[key] > 0, stroke.id + " only gives, and with a known stat")
				# A text that rounds would promise something else than the fight gives.
				var shown: float = gift[key] * (100.0 if Catalog.KEYS[key][1] == "%" else 1.0)
				check(is_equal_approx(shown, roundf(shown)), stroke.id + " says exactly what it gives")
	check(Strokes.spent(0) == 0 and Strokes.spent(2) == 32 and Strokes.spent(5) == 184, "prices add up")
	check(Strokes.sum("竖", 5) == {"max_hp": 3.0, "dodge": 0.02} and Strokes.sum("竖", 0).is_empty(), "gifts add up")
	# All of it is about a fifth more in attack: with more, the hardest difficulty would be a walk.
	var attack: float = (1.0 + Strokes.sum("长撇", 5).damage) * (1.0 + Strokes.sum("提", 5).rate) * (1.0 + Strokes.sum("点", 5).crit)
	check(attack > 1.15 and attack < 1.25, "all strokes together attack %.2f times as strong" % attack)
	check(Strokes.text({"damage": 0.04}) == "伤害 +4%" and Strokes.text(Strokes.sum("竖", 5), true) == "耐久 +3，闪避 +2%", "texts")


func _learning() -> void:
	start()
	check(Book.ink() == 0 and not Book.can_any() and not Book.practise("点"), "without ink nothing can be learned")
	Book.earn(11)
	check(not Book.can("点"), "11 is one too few")
	Book.earn(1)
	check(Book.can("点") and Book.practise("点") and Book.ink() == 0 and Book.level("点") == 1 and Book.cost("点") == 20, "the first level")
	check(Book.gifts() == {"crit": 0.01}, "it counts")
	Book.leave_out(true)
	check(Book.gifts().is_empty() and Book.active() == 0 and Book.level("点") == 1, "不带加成: nothing counts, nothing is lost")
	again()
	check(Book.plain, "and that is saved")
	Book.leave_out(false)
	check(Book.undo("点") and Book.ink() == 12 and not Book.undo("点"), "taking back returns the ink")
	Book.earn(2000)
	for id: String in Strokes.ids():
		for i in Strokes.MOST:
			check(Book.practise(id), "learn " + id)
		check(not Book.practise(id) and Book.cost(id) == -1, id + " is full")
	check(Book.total() == Strokes.WHOLE and Book.is_whole() and Book.ink() == 2012 - 8 * 184 and not Book.can_any(), "everything")
	Book.clear()
	check(Book.ink() == 2012 and Book.total() == 0, "all of it back")
	Book.practised(20)
	check(Book.total() == 20 and Book.level("点") == 3 and Book.level("捺") == 2 and Book.is_whole(), "half of it, spread evenly")
	Book.practised(7)
	check(Book.total() == 7 and not Book.is_whole(), "one is missing")


func _files() -> void:
	start()
	check(DirAccess.get_files_at(folder).is_empty(), "looking writes nothing")
	Book.earn(100)
	Book.practise("捺")
	again()
	check(Book.earned == 100 and Book.level("捺") == 1 and Book.ink() == 88, "saved and loaded")
	put("{\"ink\": 1")
	again()
	check(Book.earned == 100 and Book.level("捺") == 0, "a damaged file: the version before")
	put("\u0001", ".bak")
	put("null")
	again()
	check(Book.earned == 0 and Book.total() == 0 and not Book.plain, "both damaged: from the beginning")
	start("{\"ink\": \"many\", \"点\": 9, \"横\": -1, \"竖\": [], \"钩\": 2, \"plain\": 7, \"future\": 3}")
	check(Book.total() == 2 and Book.level("钩") == 2 and not Book.plain, "what makes sense is kept")
	check(Book.earned == 32 and Book.ink() == 0, "and the ink for it was there")
	Book.clear()
	check(Book.ink() == 32, "so it comes back too")
	put("{}", "x") # Another file beside it is not touched.
	Book.earn(5)
	check(FileAccess.file_exists(folder.path_join(Book.FILE) + "x"), "other files stay")


func _ink() -> void:
	var facts := {"held": 5, "won": 0, "lords": 1, "rares": 2, "record": 0}
	check(Tally.sum(Tally.rows(facts)) == 31, "a lost game: %s" % [Tally.rows(facts)])
	facts = {"held": 10, "won": 1, "lords": 2, "rares": 3, "record": 1}
	check(Tally.sum(Tally.rows(facts)) == 99, "the first victory: %s" % [Tally.rows(facts)])
	check(Tally.rows(facts, 2).back() == ["炼狱难度", 49] and Tally.sum(Tally.rows(facts, 1)) == 123, "more on the higher difficulties")
	check(Tally.rows(Tally.NOTHING).is_empty(), "nothing")
	check(Tally.sum(Tally.quick(60.0)) == 5 and Tally.sum(Tally.quick(11.0)) == 0, "the quick game")
	check(Tally.sum(Tally.spelling(10, true)) == 40 and Tally.sum(Tally.spelling(3, false)) == 9, "造字")


func _shop() -> void:
	var bag := Bag.new()
	var heard := []
	bag.changed.connect(heard.append.bind(1))
	bag.lasting = {}
	check(heard.is_empty(), "without strokes the fight hears nothing")
	bag.lasting = {"damage": 0.1, "reroll": 1.0, "crit": 0.05}
	check(heard.size() == 1 and is_equal_approx(bag.stat("damage"), 0.1), "with strokes the sums change")
	for i in 4:
		bag.add("whetstone")
	check(bag.full("whetstone") and is_equal_approx(bag.stat("damage"), 0.3), "and items come on top, up to their own limits")
	var chance := RandomNumberGenerator.new()
	chance.seed = 3
	var stall := Stall.new()
	stall.setup(bag, chance)
	stall.open(1)
	check(stall.reroll_price() == 0 and stall.reroll(0) == 0 and stall.reroll_price() == 7 and stall.reroll(7) == 7 and stall.reroll_price() == 11, "the first exchange is free, the next ones cost what the first ones did")
	for round_number in 30:
		var hand := Strokes.hand(bag, chance)
		var names := hand.map(func(card: Dictionary) -> String: return card.id)
		check(hand.size() == 3 and names[0] != names[1] and names[1] != names[2] and names[0] != names[2], "three different items")
		check(hand.all(func(card: Dictionary) -> bool: return Catalog.ITEMS[card.id].tier == 1 and not Catalog.is_arm(card.id) and card.detail), "of the second tier, none a weapon")


## The main scene, from the title to the report.
func _open(strokes: int) -> Node:
	Book.practised(strokes)
	Book.earned = 3000
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	seed(7)
	app.start(app.SIEGE)
	return app


func _close(app: Node) -> void:
	paused = false
	app.free()
	await process_frame


func _fight() -> void:
	Options.load_once()
	var app := _open(0)
	check(not paused and app.siege.step == app.siege.Step.FIGHT and app.run.max_hp == 8 and app.siege.keep.max_hp == 60, "without strokes the game begins as always")
	var bare := [app.weapon.damage, app.pilot.fire_interval, app.pilot.move_speed]
	await _close(app)
	app = _open(7)
	check(not paused and app.run.max_hp == 9 and app.run.hp == 9 and app.siege.keep.hp == 65 and app.weapon.damage > bare[0] and app.pilot.fire_interval < bare[1] and app.pilot.move_speed > bare[2], "seven strokes are felt, but there is no gift yet")
	var sheet: Array = app.siege.Sheet.rows(app.siege.bag, app.run, app.forge)
	check(sheet[0].value == "1.02" and sheet[2].value == "+1%", "the stat sheet shows them")
	await _close(app)

	app = _open(40)
	check(paused and app.mode == app.Mode.PREP and app.siege.step == app.siege.Step.GIFT and app.siege.prep.visible and not app.run.visible, "永 is whole: a choice comes first")
	check(app.run.max_hp == 11 and app.run.hp == 11 and app.siege.keep.max_hp == 85 and app.siege.keep.hp == 85, "a full beginning")
	app._action("pause")
	check(not app.siege.prep.visible and app.mode == app.Mode.PAUSED, "the pause covers it")
	app._action("resume")
	check(app.siege.prep.visible and app.mode == app.Mode.PREP and paused, "and gives it back")
	await create_timer(0.4).timeout
	app.siege.prep._choose(1)
	check(not paused and app.mode == app.Mode.RUNNING and app.run.visible and app.siege.step == app.siege.Step.FIGHT and app.siege.bag.owned().size() == 1, "then the first round begins")
	check(app.run.held == 0 and app.waves.is_physics_processing(), "with its enemies")
	var ink := Book.earned
	app.tally.rares = 2
	app.run.held = 3
	app.run.round_over.emit(3)
	check(Book.earned == ink + 18, "a round is paid at once: %d" % (Book.earned - ink))
	app.siege.bazaar.closed.emit()
	var told := []
	app.tally.told.connect(func(rows: Array, level: int) -> void: told.append([rows, level]))
	app.run.hurt(99)
	app.run.invulnerable = 0.0
	app.run.hp = 1
	app.run.lives = 0
	app.run.hurt(99)
	check(told.size() == 1 and told[0][1] == 40 and Tally.sum(told[0][0]) == Book.earned - ink, "the end says what the whole game brought: %s" % [told])
	check(told[0][0].any(func(row: Array) -> bool: return row[0] == "新纪录"), "with the record")
	await _close(app)

	Book.leave_out(true)
	app = _open(40)
	check(not paused and app.run.max_hp == 8 and app.siege.bag.stat("damage") == 0.0 and app.tally.level == 0, "不带加成: the game of everybody")
	# A victory, then the endless rounds: each report tells only what is new.
	told.clear()
	app.tally.told.connect(func(rows: Array, level: int) -> void: told.append([rows, level]))
	ink = Book.earned
	Options.begin_round(app.selected, 10)
	app.run.win_siege()
	check(told.size() == 1 and Tally.sum(told[0][0]) == Book.earned - ink and told[0][0][0] == ["守住 10 回合", 40] and told[0][0][1] == ["守核胜利", 30], "the victory: %s" % [told])
	app.run.go_on()
	var then := Book.earned
	check(told.size() == 1 and then == ink + Tally.sum(told[0][0]), "going on pays nothing twice")
	app.siege.bazaar.closed.emit()
	app.run.held = 12
	app.run.round_over.emit(12)
	app.siege.bazaar.closed.emit()
	app.run.invulnerable = 0.0
	app.siege.keep.hurt(9999)
	check(told.size() == 2 and told[1][0][0] == ["守住 2 回合", 8] and Book.earned == then + Tally.sum(told[1][0]), "the endless rounds after it: %s" % [told])
	await _close(app)

	Book.leave_out(false)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.start(60)
	ink = Book.earned
	app.run.hurt(99)
	check(app.run.max_hp == 5 and Book.earned == ink + 1, "the quick game knows no strokes, and even a very short one brings a drop")
	await _close(app)
	Book.practised(0)
