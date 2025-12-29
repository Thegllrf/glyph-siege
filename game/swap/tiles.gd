extends Control
## A tile for each mech: the active one is lit, the others fill up during the cooldown. Before the
## others are unlocked it shows the own mech alone.

const Rack := preload("res://swap/rack.gd")
const Say := preload("res://tongue/say.gd")
const FRAME := Vector2(1600, 900)
const BOX := Rect2(38, 730, 269, 54)
const TILE := Vector2(62, 54)
const COLORS := [Color("8cdbc9"), Color("efca84"), Color("ff9061"), Color("a5d970")]
const WHITE := Color("fff4da")
const MUTED := Color("c3c8b9")
const EDGE := Color("86724e")
const INK := Color("091312e5")

var open := false # The other mechs are unlocked.
var _song := preload("res://phases/elements.gd").song()
var _active := 0
var _filled := 1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## The cooldown is the time left in seconds.
func show_state(glyph: String, cooldown: float, unlocked := true) -> void:
	var active := Rack.GLYPHS.find(glyph)
	var filled := 1.0 - clampf(cooldown / Rack.COOLDOWN, 0.0, 1.0)
	if active == _active and filled == _filled and open == unlocked:
		return
	_active = active
	_filled = filled
	open = unlocked
	queue_redraw()


func _text(message: String, x: float, y: float, px: int, color: Color, font: Font) -> void:
	x -= font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	draw_string(font, Vector2(x, y), message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	for i: int in Rack.GLYPHS.size() if open else [_active]:
		var a := BOX.position + Vector2(i * (BOX.size.x - TILE.x) / (Rack.GLYPHS.size() - 1) if open else 0.0, 0)
		var b := a + TILE
		var path := PackedVector2Array([a + Vector2(9, 0), Vector2(b.x, a.y),
			b - Vector2(0, 9), b - Vector2(9, 0), Vector2(a.x, b.y), a + Vector2(0, 9)])
		var tint: Color = COLORS[i]
		var lit := i == _active
		var ready := lit or _filled == 1.0
		draw_colored_polygon(path, INK.lerp(Color(tint, INK.a), 0.2) if lit else INK)
		if not ready:
			draw_rect(Rect2(a.x + 7, b.y - 9, 42, 5), Color(tint, 0.2))
			draw_rect(Rect2(a.x + 7, b.y - 9, 42 * _filled, 5), tint)
		path.append(path[0])
		draw_polyline(path, tint if lit else EDGE, 1.5, true)
		if lit:
			draw_line(a + Vector2(9, 1), Vector2(b.x, a.y + 1), tint, 3.0)
		_text(Rack.GLYPHS[i], a.x + (38 if open else 31), a.y + 38, 33, tint if ready else Color(tint, 0.45), _song)
		var called := Say.word(Rack.GLYPHS[i])
		if called != Rack.GLYPHS[i]: # Its name above the tile, on the picture of the fight.
			var font := get_theme_default_font()
			var place := Vector2(a.x - 3, a.y - 6)
			var px := Say.fit(font, called, 14, 68, 10)
			draw_string_outline(font, place, called, HORIZONTAL_ALIGNMENT_CENTER, 68, px, 5, INK)
			draw_string(font, place, called, HORIZONTAL_ALIGNMENT_CENTER, 68, px, WHITE if ready else MUTED)
		if open:
			_text(str(i + 1), a.x + 13, a.y + 38, 17, WHITE if ready else Color(MUTED, 0.5), get_theme_default_font())
