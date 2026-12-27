extends Control
## The way to the page 永字八法 on the title: a small sheet with 永 as far as it is practised, and the ink.

const Book := preload("res://strokes/book.gd")
const Ink := preload("res://strokes/ink.gd")
const BOX := Rect2(703, 616, 274, 131)
const BRASS := Color("e0b977")
const TEXT := Color("f2eee0")
const DIM := Color("b0b9b0")
const HAIR := Color("756648")
const CINNABAR := Color("a73a25")

var page := preload("res://strokes/page.gd").new() # The menu puts it above everything else.
var _button := Button.new()


func _init() -> void:
	position = BOX.position
	size = BOX.size
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	Book.load_once()
	_button.name = "strokes"
	_button.focus_mode = FOCUS_NONE
	_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed"]:
		_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_button.size = size
	_button.pressed.connect(page.open)
	_button.mouse_entered.connect(queue_redraw)
	_button.mouse_exited.connect(queue_redraw)
	add_child(_button)
	page.closed.connect(queue_redraw)


func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_pressed() and not event.is_echo() and event.keycode in [KEY_5, KEY_KP_5]:
		get_viewport().set_input_as_handled()
		page.open()


func _draw() -> void:
	var hot := _button.is_hovered()
	var able := Book.can_any()
	var box := Rect2(Vector2.ZERO, size)
	var shape := PackedVector2Array([Vector2.ZERO, Vector2(box.end.x, 0), box.end - Vector2(0, 18), box.end - Vector2(18, 0), Vector2(0, box.end.y)])
	draw_colored_polygon(shape, Color("2d3938") if hot else Color("121d1eeb"))
	draw_polyline(Ink.closed(shape), BRASS if hot or able else HAIR, 1.5, true)
	var sheet := Rect2(12, 12, 107, 107)
	Ink.sheet(self, sheet, false)
	Ink.paint(self, sheet, Book.levels)
	var font := get_theme_default_font()
	var bold := get_theme_font("bold", "Menu")
	draw_string(bold, Vector2(132, 37), "永字八法", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, TEXT)
	draw_rect(Rect2(237, 13, 26, 28), BRASS, false, 1.0)
	draw_string(bold, Vector2(244, 34), "5", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, BRASS)
	Ink.drop(self, Vector2(144, 66), 27)
	draw_string(bold, Vector2(161, 75), "%d 墨" % Book.ink(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, BRASS)
	if able:
		draw_rect(Rect2(132, 89, 84, 28), CINNABAR)
		draw_string(bold, Vector2(138, 110), "可以练字", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("fff4d2"))
		return
	var words := "打一局就有墨"
	if Book.total() == Book.Strokes.WHOLE:
		words = "八笔练满"
	elif Book.earned:
		words = "再有 %d 墨可练" % Book.short()
	draw_string(font, Vector2(132, 109), words, HORIZONTAL_ALIGNMENT_LEFT, 134, 18, DIM)
