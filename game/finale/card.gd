extends Control
## The name of a great enemy across the upper part of the picture, while it arrives. At the end its
## seal flies to the health bar. It holds still in a pause and takes no input.

const Say := preload("res://tongue/say.gd")
const FRAME := Vector2(1600, 900)
const LENGTH := 1.6 # Seconds.
const LEAVE := 1.25
const BAND := Rect2(452, 112, 736, 138)
const SEAL := Vector2(492, 181)
const RADIUS := 86.0
const LETTER := 110
const BADGE := Vector2(490, 184) # In boss_bar.gd.
const BADGE_RADIUS := 24.0
const INK := Color("091312")
const RIM := Color("c7a669")
const PAPER := Color("fff4da")
const LOOKS := {
	"死": {"title": "巨型「死」", "line": "正走向太极核心", "seal": Color("1a0f10"), "glyph": Color("ff6a4a"), "light": Color("ff4a30")},
	"將": {"title": "敌将「將」", "line": "亲自出战", "seal": Color("7c1d12"), "glyph": Color("ffdf9c"), "light": Color("ffc65c")},
	"龍": {"title": "铁甲「龍」", "line": "破云而下", "seal": Color("360c08"), "glyph": Color("ff8a48"), "light": Color("ff6a2c")},
}

var _glyph := ""
var _round := ""
var _side := 1.0
var _age := LENGTH
var _song := preload("res://phases/elements.gd").song()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


## side: 1 when it arrives on the right of the player, -1 on the left.
func present(glyph: String, number: int, side: float) -> void:
	_glyph = glyph
	_round = Say.put("第 %d 回合", number)
	_side = side
	_age = 0.0
	show()
	queue_redraw()


func playing() -> bool:
	return _age < LENGTH


func stop() -> void:
	_age = LENGTH
	hide()


func _process(delta: float) -> void:
	if not playing():
		return
	visible = not get_tree().paused
	if visible:
		_age += delta
		visible = playing()
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	var look: Dictionary = LOOKS[_glyph]
	var open := 1.0 - pow(1.0 - clampf(_age / .20, 0.0, 1.0), 3.0)
	var leave := smoothstep(LEAVE, LENGTH, _age)
	_band(look, open * (1.0 - leave), 1.0 - leave)
	_seal(look, clampf(_age / .16, 0.0, 1.0), leave)
	_arrows(look, smoothstep(.2, .4, _age) * (1.0 - leave))


## Three marks run to the side from which it comes: it may stand outside of the picture.
func _arrows(look: Dictionary, there: float) -> void:
	var first := BAND.end.x + 26 if _side > 0.0 else SEAL.x - RADIUS - 26
	for i in 3:
		var beat := .35 + .65 * maxf(0.0, sin(_age * 9.0 - i * .9))
		var tip := Vector2(first + _side * (22 + i * 24), BAND.get_center().y)
		var back := Vector2(-_side * 17, 24)
		draw_polyline(PackedVector2Array([tip + back, tip, tip + back * Vector2(1, -1)]), Color(look.light, there * beat), 6.0, true)


## It opens from the seal to the right and closes again.
func _band(look: Dictionary, open: float, there: float) -> void:
	if open < .02:
		return
	var a := BAND.position
	var b := Vector2(a.x + BAND.size.x * open, BAND.end.y)
	var cut := minf(26.0, (b.x - a.x) * .5)
	var path := PackedVector2Array([a, Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut), b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x, b.y)])
	draw_colored_polygon(path, Color(INK, .82))
	path.append(path[0])
	draw_polyline(path, Color(RIM, .9), 2.0, true)
	draw_rect(Rect2(a.x + 100, a.y + 9, maxf(0.0, b.x - a.x - 136), 1.5), Color(RIM, .45))
	draw_rect(Rect2(a.x + 100, b.y - 10, maxf(0.0, b.x - a.x - 136), 1.5), Color(RIM, .45))
	# The letters follow the edge of the band.
	var shown := smoothstep(.08, .26, _age) * there
	var slide := 26.0 * (1.0 - shown)
	var font := get_theme_default_font()
	var title := Say.of(look.title)
	var line := Say.of(look.line)
	draw_string(_song, Vector2(606 - slide, 186), title, HORIZONTAL_ALIGNMENT_LEFT, -1, Say.fit(_song, title, 58, 544.0, 32), Color(PAPER, shown))
	draw_string(font, Vector2(610 - slide, 226), line, HORIZONTAL_ALIGNMENT_LEFT, -1, Say.fit(font, line, 25, 400.0, 15), Color(look.light, shown))
	draw_string(font, Vector2(1020 - slide, 226), _round, HORIZONTAL_ALIGNMENT_RIGHT, 134, Say.fit(font, _round, 21, 134.0), Color(RIM, shown))


func _seal(look: Dictionary, landed: float, leave: float) -> void:
	var at := SEAL.lerp(BADGE, leave)
	var r := RADIUS * lerpf(2.3, 1.0, landed * landed)
	r = lerpf(r, BADGE_RADIUS, leave)
	# The blow of the seal: a ring that runs outwards.
	var blow := clampf((_age - .15) / .45, 0.0, 1.0)
	if blow > 0.0 and blow < 1.0:
		draw_circle(at, RADIUS + 120.0 * sqrt(blow), Color(look.light, .8 * (1.0 - blow)), false, 7.0 * (1.0 - blow) + 1.0, true)
	draw_circle(at, r, Color(look.seal, landed), true, -1, true)
	draw_circle(at, r, Color(RIM, landed), false, maxf(2.0, r * .055), true)
	draw_circle(at, r * .86, Color(RIM, .55 * landed), false, maxf(1.0, r * .018), true)
	if r > RADIUS * .7:
		for i in 24:
			var ray := Vector2.from_angle(i * TAU / 24.0)
			draw_line(at + ray * r * .88, at + ray * r * .95, Color(RIM, .7 * landed), 2.0, true)
	# One size of letters, and the drawing grows: every size of a font keeps some megabytes for ever.
	var wide := _song.get_string_size(_glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER).x
	var flash := (1.0 - smoothstep(.16, .5, _age)) * landed
	draw_set_transform(at * size / FRAME, 0.0, size / FRAME * r / RADIUS)
	draw_string(_song, Vector2(-wide * .5, LETTER * .36), _glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER, Color((look.glyph as Color).lerp(Color.WHITE, flash), landed))
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
