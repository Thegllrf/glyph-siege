extends "res://zaozi/shop.gd"
## The shop of 造字 on a phone: the board on the left, the goods on the right. The piece in the hand is above the
## finger, the cell below the finger is where it goes.

const Room := preload("res://touch/zaozi/room.gd")

var _room := Rect2()


func _init() -> void:
	super()
	slack = 30.0


func _ready() -> void:
	super()
	least = Room.least()


func open(current: Run) -> void:
	_layout()
	super(current)


func _process(delta: float) -> void:
	super(delta)
	if is_visible_in_tree() and Room.of(self) != _room:
		queue_redraw()


func _layout() -> void:
	_room = Room.of(self)
	var low := _room.end.y
	side = minf(148.0, (_room.size.x - 664.0) / 5) # The goods need the rest.
	corner = Vector2(_room.position.x + 8, 98)
	var seat := minf(118.0, (side * 5 - 4) / 6)
	bench = Rect2(corner.x, low - seat, seat, seat)
	var x := corner.x + side * Board.WIDTH + 36
	var wide := _room.end.x - x
	gap = 12.0
	lock = Room.KEY
	card = Rect2(x, 130, (wide - gap * 4) / 5, 292)
	var half := (wide - 14) * 0.42
	till = Rect2(x + half + 14, 436, wide - half - 14, Room.KEY)
	var last := low - 124
	info = Rect2(x, 558, wide, last - 14 - 558)
	foe = Rect2(x, last, wide - _go() - 14, 124)


## How wide the button is that begins the fight.
func _go() -> float:
	return 320.0 if _room.size.x > 1700.0 else 250.0


func doors() -> Array[Dictionary]:
	return [
		{"id": "roll", "box": Rect2(card.position.x, till.position.y, till.position.x - 14 - card.position.x, Room.KEY), "text": Say.put("换货  %d 文", run.roll_price()), "off": run.coins < run.roll_price(), "px": 36},
		{"id": "fight", "box": Rect2(foe.end.x + 14, foe.position.y, _go(), 124), "text": "开战", "strong": true, "px": 54},
		{"id": "book", "box": Rect2(_room.end.x - 314, 10, 150, Room.KEY), "text": "字典", "px": 36},
		{"id": "leave", "box": Rect2(_room.end.x - 150, 10, 150, Room.KEY), "text": "离开", "px": 36},
	]


func _draw() -> void:
	_layout()
	if run == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	_draw_head()
	_draw_board()
	_draw_bench()
	_draw_offers()
	_draw_till("拖到这里卖掉，收回一半", 32)
	_draw_info()
	_draw_rival()
	draw_doors()
	if held:
		var goal := target()
		if goal.has_area():
			draw_rect(goal.grow(-5), Color(INK, 0.8), false, 7.0)
		_draw_hand(pointer - Vector2(0, 118), 126.0)
	if _refusal_left > 0.0:
		_draw_refusal(Rect2(corner.x + 60, 340, 620, 90), 36)


## Where the piece in the hand would go: the cell or seat below the finger.
func target() -> Rect2:
	var place := place_at(pointer)
	return _box(place) if held and place.x in [Run.GRID, Run.BENCH] else Rect2()


