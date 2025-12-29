extends Control
## The settings page. It lies over the title or the pause menu, writes into options.gd, and every
## change is applied and saved at once. `changed` tells the main scene what else has to follow.
signal changed(what: String)

const Options := preload("res://setup/options.gd")
const Touch := preload("res://touch/touch.gd")
const Say := preload("res://tongue/say.gd")
const Flow := preload("res://setup/flow.gd")
const FRAME := Vector2(1600, 900)
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")
const HAIR := Color("655b43")
const INK := Color("0d1718")
const CINNABAR := Color("a53c28")
const PAGE := Rect2(340, 90, 920, 720)
const ROWS := [
	{"id": "music", "name": "音乐音量"},
	{"id": "sound", "name": "音效音量"},
	{"id": "quality", "name": "画面质量", "values": [-1, 0, 1, 2], "names": ["自动", "高", "中", "低"]},
	{"id": "full", "name": "全屏", "values": [0, 1], "names": ["关", "开"]},
	{"id": "shake", "name": "镜头震动", "values": [0, 1], "names": ["关", "开"]},
	{"id": "numbers", "name": "伤害数字", "values": [0, 1], "names": ["关", "开"]},
	{"id": "aim", "name": "瞄准", "values": [0, 1], "names": ["自动", "手动"]},
	{"id": "tongue", "name": "语言", "door": true}, # Leads to a page of its own, tongue/picker.gd.
]
const NOTES := {
	"music": "战斗和商店的配乐。", "sound": "开火、爆炸和提示音。",
	"quality": "自动：帧数跟不上时降低 3D 清晰度，文字始终清晰。", "full": "窗口和全屏之间切换。",
	"shake": "爆炸、受击和巨型敌人倒下时的震动。", "numbers": "打中敌人、机甲和核心受伤时跳出的数字。",
	"aim": "手动：鼠标指哪打哪，按住左键开火。战斗中按 T 随时切换。",
	"tongue": "界面和说明的语言。机甲上的字不变。",
}
const THUMB := "手动：右手拖动瞄准，推得远一点就开火。" # The note for "aim" on a phone.
const FIRST := 246.0 # The middle of the first row.
const PITCH := 53.0
const VALUES := Rect2(700, 0, 500, 44) # x and width of every control, and its height.
const TRACK := Rect2(712, 0, 400, 8)
const RESET := Rect2(400, 720, 220, 56)
const DONE := Rect2(940, 720, 260, 56)

var _song: Font = preload("res://fonts/serif.tres")
var _row := 0
var _drag := -1 # The volume that follows the mouse.
var _under := "" # The button under the mouse.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(preload("res://credits/doors.gd").new())


func open() -> void:
	# The system has its own ways to leave the full screen.
	if DisplayServer.get_name() != "headless":
		Options.values.full = int(Options.is_full())
	_row = 0
	_drag = -1
	show()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or event.keycode == KEY_M or event.meta_pressed or event.ctrl_pressed or event.alt_pressed:
		return
	# The page below must not hear anything.
	get_viewport().set_input_as_handled()
	if not event.pressed:
		return
	var side := int(event.keycode in [KEY_RIGHT, KEY_D]) - int(event.keycode in [KEY_LEFT, KEY_A])
	var down := int(event.keycode in [KEY_DOWN, KEY_S]) - int(event.keycode in [KEY_UP, KEY_W])
	if down != 0:
		_row = posmod(_row + down, ROWS.size())
	elif side != 0:
		_step(side)
	elif event.echo:
		return
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and ROWS[_row].has("door"):
		_ask()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and ROWS[_row].has("values"):
		_step(1, true)
	elif event.keycode in [KEY_ESCAPE, KEY_O]:
		hide()
	elif event.keycode == KEY_BACKSPACE:
		_reset()
	queue_redraw()


