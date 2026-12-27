extends SceneTree
## Plays with random keys and clicks through all three modes and difficulties: pages, pause, restart,
## quit, mech changes, endless rounds and focus loss at every moment. After each tick the page, the
## pause and the panels must agree, no error may be printed and nothing may pile up.
## Games are kept in a folder of its own. Now and then the page is closed, and the game goes on later (last/).
## godot --headless --fixed-fps 60 --path game -s res://checks/chaos.gd -- --seed=1 --minutes=12
## --whole plays the siege without skipping ahead, losing or leaving, for long runs.
## The music only runs with a sound driver, muted here: --display-driver headless --audio-driver CoreAudio

const Options := preload("res://setup/options.gd")
const Strokes := preload("res://strokes/book.gd")
const Last := preload("res://last/last.gd")
const Spelling := preload("res://zaozi/run.gd")

const FIGHT := [KEY_1, KEY_2, KEY_3, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_SPACE, KEY_G, KEY_F, KEY_TAB, KEY_ESCAPE, KEY_P, KEY_ENTER, KEY_4, KEY_4, KEY_M, KEY_N]
const PAGE := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_1, KEY_2, KEY_3, KEY_4, KEY_R, KEY_R, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_ENTER, KEY_ESCAPE, KEY_P, KEY_SPACE, KEY_G, KEY_F, KEY_N]
const PAUSE := [KEY_ESCAPE, KEY_P, KEY_ESCAPE, KEY_P, KEY_O, KEY_O, KEY_ENTER, KEY_1, KEY_TAB, KEY_SPACE, KEY_ESCAPE, KEY_ESCAPE, KEY_P, KEY_P, KEY_R, KEY_H, KEY_N]
const TITLE := [KEY_1, KEY_2, KEY_2, KEY_2, KEY_3, KEY_4, KEY_ENTER, KEY_Q, KEY_E, KEY_E, KEY_O, KEY_O, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_N, KEY_5]
const SETUP := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_ENTER, KEY_BACKSPACE, KEY_M, KEY_1, KEY_2, KEY_R, KEY_H, KEY_P, KEY_TAB, KEY_ESCAPE, KEY_O]
const RESULT := [KEY_ENTER, KEY_ESCAPE, KEY_R, KEY_TAB, KEY_SPACE, KEY_1, KEY_E, KEY_E, KEY_E, KEY_N, KEY_5, KEY_5]
## On the page 永字八法.
const WRITE := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_RIGHT, KEY_DOWN, KEY_ENTER, KEY_ENTER, KEY_SPACE, KEY_ENTER, KEY_BACKSPACE, KEY_B, KEY_R, KEY_E, KEY_1, KEY_2, KEY_O, KEY_P, KEY_M, KEY_ESCAPE, KEY_5]
## Pressed in the moment in which a round ends, a page opens or a game is over.
const EDGE := [KEY_N, KEY_N, KEY_SPACE, KEY_G, KEY_1, KEY_4, KEY_ESCAPE, KEY_ENTER, KEY_TAB, KEY_Z]
const LIMITS := {"nodes": 9999, "mobs": 200, "score": 8, "overlay": 40, "arena": 200}
const MOVES := ["move_left", "move_right", "move_up", "move_down"]

var app: Node
var dice := RandomNumberGenerator.new()
var minutes := 12
var whole := false
var problems := {}
var ends := {}
var modes := {}
var setups := 0
var writes := 0
var gifts := 0
var closed := 0
var resumed := 0
var clicks := {}
var furthest := 0
var most := {} # The highest counts, by name.
var titles := {} # Mech -> nodes on the title page when it was first seen there.
var ear := Ear.new()
var kept: DirAccess # The folder goes with it.


## Collects what the engine reports as an error, from every thread.
class Ear extends Logger:
	var heard := {}
	var _lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING:
			return
		var text := "%s (%s:%d, %s)" % [rationale if rationale else code, file, line, function]
		_lock.lock()
		heard[text] = heard.get(text, 0) + 1
		_lock.unlock()


