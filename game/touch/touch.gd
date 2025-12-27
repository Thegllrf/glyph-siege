extends Node
## The phone: a picture as wide as the screen, controls for the thumbs and a larger HUD.
## web/bridge.gd adds this node when the page says that the machine is a phone. No other file has to know.

const FRAME := Vector2(1600, 900)
const AWAY := 20000.0
const Relief := preload("res://core/drive/relief.gd")
const Pad := preload("res://touch/pad.gd")
const Page := preload("res://touch/page.gd")
const Settings := preload("res://touch/settings.gd")
const Credits := preload("res://credits/page.gd")
const Copybook := preload("res://touch/copybook.gd")
## The last one lies on top.
const PAGES := [preload("res://touch/shop.gd"), preload("res://touch/levels.gd"), preload("res://touch/report.gd"), preload("res://touch/title.gd"), Settings, Copybook]
const REPLACED := [preload("res://core/menu.gd"), preload("res://prep/panel.gd"), preload("res://bazaar/panel.gd"),
	preload("res://setup/result.gd"), preload("res://core/rare_panel.gd"), preload("res://strokes/slip.gd")]

static var on := false # Tests switch it.
static var notch := Vector4.ZERO # Tests put one here.
static var _page: JavaScriptObject
var sides := preload("res://touch/sides.gd").new()
var pad: Control
var pages: Array[Control] = []
var _app: Node
var _credits: Control
var _below := CanvasLayer.new() # Below every page of the game, and above.
var _above := CanvasLayer.new()


## Asks the page around the game. See game/web/page.html.
static func ask(page: JavaScriptObject) -> void:
	_page = page
	on = page != null and bool(page.touch)
	if on: # The page says 1, or 2 where the memory was not enough before.
		Relief.best = 1 + int(page.lean)
		Relief.step = Relief.best


## What notch and home bar take, in the units of the picture: left, top, right, bottom.
static func edges() -> Vector4:
	if _page == null:
		return notch
	var part: PackedFloat64Array = str(_page.edges).split_floats(" ")
	return Vector4(part[0], part[1], part[2], part[3]) * FRAME.y if part.size() == 4 else Vector4.ZERO


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_app = get_parent()
	var window := get_window()
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS # Text in the sharpness of the screen.
	Relief.apply(get_viewport())
	get_tree().node_added.connect(_added)
	_below.layer = 19
	add_child(_below)
	_below.add_child(sides)
	_above.layer = 21
	add_child(_above)
	for page: Script in PAGES:
		pages.append(page.new(_app))
		_above.add_child(pages[-1])
	# The names of the makers keep their own page. It comes along, because the settings are out of sight.
	_credits = _app.menu.setup.find_children("*", "Control", true, false).filter(func(node: Control) -> bool: return node.get_script() == Credits)[0]
	_credits.reparent(_above, false)
	pages[PAGES.find(Settings)].credits = _credits
	for control: Control in _app.find_children("*", "Control", true, false):
		_fit(control)
	_process(0.0)


## 造字 is a scene of its own and has the frame of the computer.
func _exit_tree() -> void:
	var window := get_window()
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT


func _added(node: Node) -> void:
	if node is Control:
		_fit.call_deferred(node)


## The pages for the computer are drawn on 1600 x 900 and would be stretched. They stay in the middle in their own
## shape, and those with a page for the phone are pushed out of the picture: they still have to do the work.
func _fit(control: Control) -> void:
	if not is_instance_valid(control) or control is Pad or control is Page or control == sides or not control.is_inside_tree() or control.get_parent() is Control:
		return
	if control.anchor_right != 1.0 or control.anchor_bottom != 1.0 or control.anchor_left != 0.0:
		return
	var aside := AWAY if control.get_script() in REPLACED else 0.0
	control.set_anchors_preset(Control.PRESET_CENTER)
	control.offset_left = -FRAME.x * 0.5 + aside
	control.offset_right = FRAME.x * 0.5 + aside
	control.offset_top = -FRAME.y * 0.5
	control.offset_bottom = FRAME.y * 0.5


func _process(_delta: float) -> void:
	sides.visible = _credits.visible
	if pad == null and _app.run:
		pad = Pad.new(_app)
		_app.overlay.add_child(pad)
		_app.overlay.move_child(pad, 0)
