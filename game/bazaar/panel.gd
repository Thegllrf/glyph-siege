extends Control
## The shop between two rounds and the field manual during a fight.
## A passive view: it emits what the player wants and shows whatever the next `present` contains.
signal sell(index: int, all: bool)
signal buy(index: int)
signal lock(index: int)
signal reroll()
signal turn(index: int) # Tokens into the element that they feed.
signal call_in(index: int) # Enemies of an element for the next round.
signal closed()

## Gets the id of an offer and gives one text for each of its lines, "1.00 → 1.05", or "" where no number changes.
var preview := Callable()

const Say := preload("res://tongue/say.gd")
const Wheel := preload("res://five/wheel.gd")
const Dial := preload("res://five/dial.gd")
const FRAME := Vector2(1600, 900)
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")
const HAIR := Color("655b43")
const INK := Color("0d1718")
const CINNABAR := Color("a53c28")
const GAIN := Color("82e6ba")
const LOSS := Color("ff9c79")
const TINT := [Color("ffd34f"), Color("44ef87"), Color("3bbcff"), Color("ff5835"), Color("d18e60")]
const ELEMENTS := ["金", "木", "水", "火", "土"]
const KEYS := ["Z", "X", "C", "V", "B"]
## Iron, patina, brass, lacquer. The frame and the emblem differ too, see `_frame` and `_emblem`.
const TIERS := [
	{"name": "凡", "tone": Color("c3cac2"), "base": Color("141f20"), "edge": Color("5b6661")},
	{"name": "良", "tone": Color("86d6ba"), "base": Color("11241f"), "edge": Color("4c9a83")},
	{"name": "珍", "tone": Color("e3bf7c"), "base": Color("272216"), "edge": Color("c9a45f")},
	{"name": "绝", "tone": Color("ffdf9c"), "base": Color("2b1512"), "edge": Color("ffcf7d")},
]
## The eight trigrams clockwise from the top, the innermost line in the lowest bit.
const TRIGRAMS := [7, 6, 2, 4, 0, 1, 5, 3]
const BLANK := {"round": 1, "rounds": 10, "wallet": 0, "stock": [0, 0, 0, 0, 0], "prices": [0, 0, 0, 0, 0], "offers": [],
	"reroll_price": 0, "owned": [], "sheet": [], "message": "", "shopping": true,
	"turn_price": 0, "call_price": 0, "called": -1}

const CARD := Vector2(280, 406)
const SHELF := Vector2(64, 126)
const STEP := 296.0
const BUY := Rect2(14, 346, 252, 48) # On the card, like LOCK and TEXT.
const LOCK := Rect2(226, 12, 42, 42)
const TEXT := Rect2(18, 206, 244, 132)
const REROLL := Rect2(952, 544, 280, 48)
const WHEEL := Vector2(166, 758)
const ORBIT := 76.0
const SEAL := 24.0
const LEDGER := Vector2(290, 650)
const LEDGER_STEP := 94.0
const NOTE_WIDTH := 840.0
const BAG := Rect2(786, 646, 446, 218)
## Columns, tile and gap of the owned items, the first one that holds them all.
const GRIDS := [[6, 64, 6], [8, 50, 6], [10, 40, 5], [12, 33, 4], [16, 24, 4]]
const SHEET := Rect2(1258, 152, 278, 520)
const CLOSE := Rect2(1258, 690, 278, 174)
## Players still hammer keys when a round ends, so the first moments take no input.
const GUARD := 0.2

var _song: Font = preload("res://fonts/serif.tres")
var _state := BLANK.duplicate(true)
var _before: Array = [{}, {}, {}, {}] # What each slot showed before its card turned over.
var _guard := 0.0
var _fresh := false
var _rolling := false
var _gain := 0
var _beats := {} # Running reactions: name -> [seconds left, whole length]
var _buttons := {}
var _boxes := {}
var _card_under := -1
var _tile_under := -1
var _notes := {} # Sentences in rows, see `_note`: [text, size, width] -> [size that fits, rows]
var _manual := preload("res://bazaar/manual.gd").new()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for i in 4:
		var corner := SHELF + Vector2(i * STEP, 0)
		_button("Buy%d" % i, Rect2(corner + BUY.position, BUY.size), _buy.bind(i))
		_button("Lock%d" % i, Rect2(corner + LOCK.position, LOCK.size), _lock.bind(i))
	_button("Reroll", REROLL, _reroll)
	for i in 5:
		var corner := LEDGER + Vector2(i * LEDGER_STEP, 0)
		_button("Sell%d" % i, Rect2(corner + Vector2(0, 74), Vector2(88, 41)), _sell.bind(i, false))
		_button("All%d" % i, Rect2(corner + Vector2(0, 123), Vector2(88, 41)), _sell.bind(i, true))
		_button("Turn%d" % i, Rect2(corner + Vector2(0, 172), Vector2(88, 41)), _turn_over.bind(i))
		_button("Call%d" % i, Rect2(Dial.point(WHEEL, ORBIT, i) - Vector2.ONE * SEAL, Vector2.ONE * SEAL * 2.0), _call_in.bind(i))
	_button("Close", CLOSE, _close)
	resized.connect(_layout)
	_layout()
	_refresh()


func present(state: Dictionary) -> void:
	var old := _state
	_state = state.duplicate(true)
	_state.merge(BLANK.duplicate(true))
	for offer: Dictionary in _state.offers:
		if preview.is_valid() and offer and not offer.sold and not offer.get("arm", false):
			offer.changes = preview.call(offer.id)
	if not _state.shopping and (not visible or old.shopping or old.round != _state.round):
		_manual.start(_state)
	if _state.shopping:
		mouse_default_cursor_shape = CURSOR_ARROW
	if visible:
		_compare(old)
	else:
		_open()
	_rolling = false
	_refresh()
	show()


func close() -> void:
	_beats.clear()
	hide()


## The language changed while the page was open. A message is made at its event, so the old one goes.
func _retell() -> void:
	_notes.clear()
	_state.message = ""
	for offer: Dictionary in _state.offers + _before:
		offer.erase("text")
	queue_redraw()