func _initialize() -> void:
	dice.seed = 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			dice.seed = int(arg.get_slice("=", 1))
		elif arg.begins_with("--minutes="):
			minutes = int(arg.get_slice("=", 1))
		elif arg == "--whole":
			whole = true
	seed(dice.seed)
	OS.add_logger(ear)
	AudioServer.set_bus_mute(0, true)
	Options.load_once()
	Options.best["車"] = [10, 1] # Opens all difficulties. Nothing is written, see options.gd.
	Options.higher["車 困难"] = [10, 1]
	Strokes.load_once()
	Strokes.earned = 400
	for id: String in Strokes.Strokes.ids(): # 永 is whole: a siege begins with the page for the gift.
		Strokes.practise(id)
	kept = DirAccess.create_temp("chaos")
	Last.Slot.folder = kept.get_current_dir()
	_play.call_deferred()


func _play() -> void:
	change_scene_to_file("res://core/main.tscn")
	var last := ""
	var stuck := 0
	var over := false
	var setup_in := "" # The mode in which the settings page is open.
	var before := ""
	var rested := 0
	for tick in minutes * 3600:
		await physics_frame
		app = current_scene
		if app == null or not app.is_node_ready():
			continue
		if not "mode" in app: # 造字 has a scene of its own. A visit with some clicks, then back to the title.
			modes["ZAOZI"] = modes.get("ZAOZI", 0) + 1
			before = ""
			setup_in = ""
			if dice.randf() < 0.1:
				_click()
			elif dice.randf() < 0.002:
				app._leave()
			elif dice.randf() < 0.001:
				_close()
			continue
		var mode: String = app.Mode.keys()[app.mode]
		modes[mode] = modes.get(mode, 0) + 1
		rested = rested + 1 if mode == before else 0
		if app.mode != app.Mode.TITLE and app.mode != app.Mode.LEAVING:
			_check(mode)
			_count()
		elif app.mode == app.Mode.TITLE and rested == 30:
			_weigh()
		var page := _strokes()
		if page:
			writes += 1
			if app.mode not in [app.Mode.TITLE, app.Mode.RESULT]:
				_problem("永字八法 is open in " + mode)
		if Strokes.ink() < 0:
			_problem("ink below 0")
		if setup_in != "" and setup_in != mode:
			_problem("%s became %s below the settings page" % [setup_in, mode])
		setup_in = mode if app.menu.setup.is_visible_in_tree() else ""
		if setup_in != "":
			setups += 1
		if app.mode == app.Mode.RESULT and not over:
			var end: String = "won" if app.run.won else ("core" if app.run.core_lost else "mech")
			ends[end] = ends.get(end, 0) + 1
			if app.run.won and (app.run.hp <= 0 or app.siege and app.siege.keep.hp <= 0):
				_problem("won with a lost mech or core")
		over = app.mode == app.Mode.RESULT
		if before == "TITLE" and mode == "PREP" and app.run.held > 0:
			resumed += 1
		if not whole and dice.randf() < 0.0002:
			_close()
			before = ""
			setup_in = ""
			continue
		if mode != before and before != "" and dice.randf() < 0.7:
			for i in dice.randi_range(1, 3):
				_press(EDGE[dice.randi_range(0, EDGE.size() - 1)])
		before = mode
		_act()
		if tick % 40 == 0:
			for move: String in MOVES:
				Input.action_release(move)
				if dice.randf() < 0.4:
					Input.action_press(move)
		var now := "%s %s" % [mode, app.run.elapsed if app.run else 0.0]
		stuck = stuck + 1 if now == last else 0
		last = now
		if stuck == 60 * 40:
			_problem("40 s without progress in " + mode)
	for move: String in MOVES:
		Input.action_release(move)
	print("ticks ", modes, " settings ", setups, " strokes ", writes, " gifts ", gifts, " ends ", ends, " furthest round ", furthest, " closed ", closed, " gone on ", resumed)
	print("most ", most, " clicks ", clicks)
	OS.remove_logger(ear)
	for text: String in ear.heard:
		problems[text] = ear.heard[text]
	for text: String in problems:
		printerr("FAIL x%d %s" % [problems[text], text])
	print("PASS" if problems.is_empty() else "FAILED")
	quit(0 if problems.is_empty() else 1)


## The browser ends the page at any moment. The next one knows nothing but the files.
func _close() -> void:
	closed += 1
	Last.slot._loaded = false
	Spelling.slot._loaded = false
	paused = false
	change_scene_to_file("res://core/main.tscn")


