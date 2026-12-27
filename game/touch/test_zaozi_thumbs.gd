extends SceneTree
## 造字 on a phone, tried with a finger: godot --headless --fixed-fps 60 --path game -s res://touch/test_zaozi_thumbs.gd

const Touch := preload("res://touch/touch.gd")
const Run := preload("res://zaozi/run.gd")
const Board := preload("res://zaozi/board.gd")
const Tally := preload("res://strokes/tally.gd")
const KEY := 100.0
var failures := 0
var app: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", what)


func _run() -> void:
	Touch.on = true
	Tally.Book.folder = "" # Nothing is saved.
	root.size = Vector2i(1688, 780)
	change_scene_to_file("res://zaozi/zaozi.tscn")
	await _wait(5)
	app = current_scene
	app.begin(11)
	await _wait(3)
	_check(app.shop.visible and absf(app.shop.size.x - 1947.7) < 1.0, "the shop is as wide as the phone")
	await _roomy(app.shop, "shop")
	await _trade()
	await _fight()
	app.queue_free()
	await _wait(3)
	print("PASS" if failures == 0 else "FAILED")
	quit(int(failures > 0))


## The buttons and whatever else can be touched: large, apart, clear of notch and home bar.
func _roomy(page: Control, what: String) -> void:
	for wide: Array in [[1688, 780], [1334, 750], [1830, 824]]:
		root.size = Vector2i(wide[0], wide[1])
		for edge: Vector4 in [Vector4.ZERO, Vector4(136, 0, 136, 48)]:
			Touch.notch = edge
			page.queue_redraw()
			await _wait(3)
			var name := "%s on %d%s" % [what, wide[0], " with a notch" if edge else ""]
			var boxes := {}
			for door: Dictionary in page.doors():
				boxes[door.id] = door.box
			if page == app.shop:
				boxes.till = page.till
				boxes.board = Rect2(page.corner, Vector2(Board.WIDTH, Board.HEIGHT) * page.side)
				for i in Run.OFFERS:
					boxes["goods%d" % i] = Rect2(page.card_box(i).position, page.card.size - Vector2(0, page.lock))
					boxes["lock%d" % i] = Rect2(page.card_box(i).position + Vector2(0, page.card.size.y - page.lock), Vector2(page.card.size.x, page.lock))
				for i in Run.SEATS:
					boxes["seat%d" % i] = page.seat_box(i)
				_check(page.info.size.y >= 130 and page.info.end.y < page.foe.position.y, name + ": room for the explanation")
			var safe := Rect2(edge.x, 0, page.size.x - edge.x - edge.z, page.size.y - edge.w)
			var keys := boxes.keys()
			for i in keys.size():
				var box: Rect2 = boxes[keys[i]]
				_check(safe.encloses(box) and minf(box.size.x, box.size.y) >= KEY, "%s: %s %s" % [name, keys[i], box])
				for j in i:
					_check(not box.intersects(boxes[keys[j]]), "%s: %s and %s" % [name, keys[i], keys[j]])
	Touch.notch = Vector4.ZERO
	root.size = Vector2i(1688, 780)
	page.queue_redraw()
	await _wait(3)


func _trade() -> void:
	var run: Run = app.game
	run.coins = 30
	run.board.cells = Board.from_text("字1:5/口4/5/5").cells
	run.offers[0] = {"piece": "木", "locked": false}
	run.offers[1] = {"piece": "火", "locked": false}
	app.shop.open(run)
	await _wait(2)
	var shop: Control = app.shop
	# Dragged below 口 it becomes 呆.
	var goal: Vector2 = shop.cell_box(shop.corner, shop.side, 10).get_center()
	_finger(shop.card_box(0).position + Vector2(50, 60), true)
	await _wait(2)
	_drag(goal)
	await _wait(2)
	_check(shop.held == "木" and shop._hints.has(10), "the piece is in the hand and the cell shows what it makes")
	_check(shop.target() == shop.cell_box(shop.corner, shop.side, 10), "the cell below the finger is marked")
	_finger(goal, false)
	await _wait(2)
	_check(run.board.cells[10] == "木" and shop._units[0].word == "呆", "dragged and joined")
	# Touched once, then touched where it goes. A thumb is never quite still.
	var from: Vector2 = shop.card_box(1).position + Vector2(50, 60)
	_finger(from, true)
	_drag(from + Vector2(14, 9))
	_finger(from + Vector2(14, 9), false)
	await _wait(2)
	_check(shop.held == "火", "one touch picks it up")
	await _tap(shop.seat_box(2).get_center())
	_check(shop.held == "" and run.bench[2] == "火", "the next one puts it down")
	var money := run.coins
	_finger(shop.seat_box(2).get_center(), true)
	await _wait(2)
	_drag(shop.till.get_center())
	_finger(shop.till.get_center(), false)
	await _wait(2)
	_check(run.bench[2] == "" and run.coins == money + 1, "sold")
	await _tap(shop.card_box(2).end - Vector2(60, 40))
	_check(run.offers[2].locked, "kept for the next round")
	await _press(shop, "roll")
	_check(run.rolls == 1 and run.offers[0].piece != "", "new goods")
	await _press(shop, "book")
	_check(app.codex.visible, "the dictionary")
	await _roomy(app.codex, "dictionary")
	var last: Rect2 = app.codex.box_of(30)
	_check(last.end.y < app.codex.size.y - 150, "all characters fit")
	await _tap(last.get_center())
	_check(app.codex._shown == "淼", "a touched character explains itself")
	await _press(app.codex, "close")
	await _press(shop, "leave")
	_check(app.ask.visible, "a question before the run is lost")
	await _roomy(app.ask, "question")
	await _press(app.ask, "stay")
	_check(not app.ask.visible and shop.visible, "stay")


func _fight() -> void:
	await _press(app.shop, "fight")
	_check(app.duel.visible and app.field.visible, "the fight")
	await _roomy(app.duel, "fight")
	await _press(app.duel, "fast")
	_check(app.duel.speed == 2.0, "twice as fast")
	await _wait(60)
	for s in 2: # The numbers fly over the cores and not somewhere else.
		var at: Vector2 = app.field.on_screen(app.field.cores[s].position)
		_check(Rect2(0, 100, app.duel.size.x, 700).has_point(at) and (at.x < app.duel.size.x * 0.5) == (s == 0), "core %d is at %s" % [s, at])
	await _press(app.duel, "skip")
	await _wait(5)
	_check(app.duel.over, "skipped")
	await _roomy(app.duel, "report")
	app.game.wins = 10
	await _press(app.duel, "next")
	_check(app.finish.visible, "the end")
	await _roomy(app.finish, "end")
	await _press(app.finish, "again")
	_check(app.shop.visible and app.game.wins == 0, "once more")


func _press(page: Control, id: String) -> void:
	for door: Dictionary in page.doors():
		if door.id == id:
			await _tap(door.box.get_center())
			return
	_check(false, "there is no button " + id)


func _tap(at: Vector2) -> void:
	_finger(at, true)
	_finger(at, false)
	await _wait(3)


func _finger(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)


func _drag(at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
