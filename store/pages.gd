extends SceneTree
## 1920 x 1080 pictures of 造字 and 永字八法 for the store page. From the root of the repository:
##   $GODOT --path game --resolution 1920x1080 --fixed-fps 60 -s "$PWD/store/pages.gd" -- <folder> [zaozi|strokes] [seed=N] [round=N]
## 造字: the bot of zaozi/tests/bot.gd has bought and placed every piece with the money of its own run, from the first round.
## Only the fights before the picture are not shown. 永字八法: the levels are set here, half of all forty, and the ink that
## is left over is set as well. Nothing is saved.

const Bot := preload("res://zaozi/tests/bot.gd")
const Strokes := preload("res://strokes/book.gd")
const HALF := [3, 1, 4, 1, 2, 5, 1, 3]
const MOMENTS := [5.0, 9.0, 13.0, 18.0] # Seconds into the fight.

var opt := {"seed": "63", "round": "9"} # A run in which the paper is full by then: 20 pieces, 13 characters.
var folder := ""
var which := ""


func _initialize() -> void:
	for word in OS.get_cmdline_user_args():
		if "=" in word:
			opt[word.get_slice("=", 0)] = word.get_slice("=", 1)
		elif folder == "":
			folder = word
		else:
			which = word
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	_run.call_deferred()


func _run() -> void:
	if which in ["", "strokes"]:
		await _strokes()
	if which in ["", "zaozi"]:
		await _zaozi()
	print("PASS")
	quit()


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await process_frame


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.save_png(folder.path_join(label + ".png"))
	print(label, " ", picture.get_size())


func _open(path: String) -> Node:
	var app: Node = load(path).instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	return app


func _zaozi() -> void:
	var app := _open("res://zaozi/zaozi.tscn")
	app.begin(int(opt.seed))
	while app.game.number < int(opt.round):
		Bot.new().shop(app.game)
		app.game.fight()
		if app.game.is_over():
			printerr("FAIL the run was over in round %d" % app.game.number)
			quit(1)
			return
		app.game.next()
	app.shop.open(app.game)
	await _wait(1.0)
	await _shot("zaozi_offers")
	Bot.new().shop(app.game)
	app.shop.open(app.game)
	await _wait(1.0)
	await _shot("zaozi_shop")
	app.shop.press("fight")
	var clock := 0.0
	for moment: float in MOMENTS:
		await _wait(moment - clock)
		clock = moment
		await _shot("zaozi_fight_%d" % roundi(moment))
	app.queue_free()
	await process_frame


func _strokes() -> void:
	Strokes.load_once()
	for i in HALF.size():
		Strokes.levels[Strokes.Strokes.ids()[i]] = HALF[i]
	Strokes.earned = Strokes.spent() + 64
	var app := _open("res://core/main.tscn")
	await _wait(1.5)
	await _shot("strokes_title")
	app.menu.strokes.page.open()
	await _wait(1.0)
	await _shot("strokes_page")
	app.menu.strokes.page.press("捺")
	app.menu.strokes.page.press("learn")
	await _wait(0.6)
	await _shot("strokes_writing")
	await _wait(1.5)
	await _shot("strokes_written")
	app.queue_free()
	await process_frame
