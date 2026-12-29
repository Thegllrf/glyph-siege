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
## The sentences that come out of it whole, so that they are translated. test_thumbs.gd knows when one is missing.
const SAID := ["被鸡啄晕了！3 秒后可点「视角」切回", "气攒满就靠近敌群，点「滅」"]
const READS := ["zh", "zh-Hant", "ja"] # Who needs no name beside a character.
const LEAST := 26 # A translation gets no smaller than this, it takes a second line before.
const PITCH := 1.2 # From line to line in a translation, as a share of the size.
const AWAKE := 0.6 # Seconds after a touch in which it is painted in every picture, because something may move.
const NAP := 0.25 # Otherwise from time to time: every plate takes new memory on the graphics card.
const GUARD := 300 # Milliseconds in which a finger that is still busy with the last page does nothing.

static var _shapes := {} # Text, size and room -> how it was broken into lines.
static var _pointed := {} # The table of `Say` that names fingers already.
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


## Whether the names of characters have to be told, and the layout has to give long words more room.
static func far() -> bool:
	return not Say.code in READS


## For a text that has no limit in Chinese.
static func _room(room: float) -> float:
	return INF if Say.code == "zh" else room


func _wide(words: String, px: int, seal := false) -> float:
	return reach(_song if seal else get_theme_default_font(), Say.of(plain(words)), px)


## The width of a text that is translated already.
static func reach(font: Font, words: String, px: int) -> float:
	return span(font, words, px) if font == Say.SONG else font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Measuring draws the letters too, so it takes the same size as `brush`.
static func span(font: Font, words: String, px: int) -> float:
	var real := LETTER if px >= SHARED.x and px <= SHARED.y else px
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, real).x * px / real


static func plain(words: String) -> String:
	for key: String in FINGER:
		words = words.replace(key, FINGER[key])
	return words


## Many sentences are translated before they come here. So a sentence that names a key gets the translation of the one
## that names a finger, for the whole game.
static func point() -> void:
	if is_same(Say.table, _pointed):
		return
	var table := Say.table.duplicate()
	for words: String in Say.table:
		var said := plain(words)
		if said != words and Say.table.has(said):
			table[words] = Say.table[said]
	Say.table = table
	_pointed = table
	_shapes.clear()


## One line. It gets smaller, at most down to `SMALL`, when it is longer than `room`. A translation may take more lines
## where there is height for them: `high` in all, around the middle of the one line.
func _text(words: String, x: float, y: float, px: int, tint: Color, align := 0.0, seal := false, room := INF, high := 0.0) -> void:
	write(self, _song if seal else get_theme_default_font(), Say.of(plain(words)), Vector2(x, y), px, tint, align, room, high)


## A character as a picture: also two of them stay as they are.
func _sign(glyph: String, x: float, y: float, px: int, tint: Color, align := 0.0) -> void:
	write(self, _song, glyph, Vector2(x, y), px, tint, align)


## Draws a text that is translated already.
static func write(view: CanvasItem, font: Font, words: String, at: Vector2, px: int, tint: Color, align := 0.0, room := INF, high := 0.0) -> void:
	var wide := reach(font, words, px)
	var rows := PackedStringArray([words])
	if wide > room:
		var one := floori(px * room / wide)
		if Say.code == "zh":
			px = maxi(mini(px, SMALL - 2), one)
		elif high <= 0.0 or one >= maxf(LEAST, px * 0.8):
			px = maxi(mini(px, LEAST), one)
		else:
			var shape := broken(font, words, px, room, high)
			at.y += -px * 0.36 - (shape[1].size() - 1) * shape[0] * PITCH * 0.5 + shape[0] * 0.36
			px = shape[0]
			rows = shape[1]
	for row in rows:
		var start := at - Vector2(reach(font, row, px) * align if align else 0.0, 0)
		if font == Say.SONG:
			brush(view, font, start, row, px, tint)
		else:
			view.draw_string(font, start, row, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
		at.y += px * PITCH


## The largest size at most `px` in which the lines fit into the room, and the lines.
static func broken(font: Font, words: String, px: int, room: float, high: float) -> Array:
	var key := [words, px, roundi(room), roundi(minf(high, 9999.0)), font == Say.SONG]
	if _shapes.has(key):
		return _shapes[key]
	var made := []
	while true:
		var real := LETTER if font == Say.SONG and px >= SHARED.x and px <= SHARED.y else px
		var rows := Say.rows(font, words, real, room * real / px)
		made = [px, rows]
		if px <= LEAST:
			break
		if rows.size() * px * PITCH <= high and Array(rows).all(func(row: String) -> bool: return reach(font, row, px) <= room):
			break
		px = maxi(LEAST, px - 2)
	if _shapes.size() > 500:
		_shapes.clear()
	_shapes[key] = made
	return made


static func brush(view: CanvasItem, font: Font, at: Vector2, words: String, px: int, tint: Color) -> void:
	if px < SHARED.x or px > SHARED.y:
		view.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
		return
	view.draw_set_transform(at, 0.0, Vector2.ONE * px / LETTER)
	view.draw_string(font, Vector2.ZERO, words, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER, tint)
	view.draw_set_transform(Vector2.ZERO)


## As many lines as it needs. Returns the height below the last one. A translation gets smaller when it is higher than `high`.
func _lines(words: String, x: float, y: float, px: int, tint: Color, room: float, align := 0.0, high := INF) -> float:
	words = Say.of(plain(words))
	var font := get_theme_default_font()
	if Say.code != "zh":
		var shape := broken(font, words, px, room, high)
		for row: String in shape[1]:
			write(self, font, row, Vector2(x, y), shape[0], tint, align, room)
			y += shape[0] * PITCH
		return y
	var row := ""
	for word in _words(words):
		if row and reach(font, row + word, px) > room:
			write(self, font, row.strip_edges(), Vector2(x, y), px, tint, align)
			y += px * 1.3
			row = ""
		row += word
	write(self, font, row.strip_edges(), Vector2(x, y), px, tint, align)
	return y + px * 1.3


## Parts that stay together: numbers and Latin words, and a sign with what stands before it.
static func _words(words: String) -> PackedStringArray:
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
		var tight := Say.code != "zh"
		_text(words, box.get_center().x, box.get_center().y + px * 0.36, px, ink, 0.5, false, box.size.x - (16 if tight else 24), box.size.y - 14 if tight else 0.0)
	return ink


## A small seal in cinnabar, as on the other pages.
func _stamp(words: String, at: Vector2) -> void:
	draw_rect(Rect2(at, Vector2(44, 76)), CINNABAR)
	draw_rect(Rect2(at + Vector2(4, 4), Vector2(36, 68)), Color("f6ce98"), false, 1.5)
	for i in 2:
		_text(words[i], at.x + 22, at.y + 34 + i * 31, 28, PAPER, 0.5, true)


## The sign for the languages, for those who cannot read a word on the page.
func _globe(at: Vector2, radius: float, tint: Color) -> void:
	draw_circle(at, radius, tint, false, 2.5, true)
	draw_line(at - Vector2(radius, 0), at + Vector2(radius, 0), tint, 2.5)
	draw_line(at - Vector2(0, radius), at + Vector2(0, radius), tint, 2.5)
	draw_set_transform(at, 0.0, Vector2(0.48, 1.0))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, tint, 3.5, true)
	draw_set_transform(Vector2.ZERO)
	for side in [-1.0, 1.0]:
		draw_line(at + Vector2(-radius * 0.86, radius * 0.5 * side), at + Vector2(radius * 0.86, radius * 0.5 * side), tint, 2.0)


func _veil(strength := 0.93) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Color("0b1415"), strength))
