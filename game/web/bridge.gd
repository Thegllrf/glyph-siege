extends Node
## The game in the browser. The page around it is game/web/page.html; both talk through its object `battle`.
## main.gd adds this node only in the browser, and everything here that depends on the page then asks `on`.

const Touch := preload("res://touch/touch.gd")
const Last := preload("res://last/last.gd")
const Book := preload("res://strokes/book.gd")
const Found := preload("res://zaozi/book.gd")
const KEPT := "难度、纪录和墨都还在。"

static var on := OS.has_feature("web") # Tests switch it.
static var _page: JavaScriptObject # None on a page of another kind, such as Godot's own.
static var _pause: JavaScriptObject # Must live as long as the page may call it.
static var _main: Node
static var _round := 1


func _ready() -> void:
	_main = get_parent()
	if _page == null and OS.has_feature("web"):
		_page = JavaScriptBridge.get_interface("battle")
		if _page != null:
			_pause = JavaScriptBridge.create_callback(pause)
			_page.pause = _pause
			Touch.ask(_page)
	if Touch.on:
		_main.add_child(Touch.new())
	if _page == null:
		return
	# The page covers the game until the first picture is there.
	for i in 2:
		await RenderingServer.frame_post_draw
	_page.fresh = is_fresh()
	_page.shown()


func _process(_delta: float) -> void:
	if _page == null:
		set_process(false)
	elif Engine.get_process_frames() % 30 == 0:
		if _page.info: # The line that the page shows when its address ends in ?info.
			_page.scale = get_viewport().scaling_3d_scale
		# A phone has only prepared the shaders of 造字 and of the first round. In a break the page also takes
		# those of the next one, a few at a time. See game/warm.
		var next := coming()
		if Touch.on and next > _round:
			_round = next
			_page.soon(next)
		tell(fate())


## In the break the number of the next round, otherwise 0.
static func coming() -> int:
	var siege: Node = _main.siege
	return _main.run.held + 1 if siege and siege.step in [siege.Step.LEVEL, siege.Step.SHOP] else 0


## What the page says when the picture is lost and only a new start helps.
static func tell(words := KEPT) -> void:
	if _page != null:
		_page.fate = words


## What is left of the game that runs.
static func fate() -> String:
	if _main.mode in [_main.Mode.TITLE, _main.Mode.RESULT, _main.Mode.LEAVING]:
		return KEPT
	if _main.siege and Last.look():
		return "重新加载以后，可以从第 %d 回合前的铺子继续。" % (Last.look().held + 1)
	return ("第 1 回合还没有存档，" if _main.siege else "这一局没有保存，") + KEPT


## No record, no ink, no characters and no game that waits: nothing in this browser that the player could miss.
static func is_fresh() -> bool:
	for book: GDScript in [_main.Options, Book, Found]:
		book.load_once()
	var records: Array = _main.Options.best.values() + _main.Options.higher.values()
	return not (records.any(func(record: Array) -> bool: return record[0] > 0 or record[1] > 0) or Book.earned > 0 or Found.found
		or Last.look() or _main.Menu.Spelling.slot.look())


## Another scene than the main one that can pause: it has Mode.RUNNING and _action("pause") too.
static func listen(scene: Node) -> void:
	_main = scene


## The tab was hidden, the window lost the focus, or the player left the full screen.
static func pause(_arguments: Array = []) -> void:
	if is_instance_valid(_main) and _main.mode == _main.Mode.RUNNING:
		_main._action("pause")


## The whole page goes full screen, not only the picture of the game as the engine would do it.
static func fill(full: bool) -> void:
	if _page != null:
		_page.fill(full)


static func is_full() -> bool:
	return _page != null and _page.isFull()
