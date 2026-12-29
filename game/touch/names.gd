extends "res://touch/page.gd"
## The makers and the licences. See credits/page.gd, which writes the words; here they are larger.

const LARGER := 1.4

var _credits: Control
var _label: RichTextLabel


## The settings are out of sight and take their children along, so the credits come over here.
func take(credits: Control) -> void:
	_credits = credits
	_label = credits._text
	_label.reparent(self, false)
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	_label.scale = Vector2.ONE * LARGER


func _open() -> bool:
	return _credits.visible


func _paint() -> void:
	_veil(0.97)
	_text("许可全文" if _credits._full else "制作名单", _left, 88, 72, PAPER, 0.0, true, _right - _left)
	draw_line(Vector2(_left, 118), Vector2(_right, 118), HAIR, 2)
	var y := _low - 116
	var box := Rect2(_left, 138, _right - _left, y - 158)
	_boxes["words"] = box
	_label.position = box.position
	if _label.size != box.size / LARGER:
		_label.size = box.size / LARGER
	_button("leaf", Rect2(_left, y, 300, 112), "制作名单" if _credits._full else "许可全文")
	_button("done", Rect2(_right - 400, y, 400, 112), "返回", true, true, 46)


func _slide(key: String, _at: Vector2) -> void:
	if key == "words":
		_label.get_v_scroll_bar().value -= _pull.y / LARGER


func _act(key: String) -> void:
	match key:
		"leaf": _credits._turn(not _credits._full)
		"done": _credits.hide()