func _act() -> void:
	var siege: Node = app.siege
	if app.mode != app.Mode.RUNNING and not (whole and app.mode == app.Mode.PAUSED) and dice.randf() < 0.04:
		_click()
	if app.menu.setup.is_visible_in_tree():
		if dice.randf() < 0.1:
			_press(SETUP[dice.randi_range(0, SETUP.size() - 1)])
		return
	if _strokes():
		if dice.randf() < 0.1:
			_press(WRITE[dice.randi_range(0, WRITE.size() - 1)])
		return
	match app.mode:
		app.Mode.TITLE:
			if dice.randf() < 0.1:
				_press(KEY_2 if whole else TITLE[dice.randi_range(0, TITLE.size() - 1)])
		app.Mode.RUNNING:
			if dice.randf() < 0.03:
				_press(FIGHT[dice.randi_range(0, FIGHT.size() - 1)])
			if not whole:
				_meddle(siege)
			elif siege: # Nobody wins ten rounds with random keys.
				app.run.hp = maxi(3, app.run.hp)
				siege.keep.hp = mini(siege.keep.max_hp, maxi(50, siege.keep.hp))
		app.Mode.PAUSED:
			if dice.randf() < 0.1:
				_press(KEY_ESCAPE if whole else PAUSE[dice.randi_range(0, PAUSE.size() - 1)])
		app.Mode.RESULT:
			if dice.randf() < 0.05:
				_press(RESULT[dice.randi_range(0, RESULT.size() - 1)])
		_:
			if siege and dice.randf() < 0.05:
				app.forge.credit(300)
				if "wheel" in app.forge:
					app.forge.wheel.gain(dice.randi_range(0, 4), dice.randi_range(1, 9))
			if dice.randf() < 0.15:
				_press(PAGE[dice.randi_range(0, PAGE.size() - 1)], dice.randf() < 0.25)
	if dice.randf() < 0.001:
		app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)


## Skips ahead, gives levels and ends games, so that every page and every end comes up often.
func _meddle(siege: Node) -> void:
	if dice.randf() < 0.0005:
		app.waves.player_hit.emit(99)
	if not siege:
		return
	if dice.randf() < 0.002:
		siege.edict.charges = mini(3, siege.edict.charges + 1)
	if "wheel" in app.forge:
		if dice.randf() < 0.01:
			app.forge.wheel.gain(dice.randi_range(0, 4), dice.randi_range(1, 4))
		if dice.randf() < 0.001:
			app.forge.wheel.held.fill(0)
			app.forge.wheel.changed.emit()
	if dice.randf() < 0.0015 and siege.step == siege.Step.FIGHT and not app.run.finished:
		_far(dice.randi_range(2, 24))
	if dice.randf() < 0.004:
		var to: float = maxf(app.run.elapsed, app.run.Schedule.ends(app.run.held + 1) - dice.randf_range(0.0, 8.0))
		app.waves._elapsed += to - app.run.elapsed
		app.run.elapsed = to
	if dice.randf() < 0.01 and is_instance_valid(siege.giant):
		siege.giant.take_hit(dice.randi_range(20, 400))
	if dice.randf() < 0.002:
		siege.bag.add("type") # Unlocks the other mechs.
	if dice.randf() < 0.002:
		siege.track.gain(dice.randi_range(10, 200))
	if dice.randf() < 0.0005:
		siege.keep.hurt(999)


## Ends the round before this one, so that it begins with its break.
func _far(number: int) -> void:
	if is_instance_valid(app.siege._guest): # Built for the round that is left out, the next one may need another.
		app.siege._guest.free()
	app.run.endless = number > app.run.Schedule.count()
	app.run.held = number - 2
	app.run.elapsed = app.run.Schedule.ends(number - 1) - 0.05
	app.waves._elapsed = app.run.elapsed - app.run.skipped


