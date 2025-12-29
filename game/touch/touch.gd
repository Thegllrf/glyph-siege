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
const Names := preload("res://touch/names.gd")
## The last one lies on top.
const PAGES := [preload("res://touch/shop.gd"), preload("res://touch/levels.gd"), preload("res://touch/report.gd"), preload("res://touch/title.gd"), Settings, Copybook, Names]
const REPLACED := [preload("res://core/menu.gd"), preload("res://prep/panel.gd"), preload("res://bazaar/panel.gd"),
	preload("res://setup/result.gd"), preload("res://core/rare_panel.gd"), preload("res://strokes/slip.gd"), Credits]

static var on := false # Tests switch it.
static var notch := Vector4.ZERO # Tests put one here.
static var nook := 0.0 # And here what `corner` says.
static var _page: JavaScriptObject
var pad: Control
var pages: Array[Control] = []
var _app: Node
var _credits: Control
var _above := CanvasLayer.new() # Above every page of the game.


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


## Where the page's way back to the hall ends, in the units of the picture. It takes the corner above on the left.
## `high` is the height of the picture: more than 900 on an iPad.
static func corner(high: float) -> float:
	return nook if _page == null else float(_page.corner) * high


## The picture is as wide as the phone, and text has the sharpness of the screen.
static func widen(window: Window) -> void:
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS


## Every size of a letter that was ever drawn keeps its picture. After a whole game that is more than the fight itself.
## Only when a scene begins: what is on the screen already would lose its text.
static func forget_letters() -> void:
	for font: FontFile in [preload("res://fonts/sans.ttf"), preload("res://fonts/serif.otf")]:
		for i in font.get_cache_count():
			font.clear_size_cache(i)


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Page.point()
	forget_letters()
	_app = get_parent()
	widen(get_window())
	Relief.apply(get_viewport())
	get_tree().node_added.connect(_added)
	_above.layer = 21
	add_child(_above)
	for page: Script in PAGES:
		pages.append(page.new(_app))
		_above.add_child(pages[-1])
	_credits = _app.menu.setup.find_children("*", "Control", true, false).filter(func(node: Control) -> bool: return node.get_script() == Credits)[0]
	_credits.reparent(_above, false)
	pages[PAGES.find(Settings)].credits = _credits
	pages[PAGES.find(Names)].take(_credits)
	for control: Control in _app.find_children("*", "Control", true, false):
		_mark(control)
		_fit(control)
	_process(0.0)


func _added(node: Node) -> void:
	if node is Control:
		_mark(node)
		_fit.call_deferred(node)


## The large pages for the computer then do not draw at all.
func _mark(control: Control) -> void:
	if control.get_script() in REPLACED or control is Copybook.Lesson:
		control.set_meta(&"away", true)


## The pages for the computer are drawn on 1600 x 900 and would be stretched. They stay in the middle in their own
## shape, and those with a page for the phone are pushed out of the picture: they still have to do the work.
func _fit(control: Control) -> void:
	if not is_instance_valid(control) or control is Pad or control is Page or not control.is_inside_tree() or control.get_parent() is Control:
		return
	if control.anchor_right != 1.0 or control.anchor_bottom != 1.0 or control.anchor_left != 0.0:
		return
	var aside := AWAY if control.get_script() in REPLACED else 0.0
	control.set_anchors_preset(Control.PRESET_CENTER)
	control.offset_left = -FRAME.x * 0.5 + aside
	control.offset_right = FRAME.x * 0.5 + aside
	control.offset_top = -FRAME.y * 0.5
	control.offset_bottom = FRAME.y * 0.5


## After the language has changed.
func _retell() -> void:
	Page.point()


func _process(_delta: float) -> void:
	Page.point()
	if pad == null and _app.run:
		pad = Pad.new(_app)
		_app.overlay.add_child(pad)
		_app.overlay.move_child(pad, 0)
