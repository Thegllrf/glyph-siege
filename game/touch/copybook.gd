extends "res://touch/page.gd"
## 永字八法, from the title and from the report. See strokes/page.gd, which holds the state and does the work.

const Lesson := preload("res://strokes/page.gd")
const Slip := preload("res://strokes/slip.gd")
const Strokes := preload("res://strokes/strokes.gd")
const Book := preload("res://strokes/book.gd")
const Ink := preload("res://strokes/ink.gd")

var _lesson: Lesson
var _sheet := Rect2()


func _init(app: Node) -> void:
	super(app)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## The slip in the battle report, if there is one.
static func slip(tree: SceneTree) -> Slip:
	for record: Node in tree.get_nodes_in_group(&"report"):
		if record is Slip:
			return record
		for part in record.get_children():
			if part is Slip:
				return part
	return null


func _open() -> bool:
	_lesson = _app.menu.strokes.page
	var paper := slip(get_tree())
	if paper and paper.page.visible:
		_lesson = paper.page
	return _lesson.is_visible_in_tree()


func _moving() -> bool:
	return _lesson._share < 1.0 or _lesson._stamp < 1.0 or _lesson._no > 0.0


func _paint() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Lesson.NIGHT)
	_paper()
	var x := _sheet.end.x + 46
	var room := _right - x
	var ink := Say.put("%d 墨", Book.ink())
	if far(): # The line below it may need two.
		_text("永字八法", x, 68, 50, PAPER, 0.0, true, room - _wide(ink, 52, true) - 90)
	else:
		_text("永字八法", x, 82, 60, PAPER, 0.0, true)
	_text(ink, _right, 80, 52, BRASS, 1.0, true)
	Ink.drop(self, Vector2(_right - _wide(ink, 52, true) - 34, 62), 46)
	var words := "每局都有墨，输了也有"
	if Book.plain:
		words = "加成关着，墨照样有"
	elif Book.is_whole():
		words = "八笔齐全：守核开局送一件道具，三选一"
	elif Book.total() > 0:
		words = Say.put("再练 %d 笔凑齐「永」字，开局就送一件道具", Book.levels.values().count(0))
	_text(words, x, 122 if far() else 128, SMALL, LOSS if Book.plain else GAIN if Book.is_whole() else FADED, 0.0, false, room, 64)
	var wide := (room - 14) * 0.5
	for i in Strokes.LIST.size():
		_stroke(Strokes.LIST[i].id, Rect2(x + i % 2 * (wide + 14), 146 + i / 2 * 121, wide, 109))
	_detail(x, room)
	_keys(x, room)


func _paper() -> void:
	_sheet = Rect2(_left + 16, 34, 652, 652)
	draw_rect(_sheet.grow(8), BRASS, false, 2)
	Ink.sheet(self, _sheet)
	Ink.paint(self, _sheet, Book.levels, _lesson._fresh, smoothstep(0.0, 1.0, _lesson._share))
	_boxes["sheet"] = _sheet
	var scale := _sheet.size.x / 1000.0
	for stroke: Dictionary in Strokes.LIST:
		var here: bool = stroke.id == _lesson._chosen
		var at: Vector2 = _sheet.position + Lesson.NAMES[stroke.id] * scale
		if here:
			draw_polyline(Ink.closed(Ink.placed(stroke.id, _sheet)), Color("d8492e"), 4.0, true)
		draw_circle(at, 25.0, Color(CINNABAR, 0.92 if here else 0.0), true, -1, true)
		draw_circle(at, 25.0, Color(CINNABAR, 0.9 if here else 0.45), false, 2.0, true)
		_text(stroke.way, at.x, at.y + 11, SMALL, Color("fff4d2") if here else Color(CINNABAR, 0.85), 0.5, true)
	if Book.is_whole():
		var seal := Rect2(_sheet.position + Lesson.SEAL.position * scale, Vector2(68, 68))
		draw_rect(seal, Color(CINNABAR, smoothstep(0.0, 0.6, _lesson._stamp)))
		_text("永", seal.get_center().x, seal.position.y + 51, 48, PAPER, 0.5, true)


