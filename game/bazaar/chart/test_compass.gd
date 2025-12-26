extends SceneTree

const Chart := preload("res://bazaar/chart/compass.gd")
const Forge := preload("res://core/drive/forge.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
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
	_check(Forge.COST == 3, "cost matching the combat HUD")
	for n in Chart.CLOCKWISE.size():
		var i: int = Chart.CLOCKWISE[n]
		var element: String = Elements.GLYPHS[i]
		var p := Chart.point(i)
		var cap := Chart._cap(p)
		_check(Chart.hit(p) == i and Chart.hit(cap.get_center()) == i, "select seal or key " + element)
		_check(Rect2(16, 50, 384, 269).encloses(cap), "key inside chart " + element)
		_check(OS.get_keycode_string(Forge.HOTKEYS[i]) == Elements.KEYS[i], "combat hotkey " + element)
		var rival := Chart.target(i)
		_check(Chart.CLOCKWISE[(n + 2) % 5] == rival, "arrow forms a star " + element)
		_check(Wuxing.hit(1, element, Elements.GLYPHS[rival]) > 1, "increased damage " + element)
	print("Compass checks: ", failures, " failed")
	quit(1 if failures else 0)