## One step to the side. `around` goes from the last value to the first.
func _step(side: int, around := false) -> void:
	var row: Dictionary = ROWS[_row]
	if row.has("door"):
		return
	if not row.has("values"):
		_change(row.id, clampi(snappedi(Options.values[row.id], 5) + side * 5, 0, 100))
		return
	var next: int = row.values.find(Options.values[row.id]) + side
	_change(row.id, row.values[posmod(next, row.values.size()) if around else clampi(next, 0, row.values.size() - 1)])


## All languages, on a page above this one.
func _ask() -> void:
	load("res://tongue/picker.gd").open(self)


func _change(id: String, value: int) -> void:
	if Options.values[id] == value:
		return
	Options.values[id] = value
	_follow(id)


func _reset() -> void:
	var tongue: int = Options.values.tongue # Whoever cannot read the page would not find the way back.
	Options.values = Options.DEFAULTS.duplicate()
	Options.values.tongue = tongue
	_follow("all")


func _follow(what: String) -> void:
	Options.apply(get_viewport())
	Options.apply_window()
	Options.save()
	changed.emit(what)
	queue_redraw()


func _middle(row: int) -> float:
	return FIRST + row * PITCH


## The button of a row that leads to another page.
func _door(row: int) -> Rect2:
	return Rect2(VALUES.position.x, _middle(row) - VALUES.size.y * 0.5, 372, VALUES.size.y)


## The place of one of several values.
func _choice(row: int, index: int) -> Rect2:
	var count: int = ROWS[row].values.size()
	var width := 118.0
	return Rect2(VALUES.position.x + index * (width + 9), _middle(row) - VALUES.size.y * 0.5, width, VALUES.size.y)


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	accept_event()
	var at: Vector2 = event.position * FRAME / size
	var press: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_drag = -1
	_under = "reset" if RESET.has_point(at) else "done" if DONE.has_point(at) else ""
	for i in ROWS.size():
		if absf(at.y - _middle(i)) > PITCH * 0.5 or not PAGE.has_point(at) or _drag >= 0:
			continue
		_row = i
		if ROWS[i].has("door"):
			if _door(i).has_point(at):
				_under = "value"
				if press:
					_ask()
			continue
		if not ROWS[i].has("values"):
			if TRACK.grow(14).has_point(Vector2(at.x, TRACK.get_center().y)):
				_under = "value"
				if press:
					_drag = i
			continue
		for k: int in ROWS[i].values.size():
			if _choice(i, k).has_point(at):
				_under = "value"
				if press:
					_change(ROWS[i].id, ROWS[i].values[k])
	if _drag >= 0:
		_change(ROWS[_drag].id, clampi(snappedi(roundi((at.x - TRACK.position.x) / TRACK.size.x * 100), 5), 0, 100))
	elif press and _under == "reset":
		_reset()
	elif press and _under == "done":
		hide()
	mouse_default_cursor_shape = CURSOR_ARROW if _under == "" else CURSOR_POINTING_HAND
	queue_redraw()


