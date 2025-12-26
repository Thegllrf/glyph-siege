extends Control
## HUD tile for the heavenly edict. Draws nothing until the first charge was given.

const FRAME := Vector2(1600, 900)
const BOX := Rect2(1131, 790, 79, 79)
const GOLD := Color("efca84")
const RED := Color("ff785e")
const WHITE := Color("fff4da")
const MUTED := Color("c3c8b9")
const EDGE := Color("86724e")
const INK := Color("091312e5")

var _song := preload("res://phases/elements.gd").song()
var _count := 0
var _known := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func show_charges(count: int) -> void:
	_count = count
	_known = _known or count > 0
	queue_redraw()


func _text(message: String, at: Vector2, px: int, color: Color, font: Font) -> void:
	var width := font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, BOX.position + at - Vector2(width * 0.5, 0), message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	if not _known:
		return
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	var ready := _count > 0
	var a := BOX.position
	var b := BOX.end
	var path := PackedVector2Array([a + Vector2(13, 0), Vector2(b.x, a.y),
		b - Vector2(0, 13), b - Vector2(13, 0), Vector2(a.x, b.y), a + Vector2(0, 13)])
	draw_colored_polygon(path, INK)
	path.append(path[0])
	draw_polyline(path, GOLD if ready else EDGE, 1.5, true)
	var plain := get_theme_default_font()
	_text("滅", Vector2(39.5, 42), 38, RED if ready else Color(MUTED, 0.4), _song)
	var key := Rect2(a + Vector2(9, 52), Vector2(24, 21))
	draw_rect(key, GOLD if ready else Color(MUTED, 0.4), false, 1.0)
	_text("G", Vector2(21, 69), 17, WHITE if ready else Color(MUTED, 0.5), plain)
	_text("×%d" % _count, Vector2(55, 71), 21, WHITE if ready else Color(MUTED, 0.5), plain)
