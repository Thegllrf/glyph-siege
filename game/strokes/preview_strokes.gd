extends SceneTree
## Pictures of the page, the title and the report with strokes. Nothing is saved.
## godot --path game --position 30,40 --resolution 1280x720 --fixed-fps 60 -s res://strokes/preview_strokes.gd -- <folder> [part of a name]
const Book := preload("res://strokes/book.gd")
const Options := preload("res://setup/options.gd")

var folder := ""
var only := ""


func _initialize() -> void:
	_run.call_deferred()


func _shot(label: String, wait := 0.3) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var window := DisplayServer.window_get_size()
	if picture.get_size() != window:
		picture.resize(window.x, window.y, Image.INTERPOLATE_BILINEAR)
	picture.save_png(folder.path_join("%s-%d.png" % [label, window.y]))
	print(label)


func _state(levels: Array, ink: int, plain := false) -> void:
	Book.load_once()
	for i in levels.size():
		Book.levels[Book.Strokes.ids()[i]] = levels[i]
	Book.earned = Book.spent() + ink
	Book.plain = plain


func _run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 1:
		only = OS.get_cmdline_user_args()[1]
	Options.load_once()
	Options.best = {"車": [10, 2], "馬": [7, 0], "炮": [0, 0], "象": [0, 0]}
	if only in "page":
		await _pages()
	quit()


func _pages() -> void:
	var page: Control = load("res://strokes/page.gd").new()
	root.add_child(page)
	_state([0, 0, 0, 0, 0, 0, 0, 0], 37)
	page.open()
	await _shot("page-1-new")
	_state([1, 1, 2, 0, 1, 2, 0, 1], 26)
	page.open()
	page.press("钩")
	await _shot("page-2-some")
	_state([3, 1, 4, 1, 2, 5, 1, 3], 154)
	page.open()
	page.press("捺")
	page.press("learn")
	await _shot("page-3-writing", 0.25)
	page._under = "短撇"
	await _shot("page-4-half", 1.0)
	_state([5, 5, 5, 5, 5, 5, 5, 5], 61)
	page.open()
	await _shot("page-5-full")
	_state([2, 1, 1, 1, 1, 2, 1, 1], 8, true)
	page.open()
	page.press("all")
	await _shot("page-6-plain")
	page.queue_free()
