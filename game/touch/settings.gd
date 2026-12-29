extends "res://touch/page.gd"
## The settings. See setup/panel.gd, which has the rows and does the work.

const Options := preload("res://setup/options.gd")
const Setup := preload("res://setup/panel.gd")
const Doors := preload("res://credits/doors.gd")
const Picker := preload("res://tongue/picker.gd")

var credits: Control
var _tracks := {}


func _open() -> bool:
	return _app.menu.setup.is_visible_in_tree() and not credits.visible


func _paint() -> void:
	_veil(0.97)
	_text("设置", _left, 88, 72, PAPER, 0.0, true)
	_stamp("调校", Vector2(_left + 166, 24))
	draw_line(Vector2(_left, 118), Vector2(_right, 118), HAIR, 2)
	# On a phone the page around the game has the full screen.
	var rows: Array = Setup.ROWS.filter(func(row: Dictionary) -> bool: return row.id != "full")
	var half := ceili(rows.size() / 2.0)
	var wide := (_right - _left - 60) * 0.5
	for i in rows.size():
		_row(rows[i], Vector2(_left + (i / half) * (wide + 60), 142 + (i % half) * minf(196.0, 600.0 / half)), wide)
	var y := _low - 116
	_button("reset", Rect2(_left, y, 300, 112), "恢复默认")
	_button("credits", Rect2(_left + 320, y, 300, 112), "制作名单")
	_button("done", Rect2(_right - 400, y, 400, 112), "完成", true, true, 46)


func _row(row: Dictionary, at: Vector2, wide: float) -> void:
	_text(row.name, at.x, at.y + 32, 34, PAPER, 0.0, true)
	if row.id == "aim":
		_text(Setup.THUMB, at.x + _wide(row.name, 34, true) + 24, at.y + 31, SMALL, FADED, 0.0, false, wide - 110)
	if row.has("door"):
		_button(row.id, Rect2(at.x, at.y + 48, wide, KEY), Picker.Say.LIST[Picker.Say.number(Picker.Say.code)][1] + "  ›")
		return
	var value: int = Options.values[row.id]
	if row.has("values"):
		var count: int = row.values.size()
		var each := minf(230.0, (wide - (count - 1) * 12.0) / count)
		for k in count:
			_button("%s:%d" % [row.id, k], Rect2(at.x + k * (each + 12), at.y + 48, each, KEY), row.names[k], row.values[k] == value)
		return
	var track := Rect2(at.x + 20, at.y + 48, wide - 170, KEY)
	_boxes[row.id] = track.grow_individual(20, 0, 20, 0)
	_tracks[row.id] = track
	var middle := track.get_center().y
	draw_rect(Rect2(track.position.x, middle - 7, track.size.x, 14), Color("2a3430"))
	draw_rect(Rect2(track.position.x, middle - 7, track.size.x * value / 100.0, 14), BRASS)
	var knob := Vector2(track.position.x + track.size.x * value / 100.0, middle)
	draw_circle(knob, 30, BRASS if _down != row.id else PAPER, true, -1, true)
	draw_circle(knob, 30, INK, false, 3, true)
	_text(str(value) if value else "静音", at.x + wide, middle + 14, 42, PAPER, 1.0)


func _slide(key: String, at: Vector2) -> void:
	if _tracks.has(key):
		var track: Rect2 = _tracks[key]
		_app.menu.setup._change(key, clampi(snappedi(roundi((at.x - track.position.x) / track.size.x * 100), 5), 0, 100))


func _act(key: String) -> void:
	match key:
		"reset": _app.menu.setup._reset()
		"credits": credits.open()
		"done": _app.menu.setup.hide()
		"tongue": Picker.open(self)
		_:
			if ":" in key:
				var id := key.get_slice(":", 0)
				for row: Dictionary in Setup.ROWS:
					if row.id == id:
						_app.menu.setup._change(id, row.values[int(key.get_slice(":", 1))])