## `room` and `most` lines are for the other languages. In Chinese all of it fits as it is.
func _label(text: String, x: float, y: float, px: int, tint: Color, align := 0.0, song := false, room := 0.0, most := 1) -> float:
	var font: Font = _song if song else get_theme_default_font()
	text = Say.of(text)
	if room > 0.0 and not Flow.han():
		return Flow.write(self, font, text, Vector2(x, y), px, room, tint, align, most)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(x - wide * align, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	return wide


func _plate(r: Rect2, base: Color, edge: Color, cut := 8.0) -> void:
	var a := r.position
	var b := r.end
	var shape := PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut),
		b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)])
	draw_colored_polygon(shape, base)
	shape.append(shape[0])
	draw_polyline(shape, edge, 1.5, true)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	draw_rect(Rect2(Vector2.ZERO, FRAME), Color("030708c8"))
	_plate(PAGE, Color("0c1516fa"), BRASS, 32)
	_plate(PAGE.grow(-8), Color("0d1718ea"), HAIR, 27)
	var wide := _label("设置", 400, 184, 58, PAPER, 0.0, true, 400)
	var seal := 532.0 if Flow.han() else 416.0 + wide # A picture in every language.
	draw_rect(Rect2(seal, 131, 33, 58), CINNABAR)
	draw_rect(Rect2(seal + 3, 134, 27, 52), Color("f6ce98"), false, 1)
	for i in 2:
		_label(Say.sign_of("调校")[i], seal + 16.5, 156 + i * 24, 21, PAPER, 0.5, true)
	_label("上下选择  ·  左右调整", 1200, 176, 21, FADED, 1.0, false, 1160 - seal, 2)
	draw_line(Vector2(400, 214), Vector2(1200, 214), HAIR, 1.5)
	for i in ROWS.size():
		_line(i)
	var key: String = ROWS[_row].id
	_label(THUMB if key == "aim" and Touch.on else NOTES[key], 400, 680, 21, FADED, 0.0, false, 800, 2)
	draw_line(Vector2(400, 700), Vector2(1200, 700), HAIR, 1.5)
	_action(RESET, "恢复默认", "", _under == "reset", false)
	_action(DONE, "完成", "Esc", _under == "done", true)


func _line(i: int) -> void:
	var row: Dictionary = ROWS[i]
	var y := _middle(i)
	var active := i == _row
	if active:
		draw_rect(Rect2(376, y - PITCH * 0.5 + 3, 848, PITCH - 6), Color("152122"))
		draw_rect(Rect2(376, y - PITCH * 0.5 + 3, 4, PITCH - 6), BRASS)
	_label(row.name, 400, y + 10, 27, PAPER if active else FADED, 0.0, true, 286)
	if row.has("values"):
		for k: int in row.values.size():
			var chosen: bool = Options.values[row.id] == row.values[k]
			_plate(_choice(i, k), BRASS if chosen else Color("1e2a2a"), BRASS if chosen or active else HAIR)
			_label(Say.word(row.names[k]), _choice(i, k).get_center().x, y + 9, 24, INK if chosen else BRASS, 0.5, false, 102)
		return
	if row.has("door"):
		_plate(_door(i), Color("1e2a2a"), BRASS if active else HAIR)
		_label(Say.LIST[Say.number(Say.code)][1] + "  ›", _door(i).get_center().x, y + 9, 24, BRASS, 0.5)
		return
	var volume: int = Options.values[row.id]
	var track := Rect2(TRACK.position.x, y - 4, TRACK.size.x, TRACK.size.y)
	draw_rect(track, Color("2a3430"))
	draw_rect(Rect2(track.position, Vector2(track.size.x * volume / 100.0, track.size.y)), BRASS)
	var p := Vector2(track.position.x + track.size.x * volume / 100.0, y)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -17), p + Vector2(13, 0), p + Vector2(0, 17), p + Vector2(-13, 0)]), PAPER if active else BRASS)
	_label(str(volume) if volume > 0 else "静音", 1200, y + 10, 28, PAPER if active else FADED, 1.0, false, 70, 2)


func _action(r: Rect2, text: String, key: String, hot: bool, solid: bool) -> void:
	var fill := Color("ffdda0") if hot and solid else BRASS if solid else Color("38433b") if hot else Color("1e2a2a")
	var ink := INK if solid else BRASS
	_plate(r, fill, BRASS if solid or hot else HAIR)
	_label(text, r.get_center().x - (34 if key else 0), r.position.y + 37, 25, ink, 0.5, false, r.size.x - (110 if key else 30), 2)
	if key:
		var cap := Rect2(r.end.x - 86, r.position.y + 12, 64, 32)
		draw_rect(cap, ink, false, 1.25)
		_label(key, cap.get_center().x, cap.position.y + 24, 20, ink, 0.5)
