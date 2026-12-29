extends "res://zaozi/finish.gd"
## The last page of 造字 on a phone.

const Room := preload("res://touch/zaozi/room.gd")


func _ready() -> void:
	super()
	least = Room.least()


func doors() -> Array[Dictionary]:
	var middle := size.x * 0.5
	var y := Room.of(self).end.y - 124
	return [
		{"id": "again", "box": Rect2(middle - 420, y, 410, 120), "text": "再来一局", "strong": true, "px": 48},
		{"id": "leave", "box": Rect2(middle + 10, y, 410, 120), "text": "回到标题", "px": 48},
	]


func _draw() -> void:
	if run == null:
		return
	var won := run.wins >= Run.WINS
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	words(Rect2(0, 18, size.x, 96), "十胜，字阵大成" if won else "五败，这一局到此为止", 70, GOLD if won else BAD, HORIZONTAL_ALIGNMENT_CENTER, true)
	words(Rect2(0, 112, size.x, 52), Say.put("赢 %d 场，输 %d 场%s", [run.wins, run.losses, Say.put("　墨 +%d", ink) if ink else ""]), 38, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var side := 128.0
	var left := size.x * 0.5 - 720.0
	small_board(run.board, Vector2(left, 190), side)
	var x := left + side * Board.WIDTH + 70
	words(Rect2(x, 186, 640, 50), "这一局出力最多的字", 36, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	for i in _best.size():
		var word: String = _best[i][0]
		var y := 246 + i * 92.0
		glyph(Vector2(x + 40, y + 42), word, 74, Words.color(Words.WORDS[word].element))
		if meaning(word):
			words(Rect2(x + 100, y + 2, 420, 42), meaning(word), 32, TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
			words(Rect2(x + 100, y + 42, 420, 38), Words.recipe(word), 28, DIM)
		else:
			words(Rect2(x + 100, y + 4, 380, 76), Words.recipe(word), 34, TEXT)
		words(Rect2(x + 420, y + 4, 230, 76), str(_best[i][1]), 40, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	draw_doors()
