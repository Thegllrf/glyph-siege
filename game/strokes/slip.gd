extends Control
## What the game brought in ink, below the last picture and beside the battle report, with the way to the page.
## A child of the record line in the report, so that it comes, fades and goes with it.

const Book := preload("res://strokes/book.gd")
const Ink := preload("res://strokes/ink.gd")
const Tally := preload("res://strokes/tally.gd")
const FRAME := Vector2(1600, 900)
const BOX := Rect2(44, 736, 916, 116)
const DOOR := Rect2(738, 750, 208, 88)
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")
const HAIR := Color("655b43")
const DARK := Color("0d1718")
const COLUMNS := [222, 396, 540]
const COUNT := 0.9 # Seconds in which the number runs up.

var page := preload("res://strokes/page.gd").new()
var _rows: Array
var _level: int
var _app: Node
var _age := 0.0
var _button := Button.new()


func _init(rows: Array, level: int, app: Node) -> void:
	_rows = rows
	_level = level
	_app = app
	name = "Slip"
	mouse_filter = MOUSE_FILTER_IGNORE


## Into the report of the ten rounds. The quick game has none.
func lay() -> void:
	for report in _app.get_tree().get_nodes_in_group("report"):
		if not report.is_queued_for_deletion():
			report.add_child(self)
			return
	add_to_group("report")
	modulate.a = 0.0 # finale/ending.gd brings it in.
	_app.overlay.add_child(self)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_button.name = "strokes"
	_button.focus_mode = FOCUS_NONE
	_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed"]:
		_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_button.pressed.connect(open)
	_button.mouse_entered.connect(queue_redraw)
	_button.mouse_exited.connect(queue_redraw)
	add_child(_button)
	add_child(page)
	page.cue.connect(_app.sfx.cue)
	page.closed.connect(_back)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	_button.position = DOOR.position * size / FRAME
	_button.size = DOOR.size * size / FRAME


## The report reads Enter before the page could.
func open() -> void:
	_app.run.set_process_input(false)
	_app.sfx.cue("start")
	page.open()


func _back() -> void:
	_app.run.set_process_input(true)
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	if _age < 0.5 + COUNT: # The number runs up, then nothing on it moves.
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode in [KEY_5, KEY_KP_5]:
		get_viewport().set_input_as_handled()
		open()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	var font := get_theme_default_font()
	_plate(BOX, Color("091312e5"), HAIR, 16.0)
	Ink.drop(self, BOX.position + Vector2(34, 44), 46)
	var sum := Tally.sum(_rows)
	draw_string(font, BOX.position + Vector2(62, 60), "+%d 墨" % roundi(sum * smoothstep(0.4, 0.4 + COUNT, _age)), HORIZONTAL_ALIGNMENT_LEFT, -1, 38, BRASS)
	var words := ""
	if _app.siege:
		words = "加成 %d 层" % _level if _level else "没带加成" if Book.total() else ""
	draw_string(font, BOX.position + Vector2(64, 95), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, FADED)
	draw_line(BOX.position + Vector2(206, 20), BOX.position + Vector2(206, 96), HAIR, 1.0)
	for i in _rows.size():
		var at := BOX.position + Vector2(COLUMNS[i % 3], (68 if _rows.size() <= 3 else 47) + i / 3 * 42)
		draw_string(font, at, _rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, FADED)
		var wide := font.get_string_size(_rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		draw_string(font, at + Vector2(wide + 7, 0), "+%d" % _rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, PAPER)
	var able := Book.can_any()
	var hot := _button.is_hovered()
	_plate(DOOR, (Color("ffdfa1") if hot else BRASS) if able else Color("2d3938") if hot else Color("121d1e"), BRASS if able or hot else HAIR, 10.0)
	var ink := DARK if able else BRASS
	draw_string(font, DOOR.position + Vector2(20, 39), "去练字" if able else "永字八法", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, ink)
	draw_string(font, DOOR.position + Vector2(20, 70), "一共 %d 墨" % Book.ink(), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, ink)
	var cap := Rect2(DOOR.end.x - 46, DOOR.position.y + 27, 32, 34)
	draw_rect(cap, Color(ink, 0.7), false, 1.25)
	draw_string(font, cap.position + Vector2(10, 25), "5", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, ink)


func _plate(r: Rect2, base: Color, edge: Color, cut: float) -> void:
	var a := r.position
	var b := r.end
	var shape := PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut),
		b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)])
	draw_colored_polygon(shape, base)
	draw_polyline(Ink.closed(shape), edge, 1.5, true)
