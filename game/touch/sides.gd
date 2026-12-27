extends Control
## Fills the picture around a page that is only 1600 x 900.

const INK := Color("070f10")
const EDGE := Color("655b43")


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _draw() -> void:
	var page := Rect2((size - Vector2(1600, 900)) * 0.5, Vector2(1600, 900))
	for part: Rect2 in [Rect2(0, 0, page.position.x, size.y), Rect2(page.end.x, 0, page.position.x, size.y),
			Rect2(0, 0, size.x, page.position.y), Rect2(0, page.end.y, size.x, page.position.y)]:
		if part.size.x >= 1.0 and part.size.y >= 1.0:
			draw_rect(part, INK)
			draw_rect(part, EDGE, false, 2)
