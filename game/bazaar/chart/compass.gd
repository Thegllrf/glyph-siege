extends RefCounted
## Read-only, in the manual's local 416 x 405 space. No game input or tuning here.
const Say := preload("res://tongue/say.gd")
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
const NOTES := Rect2(74, 311, 330, 90) # Where the three notes stand in the other languages.

static var _rows := [] # The notes in lines, each with the number of its note, and their size.
static var _rows_of := []


static func point(index: int) -> Vector2:
	return Dial.point(CENTER, ORBIT, index)


static func hit(at: Vector2) -> int:
	for i in 5:
		if point(i).distance_to(at) <= SEAL + 5:
			return i
	return -1


## What one element does, in three lines.
static func notes(index: int) -> Array[String]:
	var from: int = Wheel.FEEDS.find(index)
	var to: int = Wheel.FEEDS[index]
	return [Say.put("%s，命中%s", [Wheel.gift(index), Wheel.TOUCHES[index]]),
		Say.put("相生  %s生%s · %s    %s生%s · %s", [Wheel.GLYPHS[from], Wheel.GLYPHS[index], Wheel.FLOWS[from],
			Wheel.GLYPHS[index], Wheel.GLYPHS[to], Wheel.FLOWS[index]]),
		Say.put("相克  为主行时对「%s」敌人伤害多 %d%%", [Wheel.GLYPHS[Wheel.BEATS[index]], roundi((Wheel.COUNTER - 1.0) * 100.0)])]


static func paint(view: Control, selected: int, counts: Array) -> void:
	var index := clampi(selected, 0, 4)
	var tone: Color = Elements.COLORS[index]
	view._label(Say.of("五行生克"), 22, 36, 27, PAPER, 210, 0.0, true)
	view._label(Say.of("点字查看"), 394, 35, 19, FADED, 154, 1.0)
	Dial.paint(view, CENTER, ORBIT, SEAL, counts, index)
	view.draw_line(Vector2(20, 304), Vector2(396, 304), Color(BRASS, 0.32), 1.2)
	view._label(Elements.GLYPHS[index], 42, 356, 40, tone, 46, 0.5, true)
	view._keycap(Elements.KEYS[index], Rect2(29, 368, 26, 26), tone)
	if Say.code != "zh":
		_long_notes(view, index)
		return
	var lines := notes(index)
	for i in 3:
		view._label(lines[i], 74, 332 + i * 29, 19, PAPER if i == 0 else FADED, 322)


## Other languages need more than a line for each note: the largest size in which all of them have room.
static func _long_notes(view: Control, index: int) -> void:
	if _rows_of != [index, Say.code]:
		_rows_of = [index, Say.code]
		var font := view.get_theme_default_font()
		for px in range(18, 10, -1):
			_rows = [px]
			var lines := notes(index)
			for i in 3:
				for row in Say.rows(font, lines[i], px, NOTES.size.x):
					_rows.append([row, i])
			if (_rows.size() - 1) * (px + 2) <= NOTES.size.y:
				break
	var pitch: float = minf(27.0, NOTES.size.y / (_rows.size() - 1))
	for i in range(1, _rows.size()):
		view._label(_rows[i][0], NOTES.position.x, NOTES.position.y + pitch * i - 4.0, _rows[0], PAPER if _rows[i][1] == 0 else FADED, NOTES.size.x + 4.0)