func _stroke(id: String, box: Rect2) -> void:
	_boxes[id] = box
	var level := Book.level(id)
	var here: bool = id == _lesson._chosen
	_plate(box, Color("2a3b37") if here else PLATE, BRASS if here else HAIR, 12, 3.0 if here else 2.0)
	var a := box.position
	_sign(Say.sign_of(id), a.x + 56, a.y + (72 if id.length() == 1 else 67), 54 if id.length() == 1 else 40, PAPER if level else FADED, 0.5)
	var gives := Strokes.text(Strokes.sum(id, level), true)
	_text(gives if gives else Strokes.text(Strokes.of(id).gives[0], true), a.x + 112, a.y + 46, 32, PAPER if gives and not Book.plain else FADED, 0.0, false, box.size.x - 126)
	for k in Strokes.MOST:
		var at := a + Vector2(124 + k * 28, 78)
		var gem := PackedVector2Array([at + Vector2(0, -11), at + Vector2(11, 0), at + Vector2(0, 11), at + Vector2(-11, 0)])
		if k < level:
			draw_colored_polygon(gem, BRASS)
		draw_polyline(Ink.closed(gem), BRASS if k < level else HAIR, 1.5, true)
	var cost := Book.cost(id)
	_text("练满" if cost < 0 else Say.put("%d 墨", cost), box.end.x - 18, a.y + 89, SMALL, BRASS if cost < 0 else GAIN if Book.can(id) else FADED, 1.0, false, _room(box.size.x - 275))


func _detail(x: float, room: float) -> void:
	var stroke := Strokes.of(_lesson._chosen)
	var level := Book.level(stroke.id)
	var name := "%s · %s" % [Say.sign_of(stroke.id), Say.word(stroke.id) if far() or Say.code == "ja" else stroke.way]
	var wide := minf(_wide(name, 38, true), _room(room * 0.45))
	_text(name, x, 668, 38, PAPER, 0.0, true, room * 0.45 if far() else INF)
	_text(stroke.about, x + wide + 22, 664 if far() else 667, SMALL, FADED, 0.0, false, room - wide - 22, 64)
	var words := "已经练满，是最浓的焦墨"
	if level < Strokes.MOST:
		words = Say.put("下一层%s墨：%s", [Strokes.TONES[level], Strokes.text(stroke.gives[level])])
	_text(words, x, 712, 34, BRASS, 0.0, false, room)


func _keys(x: float, room: float) -> void:
	var y := _low - KEY - 4
	var cost := Book.cost(_lesson._chosen)
	var short := cost - Book.ink()
	var able := cost >= 0 and short <= 0
	var shake: float = sin(_lesson._no * 24.0) * 9.0 * _lesson._no
	_button("learn", Rect2(x + shake, y, room - 432, KEY), "练满了" if cost < 0 else Say.put("练一笔  −%d 墨", cost) if able else Say.put("还差 %d 墨", short), true, able, 42)
	_button("back", Rect2(_right - 418, y, 200, KEY), "退一层", false, Book.level(_lesson._chosen) > 0)
	_button("done", Rect2(_right - 204, y, 204, KEY), "完成")
	var half := (_sheet.size.x + 16 - 14) * 0.5
	_button("switch", Rect2(_sheet.position.x - 8, y, half, KEY), "加成：关" if Book.plain else "加成：开", Book.plain)
	_button("all", Rect2(_sheet.position.x - 8 + half + 14, y, half, KEY), "再按一次" if _lesson._sure else "全部退回", _lesson._sure, Book.total() > 0)


func _act(key: String) -> void:
	if key == "sheet":
		key = Ink.at((_at - _sheet.position) * 1000.0 / _sheet.size.x)
	if key:
		_lesson.press(key)
