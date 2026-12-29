extends CanvasLayer
## Every language by its own name, to choose one. The same page for computer and phone, above everything else.
## Picker.open(self) from any page. When the language has changed, every node that has a function `_retell()` gets it
## called, for texts that it keeps, and everything is drawn anew.

const Say := preload("res://tongue/say.gd")
const Options := preload("res://setup/options.gd")
const Touch := preload("res://touch/touch.gd")
const NODE := "Tongues"
const BRASS := Color("e0b977")
const TEXT := Color("f2eee0")
const INK := Color("101818")
const PLATE := Color("121d1e")
const BOX := Rect2(-640, -390, 1280, 780) # Everything from the middle of the picture.
const COLUMNS := 3
const CELL := Vector2(392, 104)
const GAP := 14.0
const FIRST := Vector2(-602, -250)
const SHUT := Rect2(-140, 300, 280, 66)
const GUARD := 0.3 # Seconds in which the click or key that opened it does nothing more.

var _sheet := Control.new()
var _age := 0.0
var _under := -1 # -1 nothing, LIST.size() the button below.
var _place := 0
var _fonts := {} # Kept while the page is open: a font that nobody holds loses its pictures before they are shown.


static func open(from: Node) -> void:
	var scene := from.get_tree().current_scene
	if scene and not scene.has_node(NODE):
		scene.add_child(new())


func _ready() -> void:
	layer = 26
	name = NODE
	process_mode = PROCESS_MODE_ALWAYS
	_place = Say.number(Say.code)
	for code: String in Say.FONTS:
		_fonts[code] = load(Say.FONTS[code])
	# Far beyond every edge, so that nothing beside it can be pressed, and touch/touch.gd leaves it as it is.
	_sheet.anchor_left = -1.0
	_sheet.anchor_top = -1.0
	_sheet.anchor_right = 2.0
	_sheet.anchor_bottom = 2.0
	_sheet.gui_input.connect(_point)
	_sheet.draw.connect(_paint)
	add_child(_sheet)


func _process(delta: float) -> void:
	_age += delta


## Of a language, or of the button below, from the middle of the picture.
static func cell(i: int) -> Rect2:
	if i == Say.LIST.size():
		return SHUT
	return Rect2(FIRST + Vector2(i % COLUMNS, i / COLUMNS) * (CELL + Vector2(GAP, 6)), CELL)


func choose(i: int) -> void:
	if _age < GUARD or is_queued_for_deletion():
		return
	if i < Say.LIST.size():
		Options.choose_tongue(i)
		get_tree().root.propagate_call("_retell")
		get_tree().root.propagate_call("queue_redraw")
	queue_free()


func _point(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var at: Vector2 = event.position - _sheet.size * 0.5
	_under = -1
	for i in Say.LIST.size() + 1:
		if cell(i).has_point(at):
			_under = i
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _under >= 0:
			choose(_under)
		elif not BOX.has_point(at):
			choose(Say.LIST.size())
	_sheet.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _under >= 0 else Control.CURSOR_ARROW
	_sheet.queue_redraw()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed:
		return
	var side := int(event.keycode in [KEY_RIGHT, KEY_D]) - int(event.keycode in [KEY_LEFT, KEY_A])
	var down := int(event.keycode in [KEY_DOWN, KEY_S]) - int(event.keycode in [KEY_UP, KEY_W])
	_place = posmod(_place + side + down * COLUMNS, Say.LIST.size())
	_sheet.queue_redraw()
	if event.echo:
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		choose(_place)
	elif event.keycode in [KEY_ESCAPE, KEY_L]:
		choose(Say.LIST.size())


func _paint() -> void:
	var middle := _sheet.size * 0.5
	var box := Rect2(middle + BOX.position, BOX.size)
	var line := 3.0 if Touch.on else 1.5
	_sheet.draw_rect(Rect2(Vector2.ZERO, _sheet.size), Color("070e10c8"))
	_sheet.draw_rect(box, Color("0d1718"))
	_sheet.draw_rect(box, BRASS, false, line)
	_sheet.draw_rect(box.grow(-8), Color(BRASS, 0.25), false, line * 0.7)
	_sheet.draw_string(_sheet.get_theme_font("bold", "Menu"), middle + Vector2(FIRST.x, -300), "语言  Language", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, TEXT)
	for i in Say.LIST.size() + 1:
		var plate := cell(i)
		plate.position += middle
		var chosen: bool = i < Say.LIST.size() and Say.LIST[i][0] == Say.code
		var hot := i == _under or i == _place and not Touch.on
		_sheet.draw_rect(plate, BRASS if chosen else Color("2d3938") if hot else PLATE)
		_sheet.draw_rect(plate, BRASS if chosen or hot else Color("756648"), false, line)
		var words: String = Say.LIST[i][1] if i < Say.LIST.size() else "✕"
		_sheet.draw_string(_font(i), plate.position + Vector2(0, plate.size.y * 0.5 + 12), words, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 36, INK if chosen else TEXT)


## Its own name in its own characters, whatever language is chosen now.
func _font(i: int) -> Font:
	var code: String = Say.LIST[i][0] if i < Say.LIST.size() else ""
	return _fonts.get(code, _sheet.get_theme_default_font())