## Languages whose words are longer than the Chinese ones, so that parts of the page need other places.
func _foreign() -> bool:
	return not Say.code in ["zh", "zh-Hant"]


func _open() -> void:
	_guard = GUARD
	_fresh = true
	_beats.clear()
	_kick("open", 0.14)
	if _state.shopping:
		for i in _state.offers.size():
			_turn(i, {})


## Starts a reaction for everything that the player should notice.
func _compare(old: Dictionary) -> void:
	var change: int = _state.wallet - old.wallet
	if change != 0:
		# Quick sales add up in one number.
		if _beat("wallet") < 0.6 or signi(change) != signi(_gain):
			_gain = 0
		_gain += change
		_kick("wallet", 1.0)
	for i in 5:
		if _state.stock[i] != old.stock[i]:
			_kick("stock%d" % i, 0.3)
	for i in _state.offers.size():
		var now: Dictionary = _state.offers[i]
		var last: Dictionary = old.offers[i] if i < old.offers.size() else {}
		if last.is_empty() or now.id != last.id or last.sold and not now.sold or _rolling and change < 0 and not now.locked:
			_turn(i, last)
		elif now.sold and not last.sold:
			_kick("stamp%d" % i, 0.18)
		elif now.locked != last.locked:
			_kick("lock%d" % i, 0.22)
	var counts := {}
	for item: Dictionary in old.owned:
		counts[item.id] = item.count
	for item: Dictionary in _state.owned:
		if item.count > counts.get(item.id, 0):
			_kick("own " + item.id, 0.45)
	var values := {}
	for row: Dictionary in old.sheet:
		values[row.name] = row.value
	for row: Dictionary in _state.sheet:
		if row.value != values.get(row.name, row.value):
			_kick("row " + row.name, 1.2)
	if _state.message != old.message:
		_kick("message", 0.4)


func _turn(slot: int, last: Dictionary) -> void:
	if slot < 4:
		_before[slot] = last
		_kick("turn%d" % slot, 0.15 + 0.03 * slot)


func _kick(what: String, seconds: float) -> void:
	_beats[what] = [seconds, seconds]
	queue_redraw()


## 1 when the reaction starts, 0 at its end.
func _beat(what: String) -> float:
	return _beats[what][0] / _beats[what][1] if what in _beats else 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	if _fresh:
		# This delta belongs to the frame before the panel opened.
		_fresh = false
		return
	if _guard > 0.0:
		_guard -= delta
		if _guard <= 0.0:
			_refresh()
	# A full drawing takes some milliseconds, so a page at rest is not drawn again.
	if not _beats.is_empty():
		queue_redraw()
	for what: String in _beats.keys():
		_beats[what][0] -= delta
		if _beats[what][0] <= 0.0:
			_beats.erase(what)
	var at := get_local_mouse_position() * FRAME / size
	var before := [_card_under, _tile_under]
	_card_under = -1
	if _state.shopping:
		for i in _state.offers.size():
			if Rect2(SHELF + Vector2(i * STEP, 0), CARD).has_point(at):
				_card_under = i
	else:
		var target := _manual.hit(at)
		if target != _manual.hover:
			_manual.hover = target
			queue_redraw()
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if target >= 0 else CURSOR_ARROW
	_tile_under = -1
	for i in _state.owned.size():
		if _tile(i).has_point(at):
			_tile_under = i
	if before != [_card_under, _tile_under]:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _state.shopping or not _ready_for_input():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_manual.click(event.position * FRAME / size)
		accept_event()
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed:
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	var code: Key = event.keycode
	if not _state.shopping and _manual.key(code, event.echo or _guard > 0.0):
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	var digit := maxi([KEY_1, KEY_2, KEY_3, KEY_4].find(code), [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4].find(code))
	if digit < 0: # Layouts on which Shift changes the key itself.
		digit = [KEY_1, KEY_2, KEY_3, KEY_4].find(event.physical_keycode)
	var element := [KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B].find(code)
	var leave := code in [KEY_ENTER, KEY_KP_ENTER, KEY_TAB]
	if digit < 0 and element < 0 and not leave and code != KEY_R:
		return
	get_viewport().set_input_as_handled()
	if event.echo or _guard > 0.0:
		return
	if digit >= 0 and event.shift_pressed:
		_kick("hit Lock%d" % digit, 0.1)
		_lock(digit)
	elif digit >= 0:
		_kick("hit Buy%d" % digit, 0.1)
		_buy(digit)
	elif element >= 0:
		_kick("hit %s%d" % ["All" if event.shift_pressed else "Sell", element], 0.1)
		_sell(element, event.shift_pressed)
	elif leave:
		_close()
	else:
		_kick("hit Reroll", 0.1)
		_reroll()


func _offered(index: int) -> bool:
	return index < _state.offers.size() and not _state.offers[index].sold


func _lockable(index: int) -> bool:
	return _state.shopping and _offered(index)


## Nothing would change if every card is kept.
func _rollable() -> bool:
	return _state.shopping and not (_state.offers.size() > 0 and
		_state.offers.all(func(offer: Dictionary) -> bool: return offer.locked and not offer.sold))


func _ready_for_input() -> bool:
	return is_visible_in_tree() and _guard <= 0.0


## Says no: the thing shakes, and the wallet too if money is the reason.
func _refuse(what: String, poor := false) -> void:
	_kick("no " + what if _state.shopping else "message", 0.28)
	if poor:
		_kick("poor", 0.5)


func _buy(index: int) -> void:
	if not _ready_for_input():
		return
	if not _state.shopping or not _offered(index):
		_refuse("Buy%d" % index)
	elif _state.wallet < _state.offers[index].price:
		_refuse("Buy%d" % index, true)
	else:
		buy.emit(index)


func _lock(index: int) -> void:
	if not _ready_for_input():
		return
	if _lockable(index):
		lock.emit(index)
	else:
		_refuse("Buy%d" % index)


func _reroll() -> void:
	if not _ready_for_input():
		return
	if not _rollable():
		_refuse("Reroll")
	elif _state.wallet < _state.reroll_price:
		_refuse("Reroll", true)
	else:
		_rolling = true
		reroll.emit()


