extends SceneTree
## godot --headless --path game -s res://prep/test_prep.gd
const PrepPanel := preload("res://prep/panel.gd")
const Workshop := preload("res://workshop/panel.gd")
const CARDS := [
	{"glyph":"命","title":"备用机甲","detail":"机体损毁后原地复活一次","status":"已持有","enabled":false},
	{"glyph":"援","title":"僚机","detail":"随行射击最近的敌机","status":"未持有","enabled":true},
	{"glyph":"令","title":"天降令","detail":"重创范围内所有敌机","status":"持有 1 枚","enabled":true},
]


## Stands for the main scene, which sees keys after the panel.
class Listener extends Node:
	var keys: Array = []

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed:
			keys.append(event.keycode)


var listener := Listener.new()
var panel := PrepPanel.new()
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


func key(code: Key, echo := false) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		event.echo = echo and pressed
		root.push_input(event)


func mouse(at: Vector2, pressed: bool, view: Viewport = root, double := false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	view.push_input(move,true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.double_click = double
	event.position = at
	view.push_input(event,true)


func click(node_name: String) -> void:
	var at := center(panel,node_name)
	mouse(at,true)
	mouse(at,false)


func center(view: Control, node_name: String) -> Vector2:
	return view.get_node(node_name).get_global_rect().get_center()


func wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await process_frame
		left -= root.get_process_delta_time()


## Opens the page and waits until it takes input.
func open(step := 2, seconds := 20.0) -> void:
	actions.clear()
	listener.keys.clear()
	panel.present(step,1,CARDS,seconds)
	await wait(0.35)


func _test() -> void:
	root.add_child(listener)
	var layer := CanvasLayer.new()
	listener.add_child(layer)
	layer.add_child(panel)
	panel.chosen.connect(func(i): actions.append(i))
	panel.skipped.connect(func(): actions.append("skip"))
	paused = true
	check(not panel.visible,"hidden until presented")
	key(KEY_1)
	key(KEY_ENTER)
	check(actions.is_empty() and listener.keys == [KEY_1,KEY_ENTER],"a hidden panel leaves the keys alone")
	await _choices()
	await _early_input()
	await _countdown()
	await _again()
	await _header()
	await _shapes()
	_texts()
	paused = false
	listener.queue_free()
	await process_frame
	await _freed_while_open()
	print("Prep checks: %d passed, %d failed" % [checks-failures,failures])
	quit(1 if failures else 0)


func _choices() -> void:
	for code in [KEY_2,KEY_KP_2]:
		await open()
		key(code)
		check(actions == [1],"number key and keypad choose")
		check(listener.keys.is_empty(),"a used key is handled")
	for code in [KEY_ENTER,KEY_KP_ENTER]:
		await open()
		key(code)
		check(actions == ["skip"] and listener.keys.is_empty(),"Enter skips")
	await open()
	click("Card2")
	check(actions == [2],"mouse chooses")
	await open()
	click("Skip")
	check(actions == ["skip"],"button skips")
	await open()
	key(KEY_1)
	key(KEY_KP_1)
	click("Card0")
	check(actions.is_empty() and listener.keys.is_empty(),"a disabled card cannot be chosen")
	click("Card1")
	check(actions == [1],"a disabled card does not use up the choice")
	await open()
	key(KEY_TAB)
	key(KEY_ESCAPE)
	check(actions.is_empty() and listener.keys == [KEY_TAB,KEY_ESCAPE],"other keys pass")
	# One signal per presentation.
	await open()
	var at := center(panel,"Card1")
	mouse(at,true)
	mouse(at,false)
	mouse(at,true,root,true)
	mouse(at,false)
	check(actions == [1],"double click")
	await open()
	key(KEY_3)
	click("Card1")
	click("Skip")
	key(KEY_ENTER)
	key(KEY_2)
	check(actions == [2] and panel.visible,"key plus clicks in one frame")
	check(listener.keys.is_empty(),"keys stay handled after the choice")
	await wait(0.4)
	key(KEY_2)
	check(actions == [2],"no further input until the next presentation")
	await open()
	mouse(at,true)
	key(KEY_ENTER)
	mouse(at,false)
	check(actions == ["skip"],"a key while the mouse is down")


func _early_input() -> void:
	actions.clear()
	listener.keys.clear()
	panel.present(2,1,CARDS,20)
	for i in 3:
		key(KEY_2)
		key(KEY_ENTER)
		click("Card1")
		click("Skip")
		await process_frame
	check(actions.is_empty() and listener.keys.is_empty(),"early input is ignored, and handled")
	var at := center(panel,"Card1")
	mouse(at,true)
	await wait(0.35)
	mouse(at,false)
	check(actions.is_empty(),"a press that began too early does not count")
	click("Card1")
	check(actions == [1],"input works after the guard")
	await open()
	for i in 5:
		key(KEY_2,true)
		key(KEY_ENTER,true)
	check(actions.is_empty() and listener.keys.is_empty(),"echo keys choose nothing, and are handled")
	key(KEY_2)
	check(actions == [1],"a fresh press after echoes")
	# A slow frame before the panel opened must not use up the guard or the time.
	actions.clear()
	panel.present(2,1,CARDS,0.5)
	panel._process(3.0)
	key(KEY_2)
	check(actions.is_empty(),"a slow frame before opening")
	panel.close()


func _countdown() -> void:
	actions.clear()
	panel.present(1,1,CARDS,0.4)
	await wait(0.3)
	check(actions.is_empty() and paused,"still counting while the tree is paused")
	await wait(0.6)
	check(actions == ["skip"],"the end of the countdown skips once")
	key(KEY_2)
	click("Skip")
	check(actions == ["skip"],"no choice after the end")
	await open(2,0.5)
	key(KEY_2)
	panel._process(1.0)
	await wait(0.4)
	check(actions == [1],"a choice in the last frame wins")
	await open(2,0.5)
	panel._process(1.0)
	key(KEY_2)
	click("Card2")
	check(actions == ["skip"],"the end wins when it comes first in the frame")
	await open(2,0.6)
	panel.close()
	check(not panel.visible,"close hides")
	await wait(0.6)
	key(KEY_2)
	panel.get_node("Card1").pressed.emit()
	panel.get_node("Skip").pressed.emit()
	check(actions.is_empty(),"nothing after close")
	panel.close()


func _again() -> void:
	# The next step opens right inside the handler, as in the real game.
	await open(1)
	var next := func(_i): panel.present(2,1,CARDS,0.7)
	panel.chosen.connect(next,CONNECT_ONE_SHOT)
	var at := center(panel,"Card1")
	for i in 2:
		mouse(at,true)
		mouse(at,false)
	key(KEY_3)
	check(actions == [1] and panel.visible,"the same click does not choose twice")
	await wait(0.35)
	key(KEY_3)
	check(actions == [1,2],"the presentation from the handler works")
	await wait(0.7)
	check(actions == [1,2],"its countdown stopped with the choice")
	await open(1,0.4)
	panel.skipped.connect(func(): panel.present(2,1,CARDS,20),CONNECT_ONE_SHOT)
	await wait(0.6)
	check(actions == ["skip"],"presented again when the countdown ends")
	key(KEY_2)
	check(actions == ["skip",1],"a choice after that")
	await open()
	panel.chosen.connect(func(_i): panel.close(),CONNECT_ONE_SHOT)
	click("Card1")
	check(actions == [1] and not panel.visible,"close inside the handler")


func _header() -> void:
	var shop := Workshop.new()
	panel.add_sibling(shop)
	panel.get_parent().move_child(shop,0)
	var offer := {"title":"精锻","detail":"伤害 +1","price":10,"enabled":true,"status":"0 / 1"}
	shop.present([1,1,1,1,1],[9,9,9,9,9],99,[offer,offer,offer],"")
	var sold: Array = []
	shop.sell.connect(func(i): sold.append(i))
	shop.closed.connect(func(): sold.append("close"))
	actions.clear()
	listener.keys.clear()
	panel.present_header(1,20)
	await wait(0.35)
	var workshop_keys := [KEY_1,KEY_2,KEY_3,KEY_KP_1,KEY_Z,KEY_X,KEY_C,KEY_V,KEY_B,KEY_TAB,KEY_ESCAPE]
	for code in workshop_keys:
		key(code)
	check(actions.is_empty() and listener.keys == workshop_keys,"the strip lets the workshop keys pass")
	for button in ["Sell0","Close"]:
		var at := center(shop,button)
		mouse(at,true)
		mouse(at,false)
	check(sold == [0,"close"] and actions.is_empty(),"the strip lets the workshop clicks pass")
	listener.keys.clear()
	key(KEY_ENTER)
	key(KEY_ENTER)
	check(actions == ["skip"] and listener.keys.is_empty(),"Enter goes to the next step once")
	panel.present_header(1,20)
	await wait(0.35)
	click("Skip")
	check(actions == ["skip","skip"],"the button works above the workshop")
	panel.present_header(2,0.3)
	await wait(0.6)
	check(actions == ["skip","skip","skip"],"the strip counts down")
	# From the page back to the strip: the page must not keep catching the mouse.
	panel.present(1,1,CARDS,20)
	check(panel.mouse_filter == Control.MOUSE_FILTER_STOP,"the page covers what is below")
	panel.present_header(1,20)
	check(panel.mouse_filter == Control.MOUSE_FILTER_IGNORE and not panel.get_node("Card0").visible,"the strip does not")
	panel.close()
	shop.queue_free()


func _shapes() -> void:
	for shape in [Vector2i(1024,768),Vector2i(1600,900),Vector2i(3440,1440)]:
		var view := SubViewport.new()
		view.size = shape
		root.add_child(view)
		var other := PrepPanel.new()
		view.add_child(other)
		var seen: Array = []
		other.chosen.connect(func(i): seen.append(i))
		other.skipped.connect(func(): seen.append("skip"))
		other.present_header(1,20)
		await wait(0.35)
		var area := Rect2(Vector2.ZERO,shape)
		var skip: Rect2 = other.get_node("Skip").get_global_rect()
		check(area.encloses(skip) and skip.end.y < 57.*shape.y/900.,"strip above the workshop at %s" % shape)
		mouse(skip.get_center(),true,view)
		mouse(skip.get_center(),false,view)
		other.present(2,1,CARDS,20)
		await wait(0.35)
		for i in 3:
			check(area.encloses(other.get_node("Card%d" % i).get_global_rect()),"card inside at %s" % shape)
		mouse(center(other,"Card2"),true,view)
		mouse(center(other,"Card2"),false,view)
		check(seen == ["skip",2],"clicks land at %s" % shape)
		view.queue_free()


func _texts() -> void:
	var long := "机体损毁后原地复活一次并在三秒内免疫全部伤害".repeat(4)
	for font: Font in [panel._song,panel.get_theme_default_font()]:
		for text in ["短",long.left(16),long,"A long line without any Chinese ".repeat(5)]:
			for px in [22,41,146]:
				var fitted: Array = panel._fit(text,font,px,302.)
				var width := font.get_string_size(fitted[0],HORIZONTAL_ALIGNMENT_LEFT,-1,fitted[1]).x
				check(width <= 302. and fitted[1] >= 17 and not fitted[0].is_empty(),"text fits: %s at %d" % [text.left(6),px])


func _freed_while_open() -> void:
	var other := PrepPanel.new()
	other.present(2,1,CARDS,20) # Before it is in the tree.
	root.add_child(other)
	other.skipped.connect(func(): actions.append("freed"))
	await wait(0.35)
	actions.clear()
	check(other.visible and not other.get_node("Card1").disabled,"presented before entering the tree")
	other.queue_free()
	await wait(0.1)
	check(actions.is_empty() and root.get_child_count() == 0,"no signal and no node left behind")