func _draw_head() -> void:
	var part := side / 148.0
	words(Rect2(corner.x, 14, 190 if dense() else int(172 * part), 68), Say.put("第 %d 回合", run.number), 36, TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	var step := (24.0 if dense() else 21.0) * part
	for row: Array in [["胜", 0.29, Run.WINS, run.wins, GOLD], ["败", 0.72, Run.LOSSES, run.losses, BAD]]:
		var x: float = corner.x + row[1] * side * Board.WIDTH
		var first := x + 50
		if dense():
			words(Rect2(x, 14, 40, 68), Say.sign_of(row[0]), 32, DIM)
		else: # The word ends where the dots begin.
			first = corner.x + (285.0 if row[0] == "胜" else 610.0) * part
			small_words(Rect2(first - 106 * part, 14, 90 * part, 68), Say.word(row[0]), 28, 18, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		for i: int in row[2]:
			draw_circle(Vector2(first + i * step, 48), step * 0.37, row[4] if i < row[3] else Color(row[4], 0.16), true, -1, true)
	words(Rect2(card.position.x, 10, 260 if dense() else int(_room.end.x - 330 - card.position.x), Room.KEY), Say.put("%d 文", run.coins), 60, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)


func _draw_hint(box: Rect2, hint: Dictionary, _cell: int) -> void:
	var data: Dictionary = Words.WORDS[hint.word]
	var color: Color = INKS[data.element]
	var hot := box.has_point(pointer)
	var strip := Rect2(box.position + Vector2(4, side - 42), Vector2(side - 8, 38))
	if hint.missing:
		draw_rect(box.grow(-6), Color(PAPER, 0.7))
		draw_rect(box.grow(-7), Color(color, 0.75), false, 2.0)
		glyph(box.get_center() - Vector2(0, 14), hint.word, 60, Color(color, 0.6))
		_name_hint(box, hint.word, color)
		small_words(strip, "差一件", Room.SMALL, 17, Color(color, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
		return
	draw_rect(box.grow(-3), PAPER.lerp(color, 0.32 if hot else 0.2))
	draw_rect(box.grow(-4), color, false, 7.0 if hot else 4.0)
	glyph(box.get_center() - Vector2(0, 18 if meaning(hint.word) == "" else 8), hint.word, 88 if meaning(hint.word) == "" else 72, INK)
	_name_hint(box, hint.word, INK)
	draw_rect(strip, color)
	small_words(strip.grow_individual(0 if dense() else -5, 0, 0 if dense() else -5, 0), data.short, Room.SMALL, 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)


func _name_hint(box: Rect2, word: String, color: Color) -> void:
	small_words(Rect2(box.position + Vector2(8, 6), Vector2(side - 16, 26)), meaning(word), 22, 15, color, HORIZONTAL_ALIGNMENT_CENTER, true)


func _draw_bench() -> void:
	for i in Run.SEATS:
		var box := seat_box(i)
		square(box, Color("d8caa6"), Color(LINE, 0.6))
		var content := run.grip(Vector2i(Run.BENCH, i))
		if held and _from == Vector2i(Run.BENCH, i):
			content = content[0] if content != held else ""
		if content:
			_draw_content(box.get_center(), content, 78)
		else:
			small_words(box.grow(0 if dense() else -4), "备用", Room.SMALL, 18, Color(INKS["土"], 0.55), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_offers() -> void:
	var owned := run.owned()
	for i in Run.OFFERS:
		var box := card_box(i)
		var offer := run.offers[i]
		var goods: String = offer.piece
		if held and _from == Vector2i(Run.SHOP, i):
			goods = ""
		if goods == "":
			frame(box, Color("0d1718"), Color(EDGE, 0.4))
			continue
		var data: Dictionary = Words.PIECES[goods]
		var dear: bool = data.price > run.coins
		frame(box, PANEL, GOLD if offer.locked else EDGE)
		var said := meaning(goods)
		var wide := 76.0 if said else 100.0
		var sheet := Rect2(box.position + Vector2((box.size.x - wide) * 0.5, 6 if said else 8), Vector2.ONE * wide)
		square(sheet, PAPER.darkened(0.35) if dear else PAPER)
		_draw_content(sheet.get_center(), goods, 62 if said else 82)
		small_words(Rect2(box.position + Vector2(4, 83), Vector2(box.size.x - 8, 30)), said, 26, 18, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
		var makes := _makes(owned, goods)
		words(Rect2(box.position + Vector2(4, 110), Vector2(box.size.x - 8, 34)), Say.of("成 ") + makes.left(3) if makes else data.element + "行" if dense() else Say.word(data.element), Room.SMALL if dense() else 26,
			TEXT if makes else DIM, HORIZONTAL_ALIGNMENT_CENTER)
		words(Rect2(box.position + Vector2(4, 144), Vector2(box.size.x - 8, 38)), Say.put("%d 文", data.price), 34, BAD if dear else GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
		var bar := Rect2(box.position + Vector2(0, box.size.y - lock), Vector2(box.size.x, lock))
		draw_line(bar.position, bar.position + Vector2(bar.size.x, 0), EDGE, 1.5)
		if offer.locked:
			draw_rect(bar.grow(-1.5), GOLD)
		words(inner(bar), "已留" if offer.locked else "留住", 32, NIGHT if offer.locked else DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_word(_at: Vector2, word: String, note: String) -> void:
	_tell(word, INKS[Words.WORDS[word].element], Words.recipe(word), note, Words.line(word))


func _draw_piece(_at: Vector2, content: String) -> void:
	if content.length() == 2:
		_draw_word(_at, Words.framed(content), Say.put("拖中间取出「%s」", StringName(content[1])))
		return
	var data: Dictionary = Words.PIECES[content]
	var lit := _hints.values().any(func(hint: Dictionary) -> bool: return hint.missing == 0)
	_tell(content, INKS[data.element], Say.put("%d 文", data.price), "放到亮起来的格子就成字" if lit else "先放着，等另一半", Say.of("没拼成字时：") + Words.alone(content))


## One character or piece: the sign, a head, a note beside it, and up to two rows about what it does.
func _tell(sign: String, color: Color, head: String, note: String, about: String) -> void:
	var at := info.position
	var sheet := Rect2(at + Vector2(12, 12), Vector2.ONE * minf(130.0, info.size.y - 24))
	square(sheet)
	_draw_content(sheet.get_center(), sign, 104) if Words.PIECES.has(sign) else glyph(sheet.get_center(), sign, 108, color)
	var x := sheet.end.x + 20
	var wide := info.end.x - x - 14
	if not dense():
		named(Rect2(x, at.y + 6, wide, 44), sign, head, 34, TEXT, TEXT, true)
		flow(Rect2(x, at.y + 52, wide, info.size.y - 58), [[about, 28, TEXT], [note, 25, GOLD]])
		return
	words(Rect2(x, at.y + 8, wide, 44), head, 34, TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	var used := bold.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 26
	if wide - used > 240:
		words(Rect2(x + used, at.y + 10, wide - used, 42), note, Room.SMALL, GOLD)
	_rows(about, Rect2(x, at.y + 56, wide, 0), 30, TEXT, 3 if info.size.y > 170 else 2)


func _rows(text: String, box: Rect2, px: int, color: Color, most: int) -> void:
	var list := Room.rows(text, get_theme_default_font(), px, box.size.x)
	if list.size() > most and px > Room.SMALL:
		px = Room.SMALL
		list = Room.rows(text, get_theme_default_font(), px, box.size.x)
	for i in mini(most, list.size()):
		words(Rect2(box.position + Vector2(0, i * px * 1.3), Vector2(box.size.x + 40, px * 1.3)), list[i], px, color)


func _draw_list(_at: Vector2) -> void:
	var list := _units.filter(func(unit: Dictionary) -> bool: return unit.word != "")
	var box := info.grow_individual(-20, -12, -14, 0)
	if list.is_empty() and not dense():
		flow(Rect2(box.position, box.size - Vector2(0, 10)), [["把部件拖进左边的格子，拼成字", 34, GOLD, true],
			["左右、上下摆对就成字，亮起来的格子放下就成。方框和门能装东西。赢 10 场通关，输 5 场结束。", 30, TEXT]])
		return
	if list.is_empty():
		words(Rect2(box.position, Vector2(box.size.x, 40)), "把部件拖进左边的格子，拼成字", 34, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
		_rows(Say.of("左右、上下摆对就成字，亮起来的格子放下就成。方框和门能装东西。赢 10 场通关，输 5 场结束。"), Rect2(box.position + Vector2(0, 44), box.size), 30, TEXT, 3 if info.size.y > 170 else 2)
		return
	var x := box.position.x
	var title := Say.of("上场的字")
	words(Rect2(box.position, Vector2(box.size.x, 40)), title, 32, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	var step := 70.0
	if meaning(list[0].word) and info.size.y > 160: # Below each character stands what it means.
		step = clampf(box.size.x / list.size(), 70.0, 150.0)
	for i in list.size():
		if x + 30 > box.end.x:
			break
		glyph(Vector2(x + (32.0 if step == 70.0 else step * 0.5), box.position.y + 80), list[i].word, 60, Words.color(list[i].element))
		if step > 90.0:
			small_words(Rect2(x + 3, box.position.y + 114, step - 6, 30), meaning(list[i].word), 24, 16, DIM, HORIZONTAL_ALIGNMENT_CENTER)
		x += step
	var main := Board.main_element(_units)
	if main:
		var used := 160.0 if dense() else bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 32
		words(Rect2(box.position + Vector2(used, 0), Vector2(box.size.x - used, 40)), Say.put("主行「%s」，怕「%s」", [main, foe_of(main)]), 30, DIM)


func _draw_rival() -> void:
	frame(foe)
	var at := foe.position
	small_board(Board.from_text(run.rival.text), at + Vector2(8, 8), 27)
	var wide := foe.size.x - 166
	words(Rect2(at + Vector2(158, 14), Vector2(wide, 46)), (Say.of("对手 ") if wide > 260 else "") + run.rival.name, 34, TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	var text := "主行「%s」，用「%s」字打它多三成" if wide > 460 else "主行%s，怕%s"
	var both := [run.rival.main, foe_of(run.rival.main)]
	if not dense() and get_theme_default_font().get_string_size(Say.put(text, both), HORIZONTAL_ALIGNMENT_LEFT, -1, least).x > wide:
		text = "主行%s，怕%s"
	words(Rect2(at + Vector2(158, 62), Vector2(wide, 44)), Say.put(text, both), 30, DIM)