func _sell(index: int, all: bool) -> void:
	if not _ready_for_input():
		return
	if _state.shopping and _state.stock[index] > 0:
		sell.emit(index, all)
	else:
		_refuse("Sell%d" % index)


func _turn_over(index: int) -> void:
	if not _ready_for_input():
		return
	if not _state.shopping or _state.stock[index] == 0:
		_refuse("Sell%d" % index)
	elif _state.wallet < _state.turn_price:
		_refuse("Sell%d" % index, true)
	else:
		turn.emit(index)


func _call_in(index: int) -> void:
	if not _ready_for_input():
		return
	if not _state.shopping or _state.called >= 0:
		_refuse("Call%d" % index)
	elif _state.wallet < _state.call_price:
		_refuse("Call%d" % index, true)
	else:
		call_in.emit(index)


func _close() -> void:
	if _ready_for_input():
		closed.emit()


func _refresh() -> void:
	if not is_node_ready():
		return
	for i in 4:
		# A card that is only too expensive still takes the click, to say no.
		_enable("Buy%d" % i, _state.shopping and _offered(i), _offered(i) and _state.wallet >= _state.offers[i].price)
		_enable("Lock%d" % i, _lockable(i))
	_enable("Reroll", _rollable(), _state.wallet >= _state.reroll_price)
	for i in 5:
		for each: String in ["Sell%d", "All%d"]:
			_enable(each % i, _state.shopping and _state.stock[i] > 0)
		_enable("Turn%d" % i, _state.shopping and _state.stock[i] > 0, _state.wallet >= _state.turn_price)
		_enable("Call%d" % i, _state.shopping, _state.called < 0 and _state.wallet >= _state.call_price)
	_enable("Close", true)
	queue_redraw()


func _enable(what: String, usable: bool, affordable := true) -> void:
	var b: Button = _buttons[what]
	# A disabled shop button must not absorb a click on the manual underneath.
	b.mouse_filter = MOUSE_FILTER_STOP if _state.shopping or what == "Close" else MOUSE_FILTER_IGNORE
	# Disabling also drops a press that began before this page opened.
	b.disabled = not usable or _guard > 0.0
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND if usable and affordable else CURSOR_ARROW


func _button(node_name: String, box: Rect2, action: Callable) -> void:
	var b := Button.new()
	b.name = node_name
	b.focus_mode = FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(action)
	for change: Signal in [b.mouse_entered, b.mouse_exited, b.button_down, b.button_up]:
		change.connect(queue_redraw)
	_buttons[node_name] = b
	_boxes[node_name] = box
	add_child(b)


func _layout() -> void:
	for what: String in _buttons:
		_buttons[what].position = _boxes[what].position * size / FRAME
		_buttons[what].size = _boxes[what].size * size / FRAME


func _hot(what: String) -> bool:
	return _buttons[what].is_hovered() and not _buttons[what].disabled


func _down(what: String) -> bool:
	return _buttons[what].button_pressed or _beat("hit " + what) > 0.0


func _shake(what: String) -> float:
	var left := _beat("no " + what)
	return sin(left * 22.0) * 9.0 * left


## The largest letters that have room. `changes` stand at the right end of their lines, on a row of their own
## where a line is too long, and not at all if the card would be too full.
func _compose(lines: Array, changes := []) -> Dictionary:
	var font := get_theme_default_font()
	var made := {}
	var foreign := _foreign()
	for px: int in range(23, 11 if foreign else 15, -1):
		var pitch := px + (4 if foreign else 6)
		var parts := []
		var height := -7.0
		for i in mini(4, lines.size()):
			var line: Dictionary = lines[i]
			var rows := Say.rows(font, Say.of(line.text).replace("\n", " "), px, TEXT.size.x - 34)
			var change: String = Say.of(changes[i]).replace(" → ", "→").replace("→−", "→ −") if i < changes.size() else ""
			var wide := func(text: String, size: int) -> float: return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			if change and wide.call(rows[-1], px) + wide.call(change, px - 3) + 10.0 > TEXT.size.x - 30:
				rows.append("")
			parts.append({"rows": rows, "good": line.good, "change": change})
			height += rows.size() * pitch + 7
		made = {"px": px, "pitch": pitch, "parts": parts, "height": height}
		if height <= TEXT.size.y:
			return made
	return _compose(lines) if changes else made


## Returns how wide the text became.
func _label(text: String, x: float, y: float, px: int, tint: Color, width: float, align := 0.0, song := false) -> float:
	var font: Font = _song if song else get_theme_default_font()
	text = Say.of(text)
	var measured := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if measured > width:
		var wanted := px
		px = maxi(mini(px, 12 if _foreign() else 16), floori(width * px / measured))
		if _foreign(): # Much smaller letters stay in the middle of their line.
			y -= (wanted - px) * 0.36
		while text.length() > 1 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			text = text.left(text.length() - 2) + "…"
		measured = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(x - measured * align, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	return measured


## A sentence in the place of one line. A long language gets two rows around the same middle before the letters become small.
func _note(text: String, x: float, y: float, px: int, tint: Color, width: float, align := 0.0) -> void:
	if not _foreign():
		_label(text, x, y, px, tint, width, align)
		return
	var font := get_theme_default_font()
	text = Say.of(text)
	var key := [text, px, width]
	if not key in _notes:
		if _notes.size() > 80:
			_notes.clear()
		var fits := Say.fit(font, text, px, width, roundi(px * 0.85))
		var broken := Say.rows(font, text, fits, width)
		while broken.size() > 2 and fits > 11:
			fits -= 1
			broken = Say.rows(font, text, fits, width)
		_notes[key] = [fits, broken]
	var size_now: int = _notes[key][0]
	var rows: PackedStringArray = _notes[key][1]
	var pitch := size_now * 1.22
	y += (size_now - px) * 0.36 - (rows.size() - 1) * pitch * 0.5
	for row in rows:
		var wide := font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, size_now).x if align else 0.0
		draw_string(font, Vector2(x - wide * align, y), row, HORIZONTAL_ALIGNMENT_LEFT, -1, size_now, tint)
		y += pitch


