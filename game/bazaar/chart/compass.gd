extends RefCounted
## Read-only, in the manual's local 416 x 405 space. No game input or tuning here.
const Dial := preload("res://five/dial.gd")
const Wheel := preload("res://five/wheel.gd")
const Elements := preload("res://phases/elements.gd")
const Forge := preload("res://core/drive/forge.gd")

const CENTER := Vector2(208, 180)
const ORBIT := 96.0
const SEAL := 29.0
const PAPER := Color("f4eedf")
const BRASS := Color("e3bf7c")
const FADED := Color("b1bcb4")


static func point(index: int) -> Vector2:
	return Dial.point(CENTER, ORBIT, index)


static func hit(at: Vector2) -> int:
	for i in 5:
		if point(i).distance_to(at) <= SEAL + 5:
			return i
	return -1


## What one element does, in three lines.
static func notes(index: int) -> Array[String]:
	var give: Array = Wheel.GIVES[index]
	var each := "每 5 枚%s +1" % Wheel.NAMES[index] if give[0] == "max_hp" else "每枚%s +%s" % [Wheel.NAMES[index],
		str(int(give[1])) if give[0] in Wheel.WHOLE_NUMBERS else "%d%%" % roundi(give[1] * 100.0)]
	var from: int = Wheel.FEEDS.find(index)
	var to: int = Wheel.FEEDS[index]
	return ["%s，为主行时命中%s" % [each, Wheel.TOUCHES[index]],
		"相生  %s生%s · %s    %s生%s · %s" % [Wheel.GLYPHS[from], Wheel.GLYPHS[index], Wheel.FLOWS[from],
			Wheel.GLYPHS[index], Wheel.GLYPHS[to], Wheel.FLOWS[index]],
		"相克  为主行时对「%s」敌人伤害多 %d%%" % [Wheel.GLYPHS[Wheel.BEATS[index]], roundi((Wheel.COUNTER - 1.0) * 100.0)]]


static func paint(view: Control, selected: int, counts: Array) -> void:
	var index := clampi(selected, 0, 4)
	var tone: Color = Elements.COLORS[index]
	view._label("五行生克", 22, 36, 27, PAPER, 145, 0.0, true)
	view._label("点字查看", 394, 35, 19, FADED, 154, 1.0)
	Dial.paint(view, CENTER, ORBIT, SEAL, counts, index)
	view.draw_line(Vector2(20, 304), Vector2(396, 304), Color(BRASS, 0.32), 1.2)
	view._label(Elements.GLYPHS[index], 42, 356, 40, tone, 46, 0.5, true)
	view._keycap(Elements.KEYS[index], Rect2(29, 368, 26, 26), tone)
	var lines := notes(index)
	for i in 3:
		view._label(lines[i], 74, 332 + i * 29, 19, PAPER if i == 0 else FADED, 322)
