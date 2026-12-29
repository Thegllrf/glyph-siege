extends RefCounted
## Draws the five elements as a wheel: the ring of each one shows its share of the tokens, the outer
## arrows are 相生, the star is 相克, and the middle names the 命格. `view` is a page of the shop.

const Say := preload("res://tongue/say.gd")
const Wheel := preload("res://five/wheel.gd")
const Elements := preload("res://phases/elements.gd")
const CLOCKWISE := [0, 2, 1, 3, 4] # Each element feeds the next one and beats the one after.
const INK := Color("0d1718")
const PAPER := Color("f4eedf")
const BRASS := Color("e3bf7c")
const RED := Color("ff7a5c")


static func point(center: Vector2, orbit: float, index: int) -> Vector2:
	return (center + Vector2.UP.rotated(TAU * CLOCKWISE.find(index) / 5.0) * orbit).round()


static func paint(view: Control, center: Vector2, orbit: float, seal: float, counts: Array, hot := -1, called := -1) -> void:
	var fate := Wheel.read(counts)
	var total: int = maxi(1, counts.reduce(func(sum: int, each: int) -> int: return sum + each, 0))
	view.draw_circle(center, orbit, Color(BRASS, 0.05), true, -1, true)
	for i in 5:
		_beats(view, center, orbit, seal, i, fate)
	for i in 5:
		_feeds(view, center, orbit, seal, i, fate)
	for i in 5:
		var p := point(center, orbit, i)
		var tint: Color = Elements.COLORS[i]
		var share: float = counts[i] / float(total)
		var part: bool = i == fate.lead or i == fate.second or fate.kind == Wheel.WHOLE
		view.draw_circle(p, seal, INK.lerp(tint, 0.3 if i == hot else 0.2 if part else 0.08), true, -1, true)
		view.draw_circle(p, seal, Color(tint, 0.35), false, 1.2, true)
		if share > 0.0:
			view.draw_arc(p, seal, -PI / 2, -PI / 2 + TAU * share, 40, tint, seal * 0.17, true)
		view._label(Elements.GLYPHS[i], p.x, p.y + seal * 0.42, roundi(seal * 1.15), tint if counts[i] else tint.lerp(INK, 0.4), seal * 2, 0.5, true)
		if i == called:
			var flag := p + Vector2(seal * 0.75, -seal * 0.8)
			view.draw_circle(flag, seal * 0.42, RED, true, -1, true)
			view._label("引", flag.x, flag.y + seal * 0.2, roundi(seal * 0.56), INK, seal, 0.5)
		_name(view, Elements.GLYPHS[i], p + Vector2(0, seal), tint if counts[i] else tint.lerp(INK, 0.3))
	var word: String = ["", "单行", "", "相冲", "混元"][fate.kind]
	if fate.kind == Wheel.FLOW:
		word = Wheel.FLOWS[Wheel.source(fate)]
	word = Say.of(word)
	var px := roundi(orbit * 0.36)
	var rows := PackedStringArray([word])
	if Say.code != "zh": # Smaller, and in two lines before it gets too small.
		px = Say.fit(Elements.song(), word, px, orbit, roundi(orbit * 0.24))
		rows = Say.rows(Elements.song(), word, px, orbit)
	for i in rows.size():
		var y := center.y + orbit * 0.13 + (i - (rows.size() - 1) * 0.5) * px
		if Say.code != "zh": # A longer word lies on the arrows, so it gets a dark edge.
			var wide := Elements.song().get_string_size(rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			view.draw_string_outline(Elements.song(), Vector2(center.x - wide * 0.5, y), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, 10, INK)
		view._label(rows[i], center.x, y, px, RED if fate.kind == Wheel.CLASH else PAPER, orbit, 0.5, true)


## Below its seal, for those who cannot read the character.
static func _name(view: Control, glyph: String, at: Vector2, tint: Color) -> void:
	var said := Say.word(glyph)
	if said == glyph:
		return
	var font := view.get_theme_default_font()
	var wide := font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	at += Vector2(-wide * 0.5, 12)
	view.draw_string_outline(font, at, said, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 6, INK)
	view.draw_string(font, at, said, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tint)


static func _feeds(view: Control, center: Vector2, orbit: float, seal: float, i: int, fate: Dictionary) -> void:
	var on: bool = fate.kind == Wheel.WHOLE or fate.kind == Wheel.FLOW and Wheel.source(fate) == i
	var from := -PI / 2 + TAU * CLOCKWISE.find(i) / 5.0
	var gap := (seal + 5.0) / orbit
	var end := from + TAU / 5.0 - gap - 0.07
	var tint: Color = Elements.COLORS[i] if on else Color(BRASS, 0.55)
	view.draw_arc(center, orbit, from + gap, end, 16, tint, 3.5 if on else 1.4, true)
	_head(view, center + Vector2.from_angle(end + 0.05) * orbit, Vector2.from_angle(end + PI / 2), tint, 8.0 if on else 5.5)


static func _beats(view: Control, center: Vector2, orbit: float, seal: float, i: int, fate: Dictionary) -> void:
	var on: bool = fate.kind == Wheel.CLASH and Wheel.source(fate) == i
	var a := point(center, orbit, i)
	var b := point(center, orbit, Wheel.BEATS[i])
	var ray := a.direction_to(b)
	var tip := b - ray * (seal + 4.0)
	var tint := RED if on else Color("9b9275", 0.35)
	view.draw_line(a + ray * (seal + 2.0), tip - ray * 6.0, tint, 3.5 if on else 1.1, true)
	_head(view, tip, ray, tint, 8.0 if on else 4.5)


static func _head(view: Control, tip: Vector2, ray: Vector2, tint: Color, r: float) -> void:
	var foot := tip - ray * r * 1.5
	view.draw_colored_polygon(PackedVector2Array([tip, foot + ray.orthogonal() * r * 0.75, foot - ray.orthogonal() * r * 0.75]), tint)
