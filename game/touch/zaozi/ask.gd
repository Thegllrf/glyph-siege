extends "res://zaozi/ask.gd"
## The question before a run of 造字 is given up, on a phone.


func doors() -> Array[Dictionary]:
	var middle := size.x * 0.5
	return [
		{"id": "stay", "box": Rect2(middle - 400, 500, 390, 120), "text": "接着玩", "strong": true, "px": 46},
		{"id": "go", "box": Rect2(middle + 10, 500, 390, 120), "text": "离开", "px": 46},
	]


func _draw() -> void:
	var box := Rect2(size.x * 0.5 - 440, 230, 880, 430)
	draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, 0.8))
	frame(box, PANEL, GOLD)
	words(Rect2(box.position + Vector2(0, 40), Vector2(box.size.x, 80)), "回到标题？", 60, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	words(Rect2(box.position + Vector2(20, 140), Vector2(box.size.x - 40, 56)), "这一局不会保存，字典里的字会留着", 38, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	draw_doors()
