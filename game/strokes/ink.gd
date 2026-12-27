extends RefCounted
## Draws 永 stroke by stroke on any canvas: red to be traced where nothing was practised yet, and ink that
## gets darker with every level. Only pictures and polygons, no shader of its own.

const Strokes := preload("res://strokes/strokes.gd")
const Shapes := preload("res://strokes/shapes.gd")
const PAPER := preload("res://strokes/ink/paper.png")
const CINNABAR := Color("b8432c")
const RED := Color("c8674c") # The lines of the exercise sheet.
const EDGE := Color("8a744a")
## The tone of each level. Several numbers: the ink is laid on more than once.
const PASSES := [[], [0.32], [0.48], [0.68], [0.92], [1.0, 1.0, 0.9]]
const THIN := Color("39434c") # Much water makes the ink look blue.
const DEEP := Color("191817")
const FAR := 1500.0

static var _edges := {}
static var _ways := {}


static func edge(id: String) -> PackedVector2Array:
	return _points(_edges, id, "edge")


static func way(id: String) -> PackedVector2Array:
	return _points(_ways, id, "way")


static func _points(book: Dictionary, id: String, key: String) -> PackedVector2Array:
	if not book.has(id):
		var numbers: Array = Shapes.LIST[id][key]
		var points := PackedVector2Array()
		for i in range(0, numbers.size(), 2):
			points.append(Vector2(numbers[i], numbers[i + 1]))
		book[id] = points
	return book[id]


## The stroke at a point of the sheet, "" beside all of them. What is written later lies on top.
static func at(point: Vector2) -> String:
	var ids := Strokes.ids()
	ids.reverse()
	for id: String in ids:
		if Geometry2D.is_point_in_polygon(point, edge(id)):
			return id
	return ""


static func tone(level: int) -> Color:
	return THIN.lerp(DEEP, (level - 1.0) / (Strokes.MOST - 1.0))


## The sheet: paper with the red 米字格 of an exercise book. `fine` leaves out what a small one cannot show.
static func sheet(on: CanvasItem, box: Rect2, fine := true) -> void:
	on.draw_texture_rect(PAPER, box, fine)
	var frame := box.grow(-box.size.x * 0.03)
	var wide := maxf(1.0, box.size.x / 300.0)
	on.draw_rect(frame, Color(RED, 0.85), false, wide * 1.3)
	if fine:
		on.draw_rect(box.grow(-box.size.x * 0.018), Color(RED, 0.45), false, 1.0)
	var middle := frame.get_center()
	var a := frame.position
	var b := frame.end
	for line: Array in [[Vector2(a.x, middle.y), Vector2(b.x, middle.y)], [Vector2(middle.x, a.y), Vector2(middle.x, b.y)], [a, b], [Vector2(b.x, a.y), Vector2(a.x, b.y)]]:
		on.draw_dashed_line(line[0], line[1], Color(RED, 0.42), wide * 0.7, box.size.x / 60.0)


## All strokes at their levels. The stroke `fresh` is being written: `share` of it has the tone of its level,
## the rest still the one before.
static func paint(on: CanvasItem, box: Rect2, levels: Dictionary, fresh := "", share := 1.0) -> void:
	for id: String in Strokes.ids():
		if levels[id] == 0 or id == fresh and levels[id] == 1 and share < 1.0:
			model(on, box, id)
	for id: String in Strokes.ids():
		if id == fresh and share < 1.0:
			_lay(on, box, id, levels[id] - 1, share, false)
			_lay(on, box, id, levels[id], share, true)
		elif levels[id] > 0:
			_lay(on, box, id, levels[id])


## The red shape that waits for ink.
static func model(on: CanvasItem, box: Rect2, id: String) -> void:
	var shape := placed(id, box)
	on.draw_colored_polygon(shape, Color(CINNABAR, 0.15))
	on.draw_polyline(closed(shape), Color(CINNABAR, 0.6), maxf(1.0, box.size.x / 480.0), true)


static func placed(id: String, box: Rect2) -> PackedVector2Array:
	return Transform2D(0.0, box.size / Shapes.SIZE, 0.0, box.position) * edge(id)


static func closed(shape: PackedVector2Array) -> PackedVector2Array:
	var line := shape.duplicate()
	line.append(shape[0])
	return line


## One stroke in one tone: all of it, or only the part up to `share` of the way (or behind it).
static func _lay(on: CanvasItem, box: Rect2, id: String, level: int, share := 1.0, before := true) -> void:
	if level <= 0:
		return
	var picture: Texture2D = Shapes.LIST[id].picture
	var corner: Vector2 = Shapes.LIST[id].at
	var size := picture.get_size()
	var scale := box.size.x / Shapes.SIZE
	var whole := Rect2(box.position + corner * scale, size * scale)
	var ink := tone(level)
	if share >= 1.0:
		for strength: float in PASSES[level]:
			on.draw_texture_rect(picture, whole, false, Color(ink, strength))
		return
	var points := _side(Rect2(corner, size), id, share, before)
	if points.size() < 3:
		return
	var places := PackedVector2Array()
	var parts := PackedVector2Array()
	for point in points:
		places.append(box.position + point * scale)
		parts.append((point - corner) / size)
	for strength: float in PASSES[level]:
		on.draw_colored_polygon(places, Color(ink, strength), parts, picture)


## The part of a picture on one side of the brush, which moves on along its way.
static func _side(area: Rect2, id: String, share: float, before: bool) -> PackedVector2Array:
	var path := way(id)
	var first := path[0]
	var last := path[path.size() - 1]
	var ahead := (last - first).normalized()
	# A little more than the stroke itself, whose ends are round.
	var from := INF
	var to := -INF
	for point in edge(id):
		from = minf(from, (point - first).dot(ahead))
		to = maxf(to, (point - first).dot(ahead))
	var middle := first + ahead * lerpf(from - 4.0, to + 4.0, share)
	var beside := ahead.orthogonal() * FAR
	var deep := ahead * FAR * (-1.0 if before else 1.0)
	var half := PackedVector2Array([middle - beside, middle + beside, middle + beside + deep, middle - beside + deep])
	var corners := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	var cut := Geometry2D.intersect_polygons(corners, half)
	return cut[0] if cut else PackedVector2Array()


## A drop of ink, the sign of the money. On dark ground it needs its light rim.
static func drop(on: CanvasItem, at_: Vector2, tall: float) -> void:
	var shape := PackedVector2Array()
	for i in 25:
		var turn := TAU * i / 24.0
		var wide := sin(turn) * pow(sin(turn * 0.5), 1.4)
		shape.append(at_ + Vector2(wide * tall * 0.42, -cos(turn) * tall * 0.5))
	shape.remove_at(24)
	on.draw_colored_polygon(shape, Color("0b0f12"))
	on.draw_polyline(closed(shape), Color("cfe3dc"), maxf(1.2, tall / 20.0), true)
	on.draw_arc(at_ + Vector2(-tall * 0.02, tall * 0.2), tall * 0.17, PI * 0.55, PI * 1.05, 8, Color("cfe3dc", 0.9), maxf(1.2, tall / 18.0), true)
