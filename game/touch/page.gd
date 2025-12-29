extends Control
## A page as large as a phone needs it. The page for the computer goes on living out of sight, this one shows
## what it holds and calls its functions. Whatever `button` draws can be pressed.
## 11 px of text on a phone 340 px high are 29 units here, 40 px of button are 106.

const Touch := preload("res://touch/touch.gd")
const Say := preload("res://tongue/say.gd")
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")
const HAIR := Color("655b43")
const INK := Color("0d1718")
const PLATE := Color("152122")
const CINNABAR := Color("a53c28")
const GAIN := Color("82e6ba")
const LOSS := Color("ff9c79")
const JADE := Color("83d6bd")
const SMALL := 30
const KEY := 108.0
const LETTER := 110 # Every size of the large font keeps 2 MB for good, so all between these two share one.
const SHARED := Vector2i(49, 150)
## What the game says for a keyboard, and what for a finger. test_thumbs.gd finds new ones.
const FINGER := {
	"按 1 到 4 换机甲": "点右下的字换机甲",
	"按 F 切回": "点「视角」切回",
	"按空格放「滅」": "点「滅」",
}
const AWAKE := 0.6 # Seconds after a touch in which it is painted in every picture, because something may move.
const NAP := 0.25 # Otherwise from time to time: every plate takes new memory on the graphics card.
const GUARD := 300 # Milliseconds in which a finger that is still busy with the last page does nothing.

var _app: Node
var _song: Font = preload("res://fonts/serif.tres")
var _boxes := {} # Key -> Rect2, new in every picture.
var _down := ""
var _at := Vector2.ZERO # Where the finger was last.
var _pull := Vector2.ZERO # How far it has moved for that.
var _since := 0
var _awake := 0.0
var _nap := 0.0
var _edge := Vector4.ZERO
var _left := 0.0 # What is free between notch and notch.
var _right := 0.0
var _low := 0.0


func _init(app: Node) -> void:
	_app = app
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_STOP
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## Whether it is its turn.
func _open() -> bool:
	return false


func _paint() -> void:
	pass


## Whether something on it moves or has just changed without a touch.
func _moving() -> bool:
	return false


func _act(_key: String) -> void:
	pass


## A finger moves over a part that it holds.
func _slide(_key: String, _at: Vector2) -> void:
	pass


func _process(delta: float) -> void:
	var now := _open()
	if now and not visible:
		_since = Time.get_ticks_msec()
		_down = ""
		_awake = AWAKE
	visible = now
	_awake -= delta
	_nap -= delta
	if not visible:
		return
	if _moving():
		_awake = maxf(_awake, 0.1) # And how it looks at the end.
	if _awake > 0.0 or _nap <= 0.0 or _edge != Touch.edges():
		_nap = NAP
		queue_redraw()


func _draw() -> void:
	_edge = Touch.edges()
	_left = _edge.x + 28.0
	_right = size.x - _edge.z - 28.0
	_low = size.y - maxf(16.0, _edge.w)
	_boxes.clear()
	_paint()


func _under(at: Vector2) -> String:
	for key: String in _boxes:
		if _boxes[key].has_point(at):
			return key
	return ""


func _gui_input(event: InputEvent) -> void:
	accept_event()
	_awake = AWAKE
	if event is InputEventMouse:
		_pull = event.position - _at if event is InputEventMouseMotion else Vector2.ZERO
		_at = event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = _under(event.position) if Time.get_ticks_msec() - _since > GUARD else ""
			_slide(_down, event.position)
		else:
			var key := _down
			_down = ""
			if key and _under(event.position) == key:
				_act(key)
	elif event is InputEventMouseMotion and _down:
		_slide(_down, event.position)


func _wide(words: String, px: int, seal := false) -> float:
	words = Say.of(plain(words))
	return span(_song, words, px) if seal else get_theme_default_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Measuring draws the letters too, so it takes the same size as `brush`.
