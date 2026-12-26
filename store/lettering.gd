extends Node2D
## 汉字机甲 as our own letters: 22 strokes, each one a plate of armour. No font is involved.
## A stroke is a centre line on a field of 100 x 100 (y points down), a width, and how far its two ends are cut slanting.
## Used by capsule.gd. Set `size` (height of a character in pixels), then queue_redraw().

const GAP := 9.0 # Between two characters.
const WORD := "汉字机甲"
const PITCH := 116.0 # From one line to the next.
## [points, width, slant of the first end, slant of the last end, 1 for a stroke that ends in a point]
const STROKES := {
	"汉": [
		[[Vector2(5, 8), Vector2(26, 22)], 14, 3, -5, 0],
		[[Vector2(0, 38), Vector2(21, 52)], 14, 3, -5, 0],
		[[Vector2(5, 97), Vector2(27, 63)], 14, 5, 0, 1],
		[[Vector2(35, 14), Vector2(87, 14), Vector2(72, 54), Vector2(31, 95)], 13, 4, 4, 0],
		[[Vector2(43, 34), Vector2(62, 68), Vector2(99, 95)], 14, -4, -7, 0],
	],
	"字": [
		[[Vector2(50, -3), Vector2(50, 15)], 15, 4, 0, 0],
		[[Vector2(8, 15), Vector2(8, 39)], 13, 0, 5, 0],
		[[Vector2(2, 20), Vector2(93, 20), Vector2(93, 39)], 12, 0, -5, 0],
		[[Vector2(23, 43), Vector2(75, 43), Vector2(52, 62)], 11, 4, 2, 0],
		[[Vector2(1, 69), Vector2(99, 69)], 12, 5, -5, 0],
		[[Vector2(51, 57), Vector2(51, 94), Vector2(29, 94)], 14, 0, 6, 0],
	],
	"机": [
		[[Vector2(0, 27), Vector2(45, 27)], 12, 4, -4, 0],
		[[Vector2(23, 40), Vector2(3, 73)], 12, 0, 5, 0],
		[[Vector2(25, 43), Vector2(43, 65)], 12, 0, -4, 0],
		[[Vector2(23, 0), Vector2(23, 100)], 14, 5, 5, 0],
		[[Vector2(57, 8), Vector2(57, 58), Vector2(43, 96)], 13, 0, 5, 0],
		[[Vector2(51, 11), Vector2(83, 11), Vector2(83, 89), Vector2(98, 89), Vector2(98, 69)], 12, 0, 5, 0],
	],
	"甲": [
		[[Vector2(12, 11), Vector2(12, 71)], 14, 0, 0, 0],
		[[Vector2(6, 11), Vector2(88, 11), Vector2(88, 71)], 13, 0, 0, 0],
		[[Vector2(12, 37), Vector2(88, 37)], 11, 0, 0, 0],
		[[Vector2(6, 64), Vector2(94, 64)], 13, 0, 0, 0],
		[[Vector2(50, 5), Vector2(50, 112)], 15, 0, 0, 1], # The sword.
	],
}
const TOP := Color("fffbee")
const LOW := Color("e9bd70")
const RIM := Color("041013")
const JADE := Color("35cdb4")

var size := 100.0
var spread := 1.0 # Of the glow of the seams. 0 for very small pictures.
var rim := 3.2
var rows := 1 # 2 sets the name in two lines of two.
var flat_ink := false # Only the shape in one colour, for tests of the outline.


func width() -> float:
	var count := WORD.length() / rows
	return size * (count * 100.0 + (count - 1) * GAP) / 100.0


func height() -> float:
	return size * (104.0 + (rows - 1) * PITCH) / 100.0


func _place(i: int) -> Vector2:
	var count := WORD.length() / rows
	return Vector2(i % count * (100.0 + GAP), i / count * PITCH) * size / 100.0


