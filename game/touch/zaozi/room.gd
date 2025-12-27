extends RefCounted
## What the pages of 造字 on a phone share. Texts have at least 28 units, buttons 108. See touch/page.gd.

const Touch := preload("res://touch/touch.gd")
const KEY := 108.0
const SMALL := 28


## The part of a page that neither notch nor home bar cover.
static func of(page: Control) -> Rect2:
	var edge := Touch.edges()
	return Rect2(edge.x + 28.0, 0, page.size.x - edge.x - edge.z - 56.0, page.size.y - maxf(16.0, edge.w))


## Splits a text into rows that are not longer than `wide`.
static func rows(text: String, font: Font, px: int, wide: float) -> PackedStringArray:
	var found := PackedStringArray([""])
	for i in text.length():
		var longer := found[-1] + text[i]
		if font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide and not text[i] in "，。、；：":
			found.append(text[i])
		else:
			found[-1] = longer
	return found
