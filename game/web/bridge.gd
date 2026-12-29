extends Node
## The game in the browser. The page around it is game/web/page.html; both talk through its object `battle`.
## main.gd adds this node only in the browser, and everything here that depends on the page then asks `on`.

const Touch := preload("res://touch/touch.gd")
const Last := preload("res://last/last.gd")
const Book := preload("res://strokes/book.gd")
const Found := preload("res://zaozi/book.gd")
const Copybook := preload("res://touch/copybook.gd")
const KEPT := "难度、纪录和墨都还在。"

static var on := OS.has_feature("web") # Tests switch it.
static var _page: JavaScriptObject # None on a page of another kind, such as Godot's own.
static var _pause: JavaScriptObject # Must live as long as the page may call it.
static var _main: Node
static var _round := 1
## The world board is all in the page. It shows its button only in two places, "title" and "report",
## and the way back to the hall of games on "title" and in the "pause".
static var place := ""
static var result := {} # The finished game that the player may put on it.
static var counts := false # The games of a script count too: only for the probe and the tests.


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
	if _main.mode != _main.Mode.RESULT:
		result = {}
	stand(where())
	if _page != null and Engine.get_process_frames() % 30 == 0:
		if _page.info: # The line that the page shows when its address ends in ?info.
			_page.scale = get_viewport().scaling_3d_scale
		# A phone has only prepared the shaders of 造字 and of the first round. In a break the page also takes
		# those of the next one, a few at a time. See game/warm.
		var next := coming()
		if Touch.on and next > _round:
			_round = next
			_page.soon(next)
		tell(fate())


func _exit_tree() -> void:
	leave()


## A game is over and its report comes. mode: "siege", "write" or "train". stage: rounds held, or the stage reached.
## Only for what a person played: tests, bots and tours run as the main loop (`-s`).
static func ended(mode: String, mech: String, tier: int, won: bool, stage: int, kills: int, seconds: float) -> void:
	if on and (counts or not Engine.get_main_loop().get_script()):
		result = {"mode": mode, "version": str(ProjectSettings.get_setting("application/config/version")), "mech": mech,
			"tier": tier, "won": won, "stage": stage, "kills": kills, "seconds": floori(seconds)}


## Tells the page where the player is: "title", "pause", "report", or "" where nothing of it may be in the way.
static func stand(now: String) -> void:
	if now != place:
		place = now
		if _page != null:
			_page.stand(place, JSON.stringify(result) if place == "report" else "")


## The report is gone, and the game with it.
static func leave() -> void:
	result = {}
	stand("")


## The same for the main scene. The short games say it themselves.
static func where() -> String:
	var busy: bool = _main.packs and _main.packs.holding()
	if _main.mode == _main.Mode.TITLE:
		var menu: Control = _main.menu
		return "" if busy or menu.setup.visible or menu.strokes.page.visible or _main.has_node("Ask") or _main.has_node("Tongues") else "title"
	if _main.mode == _main.Mode.PAUSED:
		return "" if _main.menu.setup.visible else "pause"
	if _main.mode != _main.Mode.RESULT or busy or result.is_empty() or _main.run.get_node("HUD").modulate.a < 1.0:
		return ""
	var slip := Copybook.slip(_main.get_tree())
	return "" if slip and slip.page.visible else "report"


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


## Out of the game, to the page with all games of the owner.
static func hall() -> void:
	if _page != null:
		_page.hall()


## The language that the page speaks, "" is none. `speak` tells it another one.
static func tongue() -> String:
	return str(_page.tongue) if _page != null and _page.tongue else "zh"


static func speak(code: String) -> void:
	if _page != null:
		_page.speak(code)


## The whole page goes full screen, not only the picture of the game as the engine would do it.
static func fill(full: bool) -> void:
	if _page != null:
		_page.fill(full)


static func is_full() -> bool:
	return _page != null and _page.isFull()
