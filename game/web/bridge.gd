extends Node
## The game in the browser. The page around it is game/web/page.html; both talk through its object `battle`.
## main.gd adds this node only in the browser, and everything here that depends on the page then asks `on`.

const Touch := preload("res://touch/touch.gd")
const ZAOZI := 99 # Stands for a round, see soon().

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
	_page.shown()


func _process(_delta: float) -> void:
	if _page == null:
		set_process(false)
	elif Engine.get_process_frames() % 30 == 0:
		if _page.info: # The line that the page shows when its address ends in ?info.
			_page.scale = get_viewport().scaling_3d_scale
		soon(coming())


## A phone has only prepared the shaders of the first round. In a break the page also takes those up to this
## round, a few at a time. See game/warm.
static func soon(round: int) -> void:
	if _page != null and Touch.on and round > _round:
		_round = round
		_page.soon(round)


## In the break the number of the next round, otherwise 0.
static func coming() -> int:
	var siege: Node = _main.siege
	return _main.run.held + 1 if siege and siege.step in [siege.Step.LEVEL, siege.Step.SHOP] else 0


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
