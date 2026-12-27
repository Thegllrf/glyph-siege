extends "res://zaozi/paper.gd"
## Asks before a run is given up, because nothing of it is saved.

signal answered(yes: bool)
const BOX := Rect2(480, 330, 640, 240)


func doors() -> Array[Dictionary]:
	return [
		{"id": "stay", "box": Rect2(520, 480, 270, 60), "text": "接着玩   Esc", "strong": true},
		{"id": "go", "box": Rect2(810, 480, 270, 60), "text": "离开   回车"},
	]


func press(id: String) -> void:
	hide()
	answered.emit(id == "go")


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		press("go")
	elif event.keycode == KEY_ESCAPE:
		press("stay")


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, 0.75))
	frame(BOX, PANEL, GOLD)
	words(Rect2(480, 356, 640, 50), "回到标题？", 34, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	words(Rect2(480, 412, 640, 40), "这一局不会保存。字典里的字会留着。", 21, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	draw_doors()
