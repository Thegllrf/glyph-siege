extends "res://zaozi/paper.gd"
## What lies over a fight: both healths, the time, the speed, and at the end who did what.

signal finished()
signal leave()

const Fight := preload("res://zaozi/fight.gd")
const Say := preload("res://tongue/say.gd")
const LIFE := 0.9 # Of a number.
const REPORT := Rect2(250, 120, 1100, 660)

var field: Node3D
var result := {}
var speed := 1.0
var swell := 1.0 # How much larger the flying numbers are.
var over := false
var _rest := 0.0 # Seconds until the report, so that the last blow can be seen.
var stopped := false # While something lies over the fight.
var _numbers: Array[Dictionary] = []
var _turns := [0, 0] # Per side, for the place of the next number.
var _names := ["", ""]
var _last := {}
var _score := ""


func watch(new_field: Node3D) -> void:
	field = new_field
	field.number.connect(_on_number)


func open(new_result: Dictionary, theirs: String, score: String) -> void:
	result = new_result
	over = false
	stopped = false
	_numbers.clear()
	_names = ["你的字营", theirs]
	_score = score
	_last = {"hp": [result.sides[0].health, result.sides[1].health], "shield": [0, 0]}
	field.open(result)
	show()
	queue_redraw()


func _on_number(at: Vector3, text: String, color: Color, big: bool) -> void:
	if _numbers.size() > 40:
		_numbers.pop_front()
	# Each one beside the one before, so that both can be read.
	var s := int(at.x > 0.0)
	_turns[s] = (_turns[s] + 1) % 4
	var place := Vector2([-66, 24, -22, 68][_turns[s]], [0, -34, -68, -14][_turns[s]])
	var px := int((40 if big else 28) * swell)
	var half := 100.0
	if not dense(): # Words are longer: one below the other while they rise, and on the screen, though a core stands near its edge.
		place = Vector2(place.x * 0.4, (_turns[s] - 3) * 36 * swell)
		half = 170.0 * swell
		px = Say.fit(bold, text, px, half * 2, roundi(px * 0.6))
		var wide := bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5 + 12
		place.x = clampf(field.on_screen(at).x + place.x, wide, size.x - wide) - field.on_screen(at).x
	_numbers.append({"at": field.on_screen(at) + place, "text": text, "color": color, "px": px, "half": half, "age": 0.0})


func _process(delta: float) -> void:
	if not is_visible_in_tree() or result.is_empty() or stopped:
		return
	for i in range(_numbers.size() - 1, -1, -1):
		_numbers[i].age += delta
		if _numbers[i].age > LIFE:
			_numbers.remove_at(i)
	if not over and field.assemble(delta * speed):
		if field.advance(delta * speed * Fight.TICKS, delta * speed):
			_finish()
		var state: Dictionary = field.state()
		if state:
			_last = state
	elif over:
		_rest = maxf(0.0, _rest - delta)
		field.advance(0.0, delta)
	queue_redraw()


func _finish(rest := 0.9) -> void:
	over = true
	_rest = rest
	field.settle()
	cue.emit("round_won" if result.winner == 0 else "end")


func doors() -> Array[Dictionary]:
	if over and _rest > 0.0:
		return []
	if over:
		return [{"id": "next", "box": Rect2(650, 800, 300, 68), "text": "继续   空格", "strong": true, "px": 28}]
	return [
		{"id": "slow", "box": Rect2(560, 820, 120, 52), "text": "×1", "strong": speed == 1.0},
		{"id": "fast", "box": Rect2(690, 820, 120, 52), "text": "×2", "strong": speed == 2.0},
		{"id": "skip", "box": Rect2(820, 820, 220, 52), "text": "跳过   空格"},
		{"id": "leave", "box": Rect2(1396, 820, 148, 52), "text": "离开   Esc", "px": 21},
	]


func press(id: String) -> void:
	match id:
		"slow":
			speed = 1.0
		"fast":
			speed = 2.0
		"skip":
			field.skip()
			_last = field.state() if field.state() else _last
			_numbers.clear()
			_finish(0.0)
		"leave":
			leave.emit()
		"next":
			finished.emit()
			return
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or stopped or not event.is_pressed() or event.is_echo():
		return
	if over and _rest > 0.0:
		return
	match event.keycode:
		KEY_1, KEY_KP_1:
			speed = 1.0
		KEY_2, KEY_KP_2:
			speed = 2.0
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			press("next" if over else "skip")
		KEY_ESCAPE:
			press("next" if over else "leave")
		_:
			return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	if result.is_empty():
		return
	for s in 2:
		_draw_health(s)
	_draw_clock()
	if not over and field.clock >= Fight.STORM - 30:
		_draw_warning("阴阳失衡，双方核心越掉越快" if field.clock >= Fight.STORM else "阴阳快要失衡")
	for one in _numbers:
		var way: float = one.age / LIFE
		var px: int = one.px
		var at: Vector2 = one.at - Vector2(one.half, 40 + 60 * way)
		draw_string_outline(bold, at, one.text, HORIZONTAL_ALIGNMENT_CENTER, one.half * 2, px, 8, Color(NIGHT, 1.0 - way * way))
		draw_string(bold, at, one.text, HORIZONTAL_ALIGNMENT_CENTER, one.half * 2, px, Color(one.color, 1.0 - way * way))
	if over and _rest == 0.0:
		_draw_report()
	draw_doors()


