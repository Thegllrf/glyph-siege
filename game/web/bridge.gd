extends Node
## The game in the browser: the page (game/web/page.html) tells when to pause, and is told when the
## first picture is there. main.gd adds this node only in the browser.

static var on := OS.has_feature("web") # Tests switch it.
static var _pause: JavaScriptObject # Must live as long as the page may call it.
static var _main: Node


func _ready() -> void:
	_main = get_parent()
	var page := JavaScriptBridge.get_interface("battle")
	if page == null: # A page of another kind, as Godot exports it.
		return
	if _pause == null:
		_pause = JavaScriptBridge.create_callback(pause)
		page.pause = _pause
	for i in 2:
		await RenderingServer.frame_post_draw
	if page.shown != null:
		page.shown()


## The tab was hidden, the window lost the focus, or the player left the full screen.
static func pause(_arguments: Array = []) -> void:
	if is_instance_valid(_main) and _main.mode == _main.Mode.RUNNING:
		_main._action("pause")


## In place of 退出, which a page cannot do.
static func switch_full() -> void:
	const Options := preload("res://setup/options.gd")
	Options.values.full = int(not Options.is_full())
	Options.apply_window()
	Options.save()