func _outline(r: Rect2, cut: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut),
		b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)])


func _plate(r: Rect2, base: Color, edge: Color, cut := 8.0, wide := 1.5) -> void:
	var shape := _outline(r, cut)
	draw_colored_polygon(shape, base)
	shape.append(shape[0])
	draw_polyline(shape, edge, wide, true)


## Moves the pen: everything after this is drawn in `local` coordinates of the frame.
func _pen(local := Transform2D.IDENTITY) -> void:
	draw_set_transform_matrix(Transform2D(0.0, size / FRAME, 0.0, Vector2.ZERO) * local)


## Scaled around a point, for things that pop or turn.
func _pen_around(p: Vector2, zoom: Vector2, angle := 0.0, shift := Vector2.ZERO) -> void:
	_pen(Transform2D(angle, zoom, 0.0, p + shift) * Transform2D(0.0, -p))


func _cash(p: Vector2, r: float) -> void:
	draw_circle(p, r, Color("6a4a24"), true, -1, true)
	draw_circle(p, r * 0.9, BRASS, true, -1, true)
	draw_circle(p, r * 0.71, Color("83562d"), false, r * 0.08, true)
	draw_rect(Rect2(p - Vector2.ONE * r * 0.3, Vector2.ONE * r * 0.6), INK)


func _keycap(text: String, r: Rect2, ink: Color) -> void:
	draw_rect(r, ink, false, 1.25)
	_label(text, r.get_center().x, r.get_center().y + 7.5, 20, ink, r.size.x - 4, 0.5)


## An arrow: up for a gain, down for a loss, so that the colour is not needed.
func _arrow(p: Vector2, good: bool, tint: Color, r := 6.5) -> void:
	var tip := Vector2(0, -r if good else r)
	draw_colored_polygon(PackedVector2Array([p + tip, p + Vector2(r, -tip.y * 0.75), p + Vector2(-r, -tip.y * 0.75)]), tint)


func _diamond(p: Vector2, r: float, tint: Color, filled := true) -> void:
	var shape := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	if filled:
		draw_colored_polygon(shape, tint)
	else:
		shape.append(shape[0])
		draw_polyline(shape, tint, 1.5, true)


func _draw() -> void:
	if has_meta(&"away"): # On a phone, see touch/touch.gd.
		return
	modulate.a = 1.0 - _beat("open")
	_pen()
	draw_rect(Rect2(Vector2.ZERO, FRAME), Color("030708c8"))
	_plate(Rect2(32, 20, 1536, 860), Color("0c1516fa"), BRASS, 32)
	_plate(Rect2(40, 28, 1520, 844), Color("0d1718ea"), HAIR, 27)
	_heading()
	if _state.shopping:
		_shelf()
		_counter()
		_ledger()
	else:
		var item: Dictionary = _state.owned[_tile_under] if _tile_under >= 0 and _tile_under < _state.owned.size() else {}
		_manual.draw(self, _state.stock, item)
	_bag()
	_sheet()
	_exit()


func _heading() -> void:
	var shopping: bool = _state.shopping
	var foreign := _foreign()
	var wide := _label("字铺" if shopping else "战策", 72, 90, 54, PAPER, 290 if foreign else 140, 0.0, true)
	var left := 72 + wide + 18 if foreign else 196.0
	draw_rect(Rect2(left, 42, 33, 58), CINNABAR)
	draw_rect(Rect2(left + 3, 45, 27, 52), Color("f6ce98"), false, 1)
	# The seal stays Chinese in every language: the words next to it say the same.
	var seal := "歇战" if shopping else "暂停"
	if not foreign:
		seal = Say.of(seal)
	for i in 2:
		_label(seal[i], left + 16.5, 67 + i * 24, 21, PAPER, 26, 0.5, true)
	var number: int = maxi(1, _state.round)
	var first: float = 1086.0 - _state.rounds * 34 if foreign else 540.0 # The diamonds move aside for longer words.
	_label(Say.put("第 %d 回合守住了" if shopping else "第 %d 回合", number), left + 66 - (16 if foreign else 0), 79, 24, PAPER,
		first - left - 80 if foreign else 260.0)
	for i: int in _state.rounds:
		var p := Vector2(first + i * 34, 71)
		if i > 0:
			draw_line(p - Vector2(24, 0), p - Vector2(10, 0), BRASS if i < number else HAIR, 1.5)
		if i < number:
			_diamond(p, 8, BRASS)
		else:
			_diamond(p, 8, PAPER if shopping and i == number else HAIR, false)
	# The wallet.
	var poor := _beat("poor")
	var fresh := _beat("wallet")
	var tone := BRASS.lerp(LOSS, minf(1.0, poor * 2.0))
	if fresh > 0.0:
		tone = tone.lerp(GAIN if _gain > 0 else PAPER, fresh * fresh)
		_label("%+d" % _gain, 1238 - 12, 82 - 10 * (1.0 - fresh), 28, Color(GAIN if _gain > 0 else LOSS, minf(1.0, fresh * 2.0)), 130, 1.0)
	var sway := sin(poor * 22.0) * 8.0 * poor
	_cash(Vector2(1280 + sway, 70), 23)
	_pen_around(Vector2(1318, 70), Vector2.ONE * (1.0 + 0.16 * pow(fresh, 6.0)), 0.0, Vector2(sway, 0))
	_label(Say.put("%d 文", _state.wallet), 1318, 86, 44, tone, 212)
	_pen()


