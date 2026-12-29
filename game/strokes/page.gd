extends Control
## The page 永字八法: 永 on a sheet of paper, stroke by stroke, and beside it what each stroke gives.
## It lies over the title or the battle report, every change is saved at once.

signal cue(id: String)
signal closed()

const Strokes := preload("res://strokes/strokes.gd")
const Book := preload("res://strokes/book.gd")
const Ink := preload("res://strokes/ink.gd")
const Say := preload("res://tongue/say.gd")
const Flow := preload("res://setup/flow.gd")
const SONG := preload("res://fonts/serif.tres")
const FRAME := Vector2(1600, 900)
const NIGHT := Color("081011")
const PANEL := Color("121d1e")
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")
const HAIR := Color("655b43")
const INK := Color("0d1718")
const CINNABAR := Color("a53c28")
const JADE := Color("82e6ba")
const LOSS := Color("ff9a80")

const SHEET := Rect2(64, 64, 720, 720)
const LEFT := 850.0
const RIGHT := 1536.0
const PLATE := Vector2(336, 88)
const FIRST := 206.0
const PITCH := Vector2(350, 96)
const DETAIL := Rect2(850, 598, 686, 94)
const LEARN := Rect2(850, 704, 420, 76)
const BACK := Rect2(1284, 704, 252, 76)
const SWITCH := Rect2(850, 792, 252, 68)
const ALL := Rect2(1116, 792, 200, 68)
const DONE := Rect2(1330, 792, 206, 68)
## The old name of each stroke stands beside it, as in a copybook.
const NAMES := {"点": Vector2(656, 150), "横": Vector2(236, 352), "竖": Vector2(444, 600), "钩": Vector2(338, 842), "提": Vector2(90, 500),
	"长撇": Vector2(196, 652), "短撇": Vector2(886, 288), "捺": Vector2(846, 660)}
const SEAL := Rect2(852, 902, 72, 72)
const WRITING := 0.55 # Seconds for one stroke.

var _chosen := "点"
var _under := ""
var _fresh := "" # The stroke that is being written.
var _share := 1.0
var _stamp := 1.0 # The seal comes down when 永 is whole.
var _sure := false # 全部收回 asks once more.
var _no := 0.0 # Shakes the price after a refusal.
var _time := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	process_mode = PROCESS_MODE_ALWAYS # Also over the report, where the game stands still.
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func open() -> void:
	Book.load_once()
	_chosen = _next()
	_fresh = ""
	_share = 1.0
	_stamp = 1.0
	_sure = false
	show()
	queue_redraw()


func close() -> void:
	hide()
	closed.emit()


## The first one that can be practised now, in the order of writing. The lowest level comes first.
static func _next() -> String:
	var ids := Strokes.ids()
	var able := ids.filter(Book.can)
	var least: String = able[0] if able else ids[0]
	for id: String in able:
		if Book.level(id) < Book.level(least):
			least = id
	return least


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_no = maxf(0.0, _no - delta * 3.0)
	if _share < 1.0:
		_share = minf(1.0, _share + delta / WRITING)
	elif _stamp < 1.0:
		var before := _stamp
		_stamp = minf(1.0, _stamp + delta / 0.35)
		if before < 0.6 and _stamp >= 0.6:
			cue.emit("edict_strike")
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
	if side or down:
		_choose(Strokes.ids()[posmod(Strokes.ids().find(_chosen) + side + down * 2, Strokes.LIST.size())])
	elif event.echo:
		return
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		press("learn")
	elif event.keycode == KEY_BACKSPACE:
		press("back")
	elif event.keycode == KEY_B:
		press("switch")
	elif event.keycode == KEY_R:
		press("all")
	elif event.keycode in [KEY_ESCAPE, KEY_5, KEY_KP_5]:
		press("done")


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	accept_event()
	var at: Vector2 = event.position * FRAME / size
	_under = _find(at)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if _under else CURSOR_ARROW
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _under:
		press(_under)


## What lies under a point: a stroke, on the sheet or as a plate, or a button.
func _find(at: Vector2) -> String:
	for button: Array in [["learn", LEARN], ["back", BACK], ["switch", SWITCH], ["all", ALL], ["done", DONE]]:
		if button[1].has_point(at):
			return button[0]
	for i in Strokes.LIST.size():
		if plate(i).has_point(at):
			return Strokes.LIST[i].id
	return Ink.at((at - SHEET.position) * 1000.0 / SHEET.size.x) if SHEET.has_point(at) else ""


