extends SceneTree
## Plays the browser version by itself and prints where the time goes. tools/web_probe.mjs puts this file next to
## an export, nothing of it is in the published build. Words: play=<seconds> round=<n> view=low|high off=<parts>
const PARTS := ["foes", "scene", "shadows", "hud", "fx"]
var opt := {"play": "20", "round": "1", "view": "high", "off": "", "scale": "1", "msaa": "", "seed": "411", "mech": "馬", "warm": "2", "relief": "1", "tour": "", "tier": "0", "mode": "", "lead": "0", "from": "1", "to": "10", "aim": "0", "still": "0"}
var app: Node
var last := 0
var spent := PackedFloat32Array()
var watch := false


func _initialize() -> void:
	for word in OS.get_cmdline_user_args():
		opt[word.get_slice("=", 0)] = word.get_slice("=", 1)
	print("probe %s, %s, screen %s" % [opt, RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size()])
	_play.call_deferred()


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	var ms := (now - last) / 1000.0
	last = now
	if watch:
		spent.append(ms)
		if ms > 80.0:
			print("STALL %.0f ms at %.1f s, mobs %d, script %.0f physics %.0f" % [ms, Time.get_ticks_msec() / 1000.0, get_nodes_in_group("mobs").size(),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	return false


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _keep_alive() -> void:
	if opt.mode == "zaozi":
		return
	if opt.mode in ["write", "train"]:
		if "rules" in app and not app.run.finished:
			app.run.hp = app.run.max_hp
			app.run.invulnerable = 1.0
			if app.keep:
				app.keep.repair(99)
		return
	if app and app.run and app.mode != app.Mode.TITLE:
		if app.mode == app.Mode.PAUSED:
			app._action("resume")
		app.run.hp = app.run.max_hp
		if app.siege:
			app.siege.keep.repair(99)


## The mech walks in a circle, so that the camera and the crowd move.
func _drive(seconds: float) -> void:
	var until := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < until:
		_keep_alive()
		var turn := Time.get_ticks_msec() / 1500.0
		for move: Array in [["move_left", -cos(turn)], ["move_right", cos(turn)], ["move_up", -sin(turn)], ["move_down", sin(turn)]]:
			if move[1] > 0.35 and opt.still == "0":
				Input.action_press(move[0])
			else:
				Input.action_release(move[0])
		await physics_frame


func _reach(number: int) -> void:
	if app.run.finished and app.run.won: # The tenth round is held: the player would go on without end.
		app.run.go_on()
	app.run.endless = number > 10
	while app.run.held < number - 1:
		app.run.bound = false # A great enemy holds the round until it falls, here for ever.
		app.run._physics_process(99)
		while app.siege.step == app.siege.Step.LEVEL:
			app.siege._learn(0)
		app.siege.leave()


func _report(what: String) -> void:
	var sorted := spent.duplicate()
	sorted.sort()
	var n := sorted.size()
	if n == 0:
		return
	var sum := 0.0
	for ms in sorted:
		sum += ms
	print("TIME %-12s median %.1f  mean %.1f  p90 %.1f  p99 %.1f  worst %.0f ms, over 100 ms: %d, frames %d" % [what, sorted[n / 2], sum / n, sorted[int(n * .9)], sorted[int(n * .99)], sorted[-1],
		Array(sorted).filter(func(ms: float) -> bool: return ms > 100.0).size(), n])
	print("     script %.1f ms, physics %.1f ms, draw calls %d, triangles %dk, objects %d, nodes %d, mobs %d" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), get_nodes_in_group("mobs").size()])


func _measure(what: String, seconds: float) -> void:
	watch = true
	await _drive(seconds)
	watch = false
	_report(what)
	spent.clear()


