extends Control
## Fills the picture to the left and right of a page that is only 1600 wide.

const INK := Color("070f10")
const EDGE := Color("655b43")


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _draw() -> void:
	var wide := (size.x - 1600.0) * 0.5
	if wide < 1.0:
		return
	for left: float in [0.0, size.x - wide]:
		draw_rect(Rect2(left, 0, wide, size.y), INK)
		draw_rect(Rect2(wide - 2.0 if left == 0.0 else left, 0, 2, size.y), EDGE)
