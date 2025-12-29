extends CanvasLayer
## Asks once before a new siege takes the place of the one that waits. The same page for computer and phone.

signal answered(what: String) # "last", "long" or "" for back to the title.
const Last := preload("res://last/last.gd")
const Touch := preload("res://touch/touch.gd")
const Say := preload("res://tongue/say.gd")
const Flow := preload("res://setup/flow.gd")
const BRASS := Color("e0b977")
const TEXT := Color("f2eee0")
const DIM := Color("b0b9b0")
const INK := Color("101818")
const PLATE := Color("121d1e")
const BOX := Rect2(-440, -215, 880, 430) # Everything from the middle of the picture.
const DOORS := {"last": Rect2(-400, 55, 392, 120), "long": Rect2(8, 55, 392, 120)}
const WORDS := {"last": "继续上局", "long": "开新局"}
const GUARD := 0.3 # Seconds in which the click or key that opened it does nothing more.

var _sheet := Control.new()
var _doors := {}
var _age := 0.0


## "第 8 回合 · 炮 · 炼狱": the siege that waits.
static func told() -> String:
	var last := Last.look()
	return Say.put("第 %d 回合 · %s · %s", [last.held + 1, last.mech, Last.State.Tiers.LEVELS[last.tier].name]) if last else ""


func _ready() -> void:
	layer = 25
	name = "Ask"
	# Far beyond every edge, so that nothing beside it can be pressed, and touch/touch.gd leaves it as it is.
	_sheet.anchor_left = -1.0
	_sheet.anchor_top = -1.0
	_sheet.anchor_right = 2.0
	_sheet.anchor_bottom = 2.0
	_sheet.gui_input.connect(_beside)
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)
	for what: String in DOORS:
		var door := Button.new()
		door.name = what
		door.focus_mode = Control.FOCUS_NONE
		door.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed"]:
			door.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		door.set_anchors_preset(Control.PRESET_CENTER)
		door.offset_left = DOORS[what].position.x
		door.offset_top = DOORS[what].position.y
		door.offset_right = DOORS[what].end.x
		door.offset_bottom = DOORS[what].end.y
		door.pressed.connect(_answer.bind(what))
		door.mouse_entered.connect(_sheet.queue_redraw)
		door.mouse_exited.connect(_sheet.queue_redraw)
		_sheet.add_child(door)
		_doors[what] = door


func _process(delta: float) -> void:
	_age += delta


func _answer(what: String) -> void:
	if _age < GUARD or is_queued_for_deletion():
		return
	queue_free()
	answered.emit(what)


func _beside(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not BOX.has_point(event.position - _sheet.size * 0.5):
		_answer("")


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_answer("last")
	elif event.keycode in [KEY_2, KEY_KP_2]:
		_answer("long")
	elif event.keycode == KEY_ESCAPE:
		_answer("")


func _draw_sheet() -> void:
	var middle := _sheet.size * 0.5
	var box := Rect2(middle + BOX.position, BOX.size)
	_sheet.draw_rect(Rect2(Vector2.ZERO, _sheet.size), Color("070e10c8"))
	_sheet.draw_rect(box, Color("0d1718"))
	var line := 3.0 if Touch.on else 1.5 # A phone has fewer points than the picture has units.
	_sheet.draw_rect(box, BRASS, false, line)
	_sheet.draw_rect(box.grow(-8), Color(BRASS, 0.25), false, line * 0.7)
	var bold := _sheet.get_theme_font("bold", "Menu")
	_line(bold, "开新的一局？", middle.y - 125, 56, TEXT)
	_line(_sheet.get_theme_default_font(), Say.put("上局停在%s", told()), middle.y - 55, 34, BRASS)
	_line(_sheet.get_theme_default_font(), "开了新局，上局就没有了。", middle.y - 5, 32, DIM)
	for what: String in DOORS:
		var plate := Rect2(middle + DOORS[what].position, DOORS[what].size)
		var strong := what == "last"
		var hot: bool = _doors[what].is_hovered()
		var tint := (Color("ffdfa1") if hot else BRASS) if strong else (Color("2d3938") if hot else PLATE)
		var shape := PackedVector2Array([plate.position, Vector2(plate.end.x, plate.position.y), plate.end - Vector2(0, 18), plate.end - Vector2(18, 0), Vector2(plate.position.x, plate.end.y)])
		_sheet.draw_colored_polygon(shape, tint)
		shape.append(plate.position)
		_sheet.draw_polyline(shape, BRASS if strong or hot else Color("756648"), line, true)
		var words: String = WORDS[what]
		var keys: String = "" if Touch.on else {"last": "回车", "long": "2"}[what]
		var ink := INK if strong else TEXT
		var y := plate.position.y + (74 if keys == "" else 62)
		if Flow.han():
			_sheet.draw_string(bold, Vector2(plate.position.x, y), Say.of(words), HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 42, ink)
		else:
			Flow.write(_sheet, bold, Say.of(words), Vector2(plate.get_center().x, y), 42, plate.size.x - 36, ink, 0.5)
		if keys:
			_sheet.draw_string(_sheet.get_theme_default_font(), Vector2(plate.position.x, plate.position.y + 97), Say.of(keys), HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 22, Color(ink, 0.75))


func _line(font: Font, words: String, y: float, px: int, tint: Color) -> void:
	words = Say.of(words)
	if Flow.han():
		_sheet.draw_string(font, Vector2(_sheet.size.x * 0.5 + BOX.position.x, y), words, HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x, px, tint)
	else:
		Flow.write(_sheet, font, words, Vector2(_sheet.size.x * 0.5, y), px, BOX.size.x - 60, tint, 0.5, 1 if px > 40 else 2)