func _draw() -> void:
	var k := size / 100.0
	var all := []
	for i in WORD.length():
		draw_set_transform(_place(i), 0, Vector2.ONE * k)
		for part: Array in STROKES[WORD[i]]:
			var plate := outline(part)
			all.append([i, part, plate])
			for shift: Vector2 in [Vector2(0, 4.5), Vector2.ZERO]: # A shadow below and a dark rim keep it apart from any picture.
				for grown: PackedVector2Array in Geometry2D.offset_polygon(plate, rim, Geometry2D.JOIN_MITER):
					draw_colored_polygon(_moved(grown, shift), RIM)
	for entry: Array in all:
		draw_set_transform(_place(entry[0]), 0, Vector2.ONE * k)
		_plate(entry[1], entry[2])


func _moved(shape: PackedVector2Array, shift: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in shape:
		out.append(p + shift)
	return out


static func _shade(y: float) -> Color:
	return TOP.lerp(LOW, smoothstep(0.18, 1.0, y / 104.0))


func _plate(part: Array, plate: PackedVector2Array) -> void:
	if flat_ink:
		draw_colored_polygon(plate, TOP)
		return
	for grown: PackedVector2Array in Geometry2D.offset_polygon(plate, 0.9, Geometry2D.JOIN_MITER): # Where two strokes cross.
		draw_colored_polygon(grown, RIM)
	var tints := PackedColorArray()
	for p in plate:
		tints.append(_shade(p.y))
	draw_polygon(plate, tints)
	# The slanted edges of the plate, lit from the upper left.
	var inner := _inset(plate, 2.3)
	var count := plate.size()
	for i in count:
		var j := (i + 1) % count
		var face := (plate[j] - plate[i]).orthogonal().normalized() * _turn(plate)
		var light := face.dot(Vector2(-0.45, -0.89))
		var base := _shade((plate[i].y + plate[j].y) * 0.5)
		var tone := base.lerp(Color.WHITE, 0.75 * light) if light > 0.0 else base.lerp(Color("6e3f1c"), -0.62 * light)
		draw_colored_polygon(PackedVector2Array([plate[i], plate[j], inner[j], inner[i]]), tone)
	if spread <= 0.0:
		return
	# A seam of light in the middle, as on the machines.
	var line: Array = part[0]
	var seam := PackedVector2Array()
	for p: Vector2 in line:
		seam.append(p)
	var last := seam.size() - 1
	var clip := minf(9.0, seam[0].distance_to(seam[1]) * 0.3)
	seam[0] = seam[0].move_toward(seam[1], clip)
	seam[last] = seam[last].move_toward(seam[last - 1], minf(9.0, seam[last].distance_to(seam[last - 1]) * 0.3))
	draw_polyline(seam, Color("0c3b3a"), 2.6, true)
	draw_polyline(seam, JADE.lerp(Color.WHITE, 0.25), 1.3, true)


static func _turn(shape: PackedVector2Array) -> float:
	return -1.0 if Geometry2D.is_polygon_clockwise(shape) else 1.0


static func _inset(shape: PackedVector2Array, depth: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := shape.size()
	var way := _turn(shape)
	for i in count:
		var a := (shape[i] - shape[(i + count - 1) % count]).normalized().orthogonal() * way
		var b := (shape[(i + 1) % count] - shape[i]).normalized().orthogonal() * way
		var middle := (a + b).normalized()
		out.append(shape[i] - middle * minf(depth / maxf(0.35, middle.dot(b)), depth * 1.7))
	return out


## The outline of one stroke: its centre line with mitred corners and slanted ends.
static func outline(part: Array) -> PackedVector2Array:
	var line: Array = part[0]
	var half: float = part[1] * 0.5
	var last := line.size() - 1
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in line.size():
		var into: Vector2 = (line[i] - line[maxi(i - 1, 0)]).normalized() if i else (line[1] - line[0]).normalized()
		var from: Vector2 = (line[mini(i + 1, last)] - line[i]).normalized() if i < last else into
		var side := (into + from).normalized().orthogonal()
		side *= half / maxf(0.4, side.dot(from.orthogonal()))
		var along := Vector2.ZERO
		if i == 0:
			along = from * float(part[2])
		elif i == last:
			along = into * float(part[3])
		if i == last and part[4]:
			var reach := half * 2.1
			left.append(line[i] - into * reach + side)
			right.append(line[i] - into * reach - side)
			left.append(line[i])
			continue
		left.append(line[i] + side + along)
		right.append(line[i] - side - along)
	right.reverse()
	left.append_array(right)
	return left