static func plate(i: int) -> Rect2:
	return Rect2(Vector2(LEFT, FIRST) + Vector2(i % 2, i / 2) * PITCH, PLATE)


func press(id: String) -> void:
	var sure := _sure
	_sure = false
	match id:
		"learn": _learn()
		"back":
			cue.emit("start" if Book.undo(_chosen) else "hit")
			_share = 1.0
		"switch":
			Book.leave_out(not Book.plain)
			cue.emit("start")
		"all":
			if Book.total() == 0:
				cue.emit("hit")
			elif sure:
				Book.clear()
				_share = 1.0
				cue.emit("coin")
			else:
				_sure = true
				cue.emit("start")
		"done":
			cue.emit("start")
			close()
		_: _choose(id)
	queue_redraw()


func _choose(id: String) -> void:
	_sure = false
	if id != _chosen:
		_chosen = id
		cue.emit("start")


func _learn() -> void:
	var whole := Book.is_whole()
	if not Book.practise(_chosen):
		_no = 1.0
		cue.emit("hit")
		return
	_fresh = _chosen
	_share = 0.0
	if Book.is_whole() and not whole:
		_stamp = 0.0
	cue.emit("evolve")


## `most` lines, and `narrow` in the place of `room`, are for the other languages.
func _label(text: String, x: float, y: float, px: int, tint: Color, align := 0.0, song := false, room := 0.0, most := 1, narrow := 0.0) -> float:
	var font: Font = SONG if song else get_theme_default_font()
	text = Say.of(text)
	if not Flow.han() and maxf(room, narrow) > 0.0:
		return Flow.write(self, font, text, Vector2(x, y), px, narrow if narrow else room, tint, align, most)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while room > 0.0 and wide > room and px > 14:
		px -= 1
		wide = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(x - wide * align, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	return wide


func _plate(r: Rect2, base: Color, edge: Color, cut := 10.0, wide := 1.5) -> void:
	var a := r.position
	var b := r.end
	var shape := PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut),
		b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)])
	draw_colored_polygon(shape, base)
	shape.append(shape[0])
	draw_polyline(shape, edge, wide, true)


func _draw() -> void:
	if has_meta(&"away"): # On a phone, see touch/touch.gd.
		return
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	draw_rect(Rect2(Vector2.ZERO, FRAME), NIGHT)
	_paper()
	_head()
	for i in Strokes.LIST.size():
		_stroke(i)
	_detail()
	_buttons()


func _paper() -> void:
	draw_rect(SHEET.grow(16), Color("0e1819"))
	draw_rect(SHEET.grow(16), HAIR, false, 1.5)
	draw_rect(SHEET.grow(7), BRASS, false, 1.5)
	Ink.sheet(self, SHEET)
	Ink.paint(self, SHEET, Book.levels, _fresh, smoothstep(0.0, 1.0, _share))
	var scale := SHEET.size.x / 1000.0
	for i in Strokes.LIST.size():
		var stroke: Dictionary = Strokes.LIST[i]
		var here: bool = stroke.id == _chosen
		var at: Vector2 = SHEET.position + NAMES[stroke.id] * scale
		draw_circle(at, 19.0, Color(CINNABAR, 0.92 if here else 0.0), true, -1, true)
		draw_circle(at, 19.0, Color(CINNABAR, 0.9 if here else 0.45), false, 1.5, true)
		_label(stroke.way, at.x, at.y + 9, 25, Color("fff4d2") if here else Color(CINNABAR, 0.85), 0.5, true)
	for id: String in Strokes.ids():
		if id == _chosen or id == _under:
			var beat := 0.75 + 0.25 * sin(_time * 4.0) if id == _chosen else 0.5
			draw_polyline(Ink.closed(Ink.placed(id, SHEET)), Color(Color("d8492e"), beat), 3.0, true)
	_seal(scale)
	# The five tones of the ink are the five levels.
	for i in Strokes.MOST:
		var x := SHEET.position.x + 288 + i * 92.0
		var box := Rect2(x, 814, 40, 40)
		draw_texture_rect_region(Ink.PAPER, box, Rect2(0, 0, 40, 40))
		for strength: float in Ink.PASSES[i + 1]:
			draw_rect(box.grow(-5), Color(Ink.tone(i + 1), strength))
		draw_rect(box, HAIR, false, 1.0)
		if Flow.han() or Say.code == "ja":
			_label(Say.sign_of(Strokes.TONES[i]), x + 47, 844, 27, FADED, 0.0, true)
		else:
			var tone := Say.word(Strokes.TONES[i])
			var font := get_theme_default_font()
			draw_string(font, Vector2(x + 44, 840), tone, HORIZONTAL_ALIGNMENT_LEFT, -1, Say.fit(font, tone, 18, 46, 10), FADED)
	_label("墨分五色，一层比一层深", SHEET.position.x, 843, 23, FADED, 0.0, false, 0.0, 2, 272)