func _play() -> void:
	seed(int(opt.seed))
	print("at %.1f s: engine ready" % (Time.get_ticks_msec() / 1000.0))
	var options: GDScript = load("res://setup/options.gd")
	options.load_once()
	options.tier = int(opt.tier)
	options.values.aim = int(opt.aim)
	options.apply(root)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await process_frame
	await process_frame
	print("at %.1f s: title" % (Time.get_ticks_msec() / 1000.0))
	await _wait(float(opt.warm))
	if opt.mode == "zaozi":
		await _zaozi()
		print("DONE")
		return
	if opt.mode in ["write", "train"]:
		await _trial()
		print("DONE")
		return
	app.selected = opt.mech
	watch = true
	spent.clear()
	if opt.tour == "3":
		await _title()
		_tell(1)
	app.start(app.SIEGE)
	while not app.run: # A part of the game is still on its way.
		await process_frame
	print("at %.1f s: start" % (Time.get_ticks_msec() / 1000.0))
	if opt.relief == "1":
		app.add_child(load("res://core/drive/relief.gd").new())
	await _wait(0.5)
	if opt.view == "low" and app.pilot.wide:
		app.pilot.switch_view()
	if opt.scale != "1":
		root.scaling_3d_scale = float(opt.scale)
	if opt.msaa != "":
		root.msaa_3d = int(opt.msaa) as Viewport.MSAA
	if opt.tour:
		await call(["_tour", "_tour", "_plain"][int(opt.tour) - 1])
		print("DONE")
		return
	for number in opt.round.split(","):
		if int(number) > 1:
			_reach(int(number))
			await _drive(float(opt.lead))
		print("MARK profile ", number) # web_probe.mjs --mark starts its profile here.
		await _measure("round " + number, float(opt.play))
	for part: String in opt.off.split(",", false):
		var hidden := _switch(part)
		await _drive(1.0)
		await _measure("no " + part, 5.0)
		for undo: Callable in hidden:
			undo.call()
		await _drive(0.5)
	print("DONE")


func _switch(part: String) -> Array[Callable]:
	var undo: Array[Callable] = []
	var hide := func(node: Node) -> void:
		if node.visible:
			node.visible = false
			undo.append(func() -> void: if is_instance_valid(node): node.visible = true)
	match part:
		"foes":
			for mob in get_nodes_in_group("mobs"):
				hide.call(mob)
		"hud":
			for layer in app.find_children("*", "CanvasLayer", true, false):
				hide.call(layer)
		"scene":
			for child in app.arena.get_children():
				if child is VisualInstance3D or (child is Node3D and child not in [app.pilot, app.waves, app.weapon, app.siege]):
					hide.call(child)
		"horizon":
			for child in app.arena.get_children():
				if child.get_script() == load("res://core/drive/horizon.gd"):
					hide.call(child)
		"board":
			hide.call(app.arena.get_node("Chessboard"))
		"lights": # Only the key light stays.
			for light: Light3D in app.arena.find_children("*", "DirectionalLight3D", false, false).slice(1):
				hide.call(light)
		"shadows":
			for light: Light3D in app.find_children("*", "Light3D", true, false):
				if light.shadow_enabled:
					light.shadow_enabled = false
					undo.append(func() -> void: light.shadow_enabled = true)
		"physics":
			app.process_mode = Node.PROCESS_MODE_DISABLED
			undo.append(func() -> void: app.process_mode = Node.PROCESS_MODE_ALWAYS)
		"world":
			root.disable_3d = true
			undo.append(func() -> void: root.disable_3d = false)
		"msaa":
			var was := root.msaa_3d
			root.msaa_3d = Viewport.MSAA_DISABLED
			undo.append(func() -> void: root.msaa_3d = was)
		"half":
			var was := root.scaling_3d_scale
			root.scaling_3d_scale = was * 0.5
			undo.append(func() -> void: root.scaling_3d_scale = was)
		"glow":
			var air: Environment = root.world_3d.environment if root.world_3d.environment else root.world_3d.fallback_environment
			for node: WorldEnvironment in app.find_children("*", "WorldEnvironment", true, false):
				air = node.environment
			if air and air.glow_enabled:
				air.glow_enabled = false
				undo.append(func() -> void: air.glow_enabled = true)
	return undo


## The recorder in the page notes in which round a shader is needed for the first time.
func _tell(number: int) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("shaders.round = %d" % number)


## Every page that the title leads to.
func _title() -> void:
	for glyph: String in ["車", "馬", "炮", "象", opt.mech]:
		app._select_chassis(glyph)
		await _wait(0.6)
	for page: Control in [app.menu.setup, app.menu.strokes.page]:
		page.open()
		await _wait(0.8)
		page.hide()


