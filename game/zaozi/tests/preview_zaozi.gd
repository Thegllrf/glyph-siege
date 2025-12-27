extends SceneTree
## Pictures of every page, made with real mouse events. Give an empty folder after --.
## xvfb-run godot --rendering-method gl_compatibility --fixed-fps 60 --path game -s res://zaozi/tests/preview_zaozi.gd -- <folder>

const Run := preload("res://zaozi/run.gd")
const Board := preload("res://zaozi/board.gd")
const Shop := preload("res://zaozi/shop.gd")
const Book := preload("res://zaozi/book.gd")
var folder: String
var app: Node


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_review.call_deferred()


func _wait(frames: int) -> void:
	# Frames that nobody looks at take long without a graphics card. This needs --fixed-fps.
	RenderingServer.render_loop_enabled = false
	for i in frames:
		await process_frame
	RenderingServer.render_loop_enabled = true


func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	print(label, " ", root.get_texture().get_image().save_png(folder.path_join(label + ".png")))


func _mouse(at: Vector2, press := 0) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move, true)
	if press:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = press > 0
		root.push_input(event, true)


func _review() -> void:
	seed(5)
	var title: Node = load("res://core/main.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await _wait(90)
	_mouse(Vector2(400, 724))
	await _wait(2)
	await _shot("0-title")
	title.free()
	app = load("res://zaozi/zaozi.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.begin(11)
	await _wait(3)
	await _shot("1-shop-first")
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
	for word in "杏焚雷休囚炎林":
		Book.note(word)
	app.shop.open(run)
	_mouse(Vector2(900, 560))
	await _wait(2)
	await _shot("2-shop-later")
	# A piece in the hand: 木 below 口 will be 呆.
	var goal := Shop.cell_box(app.shop.corner, app.shop.side, 10).get_center()
	_mouse(app.shop.card_box(1).position + Vector2(20, 60), 1)
	_mouse(goal + Vector2(130, 130))
	await _wait(2)
	await _shot("3-hint-fire")
	_mouse(Vector2(1000, 800), -1)
	_mouse(app.shop.card_box(0).position + Vector2(20, 60), 1)
	_mouse(goal + Vector2(40, 40))
	await _wait(2)
	await _shot("3-hint")
	_mouse(goal, -1)
	_mouse(Vector2(1000, 560))
	await _wait(5)
	await _shot("4-fusion-a")
	await _wait(12)
	await _shot("4-fusion-b")
	await _wait(60)
	await _shot("4-fusion-c")
	app.shop.press("book")
	_mouse(app.codex.card(10).get_center())
	await _wait(2)
	await _shot("5-dictionary")
	app.codex.press("close")
	app.shop.press("fight")
	await _wait(30)
	await _shot("6-fight-a")
	await _wait(200)
	await _shot("6-fight-b")
	await _wait(300)
	await _shot("6-fight-c")
	app.duel.press("skip")
	await _wait(5)
	await _shot("7-report")
	run.number = 12
	run.wins = 10
	app.duel.press("next")
	await _wait(3)
	await _shot("8-end")
	quit()
