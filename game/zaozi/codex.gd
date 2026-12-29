extends "res://zaozi/paper.gd"
## The dictionary (字典): every character, how it is put together and what it does. Those that the player has
## formed once are in ink, the others grey.

signal closed()

const Book := preload("res://zaozi/book.gd")
const Say := preload("res://tongue/say.gd")
const PAGE := Rect2(40, 28, 1520, 844)
const CARD := Vector2(180, 142)
const ACROSS := 8


func open() -> void:
	Book.load_once()
	show()
	queue_redraw()


func doors() -> Array[Dictionary]:
	return [{"id": "close", "box": Rect2(1396, 44, 148, 48), "text": "合上   Esc", "px": 21, "strong": true}]


func press(_id: String) -> void:
	hide()
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed():
		return
	# The page below must not hear anything.
	get_viewport().set_input_as_handled()
	if not event.is_echo() and event.keycode in [KEY_ESCAPE, KEY_TAB, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		press("close")


static func card(i: int) -> Rect2:
	return Rect2(Vector2(66 + i % ACROSS * (CARD.x + 4), 116 + i / ACROSS * (CARD.y + 8)), CARD)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, 0.9))
	frame(PAGE, Color("d9c8a0"), GOLD)
	glyph(Vector2(88, 70), "字", 44, INK)
	glyph(Vector2(134, 70), "典", 44, INK)
	var list := Words.WORDS.keys()
	words(Rect2(176, 46, 700, 48), Say.put("拼出过 %d 个，还有 %d 个没拼过", [Book.found.size(), list.size() - Book.found.size()]), 23, INK)
	var shown := ""
	for i in list.size():
		var word: String = list[i]
		var data: Dictionary = Words.WORDS[word]
		var known: bool = Book.found.has(word)
		var box := card(i)
		if box.has_point(pointer):
			shown = word
		var color: Color = INKS[data.element] if known else Color("8b8471")
		draw_rect(box, PAPER if known else Color("cfc0a0"))
		draw_rect(box, color, false, 4.0 if box.has_point(pointer) else 2.0)
		glyph(box.position + Vector2(48, 50), word, 72, color)
		var said := meaning(word)
		var facts := [[data.element + "行" if dense() else Say.word(data.element), 17, color, true],
			[Say.put("%d 文", Words.price(Words.parts(word))), 17, INK], ["" if known else "没拼过", 15, color]]
		if said: # Then four of them are beside the character.
			facts.push_front([said, 17, INK, true])
		for k in facts.size():
			var y: float = 8 + k * 21 if said else [12, 40, 66][k]
			words(Rect2(box.position + Vector2(94, y), Vector2(80, 21 if said else 26)), facts[k][0], facts[k][1] - (1 if said else 0), facts[k][2], HORIZONTAL_ALIGNMENT_LEFT, facts[k].size() > 3)
		words(Rect2(box.position + Vector2(8, 94), Vector2(164, 24)), Words.recipe(word), 16, INK, HORIZONTAL_ALIGNMENT_CENTER)
		words(Rect2(box.position + Vector2(8, 116), Vector2(164, 22)), data.short, 15, color, HORIZONTAL_ALIGNMENT_CENTER)
	var bar := Rect2(66, 722, 1468, 132)
	draw_rect(bar, PAPER)
	draw_rect(bar, LINE, false, 2.0)
	if shown:
		glyph(bar.position + Vector2(70, 66), shown, 96, INKS[Words.WORDS[shown].element])
		named(Rect2(bar.position + Vector2(140, 14), Vector2(1300, 48)), shown, Words.recipe(shown), 28, INK, INK, true)
		words(Rect2(bar.position + Vector2(140, 66), Vector2(1300, 48)), Words.line(shown), 26, INK)
	elif not dense():
		flow(Rect2(bar.position + Vector2(24, 10), Vector2(1420, 116)), [["把鼠标放在一个字上，看它怎么打。", 22, INK, true],
			["三件的字先成，再从上到下、从左到右；同一格先看左右，再看上下。两件一行、一件一行时，单独的那件放在哪一头都行。", 20, INK],
			["相生：木生火，火生土，土生金，金生水，水生木。相克：金克木，木克土，土克水，水克火，火克金。", 20, INK]])
	else:
		words(Rect2(bar.position + Vector2(24, 8), Vector2(1420, 38)), "把鼠标放在一个字上，看它怎么打。", 22, INK)
		words(Rect2(bar.position + Vector2(24, 46), Vector2(1420, 38)), "三件的字先成，再从上到下、从左到右；同一格先看左右，再看上下。两件一行、一件一行时，单独的那件放在哪一头都行。", 20, INK)
		words(Rect2(bar.position + Vector2(24, 84), Vector2(1420, 38)), "相生：木生火，火生土，土生金，金生水，水生木。相克：金克木，木克土，土克水，水克火，火克金。", 20, INK)
	draw_doors()