## tour=3: the rounds as a player sees them, with everything that the shop offers. For the list of phones.
func _plain() -> void:
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 180
	var relief: GDScript = load("res://core/drive/relief.gd")
	for number in range(1, int(opt.to) + 1):
		var count := 0
		while app.siege.step == app.siege.Step.FIGHT and not app.run.finished:
			if count % 4 == 0:
				relief.step = relief.best + count / 4 % (4 - relief.best) # Another inner resolution can mean other shaders.
				relief.apply(root)
			if count == 5:
				app.siege.edict.charges += 1
				app._action("edict")
			elif count == 9:
				app.pilot.switch_view()
			await _drive(1.0)
			count += 1
			var giant: Node3D = app.siege.giant
			if count > 14 and is_instance_valid(giant) and giant.alive:
				giant.take_hit(ceili(giant.max_hp / 4.0)) # Who walks in circles never fells it, and the round waits for that.
		print("tour: round %d, %d s" % [number, count])
		if app.run.finished:
			await _wait(5.0) # The report.
			break
		await _wait(0.5)
		while app.siege.step == app.siege.Step.LEVEL:
			app.siege._learn(randi() % 3)
			await _wait(0.3)
		app.siege._forge.wallet += 80
		for i in app.siege.stall.offers.size():
			app.siege._buy(i)
			await _wait(0.2)
		_tell(number + 1)
		app.siege.leave()
	Engine.time_scale = 1.0


## Everything the game can show, so that --record sees all shaders. tour=1: everything, tour=2: only the mech and three rounds.
func _tour() -> void:
	Engine.time_scale = 2.0
	Engine.physics_ticks_per_second = 120
	for number in range(int(opt.from), int(opt.to) + 1):
		if number > 1:
			_reach(number)
		if opt.tour == "2" and number not in [1, 5, 10]:
			continue
		# Another inner resolution can mean other shaders.
		var relief: GDScript = load("res://core/drive/relief.gd")
		relief.step = number % 4
		relief.apply(root)
		await _drive(3.0)
		_everyone()
		match number:
			2, 5:
				for id: String in ["bolt", "moon", "arrow", "recruit", "rattan", "firecracker", "fuse"]:
					app.siege.bag.add(id)
				app.siege._equip()
			3:
				for id: String in app.siege.bag.Catalog.ITEMS if "Catalog" in app.siege.bag else []:
					app.siege.bag.add(id)
				app.siege._equip()
			4, 6, 7, 8, 9:
				app.waves._spawn_rare(["奶奶", "熙", "区", "雨", "鸡"][[4, 6, 7, 8, 9].find(number)])
				for glyph: String in ["車", "馬", "炮", "象"]:
					app.rack.swap(glyph)
					await _drive(2.0)
		await _drive(5.0)
		app.pilot.switch_view()
		_everyone()
		app._action("edict")
		if number % 5 == 0:
			if not is_instance_valid(app.siege.giant):
				app.siege._send_giant()
			await _drive(9.0)
		await _drive(4.0)
		for mob in get_nodes_in_group("mobs"):
			if mob.has_method("take_hit"):
				mob.take_hit(9999)
		await _drive(4.0)
		app.pilot.switch_view()
		print("tour: round %d, %d mobs" % [number, get_nodes_in_group("mobs").size()])
	Engine.time_scale = 1.0
	if opt.to != "10":
		return
	app.run.hp = 1
	app.run.hurt(99)
	await _wait(6.0)


func _everyone() -> void:
	const HEAVY := {"弩": "res://foes/crossbow.gd", "冲": "res://foes/ram.gd", "砲": "res://gunner/gunner.gd"}
	var kinds := ["尸", "刀", "金", "木", "水", "火", "土", "炎", "森"]
	for i in kinds.size():
		app.waves._enlist(kinds[i], app.pilot.global_position + Vector3(cos(i) * 7.0, 0, sin(i) * 6.0), i % 2 == 0)
	for kind: String in HEAVY:
		var foe: Node3D = load(HEAVY[kind]).new()
		app.waves.add_child(foe)
		foe.global_position = Vector3(6.0, 0, 4.0 - 4.0 * HEAVY.keys().find(kind))
		app.waves.add_foe(foe)
		app.pilot.register_foe(foe)
		foe.deploy(1.2, 9)


