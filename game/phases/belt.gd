extends Control
## Visual inventory only. The combat controller owns actions and currency.

const Elements := preload("res://phases/elements.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
const Say := preload("res://tongue/say.gd")
const INK := Color("101a19")
const RIM := Color("90774f")
const GOLD := Color("e2bf7e")
const PEARL := Color("fff5df")
const MUTED := Color("a4afa5")
var _song := Elements.song()
var _active := 0
var _stock := [0, 0, 0, 0, 0]
var _wallet := 0
## Shows what each element counters, for the mode with element enemies.
var counters := false


func _ready() -> void:
	position = Vector2(485, 776)
	size = Vector2(630, 109)
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE


func refresh(index: int, stock: Array, wallet: int) -> void:
	var selected := clampi(index, 0, 4)
	var changed := selected != _active or wallet != _wallet
	_active = selected
	_wallet = wallet
	# Keep our own snapshot, as the controller may alter the same array in place.
	for i in 5:
		var count := int(stock[i]) if i < stock.size() else 0
		if _stock[i] != count:
			_stock[i] = count
			changed = true
	if changed:
		queue_redraw()


func _frame(rect: Rect2, fill: Color, edge: Color, cut := 7.0) -> void:
	var a := rect.position
	var b := rect.end
	var poly := PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y),
		b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)])
	draw_colored_polygon(poly, fill)
	poly.append(poly[0])
	draw_polyline(poly, edge, 1.4, true)


func _text(value: String, x: float, y: float, px: int, color: Color, seal := false, room := 0.0) -> void:
	var font: Font = _song if seal else get_theme_default_font()
	value = Say.of(value)
	if room and Say.code != "zh":
		px = Say.fit(font, value, px, room, 11)
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(roundf(x - width * 0.5), y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _slot(i: int) -> void:
	var chosen := i == _active
	var x := 59.0 + 98.0 * i
	var tint: Color = Elements.COLORS[i]
	var fill := INK.lerp(tint, 0.16) if chosen else INK
	var rect := Rect2(x - 46, 7 if chosen else 14, 92, 88 if chosen else 81)
	_frame(rect, fill, tint if chosen else Color("504d39"))
	if chosen:
		draw_line(Vector2(x - 22, 7), Vector2(x + 22, 7), tint, 3.5)
		draw_colored_polygon(PackedVector2Array([Vector2(x, 1), Vector2(x + 6, 7),
			Vector2(x, 13), Vector2(x - 6, 7)]), tint)
	var center := Vector2(x - 17 if counters else x, 37)
	draw_circle(center, 21.0, tint if chosen else Color(tint, 0.52), false, 1.2, true)
	_text(Elements.GLYPHS[i], center.x, 48, 32, tint, true)
	if counters:
		_text(("克" if Say.code == "zh" else "> ") + Wuxing.COUNTERS[Elements.GLYPHS[i]], x + 24, 44, 18, PEARL if chosen else MUTED)
	var keybox := Rect2(x - 34, 63, 26, 24)
	if chosen:
		draw_rect(keybox, tint)
	else:
		draw_rect(keybox, Color("69726c"), false, 1.0)
	_text(Elements.KEYS[i], x - 21, 82, 19, INK if chosen else MUTED)
	var value := str(_stock[i])
	_text(value, x + 16, 83, 23 if value.length() < 4 else 16, PEARL if _stock[i] else MUTED)


func _draw() -> void:
	_frame(Rect2(2, 10, 626, 97), Color("050a0bbf"), Color("050a0bbf"), 13)
	_frame(Rect2(2, 6, 626, 97), Color("0d1616f8"), RIM, 13)
	for i in 5:
		_slot(i)
	draw_line(Vector2(507, 22), Vector2(507, 86), Color("66583c"), 1.0)
	var coin := Vector2(531, 36)
	draw_circle(coin, 11, GOLD, true, -1, true)
	draw_circle(coin, 8.5, Color("996739"), false, 1, true)
	draw_rect(Rect2(coin - Vector2(3, 3), Vector2(6, 6)), INK)
	var money := "%d 文" % _wallet if Say.code == "zh" else str(_wallet) # The coin says the rest.
	_text(money, 580, 44, 21 if money.length() < 6 else 17, GOLD)
	draw_rect(Rect2(520, 61, 42, 25), RIM, false, 1.0)
	_text("Tab", 541, 80, 17, PEARL)
	_text("道具" if counters else "工坊", 591, 81, 21, PEARL, false, 57)
