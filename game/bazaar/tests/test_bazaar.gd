extends SceneTree
## godot --headless --path game -s res://bazaar/tests/test_bazaar.gd
const Bazaar := preload("res://bazaar/panel.gd")
const Data := preload("res://bazaar/tests/data.gd")
const KEYS := [KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B]


## Stands for the main scene, which sees keys after the panel.
class Listener extends Node:
	var keys: Array = []

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed:
			keys.append(event.keycode)


var listener := Listener.new()
var panel := Bazaar.new()
var actions: Array = []
var failures := 0
var checks := 0


func _initialize() -> void:
	_test.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAILED ", label)


## True if exactly this happened since the last question.
func did(expected: Array, label: String) -> void:
	check(actions == expected, "%s: %s" % [label, actions])
	actions.clear()


func key(code: Key, shift := false, echo := false, ctrl := false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.shift_pressed = shift
		event.ctrl_pressed = ctrl
		event.pressed = pressed
		event.echo = echo and pressed
		root.push_input(event)


func mouse(at: Vector2, pressed: bool, view: Viewport = root) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	view.push_input(move, true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	view.push_input(event, true)


func center(view: Control, node_name: String) -> Vector2:
	return view.get_node(node_name).get_global_rect().get_center()


func click(node_name: String, view: Control = panel) -> void:
	var at := center(view, node_name)
	mouse(at, true, view.get_viewport())
	mouse(at, false, view.get_viewport())


func wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await process_frame
		left -= root.get_process_delta_time()


func listen(view: Control) -> void:
	view.sell.connect(func(i: int, all: bool) -> void: actions.append(["sell", i, all]))
	view.buy.connect(func(i: int) -> void: actions.append(["buy", i]))
	view.lock.connect(func(i: int) -> void: actions.append(["lock", i]))
	view.reroll.connect(func() -> void: actions.append(["reroll"]))
	view.turn.connect(func(i: int) -> void: actions.append(["turn", i]))
	view.call_in.connect(func(i: int) -> void: actions.append(["call", i]))
	view.closed.connect(func() -> void: actions.append(["closed"]))


## Opens the page and waits until it takes input.
func open(state: Dictionary, view: Control = panel) -> void:
	view.close()
	view.present(state)
	await wait(0.3)
	actions.clear()
	listener.keys.clear()


func rich() -> Dictionary:
	var state := Data.late()
	state.stock = [2, 7, 104, 1, 9]
	state.offers[2].locked = false
	return state


func _test() -> void:
	root.add_child(listener)
	var layer := CanvasLayer.new()
	listener.add_child(layer)
	layer.add_child(panel)
	listen(panel)
	paused = true
	check(not panel.visible, "hidden until presented")
	key(KEY_1)
	key(KEY_TAB)
	did([], "a hidden panel does nothing")
	check(listener.keys == [KEY_1, KEY_TAB], "and leaves the keys alone")
	await _every_action()
	await _disabled()
	await _guard()
	await _repeated()
	await _reactions()
	await _shapes()
	_texts()
	paused = false
	listener.queue_free()
	await process_frame
	await _freed_while_open()
	print("Bazaar checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)


func _every_action() -> void:
	await open(rich())
	for i in 4:
		key(KEY_1 + i as Key)
		did([["buy", i]], "number key")
		key(KEY_KP_1 + i as Key)
		did([["buy", i]], "keypad")
		click("Buy%d" % i)
		did([["buy", i]], "buy button")
		key(KEY_1 + i as Key, true)
		did([["lock", i]], "Shift and number")
		click("Lock%d" % i)
		did([["lock", i]], "lock button")
	for i in 5:
		key(KEYS[i])
		did([["sell", i, false]], "element key")
		key(KEYS[i], true)
		did([["sell", i, true]], "Shift and element key")
		click("Sell%d" % i)
		did([["sell", i, false]], "sell one button")
		click("All%d" % i)
		did([["sell", i, true]], "sell all button")
		check("命格" in panel._forecast(), "a sale tells what it would change: " + panel._forecast())
		var few: Array = panel._state.stock
		panel._state.stock = [114, 103, 120, 106, 112] # The end of 混元 changes all five values.
		var line: String = panel._forecast()
		check(panel.get_theme_default_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= Bazaar.NOTE_WIDTH, "and all of it fits: " + line)
		panel._state.stock = few
		click("Turn%d" % i)
		did([["turn", i]], "turn button")
		click("Call%d" % i)
		did([["call", i]], "a seal of the wheel")
	key(KEY_R)
	did([["reroll"]], "reroll key")
	click("Reroll")
	did([["reroll"]], "reroll button")
	for code: Key in [KEY_ENTER, KEY_KP_ENTER, KEY_TAB]:
		key(code)
		did([["closed"]], "closing key")
	click("Close")
	did([["closed"]], "closing button")
	check(listener.keys.is_empty(), "every used key is handled")
	key(KEY_ESCAPE)
	key(KEY_W)
	key(KEY_R, false, false, true)
	did([], "other keys do nothing")
	check(listener.keys == [KEY_ESCAPE, KEY_W, KEY_R], "and pass on")
	# On a French keyboard the digits need Shift, and `keycode` is another character.
	var event := InputEventKey.new()
	event.keycode = KEY_AMPERSAND
	event.physical_keycode = KEY_1
	event.pressed = true
	root.push_input(event)
	did([["buy", 0]], "digit by its place")


func _disabled() -> void:
	await open(Data.early()) # 46 文: only the first two cards.
	for i in [2, 3]:
		key(KEY_1 + i as Key)
		click("Buy%d" % i)
	did([], "too expensive")
	check(panel._beat("poor") > 0.0 and panel._beat("no Buy3") > 0.0, "it says no")
	key(KEY_3, true)
	did([["lock", 2]], "an expensive card can be locked")
	for i in [1, 4]:
		key(KEYS[i])
		key(KEYS[i], true)
		click("Sell%d" % i)
		click("All%d" % i)
		click("Turn%d" % i)
	did([], "nothing to turn")
	var state := Data.early()
	state.turn_price = 47
	state.call_price = 47
	panel.present(state)
	click("Turn0")
	click("Call0")
	did([], "services too expensive")
	state.call_price = 1
	state.called = 2
	panel.present(state)
	click("Call0")
	did([], "one element a break")
	state.reroll_price = 47
	panel.present(state)
	key(KEY_R)
	click("Reroll")
	did([], "reroll too expensive")
	state = Data.sold_out()
	state.wallet = 900
	panel.present(state)
	for i in 4:
		key(KEY_1 + i as Key)
		key(KEY_1 + i as Key, true)
		click("Buy%d" % i)
		click("Lock%d" % i)
	did([], "sold cards")
	key(KEY_R)
	did([["reroll"]], "a sold out shop can be filled again")
	state = rich()
	for offer: Dictionary in state.offers:
		offer.locked = true
	panel.present(state)
	key(KEY_R)
	click("Reroll")
	did([], "no reroll when every card is locked")
	key(KEY_1)
	did([["buy", 0]], "a locked card can be bought")
	state.offers = []
	panel.present(state)
	for i in 4:
		key(KEY_1 + i as Key)
		click("Lock%d" % i)
	did([], "no offers")
	# Only looking.
	await open(Data.overview())
	for i in 5:
		key(KEYS[i])
		key(KEYS[i], true)
		click("Sell%d" % i)
		click("All%d" % i)
		click("Turn%d" % i)
		click("Call%d" % i)
	for i in 4:
		key(KEY_1 + i as Key)
		key(KEY_1 + i as Key, true)
		click("Buy%d" % i)
		click("Lock%d" % i)
	key(KEY_R)
	click("Reroll")
	did([], "nothing can be changed during a fight")
	check(listener.keys.is_empty(), "but the keys are handled")
	key(KEY_TAB)
	click("Close")
	did([["closed"], ["closed"]], "back to the fight")


func _guard() -> void:
	panel.close()
	actions.clear()
	listener.keys.clear()
	panel.present(rich())
	panel._process(3.0) # A slow frame before the panel opened must not use up the guard.
	for i in 3:
		for code: Key in [KEY_1, KEY_R, KEY_Z, KEY_ENTER, KEY_TAB]:
			key(code)
		for button: String in ["Buy0", "Lock0", "Reroll", "Sell0", "All0", "Close"]:
			click(button)
		await process_frame
	did([], "early input is ignored")
	check(listener.keys.is_empty(), "and handled")
	var at := center(panel, "Buy1")
	mouse(at, true)
	await wait(0.3)
	mouse(at, false)
	did([], "a press that began too early does not count")
	for code: Key in [KEY_ENTER, KEY_1, KEY_Z]:
		key(code, false, true)
	did([], "a key that is still held down does nothing")
	click("Buy1")
	did([["buy", 1]], "input works after the guard")
	panel.present(rich())
	key(KEY_2)
	did([["buy", 1]], "a later present does not block the input again")
	panel.close()
	check(not panel.visible, "close hides")
	key(KEY_2)
	panel.get_node("Buy1").pressed.emit()
	panel.get_node("Close").pressed.emit()
	did([], "nothing after close")
	panel.close()


func _repeated() -> void:
	# The caller answers inside the handler, several times in one frame.
	var state := rich()
	await open(state)
	var nodes := panel.get_child_count()
	var answer := func(i: int, _all: bool) -> void:
		state.stock[i] -= 1
		state.wallet += 10
		panel.present(state)
		panel.present(state)
	panel.sell.connect(answer)
	for i in 4:
		key(KEY_Z)
	did([["sell", 0, false], ["sell", 0, false]], "two tokens can be sold twice")
	check(panel._gain == 20, "quick sales add up")
	panel.sell.disconnect(answer)
	var bought := func(i: int) -> void:
		state.offers[i].sold = true
		panel.present(state)
	panel.buy.connect(bought)
	for i in 2:
		key(KEY_1)
		click("Buy0")
	did([["buy", 0]], "one card is bought once")
	panel.buy.disconnect(bought)
	for i in 60:
		state = [Data.early(), Data.late(), Data.sold_out(), Data.overview()][i % 4]
		panel.present(state)
	check(panel.visible and panel._state.wallet == state.wallet and panel.get_child_count() == nodes, "the last state wins")
	await wait(0.1)
	state = rich()
	panel.present(state)
	state.offers[0].price = 1
	state.owned.clear()
	check(panel._state.offers[0].price == 132 and panel._state.owned.size() == 40, "the panel keeps its own copy")
	panel.present({"wallet": 5})
	await process_frame
	check(panel._state.offers.is_empty() and panel._state.shopping, "missing keys are empty")
	panel.closed.connect(panel.close, CONNECT_ONE_SHOT)
	key(KEY_ENTER)
	key(KEY_TAB)
	did([["closed"]], "closing inside the handler")


func _reactions() -> void:
	var state := rich()
	await open(state)
	await wait(0.3)
	check(panel._beats.is_empty(), "the page comes to rest")
	var drawn := [0]
	var count := func() -> void: drawn[0] += 1
	panel.draw.connect(count)
	await wait(0.2)
	check(drawn[0] == 0, "and is not drawn again")
	mouse(center(panel, "Buy0"), false)
	await wait(0.1)
	check(drawn[0] in [1, 2], "until the mouse finds something: %d" % drawn[0])
	drawn[0] = 0
	key(KEY_ESCAPE)
	panel._kick("wallet", 0.1)
	await wait(0.3)
	check(drawn[0] >= 6 and drawn[0] <= 8, "a reaction is drawn to its end: %d" % drawn[0])
	panel.draw.disconnect(count)
	panel.present(state)
	check(panel._beats.is_empty(), "no reaction without a change")
	key(KEY_R)
	state.wallet -= state.reroll_price
	state.offers[1].locked = true
	state.offers[0] = Data.offers()[0]
	panel.present(state)
	for i in 4:
		check((panel._beat("turn%d" % i) == 1.0) == (i != 1), "reroll turns every card that is not locked")
		if i != 1:
			check(panel._beats["turn%d" % i][1] <= 0.25, "the turn is quick")
	key(KEY_1)
	check(actions == [["reroll"], ["buy", 0]], "a turning card can be bought")
	await wait(0.3)
	state.offers[0].sold = true
	state.owned[3].count += 1
	state.sheet[0].value = "+190%"
	panel.present(state)
	for what: String in ["stamp0", "own " + state.owned[3].id, "row " + state.sheet[0].name]:
		check(panel._beat(what) == 1.0, "a purchase shows: " + what)
	check(panel._beat("turn0") == 0.0, "a bought card does not turn")


func _shapes() -> void:
	for shape in [Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(3440, 1440)]:
		var view := SubViewport.new()
		view.size = shape
		root.add_child(view)
		var other := Bazaar.new()
		view.add_child(other)
		listen(other)
		await open(rich(), other)
		var area := Rect2(Vector2.ZERO, shape)
		var boxes: Array[Rect2] = []
		for button: Button in other.get_children():
			var box := button.get_global_rect()
			check(area.encloses(box) and boxes.all(func(b: Rect2) -> bool: return not b.intersects(box)), "%s has its own place at %s" % [button.name, shape])
			boxes.append(box)
		check(boxes.size() == 30, "thirty buttons")
		for what: String in ["Buy3", "All4", "Close"]:
			click(what, other)
		did([["buy", 3], ["sell", 4, true], ["closed"]], "clicks land at %s" % shape)
		view.queue_free()
	for kinds in [1, 14, 15, 24, 25, 40, 48, 70]:
		panel._state.owned = Data.owned(kinds)
		var last: Rect2 = panel._tile(kinds - 1)
		check(Bazaar.BAG.grow(1).encloses(last) and last.size.x >= (40 if kinds <= 40 else 24), "%d items fit" % kinds)


func _texts() -> void:
	var font := panel.get_theme_default_font()
	var width := Bazaar.TEXT.size.x - 34
	for offer: Dictionary in Data.offers() + Data.long_offers():
		var made: Dictionary = panel._compose(offer.lines)
		check(made.height <= Bazaar.TEXT.size.y and made.parts.size() == offer.lines.size(), "the effects fit on " + offer.title)
		for i in made.parts.size():
			check("".join(made.parts[i].rows).replace(" ", "") == offer.lines[i].text.replace(" ", ""), "no text is lost")
			for row: String in made.parts[i].rows:
				check(font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, made.px).x <= width, "row fits: " + row)
	const Catalog := preload("res://items/catalog.gd")
	for id: String in Catalog.ITEMS:
		var text: String = panel._hint({"lines": Catalog.lines(id)})
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		check(text != "" and wide <= Bazaar.NOTE_WIDTH, "the hint of an owned item fits in one line: " + text)


func _freed_while_open() -> void:
	var other := Bazaar.new()
	other.present(rich()) # Before it is in the tree.
	other.present(Data.early())
	root.add_child(other)
	await wait(0.3)
	check(other.visible and not other.get_node("Buy1").disabled, "presented before entering the tree")
	other.present(rich())
	other.queue_free()
	await wait(0.1)
	check(root.get_child_count() == 0, "no node left behind")
