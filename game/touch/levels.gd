extends "res://touch/page.gd"
## Three cards after a level, and at the start of a game with the whole 永. See prep/panel.gd.


func _open() -> bool:
	return _app.siege != null and _app.siege.prep.is_visible_in_tree()


## The next three can come by themselves when the time is up.
func _moving() -> bool:
	return _app.siege.prep._guard > 0.0


func _paint() -> void:
	_veil()
	var prep: Control = _app.siege.prep
	var gift: bool = prep._step == prep.GIFT # For the whole 永, before the first round.
	_text(prep.STEPS[prep._step], _left, 84, 68, PAPER, 0.0, true)
	var x := _left + maxf(156, _wide(prep.STEPS[prep._step], 68, true) + 20)
	_stamp(Say.sign_of("三选"), Vector2(x, 20))
	var room := _room((_right - x - 100) * 0.5)
	_text("永字八法  ·  八笔齐全" if gift else Say.put("升到 %d 级", prep._round), x + 70, 74, 40, BRASS, 0.0, false, room, 88)
	_text("选一项，立即生效", _right, 74, 34, FADED, 1.0, false, room, 80)
	var wide := (_right - _left - 48) / 3.0
	for i: int in prep._cards.size():
		_card(i, prep._cards[i], Rect2(_left + i * (wide + 24), 112, wide, _low - 116))


func _card(i: int, card: Dictionary, box: Rect2) -> void:
	var key := str(i)
	_boxes[key] = box
	var live: bool = card.enabled
	_plate(box, Color("26332e") if _down == key else PLATE, BRASS if live else Color("2c3836"), 26)
	var x := box.get_center().x
	var y := box.position.y
	var room := box.size.x - 36
	draw_circle(Vector2(x, y + 158), 122, Color(BRASS, 0.12), true, -1, true)
	draw_circle(Vector2(x, y + 158), 122, Color(BRASS, 0.7), false, 2.5, true)
	draw_circle(Vector2(x, y + 158), 134, Color(BRASS, 0.3), false, 2, true)
	_text(card.glyph, x, y + 217, 164, BRASS if live else FADED, 0.5, true)
	_text(card.title, x, y + 362, 56, PAPER, 0.5, true, _room(room))
	var below := _lines(card.detail, x, y + 420, 34, FADED, room, 0.5, box.size.y - 638)
	if card.change:
		_text(card.change, x, below + 14, 40, GAIN if "→" in card.change else FADED, 0.5, false, room)
	if _app.siege.prep._step == _app.siege.prep.GIFT: # Its second effect.
		_text(card.status, x, below + 6, 34, FADED, 0.5, false, room, 80)
	else:
		_text(card.status, x, box.end.y - 148, SMALL, BRASS if live else LOSS, 0.5, false, room)
	var plate := Rect2(box.position.x + 24, box.end.y - 128, box.size.x - 48, KEY)
	_plate(plate, BRASS if live else Color("162021"), BRASS if live else HAIR)
	_text("选择" if live else "不可选", x, plate.get_center().y + 15, 42, INK if live else FADED, 0.5, false, plate.size.x - 24)


func _act(key: String) -> void:
	_app.siege.prep._choose(int(key))
