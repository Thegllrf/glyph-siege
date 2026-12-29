extends "res://zaozi/duel.gd"
## The fight of 造字 on a phone: the same picture with larger bars, numbers, buttons and report.

const Room := preload("res://touch/zaozi/room.gd")
const ROW := 58.0


func _init() -> void:
	super()
	swell = 1.45


func _ready() -> void:
	super()
	least = Room.least()


func doors() -> Array[Dictionary]:
	var room := Room.of(self)
	var y := room.end.y - Room.KEY - 4
	var middle := size.x * 0.5
	if over and _rest > 0.0:
		return []
	if over:
		return [{"id": "next", "box": Rect2(middle - 220, y, 440, Room.KEY), "text": "继续", "strong": true, "px": 46}]
	return [
		{"id": "slow", "box": Rect2(middle - 292, y, 140, Room.KEY), "text": "×1", "strong": speed == 1.0, "px": 38},
		{"id": "fast", "box": Rect2(middle - 140, y, 140, Room.KEY), "text": "×2", "strong": speed == 2.0, "px": 38},
		{"id": "skip", "box": Rect2(middle + 12, y, 280, Room.KEY), "text": "跳过", "px": 38},
		{"id": "leave", "box": Rect2(room.end.x - 170, y, 170, Room.KEY), "text": "离开", "px": 36},
	]


func _draw_clock() -> void:
	var middle := size.x * 0.5
	frame(Rect2(middle - 90, 18, 180, 84), Color("0a1314e0"))
	words(Rect2(middle - 90, 18, 180, 84), Say.put("%.1f 秒", field.clock / Fight.TICKS), 36, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)


func _draw_warning(text: String) -> void:
	words(Rect2(size.x * 0.5 - 500, 150, 1000, 50), text, 38, Color("d8a0ff"), HORIZONTAL_ALIGNMENT_CENTER, true)


func _draw_health(s: int) -> void:
	var room := Room.of(self)
	var side: Dictionary = result.sides[s]
	var wide := size.x * 0.5 - 104 - room.position.x if s == 0 else room.end.x - size.x * 0.5 - 104
	var box := Rect2(room.position.x if s == 0 else room.end.x - wide, 18, wide, 84)
	frame(box, Color("0a1314e0"))
	var track := Rect2(box.position + Vector2(14, 56), Vector2(wide - 28, 18))
	var share := clampf(float(_last.hp[s]) / side.health, 0.0, 1.0)
	var color := Color("66f2cd") if s == 0 else Color("ff5a44")
	draw_rect(track, Color(color, 0.16))
	draw_rect(Rect2(track.position + Vector2(track.size.x * (1.0 - share) if s == 1 else 0.0, 0), Vector2(track.size.x * share, track.size.y)), color)
	if _last.shield[s] > 0:
		var guard := track.size.x * minf(1.0, float(_last.shield[s]) / side.health)
		draw_rect(Rect2(Vector2(track.end.x - guard if s == 1 else track.position.x, track.end.y - 7), Vector2(guard, 7)), Color("f0c88a"))
	var line := Rect2(box.position + Vector2(58, 6), Vector2(wide - 116, 46))
	badge(box.position + Vector2(32 if s == 0 else int(wide) - 32, 29), side.main, 19)
	var left := HORIZONTAL_ALIGNMENT_LEFT
	var right := HORIZONTAL_ALIGNMENT_RIGHT
	words(line, _names[s], 32, TEXT, left if s == 0 else right, true)
	words(line, "%d%s" % [maxi(0, _last.hp[s]), Say.put("  盾 %d", _last.shield[s]) if _last.shield[s] else ""], 34, TEXT, right if s == 0 else left, true)
	if Words.Wuxing.is_countering(side.main, result.sides[1 - s].main):
		words(Rect2(box.position + Vector2(0, 88), Vector2(wide, 40)), Say.put("「%s」克「%s」，多打三成", [side.main, result.sides[1 - s].main]), 30, GOLD, left if s == 0 else right)


func _draw_report() -> void:
	var room := Room.of(self)
	var won: bool = result.winner == 0
	var box := Rect2(room.position.x, 14, room.size.x, room.end.y - Room.KEY - 34)
	frame(box, Color("0a1314f4"), GOLD if won else BAD)
	words(Rect2(box.position + Vector2(0, 14), Vector2(box.size.x, 76)), "这一场赢了" if won else "这一场输了", 58, GOLD if won else BAD, HORIZONTAL_ALIGNMENT_CENTER, true)
	words(Rect2(box.position + Vector2(0, 92), Vector2(box.size.x, 44)), Say.put("%.1f 秒　%s", [result.ticks / 10.0, _score]), 32, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var half := (box.size.x - 88) * 0.5
	for s in 2:
		_draw_side(s, Rect2(box.position + Vector2(28 + s * (half + 32), 150), Vector2(half, box.size.y - 166)))


## What each character did, the busiest first, as many as there is room for.
func _draw_side(s: int, box: Rect2) -> void:
	var at := box.position
	var step := (box.size.x - 100) / 4.0
	words(Rect2(at, Vector2(100 if dense() else 170, 40)), "我方" if s == 0 else "对面", 32, GOLD if s == 0 else BAD, HORIZONTAL_ALIGNMENT_LEFT, true)
	for k in 4:
		words(Rect2(at + Vector2(100 + k * step, 0), Vector2(step, 40)), ["伤害", "回血", "加盾", "定身"][k], Room.SMALL, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	var list: Array = result.sides[s].units.filter(func(unit: Dictionary) -> bool: return _sum(unit) > 0 or unit.word != "")
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _sum(a) > _sum(b))
	var most := maxi(1, _sum(list[0])) if list else 1
	for i in mini(list.size(), int((box.size.y - 44) / ROW)):
		var unit: Dictionary = list[i]
		var y := 46 + i * ROW
		var color := Words.color(unit.element)
		draw_rect(Rect2(at + Vector2(0, y + ROW - 6), Vector2(box.size.x * _sum(unit) / most, 4)), Color(color, 0.7))
		glyph(at + Vector2(32, y + 26), unit.word if unit.word else unit.piece, 48 if unit.word else 34, color if unit.word else Color(color, 0.6))
		small_words(Rect2(at + Vector2(62, y), Vector2(166, 50)), meaning(unit.word if unit.word else unit.piece[0]), 26, 16, DIM)
		var has := [unit.damage, unit.heal, unit.guard, unit.hold]
		for k in 4:
			var text := Say.put("%.1f 秒", unit.hold / 10.0) if k == 3 else str(has[k])
			words(Rect2(at + Vector2(100 + k * step, y), Vector2(step, 50)), text if has[k] else "–", 32, TEXT if has[k] else Color(DIM, 0.5), HORIZONTAL_ALIGNMENT_RIGHT)
