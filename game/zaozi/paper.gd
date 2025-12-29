extends Control
## What the pages of 造字 share: colours, ways to draw a character, and buttons that are only rectangles.

signal cue(id: String)

const Words := preload("res://zaozi/words.gd")
const Board := preload("res://zaozi/board.gd")
const Tongue := preload("res://tongue/say.gd") # Not `Say`: the pages that build on this one have that name themselves.
const SONG := preload("res://fonts/serif.tres")
const SERIF := preload("res://fonts/serif.otf")
const READERS := ["zh", "zh-Hant", "ja"] # They know what 林 means.
const NIGHT := Color("0a1314")
const PANEL := Color("121d1e")
const EDGE := Color("756648")
const GOLD := Color("E0B977")
const TEXT := Color("F2EEE0")
const DIM := Color("9aa59d")
const PAPER := Color("f3e8cd")
const LINE := Color("c8674c") # Of the squares in an exercise book.
const INK := Color("1c1a17")
const BAD := Color("ff785e")
## The elements as ink on paper. On dark ground they have the colours of the rest of the game.
const INKS := {"木": Color("1d7a44"), "火": Color("c42f1a"), "土": Color("8a5722"), "金": Color("9b7300"), "水": Color("1e5fa6")}

var pointer := Vector2(-1, -1)
var least := 11 # No text gets smaller than this.
var bold: Font
var _flows := {} # What `flow` has already laid out.
static var _brush := FontVariation.new() # The large font as it is for Chinese, for characters as pictures.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bold = get_theme_font("bold", "Menu")
	resized.connect(queue_redraw)


## Chinese in either script fits into the places as they are. Every other language needs more room.
static func dense() -> bool:
	return Tongue.code.begins_with("zh")


## What a character means, "" for players who can read it.
static func meaning(sign: String) -> String:
	var said := "" if Tongue.code in READERS else Tongue.word(sign)
	return "" if said == sign else said


## All buttons of the page as it is now: {id, box, text, strong, off}. Each page has its own.
func doors() -> Array[Dictionary]:
	return []


func press(_id: String) -> void:
	pass


## The button under a point, "" if there is none or it is off.
func door_at(at: Vector2) -> String:
	for door in doors():
		if door.box.has_point(at) and not door.get("off", false):
			return door.id
	return ""


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	accept_event()
	pointer = event.position
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if door_at(pointer) else CURSOR_ARROW
	queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var id := door_at(pointer)
		if id:
			press(id)


func draw_doors() -> void:
	for door in doors():
		var box: Rect2 = door.box
		var off: bool = door.get("off", false)
		var strong: bool = door.get("strong", false) and not off
		var hot: bool = box.has_point(pointer) and not off
		var back := (Color("ffdfa1") if hot else GOLD) if strong else (Color("2d3938") if hot else PANEL)
		var corner := minf(18.0, box.size.y * 0.3)
		var outline := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end - Vector2(0, corner),
			box.end - Vector2(corner, 0), Vector2(box.position.x, box.end.y)])
		draw_colored_polygon(outline, back)
		outline.append(box.position)
		draw_polyline(outline, GOLD if strong or hot else EDGE, 1.5, true)
		words(inner(box), door.text, door.get("px", 24), NIGHT if strong else Color(DIM, 0.6) if off else TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)


## One character with its middle at `at`.
func glyph(at: Vector2, text: String, px: float, color: Color, stretch := 1.0) -> void:
	if px < 2.0:
		return
	var font: Font = SONG
	if Tongue.code != "zh": # It may write its titles with another font, but a character stays the same picture.
		if _brush.base_font == null:
			_brush.base_font = SERIF
			_brush.baseline_offset = SONG.baseline_offset
		font = _brush
	draw_set_transform(at, 0.0, Vector2.ONE * stretch)
	draw_string(font, Vector2(-0.5 * px, 0.35 * px), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), color)
	draw_set_transform(Vector2.ZERO)


## A piece alone. A frame is larger than the others and shows the place in it, or 囗 would look like 口.
func piece(at: Vector2, text: String, px: float, color: Color) -> void:
	var framed := Words.is_frame(text)
	glyph(at, text, px * (1.25 if framed else 1.0), color)
	if framed:
		var half := px * 0.26
		var box := Rect2(at + Vector2(-half, -half + (px * 0.06 if text == "门" else 0.0)), Vector2.ONE * half * 2)
		var ends := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
		for k in 4:
			draw_dashed_line(ends[k], ends[(k + 1) % 4], Color(color, color.a * 0.7), 1.5, px * 0.09)


## One line of text in a box, in the middle of its height, smaller if it would be too long.
func words(box: Rect2, text: String, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, heavy := false) -> void:
	text = Tongue.of(text)
	var font := bold if heavy else get_theme_default_font()
	while px > least and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > box.size.x:
		px -= 1
	draw_string(font, box.position + Vector2(0, box.size.y * 0.5 + px * 0.36), text, align, box.size.x, px, color)


## The same where a text in another language may get smaller than elsewhere, down to `low`.
func small_words(box: Rect2, text: String, px: int, low: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, heavy := false) -> void:
	var kept := least
	if not dense():
		least = mini(least, low)
	words(box, text, px, color, align, heavy)
	least = kept


## A box without its edges. Only a long text gets there, and Chinese has none.
static func inner(box: Rect2) -> Rect2:
	return box if dense() else box.grow_individual(-10, 0, -10, 0)


