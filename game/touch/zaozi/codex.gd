extends "res://zaozi/codex.gd"
## The dictionary of 造字 on a phone: every character large, and what the touched one does below.

const Room := preload("res://touch/zaozi/room.gd")
const MANY := 11

var _shown := ""


func _ready() -> void:
	super()
	least = Room.least()


func open() -> void:
	_shown = ""
	pointer = Vector2(-1, -1)
	super()


func doors() -> Array[Dictionary]:
	return [{"id": "close", "box": Rect2(Room.of(self).end.x - 220, 12, 220, Room.KEY), "text": "合上", "px": 42, "strong": true}]


func box_of(i: int) -> Rect2:
	var room := Room.of(self)
	var step := Vector2(room.size.x / MANY, 158)
	return Rect2(room.position + Vector2(i % MANY * step.x, 136 + i / MANY * step.y), step - Vector2(10, 10))


func _gui_input(event: InputEvent) -> void:
	super(event)
	if event is InputEventMouseButton and event.pressed:
		var list := Words.WORDS.keys()
		for i in list.size():
			if box_of(i).has_point(event.position):
				_shown = list[i]
				cue.emit("start")


func _draw() -> void:
	var room := Room.of(self)
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	glyph(room.position + Vector2(36, 66), "字", 64, GOLD)
	glyph(room.position + Vector2(104, 66), "典", 64, GOLD)
	var list := Words.WORDS.keys()
	words(Rect2(room.position.x + 166, 32, 760, 68), Say.put("拼出过 %d 个，还有 %d 个", [Book.found.size(), list.size() - Book.found.size()]), 34, TEXT)
	for i in list.size():
		var word: String = list[i]
		var box := box_of(i)
		var known: bool = Book.found.has(word)
		var color: Color = INKS[Words.WORDS[word].element] if known else Color("8b8471")
		draw_rect(box, PAPER if known else Color("cfc0a0"))
		draw_rect(box, GOLD if word == _shown else color, false, 8.0 if word == _shown else 2.0)
		var said := meaning(word)
		glyph(box.position + Vector2(box.size.x * 0.5, 42 if said else 56), word, 70 if said else 88, color)
		small_words(Rect2(box.position + Vector2(6, 78), Vector2(box.size.x - 12, 32)), said, 25, 15, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
		words(Rect2(box.position + Vector2(2, 106), Vector2(box.size.x - 4, 36)), "".join(Words.parts(word).split()), Room.SMALL, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var top := box_of(MANY * 2).end.y + 14
	var bar := Rect2(room.position.x, top, room.size.x, room.end.y - top)
	frame(bar)
	if _shown == "" and not dense():
		flow(bar.grow_individual(-24, -12, -24, -10), [["点一个字，看它怎么拼、怎么打。", 34, GOLD], ["相生（挨着出手更快）：木生火，火生土，土生金，金生水，水生木。", 30, TEXT],
			["相克（多打三成）：金克木，木克土，土克水，水克火，火克金。", 30, TEXT]])
	elif _shown == "":
		for i in 3:
			words(Rect2(bar.position + Vector2(24, 12 + i * (bar.size.y - 24) / 3.0), Vector2(bar.size.x - 48, (bar.size.y - 24) / 3.0)), ["点一个字，看它怎么拼、怎么打。",
				"相生（挨着出手更快）：木生火，火生土，土生金，金生水，水生木。", "相克（多打三成）：金克木，木克土，土克水，水克火，火克金。"][i], 34 if i == 0 else 30, GOLD if i == 0 else TEXT)
	else:
		var data: Dictionary = Words.WORDS[_shown]
		var high := minf(bar.size.y - 24, 190.0)
		var sheet := Rect2(bar.position + Vector2(14, 12), Vector2.ONE * high)
		square(sheet)
		glyph(sheet.get_center(), _shown, high * 0.82, INKS[data.element])
		var x := sheet.end.x + 26
		var wide := bar.end.x - x - 16
		var facts := Say.put("%s　%s行　%d 文%s", [StringName(Words.recipe(_shown)), data.element, Words.price(Words.parts(_shown)), "" if Book.found.has(_shown) else "　没拼过"])
		named(Rect2(x, bar.position.y + 12, wide, 54), _shown, facts, 40, GOLD, GOLD, true)
		var rows := Room.rows(Words.line(_shown), get_theme_default_font(), 36, wide)
		for i in rows.size():
			words(Rect2(x, bar.position.y + 72 + i * 48, wide + 40, 48), rows[i], 36, TEXT)
	draw_doors()
