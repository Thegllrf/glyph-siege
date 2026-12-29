extends RefCounted
## Battle-only pages. Page and element are a local reading position, never combat state.
const Say := preload("res://tongue/say.gd")
const Intel := preload("res://bazaar/intel/rounds.gd")
const Compass := preload("res://bazaar/chart/compass.gd")
const NOTES := Rect2(64, 126, 736, 405)
const CHART := Rect2(816, 126, 416, 405)
const RAIL := Rect2(82, 451, 700, 64)
const PITCH := 70.0
const STOCK := Vector2(64, 650)
const JADE := Color("83d6bd")
const VERMILION := Color("ff9674")
const PALE := Color("f8e5b6")
const BRONZE := Color("927743")
const CHARCOAL := Color("111f20")
const ELEMENT_KEYS := Compass.Forge.HOTKEYS
const FIRST_ELEMENT := 11
const LAST_PAGE := FIRST_ELEMENT - 1

var page := 1
var selected := 0
var current := 1
var pages := 10
var hover := -1


func start(state: Dictionary) -> void:
	pages = clampi(state.rounds, 1, mini(LAST_PAGE, Intel.PAGES.size()))
	current = clampi(state.round, 1, pages)
	page = current
	selected = 0
	hover = -1


func key(code: Key, blocked: bool) -> bool:
	if code not in [KEY_Q, KEY_E, KEY_LEFT, KEY_RIGHT, KEY_HOME] and code not in ELEMENT_KEYS:
		return false
	if blocked:
		return true
	match code:
		KEY_Q, KEY_LEFT:
			page = wrapi(page - 1, 1, pages + 1)
		KEY_E, KEY_RIGHT:
			page = wrapi(page + 1, 1, pages + 1)
		KEY_HOME:
			page = current
		_:
			selected = ELEMENT_KEYS.find(code)
	return true


static func token_box(index: int) -> Rect2:
	return Rect2(STOCK + Vector2(139 * index, 0), Vector2(130, 206))


## Pages are numbered from one. Chart and token buttons share the same selection.
func hit(at: Vector2) -> int:
	if RAIL.has_point(at):
		var number := floori((at.x - RAIL.position.x) / PITCH) + 1
		return number if number <= pages else -1
	if CHART.has_point(at):
		var index := Compass.hit(at - CHART.position)
		return FIRST_ELEMENT + index if index >= 0 else -1
	for i in 5:
		if token_box(i).has_point(at):
			return FIRST_ELEMENT + i
	return -1


func click(at: Vector2) -> void:
	var target := hit(at)
	if target >= FIRST_ELEMENT:
		selected = target - FIRST_ELEMENT
	elif target > 0:
		page = target


func draw(view: Control, stock: Array, item: Dictionary) -> void:
	view._plate(NOTES, CHARCOAL, BRONZE, 16)
	view._plate(CHART, Color("101e1f"), view.HAIR, 16)
	_briefing(view)
	_rail(view)
	view._pen(Transform2D(0.0, CHART.position))
	Compass.paint(view, selected, stock)
	view._pen()
	if item.get("lines", []).is_empty():
		_controls(view)
	else:
		_inspect(view, item)
	view.draw_line(Vector2(64, 600), Vector2(1232, 600), view.HAIR, 1.25)
	view.draw_line(Vector2(1245, 112), Vector2(1245, 864), view.HAIR, 1.25)
	_tokens(view, stock)


func _briefing(v: Control) -> void:
	var data: Dictionary = Intel.page(page)
	var elite := page == 5 or page == 10
	var accent: Color = VERMILION if elite else v.BRASS
	var left := 330.0
	var p := Vector2(195, 286)
	_seal(v, p, data.glyph, accent)
	v._label(data.threat, p.x, 428, 24, PALE, 223, 0.5, true)
	v._label(data.title, left, 186, 42, v.PAPER, 282, 0.0, true)
	var local := page == current
	var tone: Color = JADE if local else v.BRASS
	v._plate(Rect2(625, 150, 149, 39), Color(tone, 0.08), Color(tone, 0.58), 6)
	var mark := "当前" if local else ("回顾" if page < current else "预览")
	v._label(Say.put("%s  %02d / %02d", [mark, page, pages]), 700, 177, 20, tone, 138, 0.5)
	v.draw_line(Vector2(left, 204), Vector2(772, 204), Color(BRONZE, 0.65), 1.0)
	for i in 3:
		var y := 236.0 + i * 75.0
		var tag: Color = [VERMILION, JADE, v.BRASS][i]
		v._diamond(Vector2(left + 5, y - 7), 4, tag)
		v._label(["敌情", "应对", "要诀"][i], left + 19, y, 19, tag, 90)
		v._note([data.tell, data.tactic, data.secondary][i], left, y + (37 if v._foreign() else 32), 24, v.PAPER, 445)