static func span(font: Font, words: String, px: int) -> float:
	var real := LETTER if px >= SHARED.x and px <= SHARED.y else px
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, real).x * px / real


static func plain(words: String) -> String:
	for key: String in FINGER:
		words = words.replace(key, FINGER[key])
	return words


## One line. It gets smaller, at most down to `SMALL`, when it is longer than `room`.
func _text(words: String, x: float, y: float, px: int, tint: Color, align := 0.0, seal := false, room := INF) -> void:
	words = Say.of(plain(words))
	var wide := _wide(words, px, seal)
	if wide > room:
		px = maxi(mini(px, SMALL - 2), floori(px * room / wide))
		wide = _wide(words, px, seal)
	if seal:
		brush(self, _song, Vector2(x - wide * align, y), words, px, tint)
	else:
		draw_string(get_theme_default_font(), Vector2(x - wide * align, y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


static func brush(view: CanvasItem, font: Font, at: Vector2, words: String, px: int, tint: Color) -> void:
	if px < SHARED.x or px > SHARED.y:
		view.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
		return
	view.draw_set_transform(at, 0.0, Vector2.ONE * px / LETTER)
	view.draw_string(font, Vector2.ZERO, words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER, tint)
	view.draw_set_transform(Vector2.ZERO)


## As many lines as it needs. Returns the height below the last one.
func _lines(words: String, x: float, y: float, px: int, tint: Color, room: float, align := 0.0) -> float:
	var row := ""
	for word in _words(Say.of(plain(words))):
		if row and _wide(row + word, px) > room:
			_text(row.strip_edges(), x, y, px, tint, align)
			y += px * 1.3
			row = ""
		row += word
	_text(row.strip_edges(), x, y, px, tint, align)
	return y + px * 1.3


## Parts that stay together: numbers and Latin words, and a sign with what stands before it.
static func _words(words: String) -> PackedStringArray:
	if Say.code != "zh":
		return Say.parts(words)
	var parts := PackedStringArray()
	var word := ""
	for i in words.length():
		word += words[i]
		var next := words[i + 1] if i + 1 < words.length() else ""
		if next and (next in "，。、；：）」%·" or words[i] in "+-−（「" or next.unicode_at(0) in range(33, 127) and words.unicode_at(i) in range(33, 127)):
			continue
		parts.append(word)
		word = ""
	return parts


func _plate(box: Rect2, fill := PLATE, edge := HAIR, cut := 16.0, line := 2.0) -> void:
	var a := box.position
	var b := box.end
	var shape := PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)])
	draw_colored_polygon(shape, fill)
	shape.append(shape[0])
	draw_polyline(shape, edge, line, true)


## A plate that can be pressed. Returns the colour for what is written on it.
func _button(key: String, box: Rect2, words := "", solid := false, usable := true, px := 38) -> Color:
	_boxes[key] = box
	var fill := BRASS if solid else Color("1e2a2a")
	var ink := INK if solid else BRASS
	if not usable:
		fill = Color("121b1c")
		ink = Color("7d8882")
	elif _down == key:
		fill = Color("ffdda0") if solid else Color("4a4a35")
	_plate(box, fill, BRASS if solid and usable else Color("9b875f") if usable else Color("2c3836"))
	if words:
		_text(words, box.get_center().x, box.get_center().y + px * 0.36, px, ink, 0.5, false, box.size.x - 24)
	return ink


## A small seal in cinnabar, as on the other pages.
func _stamp(words: String, at: Vector2) -> void:
	draw_rect(Rect2(at, Vector2(44, 76)), CINNABAR)
	draw_rect(Rect2(at + Vector2(4, 4), Vector2(36, 68)), Color("f6ce98"), false, 1.5)
	for i in 2:
		_text(words[i], at.x + 22, at.y + 34 + i * 31, 28, PAPER, 0.5, true)


func _veil(strength := 0.93) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Color("0b1415"), strength))
