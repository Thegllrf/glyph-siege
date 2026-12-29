extends SceneTree
## Pictures of 造字 on a phone. Give an empty folder after --, and the word notch for a phone with one.

const Touch := preload("res://touch/touch.gd")
const Run := preload("res://zaozi/run.gd")
const Board := preload("res://zaozi/board.gd")
const Book := preload("res://zaozi/book.gd")
const Tally := preload("res://strokes/tally.gd")
const Options := preload("res://setup/options.gd")
var folder: String
var app: Node


func _initialize() -> void:
	var said := OS.get_cmdline_user_args()
	folder = said[0]
	Touch.on = true
	if "notch" in said:
		Touch.notch = Vector4(136, 0, 136, 48)
	Tally.Book.folder = "" # Nothing is saved.
	_review.call_deferred()


func _shot(label: String, frames := 3) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


func _finger(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)


func _drag(at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)


func _review() -> void:
	seed(5)
	Options.load_once()
	Options.speak() # TONGUE=de. Otherwise the title does it.
	app = load("res://zaozi/zaozi.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.begin(11)
	await _shot("1-first", 5)
	var run: Run = app.game
	run.number = 6
	run.wins = 4
	run.losses = 1
	run.coins = 23
	run.board.cells = Board.from_text("字1:木木1雨1/口火1田囗[人]/1火3/人木1木门").cells
	run.bench[0] = "月"
	run.bench[1] = "石"
	run.rival = Run.Rivals.meet(Run.Rivals.BOARDS[5][2])
	for i in 5:
		run.offers[i].piece = ["木", "火", "马", "車", "日"][i]
	run.offers[3].locked = true
	app.shop.open(run)
	await _shot("2-later")
	var goal: Vector2 = app.shop.cell_box(app.shop.corner, app.shop.side, 10).get_center()
	_finger(app.shop.card_box(0).position + Vector2(40, 60), true)
	await process_frame
	_drag(goal)
	await _shot("3-drag")
	_drag(app.shop.cell_box(app.shop.corner, app.shop.side, 14).get_center())
	await _shot("3-drag-empty")
	_drag(goal)
	_finger(goal, false)
	await _shot("4-joined", 60)
	app.shop._refuse("钱不够，这件要 8 文")
	await _shot("4-refused")
	app.codex.open()
	await _shot("5-book")
	_finger(app.codex.box_of(14).get_center(), true)
	_finger(app.codex.box_of(14).get_center(), false)
	await _shot("5-book-one", 5)
	app.codex.press("close")
	app.ask.show()
	await _shot("6-ask")
	app.ask.hide()
	app.shop.press("fight")
	await _shot("7-fight", 200)
	await _shot("7-fight-late", 240)
	app.duel.press("skip")
	await _shot("8-report", 5)
	run.wins = 10
	app.duel.press("next")
	await _shot("9-end")
	quit()
