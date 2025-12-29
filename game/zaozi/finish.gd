extends "res://zaozi/paper.gd"
## The last page of a run: how it ended, the board as it stood, and its text.

signal again()
signal leave()

const Run := preload("res://zaozi/run.gd")
const Say := preload("res://tongue/say.gd")
var run: Run
var ink := 0 # What it brought for 永字八法.
var _best := []


## `deeds` is what the characters did in the whole run: character -> sum.
func open(current: Run, deeds: Dictionary) -> void:
	run = current
	_best = deeds.keys()
	_best.sort_custom(func(a: String, b: String) -> bool: return deeds[a] > deeds[b])
	_best = _best.slice(0, 5).map(func(word: String) -> Array: return [word, deeds[word]])
	show()
	queue_redraw()


func doors() -> Array[Dictionary]:
	return [
		{"id": "again", "box": Rect2(480, 790, 300, 68), "text": "再来一局   空格", "strong": true, "px": 26},
		{"id": "leave", "box": Rect2(820, 790, 300, 68), "text": "回到标题   Esc", "px": 26},
	]


func press(id: String) -> void:
	if id == "again":
		again.emit()
	else:
		leave.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		press("again")
	elif event.keycode == KEY_ESCAPE:
		press("leave")
	else:
		return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	if run == null:
		return
	var won := run.wins >= Run.WINS
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	words(Rect2(0, 40, 1600, 90), "十胜，字阵大成" if won else "五败，这一局到此为止", 60, GOLD if won else BAD, HORIZONTAL_ALIGNMENT_CENTER, true)
	words(Rect2(0, 130, 1600, 40), Say.put("打了 %d 回合，赢 %d 场，输 %d 场%s", [run.number, run.wins, run.losses, Say.put("　　墨 +%d", ink) if ink else ""]), 26, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	small_board(run.board, Vector2(250, 200), 124)
	words(Rect2(910, 200, 440 if dense() else 640, 40), "这一局出力最多的字", 26, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	for i in _best.size():
		var word: String = _best[i][0]
		var y := 256 + i * 84.0
		glyph(Vector2(944, y + 36), word, 62, Words.color(Words.WORDS[word].element))
		named(Rect2(1000, y, 380 if dense() else 550, 36), word, Words.recipe(word), 20, TEXT, TEXT)
		words(Rect2(1000, y + 34, 380 if dense() else 550, 32), Say.put("伤害、回血、加盾一共 %d", _best[i][1]), 18, DIM)
	words(Rect2(250, 712, 1100, 28), "阵型码（以后可以发给朋友对战）", 18, DIM)
	words(Rect2(250, 738, 1100, 34), run.board.to_text(), 22, TEXT)
	draw_doors()