## The cards hang from a rail like the signs of an old shop.
func _shelf() -> void:
	draw_line(Vector2(64, 112), Vector2(1232, 112), HAIR, 3)
	for i in 4:
		_diamond(Vector2(64 + i * STEP - 8, 112) if i else Vector2(64, 112), 5, BRASS)
	_diamond(Vector2(1232, 112), 5, BRASS)
	for i in 4:
		var corner := SHELF + Vector2(i * STEP, 0)
		var offer: Dictionary = _state.offers[i] if i < _state.offers.size() else {}
		var kept: bool = not offer.is_empty() and offer.locked
		_pen()
		for x: float in [44.0, CARD.x - 44.0]:
			draw_line(corner + Vector2(x, -14), corner + Vector2(x, 2), BRASS if kept else HAIR, 6 if kept else 2)
		var zoom := 1.0
		var p := 1.0 - _beat("turn%d" % i)
		if p < 0.4:
			offer = _before[i]
			zoom = 1.0 - p / 0.4
		elif p < 1.0:
			zoom = ease((p - 0.4) / 0.6, 0.5)
		var shift := Vector2(_shake("Buy%d" % i), 0)
		zoom = maxf(0.02, zoom)
		_pen(Transform2D(0.0, Vector2(zoom, 1), 0.0, corner + shift + Vector2(CARD.x * 0.5 * (1.0 - zoom), 0)))
		if offer.is_empty():
			_plate(Rect2(Vector2.ZERO, CARD), Color("10191a"), Color("26312f"), 20)
			_label(Say.word("空"), CARD.x * 0.5, 230, 60, Color("26312f"), 200 if _foreign() else 80, 0.5, true)
		else:
			_card(i, offer)
			if offer.sold:
				_stamp(i)
			elif not _state.shopping:
				draw_colored_polygon(_outline(Rect2(Vector2.ZERO, CARD), 20), Color("0d171878"))
	_pen()


func _card(i: int, offer: Dictionary) -> void:
	var look: Dictionary = TIERS[clampi(offer.tier, 0, 3)]
	var shopping: bool = _state.shopping
	var hot: bool = shopping and _card_under == i and not offer.sold
	_frame(offer.tier, look, hot)
	_emblem(offer.tier, look, Vector2(CARD.x * 0.5, 94), i)
	_label(offer.glyph, CARD.x * 0.5, 94 + 30, 84, PAPER if offer.tier == 0 else look.tone.lightened(0.25 if hot else 0.0), 110, 0.5, true)
	# The mark of the tier: its name and one to four pips.
	draw_rect(Rect2(14, 14, 32, 32), look.tone, offer.tier == 3)
	_label(Say.sign_of(look.name), 30, 38, 22, INK if offer.tier == 3 else look.tone, 30, 0.5, true)
	for k: int in offer.tier + 1:
		_diamond(Vector2(56 + k * 13, 30), 5, look.tone)
	if offer.get("arm", false):
		if _foreign(): # In two rows, or it would run into the emblem.
			var rows := Say.rows(get_theme_default_font(), Say.of("副武器"), 14, 62)
			draw_rect(Rect2(14, 54, 66, 8 + rows.size() * 16), look.tone, false, 1.25)
			for k in rows.size():
				_label(rows[k], 47, 70 + k * 16, 14, look.tone, 60, 0.5)
		else:
			draw_rect(Rect2(14, 54, 66, 25), look.tone, false, 1.25)
			_label("副武器", 47, 73, 18, look.tone, 60, 0.5)
	if offer.max > 0 or offer.owned > 0:
		var tint: Color = look.tone if offer.tier == 3 else FADED
		_label("已有", CARD.x - 16, 116, 17, tint, 50, 1.0)
		_label(("%d / %d" % [offer.owned, offer.max]) if offer.max > 0 else str(offer.owned), CARD.x - 16, 139, 21, tint, 54, 1.0)
	_label(offer.title, CARD.x * 0.5, 194, 31, PAPER, 244, 0.5, true)
	_effects(offer)
	_price(i, offer)
	_padlock(i, offer)
	if offer.sold:
		draw_colored_polygon(_outline(Rect2(Vector2.ZERO, CARD), 20), Color("0d1718a8"))


func _frame(tier: int, look: Dictionary, hot: bool) -> void:
	var r := Rect2(Vector2.ZERO, CARD)
	var edge: Color = look.edge.lerp(Color("ffe5b9"), 0.6 if hot else 0.0)
	var base: Color = look.base.lerp(look.tone, 0.07 if hot else 0.0)
	_plate(r, base, edge, 20, 1.5 + tier * 0.5)
	if tier == 0:
		return
	if tier == 3:
		# Lacquer behind the glyph.
		var top := PackedVector2Array([Vector2(20, 2), Vector2(CARD.x - 2, 2), Vector2(CARD.x - 2, 150), Vector2(CARD.x * 0.5, 166), Vector2(2, 150), Vector2(2, 20)])
		draw_colored_polygon(top, Color("8d2d1d"))
		draw_polyline(PackedVector2Array([Vector2(2, 150), Vector2(CARD.x * 0.5, 166), Vector2(CARD.x - 2, 150)]), edge, 2.5, true)
	if tier >= 2:
		var inner := _outline(r.grow(-7), 17)
		inner.append(inner[0])
		draw_polyline(inner, Color(edge, 0.5), 1.25, true)
	# Brackets in the corners that are not cut.
	for side: Vector2 in [Vector2(1, 0), Vector2(0, 1)]:
		var p := side * CARD + Vector2(2 - 4 * side.x, 2 - 4 * side.y)
		var turn := Vector2(1 - 2 * side.x, 1 - 2 * side.y)
		draw_polyline(PackedVector2Array([p + turn * Vector2(30, 0), p, p + turn * Vector2(0, 30)]), edge, 5, true)


