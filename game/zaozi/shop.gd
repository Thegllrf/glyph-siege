extends "res://zaozi/paper.gd"
## The shop between two fights: five offers, the bench and the board. A piece is dragged, or clicked and put down
## with a second click. While it is in the hand, every cell where it forms a character shows that character.

signal fight()
signal leave()
signal dictionary()

const Run := preload("res://zaozi/run.gd")
const Book := preload("res://zaozi/book.gd")
const Say := preload("res://tongue/say.gd")
const JOIN := 0.26 # Seconds in which the pieces fly together.
const POP := 0.45
const TELL := 4.0

## Where everything lies. touch/zaozi/shop.gd has other places for a phone.
var corner := Vector2(56, 104) # Of the board.
var side := 126.0
var bench := Rect2(56, 654, 100, 100)
var card := Rect2(736, 104, 152, 196)
var gap := 12.0
var lock := 34.0 # Height of the lower edge of a card.
var till := Rect2(1064, 312, 480, 56)
var info := Rect2(736, 384, 808, 336)
var foe := Rect2(736, 736, 540, 140)
var slack := 10.0 # A press that moves less than this is a click.
var run: Run
var held := "" # The piece in the hand.
var _from := Vector2i.ZERO
var _inner := false
var _pressed := Vector2.ZERO
var _sticky := false # Picked up with a click: the next click puts it down.
var _hints := {}
var _units: Array[Dictionary] = []
var _joining := {} # First cell of a new character -> seconds since it was formed.
var _news := "" # The character that was formed last.
var _new_word := false
var _news_left := 0.0
var _refusal := ""
var _refusal_left := 0.0


func open(current: Run) -> void:
	run = current
	_joining.clear()
	_news_left = 0.0
	_drop()
	_units = run.board.units()
	show()
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var moving := not _joining.is_empty() or _news_left > 0.0 or _refusal_left > 0.0
	for cell: int in _joining.keys():
		_joining[cell] += delta
		if _joining[cell] > JOIN + POP:
			_joining.erase(cell)
	_news_left = maxf(0.0, _news_left - delta)
	_refusal_left = maxf(0.0, _refusal_left - delta)
	if moving:
		queue_redraw()


func doors() -> Array[Dictionary]:
	return [
		{"id": "roll", "box": Rect2(736, 312, 312, 56), "text": Say.put("换货  %d 文   R", run.roll_price()), "off": run.coins < run.roll_price()},
		{"id": "fight", "box": Rect2(1292, 736, 252, 140), "text": "开战   空格", "strong": true, "px": 34},
		{"id": "book", "box": Rect2(1236, 26, 148, 48), "text": "字典   Tab", "px": 21},
		{"id": "leave", "box": Rect2(1396, 26, 148, 48), "text": "离开   Esc", "px": 21},
	]


func press(id: String) -> void:
	_drop()
	match id:
		"roll":
			if run.reroll():
				cue.emit("coin")
			else:
				_refuse("钱不够换货")
		"fight":
			if run.board.price() == 0:
				_refuse("先往格子里放几个部件")
			else:
				fight.emit()
		"book":
			dictionary.emit()
		"leave":
			leave.emit()
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	match event.keycode:
		KEY_R:
			press("roll")
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			press("fight")
		KEY_TAB:
			press("book")
		KEY_ESCAPE:
			if held:
				_drop()
				queue_redraw()
			else:
				press("leave")
		_:
			return
	get_viewport().set_input_as_handled()


func card_box(i: int) -> Rect2:
	return Rect2(card.position + Vector2(i * (card.size.x + gap), 0), card.size)


func seat_box(i: int) -> Rect2:
	return Rect2(bench.position + Vector2(i * (bench.size.x + 6), 0), bench.size)