## 永 is whole: the seal of the teacher. Before that it is only an empty square.
func _seal(scale: float) -> void:
	var box := Rect2(SHEET.position + SEAL.position * scale, SEAL.size * scale)
	if not Book.is_whole():
		return
	var way := smoothstep(0.0, 0.6, _stamp)
	var grown := lerpf(2.4, 1.0, way)
	draw_set_transform(box.get_center() * size / FRAME, -0.06, size / FRAME * grown)
	var half := box.size * 0.5
	draw_rect(Rect2(-half, box.size), Color(CINNABAR, way * 0.95))
	draw_rect(Rect2(-half + Vector2.ONE * 3, box.size - Vector2.ONE * 6), Color(Color("f3e6c8"), way * 0.8), false, 1.2)
	for i in 4:
		var at := Vector2(half.x * (0.42 if i < 2 else -0.42), half.y * (-0.38 if i % 2 == 0 else 0.42))
		_label("永字八法"[i], at.x, at.y + 7, 20, Color(Color("f7ead0"), way), 0.5, true)
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)


func _head() -> void:
	var ink := str(Book.ink())
	var wide := _label(ink, RIGHT, 118, 50, BRASS, 1.0, true)
	_label("永字八法", LEFT, 116, 58, PAPER, 0.0, true, 0.0, 1, RIGHT - LEFT - wide - 80)
	if Flow.han():
		_label("墨", RIGHT - wide - 16, 114, 32, FADED, 1.0, true)
	Ink.drop(self, Vector2(RIGHT - wide - (72 if Flow.han() else 34), 98), 44)
	var words := "每打一局都有墨，输了也有。练成的笔画，守核时一直有用。"
	var tint := FADED
	if Book.plain:
		words = "加成关着：下一局和没练过一样。墨照样有。"
		tint = LOSS
	elif Book.is_whole():
		words = "八笔齐全：守核开局先送一件道具，三选一。"
		tint = JADE
	elif Book.total() > 0:
		var left := Book.levels.values().count(0)
		words = Say.put("再练 %d 笔凑齐「永」字，守核开局就送一件道具。", left)
	_label(words, LEFT, 162, 24, tint, 0.0, false, RIGHT - LEFT, 2)
	draw_line(Vector2(LEFT, 184), Vector2(RIGHT, 184), HAIR, 1.5)


func _stroke(i: int) -> void:
	var id: String = Strokes.LIST[i].id
	var level := Book.level(id)
	var r := plate(i)
	var here := id == _chosen
	var hot := id == _under
	_plate(r, Color("22302d") if here else Color("1a2728") if hot else PANEL, BRASS if here or hot else HAIR, 10.0, 2.5 if here else 1.5)
	var a := r.position
	if Flow.han():
		_label(Say.sign_of(id), a.x + 48, a.y + 55 if id.length() == 1 else a.y + 52, 42 if id.length() == 1 else 30, PAPER if level else FADED, 0.5, true)
	else: # The stroke as it is written, and what it is called.
		draw_string(SONG, a + Vector2(4, 45 if id.length() == 1 else 40), id, HORIZONTAL_ALIGNMENT_CENTER, 86, 38 if id.length() == 1 else 28, PAPER if level else FADED)
		Flow.write(self, get_theme_default_font(), Say.word(id), a + Vector2(47, 73), 16, 80, PAPER if level else FADED, 0.5, 2, 11)
	draw_line(a + Vector2(92, 16), a + Vector2(92, 72), HAIR, 1.0)
	var gives := Strokes.text(Strokes.sum(id, level), true)
	_label(gives if gives else Strokes.text(Strokes.of(id).gives[0], true), a.x + 108, a.y + 36, 23, (FADED if Book.plain else PAPER) if gives else Color(FADED, 0.6), 0.0, false, 214, 2)
	for k in Strokes.MOST:
		var at := a + Vector2(118 + k * 25, 62)
		var gem := PackedVector2Array([at + Vector2(0, -9), at + Vector2(9, 0), at + Vector2(0, 9), at + Vector2(-9, 0)])
		if k < level:
			draw_colored_polygon(gem, BRASS)
		draw_polyline(Ink.closed(gem), BRASS if k < level else HAIR, 1.3, true)
	var cost := Book.cost(id)
	if cost < 0:
		_label("练满", r.end.x - 16, a.y + 71, 23, BRASS, 1.0, false, 0.0, 1, 88)
	else:
		_label(Say.put("%d 墨", cost), r.end.x - 16, a.y + 71, 23, JADE if Book.can(id) else Color(FADED, 0.7), 1.0, false, 0.0, 1, 88)