func _emblem(tier: int, look: Dictionary, p: Vector2, turn: int) -> void:
	var faint: Color = look.tone.lerp(look.base, 0.62)
	match tier:
		0: # The grid of a copybook.
			draw_rect(Rect2(p - Vector2(52, 52), Vector2(104, 104)), faint, false, 1.5)
			draw_dashed_line(p - Vector2(52, 0), p + Vector2(52, 0), faint, 1.25, 6)
			draw_dashed_line(p - Vector2(0, 52), p + Vector2(0, 52), faint, 1.25, 6)
		1: # Two rings.
			draw_circle(p, 56, faint, false, 1.5, true)
			draw_circle(p, 50, faint, false, 4, true)
		_: # The trigrams, and for the highest tier rays behind them.
			var tint: Color = look.edge
			if tier == 3:
				for k in 8:
					var ray := Vector2.UP.rotated((k + 0.5 + turn / 4.0) * TAU / 8)
					draw_line(p + ray * 50, p + ray * 74, Color("ffcf7d"), 3, true)
					_diamond(p + ray * 74, 4, Color("ffcf7d"))
				draw_circle(p, 51, Color("6d1f14"), true, -1, true)
			draw_circle(p, 51, tint, false, 2, true)
			for k in 8:
				var out := Vector2.UP.rotated((k + turn / 4.0) * TAU / 8)
				var side := out.orthogonal()
				for j in 3:
					var at := p + out * (57.0 + j * 5.0)
					if TRIGRAMS[k] >> j & 1:
						draw_line(at - side * 10, at + side * 10, tint, 2.25, true)
					else:
						draw_line(at - side * 10, at - side * 2.5, tint, 2.25, true)
						draw_line(at + side * 2.5, at + side * 10, tint, 2.25, true)


func _effects(offer: Dictionary) -> void:
	if not offer.has("text"):
		offer.text = _compose(offer.lines, offer.get("changes", []))
	var text: Dictionary = offer.text
	var y: float = TEXT.position.y + minf(8.0, (TEXT.size.y - text.height) * 0.5)
	for part: Dictionary in text.parts:
		var height: float = part.rows.size() * text.pitch
		if not part.good:
			draw_rect(Rect2(TEXT.position.x - 4, y - 2, TEXT.size.x + 8, height + 3), Color(CINNABAR, 0.3))
		_arrow(Vector2(TEXT.position.x + 11, y + text.pitch * 0.5), part.good, GAIN if part.good else LOSS)
		for row: String in part.rows:
			_label(row, TEXT.position.x + 30, y + text.px * 0.98, text.px, PAPER if part.good else Color("ffc0a4"), TEXT.size.x - 30)
			y += text.pitch
		if part.change:
			var tone := FADED if not "→" in part.change else GAIN if part.good else LOSS
			_label(part.change, TEXT.end.x, y - text.pitch + text.px * 0.98, text.px - 3, tone, TEXT.size.x - 30, 1.0)
		y += 7


func _price(i: int, offer: Dictionary) -> void:
	var what := "Buy%d" % i
	var short: int = offer.price - _state.wallet
	var r := BUY
	var fill := BRASS
	var ink := INK
	if offer.sold or not _state.shopping:
		fill = Color("162021")
		ink = FADED
	elif short > 0:
		fill = Color("2c2422").lerp(CINNABAR, _beat("no " + what))
		ink = LOSS
	elif _down(what):
		fill = Color("ad884e")
		r.position.y += 2
	elif _hot(what):
		fill = Color("ffdda0")
	_plate(r, fill, fill.lightened(0.15))
	if _state.shopping:
		_keycap(str(i + 1), Rect2(r.position + Vector2(9, 8), Vector2(32, 32)), ink)
	var lacking: bool = short > 0 and _state.shopping and not offer.sold
	var tight := lacking and _foreign() # The two texts share the place next to the key.
	_label(Say.put("%d 文", offer.price), r.get_center().x - (28 if tight else 0), r.position.y + 34, 27, ink, 94 if tight else 110, 0.5)
	if lacking:
		_label(Say.put("差 %d", short), r.end.x - 12, r.position.y + 32, 19, ink, 80 if _foreign() else 70, 1.0)


func _padlock(i: int, offer: Dictionary) -> void:
	if offer.sold or not _state.shopping and not offer.locked:
		return
	var what := "Lock%d" % i
	var hot := _hot(what)
	var p := LOCK.get_center()
	var pop := 1.0 + 0.45 * _beat("lock%d" % i)
	var ink := INK if offer.locked else BRASS if hot else FADED
	if offer.locked or hot:
		_plate(LOCK.grow(3.0 * (pop - 1.0) / 0.45), BRASS if offer.locked else Color("38433b"), BRASS)
	draw_rect(Rect2(p + Vector2(-9, -1) * pop, Vector2(18, 13) * pop), ink)
	var hinge := p + Vector2(0 if offer.locked else 5, -2) * pop
	draw_arc(hinge, 6.0 * pop, PI, TAU, 12, ink, 2.75, true)
	if not offer.locked:
		draw_line(hinge + Vector2(-6, 0), hinge + Vector2(-6, 3), ink, 2.75)


func _stamp(i: int) -> void:
	var fall := _beat("stamp%d" % i)
	var tint := Color(Color("e8604a"), 1.0 - fall * 0.7)
	var p := SHELF + Vector2(i * STEP, 0) + Vector2(CARD.x * 0.5, 270)
	_pen_around(p, Vector2.ONE * (1.0 + fall * 0.9), -0.2)
	draw_rect(Rect2(p - Vector2(82, 48), Vector2(164, 96)), tint, false, 5)
	draw_rect(Rect2(p - Vector2(74, 40), Vector2(148, 80)), tint, false, 1.5)
	_label("已售", p.x, p.y + 22, 62, tint, 140, 0.5, true)
	_pen()


## Of one owned item. The heading of the bag has no room for four of them.
func _hint(item: Dictionary) -> String:
	return "  ".join(item.get("lines", []).map(func(line: Dictionary) -> String: return Say.of(line.text)))