## A short game: its stages with everything that it has to show, the five blows, 死 and 將, cards and report.
func _trial() -> void:
	watch = true
	_tell(1)
	app.selected = opt.mech
	app._open_trial(opt.mode)
	while not (current_scene and "rules" in current_scene):
		await process_frame
	app = current_scene
	app.rules.parade()
	await _measure("parade", float(opt.play))
	for element: String in app.strikes.LIST:
		app.strikes.arm(element)
		app.strikes.strike(element, app.pilot.global_position, Vector3.FORWARD)
		app.strikes.land(app.pilot.global_position + Vector3(4, 0, 0), 3.0, Color.WHITE)
		await _measure("blow " + element, 3.0)
	for i in 10: # What the mech carries grows twice more, and its own shots with it.
		app.strikes.arm(app.strikes.LIST.keys()[i % 5])
	await _measure("armed 3", 5.0)
	app.evolve()
	for glyph: String in ["死", "將"]:
		app.send(glyph, 60, app.keep if app.keep else app.pilot)
		await _measure("giant " + glyph, float(opt.play))
		app.lord.take_hit(9999)
		await _measure("fall " + glyph, 4.0)
	app.run.bound = false
	app.run.left = 0.0
	await _measure("cards", 1.5)
	if app.mode == app.Mode.CARDS:
		app.choose(0)
	await _measure("next stage", 2.0)
	app.run.finish(true)
	await _measure("report", 1.5)


## 造字: every page, and fights in which all characters take part. play: seconds of each fight.
func _zaozi() -> void:
	const Board := preload("res://zaozi/board.gd")
	const Words := preload("res://zaozi/words.gd")
	const Fight := preload("res://zaozi/fight.gd")
	watch = true
	_tell(1) # A phone prepares it together with the first round.
	app._open_zaozi()
	for i in 3:
		await process_frame
	app = current_scene
	app.begin(11)
	await _measure("shop", 2.0)
	for i in 2:
		app.game.offers[i].piece = ["木", "口"][i]
	for i in 2: # Drags 木 on the board and then 口 below it: 杏.
		var goal: Vector2 = app.shop.cell_box(app.shop.corner, app.shop.side, 7 + 5 * i).get_center()
		_mouse(app.shop.card_box(i).position + Vector2(12, 60), 1)
		await _wait(0.3)
		_mouse(goal)
		await _wait(0.5)
		_mouse(goal, -1)
		await _wait(0.8)
	app.shop.press("book")
	_mouse(app.codex.card(10).get_center())
	await _wait(0.8)
	app.codex.press("close")
	await _measure("fusion and dictionary", 0.5)
	var words: Array = Words.WORDS.keys()
	for first in range(0, words.size(), 8):
		var sides: Array = [Board.new(), Board.new()]
		for i in 8:
			var kind: Dictionary = Words.WORDS[words[(first + i) % words.size()]]
			var corner: int = [0, 3, 10, 13][i % 4]
			var rows: Array = kind.get("rows", [])
			if kind.has("frame"):
				sides[i / 4].cells[corner] = kind.frame
			for y in rows.size():
				for x: int in rows[y].length():
					sides[i / 4].cells[corner + y * Board.WIDTH + x] = rows[y][x]
		var result := Fight.fight(sides[0], sides[1], 9, 5)
		print("characters: ", " ".join((result.sides[0].units + result.sides[1].units).map(func(unit: Dictionary) -> String: return unit.word if unit.word else "(" + unit.piece + ")")))
		app._show(app.duel)
		app.duel.open(result, "测试", "")
		app._play("fight", "battle")
		await _measure("fight %d" % (first / 8 + 1), float(opt.play))
		app.duel.press("skip")
		await _measure("report", 1.0)
	app.game.number = 12
	app.game.wins = 10
	app._after()
	await _measure("end", 2.0)


func _mouse(at: Vector2, press := 0) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move, true)
	if press:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = press > 0
		root.push_input(event, true)
