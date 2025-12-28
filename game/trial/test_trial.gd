extends SceneTree
## The frame of the short games: way in, cards, pause, report, again, way back, and that the siege has its own board after it.
## godot --headless --fixed-fps 60 --path game -s res://trial/test_trial.gd

const Board := preload("res://wave/board.gd")
const Trial := preload("res://trial/trial.gd")
const Tally := preload("res://trial/tally.gd")
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(good: bool, what: String) -> void:
	if not good:
		bad += 1
		push_error("FAILED: " + what)


func frames(count: int) -> void:
	for i in count:
		await process_frame


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)
	await frames(3)


func _run() -> void:
	seed(3)
	var temp := DirAccess.create_temp("trial")
	Tally.Slot.folder = temp.get_current_dir()
	for kind: String in Trial.KINDS:
		root.add_child(load("res://core/main.tscn").instantiate())
		current_scene = root.get_child(-1)
		await frames(3)
		check(Board.edge == Board.SIEGE, "the siege has its own board")
		await key(KEY_6 if kind == "write" else KEY_7)
		await frames(3)
		var app: Node = current_scene
		check(app is Trial and Trial.kind == kind, "the title opens " + kind)
		check(Board.edge == Trial.EDGE, "the board is large")
		await key(KEY_P)
		check(app.mode == app.Mode.PAUSED and paused, "P is the pause")
		var stood: float = app.run.clock
		await frames(20)
		check(app.run.clock == stood, "the clock stands")
		await key(KEY_P)
		check(app.mode == app.Mode.RUNNING and not paused, "P again goes on")
		var stages: int = app._plans.size()
		check(stages >= 2, "it has stages")
		while app.run.number < stages:
			var number: int = app.run.number
			app.run.left = 0.0
			app.run.bound = false
			await frames(3)
			if app.mode == app.Mode.CARDS:
				check(app.cards.size() in [2, 3], "two or three cards")
				var kinds: Array = app.cards.map(func(card: Dictionary) -> String: return card.kind)
				check(kinds.all(func(one: String) -> bool: return one in ["weapon", "boost"]), "every card says what it is")
				check(kinds.has("weapon"), "one of them is a weapon")
				for card: Dictionary in app.cards:
					check(card.name.length() <= 6 and card.text.length() <= 10, "short: %s %s" % [card.name, card.text])
				await key(KEY_1)
			check(app.run.number == number + 1 and app.mode == app.Mode.RUNNING, "stage %d follows" % (number + 1))
			if app.run.number != number + 1:
				break
		app.run.finish(false)
		await frames(2)
		check(app.mode == app.Mode.RESULT and paused, "the report")
		check(Tally.of(kind).games == 1 and Tally.of(kind).wins == 0, "the game is counted")
		var told: Dictionary = app.rules.report(false)
		check(told.has("title") and told.get("next", "") != "", "it says what to do next time")
		app.page.since = -1000
		await key(KEY_SPACE)
		await frames(3)
		check(current_scene is Trial and current_scene != app and current_scene.run.number == 1 and not paused, "space begins again at once")
		current_scene.run.finish(true)
		await frames(2)
		current_scene.page.since = -1000
		await key(KEY_ESCAPE)
		await frames(4)
		check(not current_scene is Trial and Board.edge == Board.SIEGE and not paused, "Esc leads back to the title")
		check(Tally.of(kind).wins == 1 and Tally.told(kind).contains("2"), "the title tells it")
		current_scene.free()
	print("test_trial: %s" % ("ok" if bad == 0 else "%d failed" % bad))
	quit(mini(bad, 1))