func _counter() -> void:
	var shopping: bool = _state.shopping
	var text: String = Say.of(_state.message).replace("\n", " ").strip_edges()
	var tone := BRASS
	if text == "":
		text = "1 到 4 购买，Shift 加数字锁住；Z X C V B 卖一枚令牌，加 Shift 全卖；点五行盘引敌。" if shopping else "战斗中只能查看，回合结束后才能买卖。"
		tone = FADED
	tone = tone.lerp(PAPER, _beat("message"))
	for i in _state.offers.size():
		if _hot("Lock%d" % i):
			text = Say.put("Shift + %d 解开这张卡的锁。" if _state.offers[i].locked else "Shift + %d 锁住这张卡，换一批和下回合都留着。", i + 1)
			tone = PAPER
	if shopping and _tile_under >= 0 and _tile_under < _state.owned.size():
		text = _hint(_state.owned[_tile_under])
		tone = PAPER
	var forecast := _forecast()
	if forecast:
		text = forecast
		tone = PAPER
	draw_rect(Rect2(68, 555, 5, 26), tone)
	_note(text, 88, 577, 23, tone, NOTE_WIDTH)
	var usable := _rollable()
	var short: int = _state.reroll_price - _state.wallet
	var r := REROLL
	r.position.x += _shake("Reroll")
	var fill := Color("1e2a2a")
	var ink := BRASS
	if not usable:
		ink = Color("88928a")
	elif short > 0:
		ink = LOSS
	elif _down("Reroll"):
		fill = Color("3c4638")
		r.position.y += 2
	elif _hot("Reroll"):
		fill = Color("38433b")
		ink = Color("ffe5b9")
	_plate(r, fill, Color("9b875f") if usable and short <= 0 else Color("34413f"))
	if shopping:
		_keycap("R", Rect2(r.position + Vector2(9, 8), Vector2(32, 32)), ink)
	var cost := _label(Say.put("%d 文", _state.reroll_price) if _state.reroll_price else "免费", r.end.x - 14, r.position.y + 33, 25, ink, 100, 1.0)
	_label("换一批", r.position.x + 58, r.position.y + 33, 25, ink, r.size.x - 84 - cost if _foreign() else 90.0)
	draw_line(Vector2(64, 603), Vector2(1232, 603), HAIR, 1.25)
	draw_line(Vector2(1245, 112), Vector2(1245, 864), HAIR, 1.25)


