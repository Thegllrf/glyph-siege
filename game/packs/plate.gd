extends Control
## 正在准备…, while the next round waits for its pack.

const Say := preload("res://tongue/say.gd")
const Flow := preload("res://setup/flow.gd")
const BOX := Rect2(590, 392, 420, 116)
const INK := Color("0d1718f2")
const EDGE := Color("655b43")
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")

var _share := 0.0
var _trouble := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func tell(share: float, trouble: bool) -> void:
	if int(share * 100.0) != int(_share * 100.0) or trouble != _trouble:
		queue_redraw()
	_share = share
	_trouble = trouble


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / Vector2(1600, 900))
	var b := BOX.end
	var path := PackedVector2Array([BOX.position, Vector2(b.x, BOX.position.y), b - Vector2(0, 16), b - Vector2(16, 0), Vector2(BOX.position.x, b.y)])
	draw_colored_polygon(path, INK)
	path.append(path[0])
	draw_polyline(path, EDGE, 1.5, true)
	var words := Say.of("网络断了，正在重试…" if _trouble else "正在准备…")
	if Flow.han():
		draw_string(get_theme_font("bold", "Menu"), BOX.position + Vector2(28, 48), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, PAPER)
	else:
		Flow.write(self, get_theme_font("bold", "Menu"), words, BOX.position + Vector2(28, 48), 26, 290, PAPER, 0.0, 2)
	draw_string(get_theme_default_font(), BOX.position + Vector2(300, 47), "%d%%" % int(_share * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 92, 22, FADED)
	var bar := Rect2(BOX.position + Vector2(28, 74), Vector2(364, 8))
	draw_rect(bar, Color("101b1b"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _share, 8)), BRASS)
