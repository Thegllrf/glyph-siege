extends Control
## The guests of the game in numbers, above the ink and beside the battle report. See finale/deeds.gd.
## A child of the record line in the report, so that it comes, fades and goes with it.

const Say := preload("res://tongue/say.gd")
const FRAME := Vector2(1600, 900)
const BOX := Rect2(44, 624, 916, 100)
const CELL := BOX.size.x / 4.0
const SEAL := 30.0
const EDGE := 13.0
const GAP := 12.0 # Between the seal and the words.
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")
const HAIR := Color("655b43")

var _rows: Array
var _song: Font = preload("res://fonts/serif.tres")


func _init(rows: Array) -> void:
	_rows = rows
	name = "Deeds"
	mouse_filter = MOUSE_FILTER_IGNORE


func lay(tree: SceneTree) -> void:
	for report in tree.get_nodes_in_group("report"):
		if not report.is_queued_for_deletion():
			report.add_child(self)
			return
	queue_free()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	var a := BOX.position
	var b := BOX.end
	var shape := PackedVector2Array([a + Vector2(16, 0), Vector2(b.x, a.y), b - Vector2(0, 16), b - Vector2(16, 0), Vector2(a.x, b.y), a + Vector2(0, 16)])
	draw_colored_polygon(shape, Color("091312e5"))
	shape.append(shape[0])
	draw_polyline(shape, HAIR, 1.5, true)
	for i in _rows.size():
		if i:
			draw_line(a + Vector2(CELL * i, 20), a + Vector2(CELL * i, BOX.size.y - 20), HAIR, 1.0)
		_cell(a + Vector2(CELL * i + EDGE, 0), _rows[i][0], _rows[i][1], _rows[i][2])


func _cell(at: Vector2, deed: Dictionary, here: int, all: int) -> void:
	var tint: Color = deed.tint if here else Color(deed.tint, 0.45)
	var middle := at + Vector2(SEAL, BOX.size.y * 0.5)
	draw_circle(middle, SEAL, Color("0b1415"), true, -1, true)
	draw_circle(middle, SEAL, Color(tint, tint.a * 0.8), false, 2.0, true)
	var wide := _song.get_string_size(deed.glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	draw_string(_song, middle + Vector2(-wide * 0.5, 14), deed.glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, tint)
	var x := SEAL * 2.0 + GAP
	var says := Say.of(deed.says)
	var total := Say.put("累计 %d %s", [all, deed.unit])
	if Say.code != "zh":
		_long_cell(at + Vector2(x, 0), says, here, total, tint)
		return
	var end := _words(at + Vector2(x, 45), says, 20, PAPER if here else FADED)
	_words(Vector2(end + 9, at.y + 48), str(here), 34, tint if here else FADED)
	_words(at + Vector2(x, 78), total, 19, FADED)


## Other languages need more room: the words in up to two lines, the numbers below them.
func _long_cell(at: Vector2, says: String, here: int, total: String, tint: Color) -> void:
	var font := get_theme_default_font()
	var room := CELL - EDGE - SEAL * 2.0 - GAP - 6.0
	var px := 18
	var rows := Say.rows(font, says, px, room)
	while px > 13 and (rows.size() > 2 or font.get_multiline_string_size("\n".join(rows), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room):
		px -= 1
		rows = Say.rows(font, says, px, room)
	for i in mini(2, rows.size()):
		_words(at + Vector2(0, 30 + i * 19 if rows.size() > 1 else 38), rows[i], px, PAPER if here else FADED)
	var end := _words(at + Vector2(0, 80), str(here), 28, tint if here else FADED) + 9.0
	_words(Vector2(end, at.y + 78), total, Say.fit(font, total, 17, at.x + room - end, 11), FADED)


## Returns where it ends.
func _words(at: Vector2, text: String, px: int, tint: Color) -> float:
	var font := get_theme_default_font()
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	return at.x + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