func _ledger() -> void:
	var held: Array = _state.stock
	var fate := Wheel.read(held)
	var clash: bool = fate.kind == Wheel.CLASH
	_fate(Wheel.title(fate) if fate.kind else "命格", LOSS if clash else PAPER, Wheel.effect(fate), LOSS if clash else BRASS if fate.kind else FADED, 754)
	var under := -1
	for i in 5:
		if _hot("Call%d" % i):
			under = i
	Dial.paint(self, WHEEL, ORBIT, SEAL, held, under, _state.called)
	var stats := Wheel.stats_of(held)
	for i in 5:
		var a := LEDGER + Vector2(i * LEDGER_STEP + _shake("Sell%d" % i), 0)
		var tint: Color = TINT[i].lerp(PAPER, 0.18)
		if held[i] == 0:
			tint = tint.lerp(INK, 0.45)
		var pulse := _beat("stock%d" % i)
		_label(ELEMENTS[i], a.x + 22, a.y + 33, 33, tint, 40, 0.5, true)
		_label(str(held[i]), a.x + 64, a.y + 33, 31, (PAPER if held[i] else Color("88928a")).lerp(BRASS, pulse), 48, 0.5)
		var gift := Say.put("%s %s", [Wheel.SHORT[i], Wheel.amount(i, stats)])
		var called := Say.word(ELEMENTS[i])
		if called != ELEMENTS[i]: # The name of the character too.
			_label(called, a.x + 44, a.y + 50, 14, tint, 88, 0.5)
			if get_theme_default_font().get_string_size(gift, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > 90: # The number matters more.
				gift = Wheel.amount(i, stats)
			_label(gift, a.x + 44, a.y + 66, 14, FADED if held[i] else tint, 90, 0.5)
		else:
			_label(gift, a.x + 44, a.y + 59, 17, tint, 90, 0.5)
		_ledger_button("Sell%d" % i, a.x, held[i] > 0, KEYS[i], Say.put("卖 %d", _state.prices[i]))
		_ledger_button("All%d" % i, a.x, held[i] > 0, "", "全卖")
		_ledger_button("Turn%d" % i, a.x, held[i] > 0, "", Say.put("化%s", ELEMENTS[Wheel.FEEDS[i]]))


## The heading over the tokens: the 命格, and at the right end what it does. Also for the manual.
func _fate(title: String, tint: Color, effect: String, tone: Color, right: float) -> void:
	var wide := _label(title, 64, 635, 27, tint, 300 if _foreign() else 210, 0.0, true)
	_note(effect, right, 633, 19, tone, right - 84 - wide if _foreign() else 460.0, 1.0)


func _ledger_button(what: String, x: float, usable: bool, cap: String, text: String) -> void:
	var r: Rect2 = _boxes[what]
	r.position.x = x
	var fill := Color("1e2a2a")
	var ink := BRASS
	var edge := Color("9b875f")
	if not usable:
		fill = Color("121b1c")
		ink = Color("6f7a74")
		edge = Color("2c3836")
	elif _down(what):
		fill = Color("4a4a35")
		r.position.y += 2
	elif _hot(what):
		fill = Color("38433b")
		ink = Color("ffe5b9")
		edge = ink
	_plate(r, fill, edge)
	if cap:
		_keycap(cap, Rect2(r.position + Vector2(6, 7), Vector2(26, 27)), ink)
	_label(text, r.get_center().x + (15 if cap else 0), r.position.y + 28, 20, ink, 52 if cap else 80, 0.5)


## What the button under the mouse would do to the tokens, "" for none.
func _forecast() -> String:
	var held: Array = _state.stock
	for i in 5:
		var after := held.duplicate()
		if _hot("Call%d" % i):
			if _state.called >= 0:
				return Say.put("下回合的五行敌人多半是「%s」。", ELEMENTS[_state.called])
			return Say.put("花 %d 文引敌：下回合多来「%s」敌人，掉的令牌也多是%s。", [_state.call_price, ELEMENTS[i], ELEMENTS[i]])
		if _hot("Turn%d" % i):
			var moved := mini(Wheel.TURN, held[i])
			after[i] -= moved
			after[Wheel.FEEDS[i]] += moved
			return Say.put("花 %d 文，%d 枚%s化%s：%s", [_state.turn_price, moved, ELEMENTS[i], ELEMENTS[Wheel.FEEDS[i]], Wheel.outcome(held, after)])
		if _hot("Sell%d" % i):
			after[i] -= 1
			return Say.put("卖一枚%s：%s", [ELEMENTS[i], Wheel.outcome(held, after)])
		if _hot("All%d" % i):
			after[i] = 0
			return Say.put("%s全部卖掉：%s", [ELEMENTS[i], Wheel.outcome(held, after)])
	return ""


## The place of one owned item.
func _tile(index: int) -> Rect2:
	for grid: Array in GRIDS:
		var pitch: int = grid[1] + grid[2]
		if grid[0] * floori((BAG.size.y + grid[2]) / pitch) >= _state.owned.size() or grid == GRIDS[-1]:
			return Rect2(BAG.position + Vector2(index % int(grid[0]), index / int(grid[0])) * pitch, Vector2.ONE * grid[1])
	return Rect2()


func _bag() -> void:
	draw_line(Vector2(770, 620), Vector2(770, 864), HAIR, 1.25)
	var owned: Array = _state.owned
	var wide := _label("已有道具", BAG.position.x, 635, 27, PAPER, 200 if _foreign() else 130, 0.0, true)
	var note := Say.put("%d 种", owned.size())
	if not _state.shopping and not owned.is_empty():
		note += Say.of("  ·  悬停查看单件效果")
	var tone := FADED
	if _tile_under >= 0 and _tile_under < owned.size():
		var item: Dictionary = owned[_tile_under]
		note = Say.put("%s ×%d", [item.title, item.count])
		tone = TIERS[clampi(item.tier, 0, 3)].tone
	_note(note, 1232, 633, 21, tone, BAG.size.x - wide - 20 if _foreign() else 300.0, 1.0)
	# Empty drawers, as many as still fit.
	if owned.is_empty() and not _state.shopping:
		_plate(BAG.grow(-4), Color("101b1c"), Color("344547"), 12)
		_label("尚未装备道具", BAG.get_center().x, 738, 28, PAPER, 430, 0.5, true)
		_label("回合结束后，到字铺购入道具", BAG.get_center().x, 783, 21, FADED, 420, 0.5)
		return
	var drawer := owned.size()
	while BAG.grow(1).encloses(_tile(drawer)):
		_plate(_tile(drawer), Color("0f191a"), Color("1f2a29"), 7, 1)
		drawer += 1
	for i in owned.size():
		var item: Dictionary = owned[i]
		var look: Dictionary = TIERS[clampi(item.tier, 0, 3)]
		var r := _tile(i)
		var pop := _beat("own " + item.id)
		if pop > 0.0:
			_pen_around(r.get_center(), Vector2.ONE * (1.0 + 0.35 * pop * pop))
		var base: Color = look.base.lerp(look.tone, 0.12 + 0.5 * pop)
		if item.tier == 3:
			base = Color("8d2d1d").lerp(look.tone, 0.5 * pop)
		_plate(r, base, PAPER if i == _tile_under else look.edge, 7, 1.0 + 0.5 * item.tier)
		if item.tier == 2:
			draw_rect(r.grow(-4), Color(look.edge, 0.55), false, 1)
		_label(item.glyph, r.get_center().x, r.get_center().y + r.size.y * 0.21, roundi(r.size.y * 0.58), look.tone, r.size.x, 0.5, true)
		if item.count > 1:
			var small := minf(1.0, r.size.x / 50.0) # Or it hides the character of a small tile.
			var badge := Rect2(r.end - Vector2(21, 17) * small, Vector2(25, 21) * small)
			draw_rect(badge, INK)
			draw_rect(badge, look.edge, false, 1)
			_label(str(item.count), badge.get_center().x, badge.end.y - 4 * small, roundi(18 * small), PAPER, 24, 0.5)
		if pop > 0.0:
			_pen()


func _sheet() -> void:
	_label("机甲属性", 1258, 139, 27, PAPER, SHEET.size.x if _foreign() else 130.0, 0.0, true)
	var rows: Array = _state.sheet
	var pitch := minf(37.0, SHEET.size.y / maxf(1.0, rows.size()))
	var px := mini(22, floori(pitch * 0.62))
	for i in rows.size():
		var row: Dictionary = rows[i]
		var r := Rect2(SHEET.position.x, SHEET.position.y + i * pitch, SHEET.size.x, pitch)
		var pulse := _beat("row " + row.name)
		if pulse > 0.0:
			draw_rect(r, Color(GAIN if row.good else LOSS, 0.3 * pulse))
		elif i % 2 == 0:
			draw_rect(r, Color("152122"))
		var y := r.position.y + pitch * 0.5 + px * 0.37
		var plain: bool = _is_zero(row.value)
		var wide := _label(row.value, r.end.x - 32, y, px + 1, Color("7d8882") if plain else PAPER if row.good else LOSS, 120, 1.0)
		_label(row.name, r.position.x + 10, y, px, FADED, r.size.x - 54 - wide if _foreign() else 130.0)
		if not plain and (row.value.begins_with("+") or not row.good):
			_arrow(Vector2(r.end.x - 15, r.get_center().y), row.good, GAIN if row.good else LOSS, 5.5)


func _is_zero(value: String) -> bool:
	for digit in "123456789":
		if digit in value:
			return false
	return true


func _exit() -> void:
	var r := CLOSE
	var fill := BRASS
	if _down("Close"):
		fill = Color("ad884e")
		r.position.y += 2
	elif _hot("Close"):
		fill = Color("ffdda0")
	_plate(r, fill, fill, 24)
	var inner := _outline(r.grow(-7), 20)
	inner.append(inner[0])
	draw_polyline(inner, Color("83562d"), 1.5, true)
	var x := r.get_center().x
	var y := r.position.y
	if _state.shopping:
		_label(Say.put("第 %d 回合", _state.round + 1), x, y + 40, 24, INK, 240, 0.5)
		_label("迎战", x, y + 103, 62, INK, 240, 0.5, true)
	else:
		_label("返回战斗", x, y + 92, 52, INK, 240, 0.5, true)
	_keycap("Enter", Rect2(x - 78, y + 127, 80, 30), INK)
	_keycap("Tab", Rect2(x + 14, y + 127, 62, 30), INK)
