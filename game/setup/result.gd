extends Control
## The record in one line, in the battle report below the mech.

const FRAME := Vector2(1600, 900)
const AT := Vector2(1122, 265)
const ROOM := 408.0
const Flow := preload("res://setup/flow.gd")
var _text: String


func _init(text: String) -> void:
	_text = text
	mouse_filter = MOUSE_FILTER_IGNORE
	add_to_group("report") # run.gd takes it away when the fight goes on.


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	var font := get_theme_default_font()
	if not Flow.han():
		Flow.write(self, font, _text, AT, 19, ROOM, Color("efca84"), 0.0, 2, 13)
		return
	var px := 19
	while px > 14 and font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > ROOM:
		px -= 1
	draw_string(font, AT, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("efca84"))