func _check(mode: String) -> void:
	var fights: bool = app.mode == app.Mode.RUNNING
	_same(mode, "tree paused", paused, not fights)
	_same(mode, "pause menu", app.menu.visible, app.mode == app.Mode.PAUSED)
	_same(mode, "radar", app.radar.visible, fights)
	if app.run.hp > app.run.max_hp:
		_problem("health above the maximum")
	if app.forge:
		_same(mode, "belt", app.forge.belt.visible, fights)
		_same(mode, "workshop", app.forge.panel.visible, app.mode == app.Mode.WORKSHOP and not app.siege)
		if app.forge.wallet < 0:
			_problem("money below 0")
		if fights and (app.forge.belt._wallet != app.forge.wallet or app.run.balance != app.forge.wallet):
			_problem("the HUD shows %d of money, not %d" % [app.forge.belt._wallet, app.forge.wallet])
		if fights and app.forge.belt.get("_held" if "wheel" in app.forge else "_stock") != Array(app.forge.stock):
			_problem("the HUD shows other tokens")
	var siege: Node = app.siege
	if not siege:
		return
	mode += " " + siege.Step.keys()[siege.step]
	var pause: bool = app.mode == app.Mode.PREP
	_same(mode, "level page", siege.prep.visible, pause and siege.step in [siege.Step.LEVEL, siege.Step.GIFT])
	gifts += int(siege.step == siege.Step.GIFT)
	_same(mode, "shop", siege.bazaar.visible, app.mode == app.Mode.WORKSHOP or pause and siege.step == siege.Step.SHOP)
	if fights and siege.step != siege.Step.FIGHT:
		_problem(mode + ": the fight goes on")
	if siege.keep.hp > siege.keep.max_hp:
		_problem("core above the maximum")
	# An early victory leaves out the rest of its round, which only the run counts.
	if absf(app.waves._elapsed + app.run.skipped - app.run.elapsed) > 0.2:
		_problem("the clocks of the waves and of the run differ")
	for mech: RefCounted in app.rack._mechs.values(): # Two are visible only during a change.
		if mech.unit.visible != (mech.unit == app.rack.chassis or mech.moving):
			_problem("%s is visible or missing" % mech.unit.name)
	# The forge looks for skills that have ended only ten times a second.
	for i in 5:
		if app.forge._until[i] > 0.0 and not app.forge._live(i):
			return
	# However often the mech changes, its values follow from items, levels and skills alone.
	var damage: float = app.weapon.damage
	var interval: float = app.pilot.fire_interval
	app.forge.apply()
	if not is_equal_approx(damage, app.weapon.damage) or not is_equal_approx(interval, app.pilot.fire_interval):
		_problem("%s: damage or fire rate drifted" % mode)


## The page 永字八法 if it is open, on the title or in the report.
func _strokes() -> Control:
	if app.menu.strokes.page.is_visible_in_tree():
		return app.menu.strokes.page
	for slip: Node in app.overlay.find_children("Slip", "", true, false):
		if slip.page.is_visible_in_tree():
			return slip.page
	return null


## What a game holds at once. The limits are about twice of what a full round 10 needs.
func _count() -> void:
	var now := {
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"mobs": get_node_count_in_group("mobs"),
		"score": app.sfx.score.get_child_count(),
		"overlay": app.overlay.get_child_count(),
		"arena": app.arena.get_child_count(),
	}
	for what: String in now:
		most[what] = maxi(most.get(what, 0), now[what])
		if now[what] > LIMITS[what]:
			_problem("too many " + what)
	furthest = maxi(furthest, app.run.held + 1)
	var reports := get_nodes_in_group("report").filter(func(node: Node) -> bool: return not node.is_queued_for_deletion())
	if reports.size() > int(app.mode == app.Mode.RESULT):
		_problem("a report stays")
	if not app.pilot.position.is_finite():
		_problem("the mech has left the world")
	for mob: Node in get_nodes_in_group("mobs"):
		if mob is Node3D and not mob.position.is_finite():
			_problem("an enemy has left the world")


## The title page must weigh the same after every game.
func _weigh() -> void:
	var glyph: String = app.selected
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if not titles.has(glyph):
		titles[glyph] = nodes
	most["title"] = maxi(most.get("title", 0), nodes)
	if absi(nodes - titles[glyph]) > 12:
		_problem("the title page of %s has %d nodes, before %d" % [glyph, nodes, titles[glyph]])
	if int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) > 60:
		_problem("%d nodes without a parent" % Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))


## Clicks on one of the buttons that can be seen, except the one that quits.
func _click() -> void:
	var seen := app.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
		return button.is_visible_in_tree() and not button.disabled and not button.name in ["exit", "retry", "menu"])
	if seen.is_empty():
		return
	var button: Button = seen[dice.randi_range(0, seen.size() - 1)]
	var kind := String(button.name).rstrip("0123456789")
	button.pressed.connect(func() -> void: clicks[kind] = clicks.get(kind, 0) + 1, CONNECT_ONE_SHOT)
	var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)


func _same(mode: String, what: String, is_shown: bool, wanted: bool) -> void:
	if is_shown != wanted:
		_problem("%s: %s is %s" % [mode, what, is_shown])


func _problem(text: String) -> void:
	problems[text] = problems.get(text, 0) + 1


func _press(code: Key, shift := false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		event.shift_pressed = shift
		Input.parse_input_event(event)