## Engraved round seal, assembled from strokes and concentric brass fittings.
func _seal(v: Control, p: Vector2, glyph: String, tint: Color) -> void:
	var dark := Color("261916") if tint == VERMILION else Color("162a2b")
	v.draw_circle(p + Vector2(0, 6), 111, Color("080e10"), true, -1, true)
	v.draw_circle(p, 110, dark, true, -1, true)
	for i in 5:
		v.draw_circle(p, 107 - i * 13, Color(tint, 0.028), true, -1, true)
	for r: float in [112, 106, 91, 86]:
		v.draw_circle(p, r, Color(tint, 0.76 if r == 106 or r == 86 else 0.4), false, 1.4, true)
	for i in 64:
		var ray := Vector2.RIGHT.rotated(TAU * i / 64.0)
		if i % 8 == 0:
			v._diamond(p + ray * 98, 5.5, tint)
		else:
			v.draw_line(p + ray * (93 if i % 2 == 0 else 96), p + ray * 102, Color(tint, 0.65), 1.5, true)
	for i in 4:
		var angle := PI * 0.5 * i
		v.draw_arc(p, 114, angle - 0.21, angle + 0.21, 15, tint, 3, true)
		v.draw_arc(p, 80, angle + 0.14, angle + 1.43, 28, Color(tint, 0.36), 2, true)
	v._label(glyph, p.x + 2, p.y + 43, 108, Color("0a1112"), 135, 0.5, true)
	v._label(glyph, p.x, p.y + 39, 108, PALE if tint != VERMILION else tint, 135, 0.5, true)


func _rail(v: Control) -> void:
	for i in pages:
		var x := RAIL.position.x + (i + 0.5) * PITCH
		var at := i + 1
		var active := page == at
		var tone: Color = v.BRASS if active else (JADE if at == current else v.FADED)
		if hover == at:
			tone = v.PAPER
		var rect := Rect2(x - 31, 452, 62, 57)
		v._plate(rect, Color(tone, 0.15 if active or hover == at else 0.02), tone if active or hover == at else Color("344547"), 6, 1.8 if active else 1.0)
		v._label("%02d" % at, x, 489, 26, tone, 56, 0.5)
		if at == current:
			v._diamond(Vector2(x, 509), 5.0, JADE)


func _controls(v: Control) -> void:
	var foreign: bool = v._foreign()
	v._keycap("Q", Rect2(66, 548, 35, 32), v.BRASS)
	v._keycap("E", Rect2(107, 548, 35, 32), v.BRASS)
	var wide: float = v._label("翻阅回合", 154, 572, 21, v.FADED, 190 if foreign else 114)
	var x := 154 + wide + 24 if foreign else 287.0
	v._keycap("Home", Rect2(x, 548, 72, 32), v.BRASS)
	wide = v._label("回到本轮", x + 84, 572, 21, v.FADED, 190 if foreign else 112)
	v._note("点选五行或按对应键查阅，战斗配置不变", 1230, 572, 21, v.FADED, 1116 - x - wide if foreign else 600.0, 1.0)


## Four effects, including penalties, would truncate in the inventory heading.
func _inspect(v: Control, item: Dictionary) -> void:
	v._label(Say.put("%s  × %d", [item.title, item.count]), 70, 571, 26, v.PAPER, 242, 0.0, true)
	v._label("单件效果", 328, 571, 19, v.BRASS, 94)
	for i in mini(4, item.lines.size()):
		var entry: Dictionary = item.lines[i]
		var tone: Color = v.GAIN if entry.good else v.LOSS
		var x := 446 + (i % 2) * 396
		var y := 572 if item.lines.size() < 3 else (557 if i < 2 else 585)
		v._arrow(Vector2(x, y - 8), entry.good, tone)
		v._label(entry.text, x + 17, y, 21, tone, 365)


func _tokens(v: Control, stock: Array) -> void:
	var fate := Compass.Wheel.read(stock)
	var stats := Compass.Wheel.stats_of(stock)
	v._fate(Compass.Wheel.title(fate) if fate.kind else "五行令牌", v.PAPER, Compass.Wheel.effect(fate), v.FADED, 750)
	for i in 5:
		var r := token_box(i)
		var x := r.get_center().x
		var tint: Color = v.TINT[i].lerp(v.PAPER, 0.22)
		var hot := hover == FIRST_ELEMENT + i
		var tone: Color = v.PAPER if hot else tint
		var chosen := selected == i
		v._plate(r, CHARCOAL.lerp(tint, 0.1 if chosen else 0.02), tone if chosen or hot else Color("344547"), 10)
		v._keycap(v.KEYS[i], Rect2(x - 16, 665, 32, 29), tone)
		var called := Say.word(v.ELEMENTS[i])
		var named: bool = called != v.ELEMENTS[i] # Then the name stands under the character.
		v._label(v.ELEMENTS[i], x, 735 if named else 743, 40, tint, 92, 0.5, true)
		if named:
			v._label(called, x, 757, 16, tint, 116, 0.5)
		v._label(str(stock[i]), x, 790, 32, v.PAPER, 82, 0.5)
		v._label(Compass.Wheel.NAMES[i], x, 820, 19, v.FADED, 116, 0.5)
		v._label(Compass.Wheel.amount(i, stats), x, 845, 21, tint if stock[i] else v.FADED, 116, 0.5)