## The place under a point, x is -1 if there is none.
func place_at(at: Vector2) -> Vector2i:
	for i in Run.OFFERS:
		if card_box(i).has_point(at):
			return Vector2i(Run.SHOP, i)
	for i in Run.SEATS:
		if seat_box(i).has_point(at):
			return Vector2i(Run.BENCH, i)
	var cell := ((at - corner) / side).floor()
	if cell.x >= 0 and cell.x < Board.WIDTH and cell.y >= 0 and cell.y < Board.HEIGHT:
		return Vector2i(Run.GRID, int(cell.x + cell.y * Board.WIDTH))
	return Vector2i(-1, 0)


func _box(place: Vector2i) -> Rect2:
	match place.x:
		Run.SHOP:
			return card_box(place.y)
		Run.BENCH:
			return seat_box(place.y)
	return cell_box(corner, side, place.y)


func _gui_input(event: InputEvent) -> void:
	super(event)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if held:
				_put_down(pointer)
			else:
				_pick_up(pointer)
		elif held and not _sticky:
			if pointer.distance_to(_pressed) < slack:
				_sticky = true
			else:
				_put_down(pointer)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_send(pointer)
	elif event is InputEventMouseMotion and not held:
		_look_ahead()


## The hints for an offer or a waiting piece show before it is picked up.
func _look_ahead() -> void:
	var place := place_at(pointer)
	var goods := run.look(place) if place.x in [Run.SHOP, Run.BENCH] else ""
	_hints = run.board.hints(goods) if goods else {}


func _pick_up(at: Vector2) -> void:
	var place := place_at(at)
	if place.x < 0:
		return
	if place.x == Run.SHOP and at.y > card_box(place.y).end.y - lock:
		if run.offers[place.y].piece:
			run.lock(place.y)
			cue.emit("start")
		return
	# In the middle of a frame lies the goods that it holds.
	var box := _box(place)
	_inner = Rect2(box.position + box.size * 0.25, box.size * 0.5).has_point(at)
	var goods := run.grip(place, _inner)
	if goods == "":
		return
	if place.x == Run.SHOP and run.coins < Words.price(goods):
		_refuse(Say.put("钱不够，这件要 %d 文", Words.price(goods)))
		return
	held = goods
	_from = place
	_pressed = at
	_sticky = false
	_hints = _without_held().hints(held)
	cue.emit("start")


## The board as it is while the piece is in the hand.
func _without_held() -> Board:
	var board: Board = run.board.copy()
	if held and _from.x == Run.GRID:
		var all := board.cells[_from.y]
		board.cells[_from.y] = all[0] if all != held else ""
	return board


func _drop() -> void:
	held = ""
	_sticky = false
	_hints = {}


func _put_down(at: Vector2) -> void:
	var to := place_at(at)
	if till.has_point(at):
		if _from.x == Run.SHOP:
			_refuse("还没买，不能卖")
		elif run.sell(_from, _inner):
			cue.emit("coin")
	elif to.x < 0 or to.x == Run.SHOP:
		pass
	elif to != _from:
		if run.move(_from, to, _inner):
			cue.emit("buy" if _from.x == Run.SHOP else "swap")
		else:
			_refuse("备用格满了，先腾个位置")
	_drop()
	_changed()


## A click with the other button: to the first free seat of the bench.
func _send(at: Vector2) -> void:
	if held:
		_drop()
		return
	var place := place_at(at)
	if place.x < 0 or place.x == Run.BENCH or run.look(place) == "":
		return
	if place.x == Run.SHOP and run.coins < Words.price(run.look(place)):
		_refuse(Say.put("钱不够，这件要 %d 文", Words.price(run.look(place))))
	elif run.seat() < 0:
		_refuse("备用格满了，先腾个位置")
	elif run.move(place, Vector2i(Run.BENCH, run.seat())):
		cue.emit("buy" if place.x == Run.SHOP else "swap")
	_changed()


## Looks for characters that were not there before.
func _changed() -> void:
	var before := {}
	for unit in _units:
		if unit.word:
			before[unit.word + str(unit.cells)] = true
	_units = run.board.units()
	_joining.clear()
	for unit in _units:
		if unit.word and not before.has(unit.word + str(unit.cells)):
			_joining[unit.cells[0]] = 0.0
			_news = unit.word
			_new_word = Book.note(unit.word)
			_news_left = TELL
	if not _joining.is_empty():
		cue.emit("evolve" if _new_word else "level_up")
	queue_redraw()


