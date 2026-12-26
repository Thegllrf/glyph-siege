extends SceneTree

const Chart := preload("res://bazaar/chart/compass.gd")
const Forge := preload("res://core/drive/forge.gd")
const Wheel := preload("res://five/wheel.gd")
const Elements := preload("res://phases/elements.gd")

var failures := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	_check(Chart.hit(Chart.CENTER) == -1, "empty centre")
	_check(Chart.hit(Vector2(-1, -1)) == -1, "outside the chart")
	_check(Elements.GLYPHS == Forge.ELEMENTS, "same elemental order as the battle")
	for n in 5:
		var i: int = Chart.Dial.CLOCKWISE[n]
		var element: String = Elements.GLYPHS[i]
		var p := Chart.point(i)
		_check(Chart.hit(p) == i, "select seal " + element)
		_check(Rect2(16, 44, 384, 256).encloses(Rect2(p - Vector2.ONE * Chart.SEAL, Vector2.ONE * Chart.SEAL * 2)), "inside the chart " + element)
		_check(OS.get_keycode_string(Forge.HOTKEYS[i]) == Elements.KEYS[i], "hotkey " + element)
		_check(Chart.Dial.CLOCKWISE[(n + 1) % 5] == Wheel.FEEDS[i], "the circle is 相生 " + element)
		_check(Chart.Dial.CLOCKWISE[(n + 2) % 5] == Wheel.BEATS[i], "the star is 相克 " + element)
		var lines := Chart.notes(i)
		_check(lines.size() == 3 and Wheel.TOUCHES[i] in lines[0] and Wheel.FLOWS[i] in lines[1]
			and Wheel.GLYPHS[Wheel.BEATS[i]] in lines[2], "notes on " + element)
	_check(Chart.notes(0)[0].begins_with("每枚伤害 +2%") and Chart.notes(1)[0].begins_with("每 5 枚机体耐久 +1")
		and Chart.notes(4)[0].begins_with("每枚核心耐久 +3"), "The numbers of the rule")
	print("Compass checks: ", failures, " failed")
	quit(1 if failures else 0)
