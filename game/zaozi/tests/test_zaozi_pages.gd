extends SceneTree
## The pages of 造字 with real mouse and key events: from the title through a whole run to the last page and back.
## godot --headless --path game -s res://zaozi/tests/test_zaozi_pages.gd

const Run := preload("res://zaozi/run.gd")
const Board := preload("res://zaozi/board.gd")
const Shop := preload("res://zaozi/shop.gd")
const Fight := preload("res://zaozi/fight.gd")
const Words := preload("res://zaozi/words.gd")
const Book := preload("res://zaozi/book.gd")
const Bot := preload("res://zaozi/tests/bot.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	_test.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	root.push_input(event, true)


func button(at: Vector2, down: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = which
	event.pressed = down
	root.push_input(event, true)


func click(at: Vector2) -> void:
	move(at)
	button(at, true)
	button(at, false)


func drag(from: Vector2, to: Vector2) -> void:
	move(from)
	button(from, true)
	move(to)
	button(to, false)


## A button of a page.
func press(page: Control, id: String) -> void:
	for door: Dictionary in page.doors():
		if door.id == id:
			click(door.box.get_center())
			return
	check(false, "There is no button " + id)


func offer(i: int) -> Vector2:
	return current_scene.shop.card_box(i).position + Vector2(12, 60)


func seat(i: int) -> Vector2:
	return current_scene.shop.seat_box(i).position + Vector2(10, 10)


func cell(i: int, corner := true) -> Vector2:
	var box := Shop.cell_box(current_scene.shop.corner, current_scene.shop.side, i)
	return box.position + Vector2(10, 10) if corner else box.get_center()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _test() -> void:
	seed(77)
	change_scene_to_file("res://core/main.tscn")
	await _wait(5)
	check(current_scene.menu.visible, "The title")
	while Time.get_ticks_msec() - current_scene.menu.shown_at <= 320: # It ignores clicks at first.
		await process_frame
	click(current_scene.menu.get_node("zaozi").get_global_rect().get_center())
	await _wait(5)
	var app := current_scene
	check(app.name == "Zaozi" and app.shop.visible and not app.duel.visible, "The button opens the shop")
	check(app.get("run") == null and app.get("menu") == null, "Names that audio/ears.gd would listen to")
	_shopping(app)
	await _playback(app)
	await _whole_run(app)
	check(app.finish.visible, "The last page")
	var before: Run = app.game
	key(KEY_SPACE)
	check(app.game != before and app.shop.visible and app.game.wins == 0 and app.game.number == 1, "Once more")
	# Leaving asks first.
	key(KEY_ESCAPE)
	check(app.ask.visible, "A question before the run is lost")
	key(KEY_SPACE)
	check(app.ask.visible and app.shop.visible, "The shop below hears nothing")
	key(KEY_ESCAPE)
	check(not app.ask.visible and app.shop.visible, "Stay")
	key(KEY_ESCAPE)
	press(app.ask, "go")
	await _wait(5)
	check(current_scene.name == "Main" and current_scene.menu.visible and not paused, "Back on the title")
	key(KEY_4)
	await _wait(5)
	check(current_scene.name == "Zaozi", "Also with the key")
	key(KEY_M)
	check(current_scene.sfx.muted, "Silence")
	key(KEY_ESCAPE)
	key(KEY_ENTER)
	await _wait(5)
	check(current_scene.name == "Main" and current_scene.sfx.muted and current_scene.menu.muted, "Silence also on the title")
	key(KEY_M)
	key(KEY_2)
	await _wait(5)
	check(current_scene.duration == current_scene.SIEGE and current_scene.mode == current_scene.Mode.RUNNING, "The other mode begins as before")
	print("Zaozi pages: %d checks, failures: %d" % [checks, failures])
	quit(1 if failures else 0)


func _shopping(app: Node) -> void:
	app.begin(11)
	var game: Run = app.game
	var shop: Shop = app.shop
	for i in 5:
		game.offers[i].piece = ["木", "口", "木", "人", "日"][i]
	drag(offer(0), cell(7))
	check(game.board.cells[7] == "木" and game.coins == 10 and shop.held == "", "Bought by dragging")
	move(offer(1))
	check(shop._hints.get(12, {}).get("word") == "杏" and shop._hints.get(2, {}).get("word") == "呆", "Hints already under the mouse")
	click(offer(1))
	check(shop.held == "口" and shop._hints.size() == 2, "Picked up with a click")
	move(cell(12))
	click(cell(12))
	check(shop.held == "" and game.board.cells[12] == "口" and shop._news == "杏" and Book.found.has("杏"), "Put down with the next: 杏")
	drag(cell(12), cell(2))
	check(game.board.units()[0].word == "呆" and shop._news == "呆", "The same two the other way round: 呆")
	button(offer(3), true, MOUSE_BUTTON_RIGHT)
	check(game.bench[0] == "人" and game.coins == 6, "The other button sends to the bench")
	button(cell(2), true, MOUSE_BUTTON_RIGHT)
	check(game.bench[1] == "口" and game.board.cells[2] == "", "Also from the board")
	drag(seat(1), app.shop.till.get_center())
	check(game.bench[1] == "" and game.coins == 7, "Sold")
	drag(offer(2), Vector2(1200, 560))
	check(game.offers[2].piece == "木" and game.coins == 7, "Dropped beside everything: nothing is bought")
	click(app.shop.card_box(2).end - Vector2(60, 10))
	check(game.offers[2].locked and shop.held == "", "Locked")
	press(shop, "roll")
	check(game.coins == 6 and game.offers[2].piece == "木", "New goods, the locked one stays")
	key(KEY_R)
	check(game.coins == 5, "Also with the key")
	game.coins = 1
	click(offer(2))
	check(shop.held == "" and shop._refusal != "" and game.offers[2].piece == "木", "Too dear")
	# In and out of a frame.
	game.bench[2] = "囗"
	drag(seat(2), cell(7))
	check(game.board.cells[7] == "囗木" and shop._news == "困", "The frame over the piece: 困")
	drag(cell(7, false), cell(9))
	check(game.board.cells[7] == "囗" and game.board.cells[9] == "木", "The middle takes the piece out")
	drag(cell(9), cell(7))
	drag(cell(7), cell(0))
	check(game.board.cells[0] == "囗木" and game.board.cells[7] == "", "The edge takes both")
	click(cell(0))
	key(KEY_ESCAPE)
	check(shop.held == "" and not app.ask.visible and game.board.cells[0] == "囗木", "Escape only puts it back")
	key(KEY_TAB)
	check(app.codex.visible, "The dictionary")
	for i in Words.WORDS.size():
		move(app.codex.card(i).get_center())
	key(KEY_R)
	check(game.coins == 1, "The shop below hears nothing")
	key(KEY_TAB)
	check(not app.codex.visible and app.shop.visible, "Closed again")


## A few boards that together hold every character, as close as they fit.
func _packed() -> Array:
	var open := Words.WORDS.keys()
	var boards := []
	while open and boards.size() < 20:
		var board := Board.new()
		for word: String in open.duplicate():
			if _fit(board, word):
				open.erase(word)
		boards.append(board)
	return boards


func _fit(board: Board, word: String) -> bool:
	var goal: Array = board.units().map(func(unit: Dictionary) -> String: return unit.word) + [word]
	goal.sort()
	var shapes: Array = [[[0, 0, Words.parts(word)]]] if Words.WORDS[word].has("frame") else Words.shapes(word)
	for cell in Board.CELLS:
		for shape: Array in shapes:
			var trial: Board = board.copy()
			var free := true
			for part: Array in shape:
				var x: int = cell % Board.WIDTH + part[0]
				var y: int = cell / Board.WIDTH + part[1]
				if x < 0 or x >= Board.WIDTH or y >= Board.HEIGHT or trial.cells[y * Board.WIDTH + x]:
					free = false
					break
				trial.cells[y * Board.WIDTH + x] = part[2]
			if free:
				var now: Array = trial.units().map(func(unit: Dictionary) -> String: return unit.word)
				now.sort()
				if now == goal:
					board.cells = trial.cells
					return true
	return false


## All characters fight, played back frame by frame.
func _playback(app: Node) -> void:
	var boards := _packed()
	var seen := {}
	var played := {}
	for i in boards.size():
		app.game.board.cells = boards[i].cells.duplicate()
		app.game.number = 12
		app.game.rival = Run.Rivals.meet(boards[(i + 1) % boards.size()].to_text())
		app.shop.open(app.game)
		press(app.shop, "fight")
		check(app.duel.visible and app.field.visible and not app.shop.visible, "The fight begins")
		press(app.duel, "fast")
		check(app.duel.speed == 2.0, "Twice as fast")
		if i == 0:
			await _wait(120)
			key(KEY_ESCAPE)
			var clock: float = app.field.clock
			await _wait(20)
			check(app.ask.visible and app.field.clock == clock and clock > 0.0, "The question stops the fight")
			key(KEY_ESCAPE)
		Engine.time_scale = 6.0
		var result: Dictionary = app.duel.result
		for event: Dictionary in result.events:
			seen[event.kind] = true
		for unit: Dictionary in result.sides[0].units:
			played[unit.word] = true
		# Without a picture the frames are much shorter than usual, so this goes by the clock.
		var latest := Time.get_ticks_msec() + 20000
		while not app.duel.over and Time.get_ticks_msec() < latest:
			await process_frame
		check(app.duel.over and app.field.clock >= result.ticks - 1, "It plays to the end")
		for s in 2:
			check(app.field.cores[s].hp == maxi(0, result.sides[s].hp), "The core shows what the fight says: %d, %d" % [app.field.cores[s].hp, result.sides[s].hp])
		check(app.duel.doors().is_empty(), "The last blow can be seen before the report")
		while app.duel.doors().is_empty() and Time.get_ticks_msec() < latest:
			await process_frame
		press(app.duel, "next")
		check(app.shop.visible and not app.field.visible, "On to the shop")
	Engine.time_scale = 1.0
	check(Words.WORDS.keys().all(func(word: String) -> bool: return played.has(word)), "All characters were on the field, only %s" % [played.keys()])
	for kind in ["act", "hit", "burn", "scorch", "heal", "shield", "dodge", "miss", "thorns", "stun", "root", "jail", "free", "rush", "soak", "wash"]:
		check(seen.has(kind), "The picture had to show " + kind)


func _whole_run(app: Node) -> void:
	app.begin(5)
	var frames := 0
	while not app.finish.visible and frames < 200:
		frames += 1
		Bot.new().shop(app.game)
		app.shop.open(app.game)
		key(KEY_SPACE)
		await _wait(2)
		key(KEY_SPACE) # Skip.
		check(app.duel.over, "Skipped")
		await _wait(2)
		check(not app.duel.doors().is_empty(), "The report")
		key(KEY_SPACE)
		await _wait(2)
	check(app.game.is_over() and app.game.wins + app.game.losses == app.game.number, "The run is over")