func _detail() -> void:
	var stroke := Strokes.of(_chosen)
	var level := Book.level(_chosen)
	var name := "%s · %s" % [Say.word(stroke.id), stroke.way]
	if not Flow.han(): # The old name of the stroke says nothing there.
		name = "%s  %s" % [stroke.id, Say.word(stroke.id)]
	var wide := _label(name, LEFT, DETAIL.position.y + 34, 32, PAPER, 0.0, true, 0.0, 1, 280)
	_label(stroke.about, LEFT + wide + 20, DETAIL.position.y + 32, 24, FADED, 0.0, false, RIGHT - LEFT - wide - 20, 2)
	var words := "已经练满，是最浓的焦墨"
	if level < Strokes.MOST:
		words = Say.put("下一层%s墨：%s", [Strokes.TONES[level], Strokes.text(stroke.gives[level])])
	_label(words, LEFT, DETAIL.position.y + 76, 27, BRASS, 0.0, false, RIGHT - LEFT, 2)


func _buttons() -> void:
	var cost := Book.cost(_chosen)
	var short := cost - Book.ink()
	var words := "练满了" if cost < 0 else Say.put("练一笔   −%d 墨", cost) if short <= 0 else Say.put("还差 %d 墨", short)
	var learn := LEARN
	learn.position.x += sin(_no * 24.0) * 7.0 * _no
	_button("learn", learn, words, "Enter", cost >= 0 and short <= 0, true, LOSS if short > 0 and cost >= 0 else FADED)
	_button("back", BACK, "退一层", "", Book.level(_chosen) > 0)
	_button("switch", SWITCH, "加成：关" if Book.plain else "加成：开", "B", true)
	_button("all", ALL, "再按一次" if _sure else "全部退回", "R", Book.total() > 0)
	_button("done", DONE, "完成", "Esc", true)


func _button(id: String, r: Rect2, text: String, key: String, usable: bool, strong := false, off := Color("88928a")) -> void:
	var hot := _under == id and usable
	var fill := Color("1e2a2a")
	var ink := BRASS
	if not usable:
		fill = Color("141e1f")
		ink = off
	elif strong:
		fill = Color("ffdda0") if hot else BRASS
		ink = INK
	elif id == "switch" and Book.plain or id == "all" and _sure:
		fill = CINNABAR.lightened(0.12) if hot else CINNABAR
		ink = Color("fff4d2")
	elif hot:
		fill = Color("38433b")
	_plate(r, fill, BRASS if usable and (strong or hot) else HAIR, 10.0)
	var px := 30 if strong else 25
	var y := r.get_center().y + px * 0.36
	if key == "":
		_label(text, r.get_center().x, y, px, ink, 0.5, false, 0.0, 2, r.size.x - 28)
		return
	var cap := Rect2(r.end.x - 18 - (80 if key == "Enter" else 52 if key == "Esc" else 34), r.get_center().y - 17, 80 if key == "Enter" else 52 if key == "Esc" else 34, 34)
	_label(text, (r.position.x + cap.position.x) * 0.5 + 4, y, px, ink, 0.5, false, 0.0, 2, cap.position.x - r.position.x - 22)
	draw_rect(cap, Color(ink, 0.7), false, 1.25)
	_label(key, cap.get_center().x, cap.position.y + 25, 21, ink, 0.5)
