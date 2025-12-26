extends RefCounted
## Read-only, in the manual's local 416 x 405 space. No game input or tuning here.
const Elements := preload("res://phases/elements.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
const Forge := preload("res://core/drive/forge.gd")

const CENTER := Vector2(208, 193)
const ORBIT := 105.0
const SEAL := 27.0
const CLOCKWISE := [0, 2, 1, 3, 4] # The cycle of generation places each counter two steps ahead.
const INK := Color("0d1718")
const PAPER := Color("f4eedf")
const BRASS := Color("e3bf7c")
const FADED := Color("b1bcb4")


static func point(index: int) -> Vector2:
	return (CENTER + Vector2.UP.rotated(TAU * CLOCKWISE.find(index) / 5.0) * ORBIT).round()


static func _cap(p: Vector2) -> Rect2:
	var side := -1 if p.x < CENTER.x else 1
	return Rect2(p + Vector2(side * 53 - 14, -14), Vector2(28, 28))


static func hit(at: Vector2) -> int:
	for i in CLOCKWISE:
		var p := point(i)
		if p.distance_squared_to(at) <= (SEAL + 5) ** 2 or _cap(p).has_point(at):
			return i
	return -1


static func target(index: int) -> int:
	return Elements.GLYPHS.find(Wuxing.COUNTERS[Elements.GLYPHS[index]])


static func _dial(view: Control) -> void:
	view.draw_circle(CENTER, ORBIT, Color(BRASS, 0.035), true, -1, true)
	for radius: float in [ORBIT, ORBIT - 10]:
		view.draw_circle(CENTER, radius, Color(BRASS, 0.27), false, 1.1, true)
	for step in 60:
		var ray := Vector2.UP.rotated(TAU * step / 60.0)
		var major := step % 6 == 0
		view.draw_line(CENTER + ray * (96 if major else 100), CENTER + ray * 104,
			Color(BRASS, 0.65 if major else 0.32), 2.0 if major else 1.0, true)
	view.draw_circle(CENTER, 5, Color(BRASS, 0.45), false, 1.0, true)
	view.draw_circle(CENTER, 2, BRASS, true, -1, true)


static func _arrow(view: Control, i: int, focus: bool) -> void:
	var a := point(i)
	var b := point(target(i))
	var ray := a.direction_to(b)
	var start := a + ray * SEAL
	var tip := b - ray * (SEAL + 10)
	var foot := tip - ray * (15 if focus else 12)
	var edge := ray.orthogonal() * (7 if focus else 5)
	var ink: Color = Elements.COLORS[i] if focus else Color("9b9275")
	if focus:
		view.draw_line(start, foot, INK, 9, true)
		view.draw_line(start, foot, Color(ink, 0.18), 7, true)
	view.draw_line(start, foot, ink, 3.0 if focus else 1.6, true)
	view.draw_colored_polygon(PackedVector2Array([tip, foot + edge, foot - edge]), ink)


static func _seal(view: Control, i: int, selected: int) -> void:
	var p := point(i)
	var tone: Color = Elements.COLORS[i]
	var focus := i == selected
	var stroke := INK if focus else tone
	if focus or i == target(selected):
		for n in 4:
			var angle := n * PI * 0.5
			view.draw_arc(p, SEAL + 4, angle + 0.17, angle + 1.40, 12, tone, 2.4 if focus else 1.2, true)
	view.draw_circle(p, SEAL, tone if focus else INK.lerp(tone, 0.09), true, -1, true)
	view.draw_circle(p, SEAL, tone, false, 1.6, true)
	view.draw_circle(p, SEAL - 4, Color(stroke, 0.5), false, 1.0, true)
	view._label(Elements.GLYPHS[i], p.x, p.y + 11, 31, stroke, 44, 0.5, true)
	var r := _cap(p)
	view.draw_rect(r, tone if focus else INK.lerp(tone, 0.07))
	view.draw_rect(r, Color(tone, 0.7), false, 1.1)
	view._label(Elements.KEYS[i], r.get_center().x, p.y + 7, 20, stroke, 24, 0.5)


static func paint(view: Control, selected: int) -> void:
	var index := clampi(selected, 0, 4)
	var rival := target(index)
	var tone: Color = Elements.COLORS[index]
	view._label("五行相克", 22, 36, 27, PAPER, 145, 0.0, true)
	view._label("点字查看技能", 394, 35, 19, FADED, 154, 1.0)
	for y in [49, 320]:
		view.draw_line(Vector2(20, y), Vector2(396, y), Color(BRASS, 0.32), 1.2)
	_dial(view)
	for i in CLOCKWISE:
		if i != index:
			_arrow(view, i, false)
	_arrow(view, index, true)
	for i in CLOCKWISE:
		_seal(view, i, index)
	view._label(Elements.GLYPHS[index], 38, 354, 29, tone, 36, 0.5, true)
	view._label("克", 76, 353, 23, PAPER, 28, 0.5, true)
	view._label(Elements.GLYPHS[rival], 114, 354, 29, Elements.COLORS[rival], 36, 0.5, true)
	view._label("空格施放  ·  消耗 %d 枚%s令" % [Forge.COST, Elements.GLYPHS[index]], 394, 352, 20, FADED, 240, 1.0)
	view._label(Forge.SKILLS[index], 22, 387, 23, PAPER, 372)
