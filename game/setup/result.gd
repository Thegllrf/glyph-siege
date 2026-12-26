extends Control
## The record in one line, below the buttons of the battle report.

const FRAME := Vector2(1600, 900)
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
	var width := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(800 - width * 0.5, 652), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("efca84"))
