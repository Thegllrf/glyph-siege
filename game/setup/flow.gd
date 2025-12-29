extends RefCounted
## Translations in the boxes that were made for Chinese: a text gets smaller, and then it takes several lines.
## In Chinese every text has its fixed place and nobody asks here.

const Say := preload("res://tongue/say.gd")
const KEPT := 400
static var _kept := {}


## Chinese characters, as wide as the original: the old places are right.
static func han() -> bool:
	return Say.code in ["zh", "zh-Hant"]


## [size, lines] for a text that is translated already: one line, a little smaller if needed, then up to `most` lines.
## `least` is the smallest size, 0 for 70 per cent. What does not fit even so goes below it.
static func lay(font: Font, text: String, px: int, room: float, most := 1, least := 0) -> Array:
	var key := [Say.code, font.get_instance_id(), text, px, roundi(room), most, least]
	if _kept.has(key):
		return _kept[key]
	if _kept.size() > KEPT:
		_kept.clear()
	_kept[key] = _lay(font, text, px, room, most, least if least else ceili(px * 0.7))
	return _kept[key]


static func _lay(font: Font, text: String, px: int, room: float, most: int, least: int) -> Array:
	for count in range(1, most + 1):
		var last := count == most
		var size := px if count == 1 else ceili(px * 0.86)
		while size >= (8 if last else maxi(least, ceili(px * 0.8))):
			var rows := Say.rows(font, text, size, room) if count > 1 else PackedStringArray([text])
			if rows.size() <= count and wide(font, rows, size) <= room:
				return [size, rows]
			size -= 1
	return [least, Say.rows(font, text, least, room)]


static func wide(font: Font, rows: PackedStringArray, px: int) -> float:
	var most := 0.0
	for row in rows:
		most = maxf(most, font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return most


## Draws it. `at` is where the base line of the Chinese text is; the lines stand around its middle. `align` 0 begins
## at the point, 0.5 has its middle there, 1 ends there. Gives the width of the longest line.
static func write(on: CanvasItem, font: Font, text: String, at: Vector2, px: int, room: float, tint: Color, align := 0.0, most := 1, least := 0) -> float:
	var made := lay(font, text, px, room, most, least)
	var size: int = made[0]
	var rows: PackedStringArray = made[1]
	var pitch := size * 1.22
	var y := at.y - px * 0.36 + size * 0.36 - (rows.size() - 1) * pitch * 0.5
	for i in rows.size():
		var x := at.x
		if align > 0.0:
			x -= font.get_string_size(rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * align
		on.draw_string(font, Vector2(x, y + i * pitch), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)
	return wide(font, rows, size)
