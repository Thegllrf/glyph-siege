extends Control
## The bottom of the HUD in the siege: 命格, breath for the great strike, five numbers, money.

const Say := preload("res://tongue/say.gd")
const Wheel := preload("res://five/wheel.gd")
const Elements := preload("res://phases/elements.gd")
const INK := Color("0d1616f0")
const RIM := Color("90774f")
const GOLD := Color("e2bf7e")
const PEARL := Color("fff5df")
const MUTED := Color("a4afa5")
const RED := Color("ff8a6c")
const CELL := 98.0
const BREATH := Rect2(214, 20, 250, 12)
const NAME_ROOM := 230.0

var _song := Elements.song()
var _held: Array = [0, 0, 0, 0, 0]
var _wallet := 0
var _breath := 0.0
var _strikes := 0
var _glow := [0.0, 0.0, 0.0, 0.0, 0.0] # A number that has just changed.


func _ready() -> void:
	position = Vector2(485, 776)
	size = Vector2(630, 109)
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE


func show_state(wheel: RefCounted, wallet: int, breath: float, strikes: int) -> void:
	if _held == wheel.held and wallet == _wallet and is_equal_approx(breath, _breath) and strikes == _strikes:
		return
	for i in 5:
		if _held[i] != wheel.held[i]:
			_glow[i] = 1.0
	_held = wheel.held.duplicate()
	_wallet = wallet
	_breath = breath
	_strikes = strikes
	queue_redraw()


func _process(delta: float) -> void:
	if _glow.max() > 0.0:
		_glow = _glow.map(func(left: float) -> float: return maxf(0.0, left - delta * 1.5))
		queue_redraw()


func _wide(value: String, px: int) -> float:
	return get_theme_default_font().get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _text(value: String, x: float, y: float, px: int, color: Color, align := 0.5, seal := false, room := INF) -> void:
	var font: Font = _song if seal else get_theme_default_font()
	px = Say.fit(font, value, px, room, 10)
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(roundf(x - width * align), y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	var a := Vector2(2, 6)
	var b := Vector2(628, 105)
	var frame := PackedVector2Array([a + Vector2(13, 0), Vector2(b.x, a.y), b - Vector2(0, 13), b - Vector2(13, 0), Vector2(a.x, b.y), a + Vector2(0, 13)])
	draw_colored_polygon(frame, INK)
	frame.append(frame[0])
	draw_polyline(frame, RIM, 1.4, true)
	var fate := Wheel.read(_held)
	var total: int = _held.reduce(func(sum: int, each: int) -> int: return sum + each, 0)
	var name_text := Wheel.title(fate) if fate.kind else Say.put("命格  %d / %d", [total, Wheel.FORMED])
	_text(name_text, 22, 34, 20, RED if fate.kind == Wheel.CLASH else GOLD if fate.kind else MUTED, 0.0, false, NAME_ROOM)
	# In a language with long words the bar gives way on both sides.
	var key := Say.of("空格")
	var blow := Say.put("滅 × %d", _strikes)
	var cap := Rect2(480, 14, clampf(_wide(key, 18) + 14.0, 50.0, 78.0), 24)
	var blow_room := clampf(_wide(blow, 21), 76.0, 130.0)
	cap.position.x = 606.0 - blow_room - cap.size.x
	var bar := BREATH
	if Say.code != "zh":
		bar.position.x = maxf(bar.position.x, 36.0 + minf(NAME_ROOM, _wide(name_text, 20)))
	bar.size.x = cap.position.x - 16.0 - bar.position.x
	# The breath, and how many strikes are ready.
	draw_rect(bar, Color(RIM, 0.35))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(_breath, 0.0, 1.0), bar.size.y)), GOLD)
	draw_rect(bar, RIM, false, 1.0)
	var ready := _strikes > 0
	draw_rect(cap, GOLD if ready else Color(RIM, 0.3))
	_text(key, cap.get_center().x, 33, 18, Color("101a19") if ready else MUTED, 0.5, false, cap.size.x - 8.0)
	_text(blow, cap.end.x + 10.0, 35, 21, PEARL if ready else MUTED, 0.0, false, blow_room)
	draw_line(Vector2(14, 44), Vector2(616, 44), Color(RIM, 0.5), 1.0)
	var stats := Wheel.stats_of(_held)
	for i in 5:
		var x := 12.0 + CELL * i
		var tint: Color = Elements.COLORS[i]
		var leads: bool = i == fate.lead or i == fate.second or fate.kind == Wheel.WHOLE
		if leads or _glow[i] > 0.0:
			draw_rect(Rect2(x, 49, CELL - 6, 50), Color(tint, 0.13 + 0.25 * _glow[i]))
		var held: int = _held[i]
		var said := Say.word(Elements.GLYPHS[i])
		var named: bool = said != Elements.GLYPHS[i] # Its name below it, for those who cannot read the character.
		_text(Elements.GLYPHS[i], x + 22, 78 if named else 86, 26 if named else 31, tint if held else Color(tint, 0.5), 0.5, true)
		if named:
			_text(said, x + 21, 95, 13, tint if held else MUTED, 0.5, false, 38.0)
		_text(str(held), x + 62, 72, 23, PEARL if held else MUTED)
		_text(Wheel.amount(i, stats), x + (65 if named else 62), 94, 15 if named else 16, tint if held else MUTED)
	var coin := Vector2(520, 74)
	draw_circle(coin, 11, GOLD, true, -1, true)
	draw_circle(coin, 8.5, Color("996739"), false, 1, true)
	draw_rect(Rect2(coin - Vector2(3, 3), Vector2(6, 6)), Color("101a19"))
	var money := Say.put("%d 文", _wallet)
	var px := 22 if _wallet < 10000 else 17
	if Say.code != "zh" and _wide(money, px) > 84.0: # The coin in front of it says it too.
		money = str(_wallet)
	_text(money, 575, 82, px, GOLD)