func _draw_clock() -> void:
	frame(Rect2(730, 22, 140, 58), Color("0a1314e0"))
	words(Rect2(730, 22, 140, 58), Say.put("%.1f 秒", field.clock / Fight.TICKS), 27, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)


func _draw_warning(text: String) -> void:
	words(Rect2(400, 116, 800, 40), text, 26, Color("d8a0ff"), HORIZONTAL_ALIGNMENT_CENTER, true)


func _draw_health(s: int) -> void:
	var side: Dictionary = result.sides[s]
	var box := Rect2(56, 22, 656, 58) if s == 0 else Rect2(888, 22, 656, 58)
	frame(box, Color("0a1314e0"))
	var track := Rect2(box.position + Vector2(12, 34), Vector2(632, 14))
	var share := clampf(float(_last.hp[s]) / side.health, 0.0, 1.0)
	var color := Color("66f2cd") if s == 0 else Color("ff5a44")
	draw_rect(track, Color(color, 0.16))
	# Both bars shrink towards the middle of the screen's edge.
	var full := Rect2(track.position + Vector2(track.size.x * (1.0 - share) if s == 1 else 0.0, 0), Vector2(track.size.x * share, track.size.y))
	draw_rect(full, color)
	if _last.shield[s] > 0:
		var wide := track.size.x * minf(1.0, float(_last.shield[s]) / side.health)
		draw_rect(Rect2(Vector2(track.end.x - wide if s == 1 else track.position.x, track.end.y - 5), Vector2(wide, 5)), Color("f0c88a"))
	var line := Rect2(box.position + Vector2(44, 2), Vector2(568, 32))
	badge(box.position + Vector2(24 if s == 0 else 632, 18), side.main, 13)
	var left := HORIZONTAL_ALIGNMENT_LEFT
	var right := HORIZONTAL_ALIGNMENT_RIGHT
	words(line, _names[s], 21, TEXT, left if s == 0 else right, true)
	var health := "%d / %d%s" % [maxi(0, _last.hp[s]), side.health, Say.put("   盾 %d", _last.shield[s]) if _last.shield[s] else ""]
	words(line, health, 20, TEXT, right if s == 0 else left)
	if Words.Wuxing.is_countering(side.main, result.sides[1 - s].main):
		words(Rect2(box.position + Vector2(0, 60), Vector2(box.size.x, 30)), Say.put("「%s」克「%s」，%s字多打三成", [side.main, result.sides[1 - s].main, side.main]), 18, GOLD, left if s == 0 else right)


func _draw_report() -> void:
	frame(REPORT, Color("0a1314f4"), GOLD if result.winner == 0 else BAD)
	var won: bool = result.winner == 0
	words(Rect2(REPORT.position + Vector2(0, 14), Vector2(REPORT.size.x, 60)), "这一场赢了" if won else "这一场输了", 42, GOLD if won else BAD, HORIZONTAL_ALIGNMENT_CENTER, true)
	words(Rect2(REPORT.position + Vector2(0, 74), Vector2(REPORT.size.x, 34)), Say.put("%.1f 秒   %s", [result.ticks / 10.0, _score]), 22, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	for s in 2:
		_draw_deeds(s, REPORT.position + Vector2(28 + s * 536, 124))


## What each character did, the busiest first.
func _draw_deeds(s: int, at: Vector2) -> void:
	words(Rect2(at, Vector2(180, 30)), _names[s], 21, GOLD if s == 0 else BAD, HORIZONTAL_ALIGNMENT_LEFT, true)
	var heads := ["伤害", "回血", "加盾", "定身"]
	for k in 4:
		words(Rect2(at + Vector2(186 + k * 80, 0), Vector2(76, 30)), heads[k], 17, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	var list: Array = result.sides[s].units.filter(func(unit: Dictionary) -> bool: return _sum(unit) > 0 or unit.word != "")
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _sum(a) > _sum(b))
	var most := maxi(1, _sum(list[0])) if list else 1
	for i in mini(list.size(), 12):
		var unit: Dictionary = list[i]
		var y := 38 + i * 40.0
		var color := Words.color(unit.element)
		draw_rect(Rect2(at + Vector2(44, y + 29), Vector2(460.0 * _sum(unit) / most, 3)), Color(color, 0.7))
		glyph(at + Vector2(20, y + 17), unit.word if unit.word else unit.piece, 33 if unit.word else 24, color if unit.word else Color(color, 0.6))
		var did := Say.put("出手 %d 次", unit.acts) if unit.word else "部件"
		var said := meaning(unit.word if unit.word else unit.piece[0])
		if said:
			words(Rect2(at + Vector2(46, y - 3), Vector2(136, 18)), said, 15, TEXT)
			words(Rect2(at + Vector2(46, y + 13), Vector2(136, 15)), did, 12, DIM)
		else:
			words(Rect2(at + Vector2(46, y), Vector2(130, 32)), did, 16, DIM)
		var deeds := [str(unit.damage), str(unit.heal), str(unit.guard), Say.put("%.1f 秒", unit.hold / 10.0)]
		var has := [unit.damage, unit.heal, unit.guard, unit.hold]
		for k in 4:
			words(Rect2(at + Vector2(186 + k * 80, y), Vector2(76, 32)), deeds[k] if has[k] else "–", 19, TEXT if has[k] else Color(DIM, 0.5), HORIZONTAL_ALIGNMENT_RIGHT)


static func _sum(unit: Dictionary) -> int:
	return unit.damage + unit.heal + unit.guard + unit.hold / 3