## What a character means, and behind it `rest`: how it is put together or what it costs.
func named(box: Rect2, sign: String, rest: String, px: int, color: Color, other: Color, heavy := false) -> void:
	var said := meaning(sign)
	if said == "":
		words(box, rest, px, color, HORIZONTAL_ALIGNMENT_LEFT, heavy)
		return
	var font := get_theme_default_font()
	var small := roundi(px * 0.8)
	while px > least and bold.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 0.7 + font.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x > box.size.x:
		px -= 1
		small = maxi(mini(px, least), roundi(px * 0.8))
	words(box, said, px, color, HORIZONTAL_ALIGNMENT_LEFT, true)
	var used := bold.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 0.7
	words(Rect2(box.position + Vector2(used, 0), Vector2(box.size.x - used, box.size.y)), rest, small, other)


## Texts below each other, each in as many lines as it needs: [text, size, colour, heavy]. All of them get smaller
## until they fit into the box, but not below 70 %. Then the last one stays away.
func flow(box: Rect2, texts: Array) -> void:
	var key := hash([Tongue.code, box.size, texts])
	if not _flows.has(key):
		if _flows.size() > 60:
			_flows.clear()
		_flows[key] = _lay_out(box.size, texts)
	for row: Array in _flows[key]:
		words(Rect2(box.position + Vector2(0, row[4]), Vector2(box.size.x, row[1] * 1.3)), row[0], row[1], row[2], HORIZONTAL_ALIGNMENT_LEFT, row[3])


## Rows of [text, size, colour, heavy, y].
func _lay_out(room: Vector2, texts: Array) -> Array:
	var share := 1.0
	while true:
		var made := []
		var high := 0.0
		for one: Array in texts:
			var px := maxi(least, roundi(one[1] * share))
			var heavy: bool = one.size() > 3 and one[3]
			high += px * 0.35 if made else 0.0
			for row in Tongue.rows(bold if heavy else get_theme_default_font(), Tongue.of(one[0]), px, room.x):
				made.append([row, px, one[2], heavy, high])
				high += px * 1.3
		share -= 0.05
		if high <= room.y or share < 0.7 and texts.size() < 2:
			return made
		if share < 0.7:
			texts = texts.slice(0, -1)
			share = 1.0
	return []


func frame(box: Rect2, back := PANEL, edge := EDGE) -> void:
	draw_rect(box, back)
	draw_rect(box, edge, false, 1.5)


## An empty square of an exercise book (田字格).
func square(box: Rect2, back := PAPER, line := LINE) -> void:
	draw_rect(box, back)
	draw_rect(box, line, false, 2.0)
	var middle := box.get_center()
	var faint := Color(line, 0.45)
	draw_dashed_line(Vector2(box.position.x, middle.y), Vector2(box.end.x, middle.y), faint, 1.0, 6.0)
	draw_dashed_line(Vector2(middle.x, box.position.y), Vector2(middle.x, box.end.y), faint, 1.0, 6.0)


## Where cell `i` lies on a board that begins at `corner`.
static func cell_box(corner: Vector2, side: float, i: int) -> Rect2:
	return Rect2(corner + Vector2(i % Board.WIDTH, i / Board.WIDTH) * side, Vector2.ONE * side)


## Where the character of a unit stands: over its two cells, of three over the row of two.
static func seat_of(cells: Array, corner: Vector2, side: float) -> Vector2:
	var row: Array = cells
	if cells.size() == 3:
		row = cells.filter(func(c: int) -> bool: return cells.any(func(d: int) -> bool: return d != c and d / Board.WIDTH == c / Board.WIDTH))
	var sum := Vector2.ZERO
	for cell: int in row:
		sum += cell_box(corner, side, cell).get_center()
	return sum / row.size()


## The cells of one unit as one tile with an outline around all of them.
func tile(cells: Array, corner: Vector2, side: float, color: Color, strength := 0.3, width := 4.0) -> void:
	for cell: int in cells:
		draw_rect(cell_box(corner, side, cell), Color(color, strength))
	for cell: int in cells:
		var box := cell_box(corner, side, cell).grow(-width * 0.5)
		var x := cell % Board.WIDTH
		var ends := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
		var beside := [cell - Board.WIDTH, cell + 1 if x < Board.WIDTH - 1 else -1, cell + Board.WIDTH, cell - 1 if x > 0 else -1]
		for k in 4:
			if not beside[k] in cells:
				draw_line(ends[k], ends[(k + 1) % 4], color, width)


## A whole board, small: for the next rival, the end of a run and the dictionary.
func small_board(board: Board, corner: Vector2, side: float) -> void:
	for i in Board.CELLS:
		var box := cell_box(corner, side, i)
		draw_rect(box, PAPER)
		draw_rect(box, Color(LINE, 0.7), false, 1.0)
	for unit in board.units():
		var color: Color = INKS[unit.element]
		if unit.word:
			tile(unit.cells, corner, side, color, 0.3, 2.0)
			glyph(seat_of(unit.cells, corner, side), unit.word, side * (0.86 if unit.cells.size() == 1 else 0.98), INK)
		else:
			piece(cell_box(corner, side, unit.cells[0]).get_center(), unit.piece, side * 0.6, Color(color, 0.75))


## 金 with the colour of 金, for dark ground.
func badge(at: Vector2, element: String, radius := 15.0) -> void:
	if element:
		var color := Words.color(element)
		draw_circle(at, radius, Color(color, 0.22))
		draw_arc(at, radius, 0, TAU, 32, color, 1.5, true)
		glyph(at, element, radius * 1.35, color)


static func foe_of(element: String) -> String:
	for other: String in Words.Wuxing.COUNTERS:
		if Words.Wuxing.COUNTERS[other] == element:
			return other
	return ""
