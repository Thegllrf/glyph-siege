extends SceneTree
## godot --headless --path game -s res://workshop/test_panel.gd
## Without --headless, pass -- /path/to/new.png to also capture the first view.
const PanelView := preload("res://workshop/panel.gd")
var panel := PanelView.new()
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


func click(node_name: String) -> void:
	var button: Button = panel.get_node(node_name)
	var at := button.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move,true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		root.push_input(event,true)


func _test() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	layer.add_child(panel)
	panel.sell.connect(func(i): actions.append("sell%d" % i))
	panel.buy.connect(func(i): actions.append("buy%d" % i))
	panel.closed.connect(func(): actions.append("close"))
	check(not panel.visible, "hidden until presented")
	paused = true
	var stock := [3,0,12,8,25]
	var prices := [18,14,20,14,22]
	var offers := [
		{"title":"精锻","detail":"本局每次命中伤害 +1","price":120,"enabled":true,"status":"0 / 1"},
		{"title":"机簧","detail":"本局射击间隔缩短 10%","price":85,"enabled":true,"status":"1 / 3"},
		{"title":"补甲","detail":"恢复 1 点耐久","price":30,"enabled":false,"status":"耐久已满"},
	]
	panel.present([3,1,12,8,25],[18,16,20,14,22],79,offers,"")
	panel.present(stock,prices,95,offers,"售出一枚「木」  +16 文")
	await process_frame
	check(panel.is_visible_in_tree() and panel.can_process(),"panel works while paused")
	var args := OS.get_cmdline_user_args()
	if args.size() == 1 and DisplayServer.get_name() != "headless" and not FileAccess.file_exists(args[0]):
		for frame in 4:
			await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(args[0]) == OK,"save preview")
	click("Buy0")
	click("Buy2")
	click("Sell1")
	check(actions.is_empty(),"reject insufficient balance, restricted offer and empty stock")
	click("Buy1")
	click("Sell0")
	check(actions == ["buy1","sell0"],"accept valid mouse actions while paused")
	check(stock == [3,0,12,8,25] and offers[1].price == 85,"caller owns economic state")
	stock[1] = 2
	offers[2].enabled = true
	offers[2].status = "3 / 5"
	actions.clear()
	click("Sell1")
	click("Buy2")
	check(actions.is_empty(),"view retains the displayed snapshot until refreshed")
	panel.present(stock,prices,120,offers,"")
	actions.clear()
	for i in 5:
		click("Sell%d" % i)
	for i in 3:
		click("Buy%d" % i)
	check(actions == ["sell0","sell1","sell2","sell3","sell4","buy0","buy1","buy2"],"refresh and index order")
	offers[0].enabled = false
	offers[0].status = "已满级"
	panel.present(stock,prices,9999,offers,"")
	actions.clear()
	click("Buy0")
	click("Buy1")
	check(actions == ["buy1"],"fully upgraded item disabled even with enough money")
	actions.clear()
	panel.present([0,0,0,0,0],prices,0,offers,"")
	for i in 5:
		click("Sell%d" % i)
	for i in 3:
		click("Buy%d" % i)
	check(actions.is_empty(),"re-present disables actions after stock or funds exhausted")
	click("Close")
	check(actions == ["close"] and paused and panel.visible,"signal close while caller controls visibility and pause")
	panel.hide()
	panel.get_node("Close").pressed.emit()
	check(actions == ["close"],"ignore hidden controls")
	panel.present(stock,prices,85,offers,"")
	click("Buy1")
	check(actions == ["close","buy1"],"reopened at exact price")
	paused = false
	print("Workshop checks: %d passed, %d failed" % [checks-failures,failures])
	quit(1 if failures else 0)