func _refuse(why: String) -> void:
	_refusal = why
	_refusal_left = 2.0
	cue.emit("refuse")
	queue_redraw()


func _draw() -> void:
	if run == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	_draw_head()
	_draw_board()
	_draw_bench()
	_draw_offers()
	_draw_till("把部件拖到这里卖掉，收回一半的钱", 21)
	_draw_info()
	_draw_rival()
	draw_doors()
	if held:
		_draw_hand(pointer, 88.0)
	if _refusal_left > 0.0:
		_draw_refusal(Rect2(corner.x + 90, 340, 450, 60), 24)


func _draw_till(offer: String, px: int) -> void:
	var sale := held and _from.x != Run.SHOP
	frame(till, Color("2a1a16") if sale else PANEL, BAD if sale else EDGE)
	words(inner(till), Say.put("松手卖掉，得 %d 文", Run.refund(held)) if sale else offer, px, TEXT if held else DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_hand(at: Vector2, wide: float) -> void:
	draw_rect(Rect2(at - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), Color(PAPER, 0.92))
	_draw_content(at, held, wide * 0.82)


func _draw_refusal(box: Rect2, px: int) -> void:
	frame(box, Color("2a1512f5"), BAD)
	words(inner(box), _refusal, px, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)


func _draw_head() -> void:
	glyph(Vector2(78, 50), "造", 46, GOLD)
	glyph(Vector2(126, 50), "字", 46, GOLD)
	words(Rect2(170, 26, 150, 48), Say.put("第 %d 回合", run.number), 27, TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	# Longer words push the dots together.
	var step := 26 if dense() else 22
	if dense():
		words(Rect2(330, 26, 40, 48), Say.sign_of("胜"), 22, DIM)
		words(Rect2(650, 26, 40, 48), Say.sign_of("败"), 22, DIM)
	else:
		words(Rect2(318, 26, 82, 48), Say.word("胜"), 21, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		words(Rect2(630, 26, 82, 48), Say.word("败"), 21, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in Run.WINS:
		var at := Vector2((372 if dense() else 418) + i * step, 50)
		draw_circle(at, 9, GOLD if i < run.wins else Color(GOLD, 0.16))
	for i in Run.LOSSES:
		var at := Vector2((692 if dense() else 730) + i * step, 50)
		draw_circle(at, 9, BAD if i < run.losses else Color(BAD, 0.16))
	words(Rect2(870, 20, 330, 60), Say.put("%d 文", run.coins), 40, GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)


func _draw_content(at: Vector2, content: String, px: float, alpha := 1.0) -> void:
	if content.length() == 2:
		var word := Words.framed(content)
		glyph(at, word, px, Color(INKS[Words.WORDS[word].element], alpha))
	else:
		piece(at, content, px, Color(INKS[Words.PIECES[content].element], alpha))


func _draw_board() -> void:
	draw_rect(Rect2(corner, Vector2(Board.WIDTH, Board.HEIGHT) * side).grow(8), Color("d9c8a0"))
	for i in Board.CELLS:
		square(cell_box(corner, side, i))
	var gone := _from.y if held and _from.x == Run.GRID else -1
	# While something of the board is in the hand, its cells show what would stay.
	var units := _without_held().units() if gone >= 0 else _units
	for unit in units:
		var color: Color = INKS[unit.element]
		if unit.word == "":
			var box := cell_box(corner, side, unit.cells[0])
			_draw_content(box.get_center(), unit.piece, side * 0.62, 0.85)
			continue
		var age: float = _joining.get(unit.cells[0], 9.0) if gone < 0 else 9.0
		var seat := seat_of(unit.cells, corner, side)
		var whole := side * (0.86 if unit.cells.size() == 1 else 0.98)
		tile(unit.cells, corner, side, color, 0.24 * clampf(age / JOIN, 0.0, 1.0))
		if age < JOIN:
			# The pieces fly to where the character will stand.
			for k: int in unit.piece.length():
				var cell: int = unit.cells[mini(k, unit.cells.size() - 1)]
				var start := cell_box(corner, side, cell).get_center() + (Vector2(0, -40) if unit.cells.size() == 1 and k == 1 else Vector2.ZERO)
				glyph(start.lerp(seat, ease(age / JOIN, 2.6)), unit.piece[k], side * 0.62, color)
			continue
		var late := (age - JOIN) / POP
		if late < 1.0:
			draw_arc(seat, side * (0.4 + 0.7 * late), 0, TAU, 48, Color(color, 1.0 - late), 6.0, true)
			glyph(seat, unit.word, whole, color.lerp(INK, late), 1.0 + 0.45 * pow(1.0 - late, 3.0))
		else:
			glyph(seat, unit.word, whole, INK)
		if unit.cells.size() > 1:
			for k: int in unit.cells.size():
				var box := cell_box(corner, side, unit.cells[k])
				var right: bool = unit.cells.any(func(c: int) -> bool: return c == unit.cells[k] - 1)
				glyph(box.position + Vector2(side - 18 if right else 18.0, 18), unit.piece[k], 24, Color(color, 0.9))
	for cell: int in _hints:
		_draw_hint(cell_box(corner, side, cell), _hints[cell], cell)


func _draw_hint(box: Rect2, hint: Dictionary, cell: int) -> void:
	var data: Dictionary = Words.WORDS[hint.word]
	var color: Color = INKS[data.element]
	var hot := box.has_point(pointer)
	if hint.missing:
		draw_rect(box.grow(-6), Color(PAPER, 0.7))
		draw_rect(box.grow(-7), Color(color, 0.75), false, 2.0)
		glyph(box.get_center() - Vector2(0, 8), hint.word, 46, Color(color, 0.6))
		_name_hint(box, hint.word, color)
		words(Rect2(box.position + Vector2(8, side - 34), Vector2(side - 16, 24)), "还差一件", 16, Color(color, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
		return
	draw_rect(box.grow(-3), PAPER.lerp(color, 0.32 if hot else 0.2))
	draw_rect(box.grow(-4), color, false, 6.0 if hot else 4.0)
	glyph(box.get_center() - Vector2(0, 12 if meaning(hint.word) == "" else 7), hint.word, 78 if meaning(hint.word) == "" else 66, INK)
	_name_hint(box, hint.word, INK)
	draw_rect(Rect2(box.position + Vector2(4, side - 32), Vector2(side - 8, 28)), color)
	words(Rect2(box.position + Vector2(8, side - 31), Vector2(side - 16, 26)), data.short, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)


## What the character that would stand there means, at the top of the cell.
func _name_hint(box: Rect2, word: String, color: Color) -> void:
	words(Rect2(box.position + Vector2(8, 7), Vector2(side - 16, 17)), meaning(word), 15, color, HORIZONTAL_ALIGNMENT_CENTER, true)


func _draw_bench() -> void:
	words(Rect2(56, 622, 636, 28), "备用  ·  不上场，右键点部件直接送过来", 18, DIM)
	for i in Run.SEATS:
		var box := seat_box(i)
		square(box, Color("d8caa6"), Color(LINE, 0.6))
		var content := run.grip(Vector2i(Run.BENCH, i))
		if held and _from == Vector2i(Run.BENCH, i):
			content = content[0] if content != held else ""
		if content:
			_draw_content(box.get_center(), content, 66)
	var main := Board.main_element(_units)
	if main:
		badge(Vector2(74, 796), main)
		words(Rect2(100, 778, 592, 36), Say.put("主行「%s」。对面的「%s」字打你多三成", [main, foe_of(main)]), 19, TEXT)
	if not dense():
		flow(Rect2(56, 816, 650, 78), [["挨着能生它的五行，出手更快：木生火，火生土，土生金，金生水，水生木", 17, DIM],
			["没拼成字的部件只给一点小加成。字里的字也能再拼：林 加 木 成 森", 17, DIM]])
		return
	words(Rect2(56, 818, 636, 30), "挨着能生它的五行，出手更快：木生火，火生土，土生金，金生水，水生木", 18, DIM)
	words(Rect2(56, 848, 636, 30), "没拼成字的部件只给一点小加成。字里的字也能再拼：林 加 木 成 森", 18, DIM)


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
		frame(box, Color("26302d") if box.has_point(pointer) and not held else PANEL, GOLD if offer.locked else EDGE)
		var said := meaning(goods)
		var sheet := Rect2(box.position + (Vector2(36, 8) if said else Vector2(28, 10)), Vector2.ONE * (80 if said else 96))
		square(sheet, PAPER.darkened(0.35) if dear else PAPER)
		_draw_content(sheet.get_center(), goods, 66 if said else 78)
		words(Rect2(box.position + Vector2(6, 90), Vector2(140, 20)), said, 17, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
		words(Rect2(box.position + Vector2(10, 108), Vector2(132, 28)), Say.put("%d 文", data.price), 22, BAD if dear else GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
		var makes := _makes(owned, goods)
		words(Rect2(box.position + Vector2(6, 134), Vector2(140, 24)), _goal(makes, "可拼 ", 6) if makes else Say.of("五行 ") + Say.word(data.element), 17,
			TEXT if makes else DIM, HORIZONTAL_ALIGNMENT_CENTER)
		var bar := Rect2(box.position + Vector2(0, box.size.y - lock), Vector2(box.size.x, lock))
		draw_line(bar.position, bar.position + Vector2(bar.size.x, 0), EDGE, 1.0)
		if offer.locked:
			draw_rect(bar.grow(-1.5), GOLD)
		words(inner(bar), "已锁住" if offer.locked else "锁住", 17, NIGHT if offer.locked else TEXT if bar.has_point(pointer) else DIM, HORIZONTAL_ALIGNMENT_CENTER)


## "可拼 杏呆林". Behind a longer word there is only room for some of them.
static func _goal(makes: String, intro: String, most: int) -> String:
	return Say.of(intro) + (makes if dense() or makes.length() <= most else makes.left(most) + "…")


## The characters that a new piece completes.
static func _makes(owned: String, goods: String) -> String:
	var found := ""
	for word: String in Words.WORDS:
		var parts := Words.parts(word)
		if goods in parts and _covers(owned + goods, parts):
			found += word
	return found


static func _covers(have: String, parts: String) -> bool:
	for piece in parts:
		var at := have.find(piece)
		if at < 0:
			return false
		have = have.erase(at)
	return true


func _draw_info() -> void:
	frame(info)
	var at := info.position + Vector2(20, 12)
	var place := place_at(pointer)
	var hint: Dictionary = _hints.get(place.y, {}) if place.x == Run.GRID else {}
	var under := Board.at(_units, place.y) if place.x == Run.GRID and not held else {}
	if hint and not hint.missing:
		_draw_word(at, hint.word, "放在这里就成")
	elif held:
		_draw_piece(at, held)
	elif place.x in [Run.SHOP, Run.BENCH] and run.look(place):
		_draw_piece(at, run.look(place))
	elif under:
		if under.word:
			_draw_word(at, under.word, _pace(under))
		else:
			_draw_piece(at, under.piece)
	elif _news_left > 0.0:
		_draw_word(at, _news, "新字！已记进字典" if _new_word else "拼成了")
	else:
		_draw_list(at)


## How much faster a character on the board is because of its neighbours.
func _pace(unit: Dictionary) -> String:
	var fed := 0
	for next: int in unit.near:
		fed += int(Words.Wuxing.is_generating(_units[next].element, unit.element))
	return Say.put("旁边有 %d 个生它的，快 %d%%", [fed, mini(fed, Run.Fight.NURTURES) * Run.Fight.NURTURE]) if fed else "旁边没有生它的五行"


func _draw_word(at: Vector2, word: String, note: String) -> void:
	var data: Dictionary = Words.WORDS[word]
	var sheet := Rect2(at + Vector2(0, 6), Vector2(150, 150))
	square(sheet)
	glyph(sheet.get_center(), word, 124, INKS[data.element])
	badge(at + Vector2(192, 32), data.element, 19)
	if not dense():
		named(Rect2(at + Vector2(224, 10), Vector2(540, 44)), word, Words.recipe(word), 28, TEXT, TEXT, true)
		flow(Rect2(at + Vector2(174, 62), Vector2(596, 106)), [[Words.line(word), 22, TEXT], [note, 19, GOLD]])
		_draw_uses(at + Vector2(0, 176), word)
		return
	words(Rect2(at + Vector2(224, 10), Vector2(540, 44)), Words.recipe(word), 28, TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	words(Rect2(at + Vector2(174, 66), Vector2(596, 36)), Words.line(word), 23, TEXT)
	words(Rect2(at + Vector2(174, 108), Vector2(596, 36)), note, 21, GOLD)
	_draw_uses(at + Vector2(0, 176), word)


func _draw_piece(at: Vector2, content: String) -> void:
	if content.length() == 2:
		_draw_word(at, Words.framed(content), Say.put("拖中间取出「%s」，拖边框整个移动", StringName(content[1])))
		return
	var data: Dictionary = Words.PIECES[content]
	var sheet := Rect2(at + Vector2(0, 6), Vector2(150, 150))
	square(sheet)
	_draw_content(sheet.get_center(), content, 118)
	badge(at + Vector2(192, 32), data.element, 19)
	var cost := Say.put("%d 文%s", [data.price, Say.put("，在字的左边写成「%s」", StringName(data.aside)) if data.has("aside") else "，里面能放一个部件" if Words.is_frame(content) else ""])
	var alone := Say.of("没拼成字时：") + Words.alone(content)
	var lit := _hints.values().filter(func(hint: Dictionary) -> bool: return hint.missing == 0).size()
	var next := "亮起来的格子放下就成字" if lit else "现在还拼不成字，先放着等另一半"
	if dense():
		words(Rect2(at + Vector2(224, 10), Vector2(540, 44)), cost, 25, TEXT)
		words(Rect2(at + Vector2(174, 66), Vector2(596, 36)), alone, 22, DIM)
		words(Rect2(at + Vector2(174, 108), Vector2(596, 36)), next, 21, GOLD if lit else DIM)
	else:
		named(Rect2(at + Vector2(224, 10), Vector2(540, 44)), content, cost, 26, TEXT, TEXT)
		flow(Rect2(at + Vector2(174, 62), Vector2(596, 106)), [[alone, 20, DIM], [next, 20, GOLD if lit else DIM]])
	_draw_uses(at + Vector2(0, 176), content)


## Everything that a piece can become, with the way to put it together.
func _draw_uses(at: Vector2, piece: String) -> void:
	var list := Words.WORDS.keys().filter(func(word: String) -> bool:
		return word != piece and (piece in Words.parts(word) if Words.PIECES.has(piece) else Words.parts(piece) in Words.parts(word)))
	if list.is_empty():
		return
	draw_line(at + Vector2(0, 0), at + Vector2(768, 0), Color(EDGE, 0.6), 1.0)
	for i in mini(list.size(), 9):
		var word: String = list[i]
		var box := Rect2(at + Vector2(i % 3 * 258, 10 + i / 3 * 44), Vector2(250, 40))
		glyph(box.position + Vector2(20, 20), word, 34, Words.color(Words.WORDS[word].element))
		var color := TEXT if Book.found.has(word) else DIM
		if meaning(word):
			words(Rect2(box.position + Vector2(44, 1), Vector2(204, 20)), meaning(word), 16, color, HORIZONTAL_ALIGNMENT_LEFT, true)
			words(Rect2(box.position + Vector2(44, 20), Vector2(204, 19)), Words.recipe(word), 15, color)
		else:
			words(Rect2(box.position + Vector2(44, 0), Vector2(200, 40)), Words.recipe(word), 18, color)


func _draw_list(at: Vector2) -> void:
	var list := _units.filter(func(unit: Dictionary) -> bool: return unit.word != "")
	if list.is_empty() and not dense():
		flow(Rect2(at, Vector2(768, 314)), [["把偏旁部首拖进左边的格子，拼成字，字就会上场打仗", 24, TEXT, true],
			["左右、上下摆对就成字：木 在上 口 在下 是 杏，倒过来是 呆", 20, TEXT], ["方框 和 门 能装东西，把部件放进里面：方框 里放 木 是 困", 20, TEXT],
			["拿起一个部件，能成字的格子会亮，写着变成什么字、有什么用", 20, TEXT], ["三个一样的摆成品字形，字更厉害：木 上 木木 下 是 森", 20, DIM],
			["赢 10 场通关，输 5 场结束", 20, DIM]])
		return
	if list.is_empty():
		words(Rect2(at, Vector2(768, 40)), "把偏旁部首拖进左边的格子，拼成字，字就会上场打仗", 25, TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
		var lines := ["左右、上下摆对就成字：木 在上 口 在下 是 杏，倒过来是 呆", "方框 和 门 能装东西，把部件放进里面：方框 里放 木 是 困",
			"拿起一个部件，能成字的格子会亮，写着变成什么字、有什么用", "三个一样的摆成品字形，字更厉害：木 上 木木 下 是 森", "赢 10 场通关，输 5 场结束"]
		for i in lines.size():
			words(Rect2(at + Vector2(0, 58 + i * 42), Vector2(768, 40)), lines[i], 21, TEXT if i < 3 else DIM)
		return
	var most := 11
	if not dense():
		var step := clampf(312.0 / mini(list.size(), most), 28.0, 56.0)
		for i in mini(list.size(), most):
			var word: String = list[i].word
			var y := i * step
			glyph(at + Vector2(14, y + 14), word, 25, Words.color(list[i].element))
			words(Rect2(at + Vector2(38, y), Vector2(122, 28)), meaning(word), 17, Words.color(list[i].element))
			var line := Rect2(at + Vector2(170 if meaning(word) else 38, y + 3), Vector2(598 if meaning(word) else 730, step - 5))
			if step > 40.0:
				flow(line, [[Words.line(word), 17, TEXT]])
			else:
				words(line, Words.line(word), 17, TEXT)
		return
	for i in mini(list.size(), most):
		var word: String = list[i].word
		var y := i * 28.0
		glyph(at + Vector2(14, y + 14), word, 25, Words.color(list[i].element))
		words(Rect2(at + Vector2(38, y), Vector2(730, 28)), Words.line(word), 18, TEXT)


func _draw_rival() -> void:
	frame(foe)
	var at := foe.position
	small_board(Board.from_text(run.rival.text), at + Vector2(14, 14), 28)
	words(Rect2(at + Vector2(172, 12), Vector2(356, 34)), Say.of("下一个对手  ") + run.rival.name, 24, TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	badge(at + Vector2(188, 72), run.rival.main)
	var weak := Say.put("主行，用「%s」字打它多三成", foe_of(run.rival.main))
	var cores := Say.put("双方核心各 %d 点，30 秒后一起掉血", Run.Fight.health(run.number))
	if dense():
		words(Rect2(at + Vector2(212, 54), Vector2(316, 36)), weak, 19, TEXT)
		words(Rect2(at + Vector2(172, 94), Vector2(356, 34)), cores, 17, DIM)
	else:
		flow(Rect2(at + Vector2(212, 56), Vector2(318, 42)), [[weak, 18, TEXT]])
		flow(Rect2(at + Vector2(172, 98), Vector2(358, 40)), [[cores, 16, DIM]])
