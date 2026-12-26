extends SceneTree
## Plays with random keys through all three modes: pages, pause, restart, quit, mech changes and
## focus loss at every moment. After each tick the page, the pause and the panels must agree.
## godot --headless --fixed-fps 60 --path game -s res://checks/chaos.gd -- --seed=1 --minutes=12
## --whole plays the siege without skipping ahead, losing or leaving, for long runs.

const FIGHT := [KEY_1, KEY_2, KEY_3, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_SPACE, KEY_G, KEY_F, KEY_TAB, KEY_ESCAPE, KEY_P, KEY_ENTER, KEY_4, KEY_M]
const PAGE := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_1, KEY_2, KEY_3, KEY_4, KEY_R, KEY_R, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_ENTER, KEY_ESCAPE, KEY_P, KEY_SPACE, KEY_G, KEY_F]
const PAUSE := [KEY_ESCAPE, KEY_P, KEY_ESCAPE, KEY_P, KEY_O, KEY_O, KEY_ENTER, KEY_1, KEY_TAB, KEY_SPACE, KEY_R, KEY_H]
const TITLE := [KEY_1, KEY_2, KEY_2, KEY_2, KEY_3, KEY_ENTER, KEY_Q, KEY_E, KEY_O, KEY_O]
const SETUP := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_ENTER, KEY_BACKSPACE, KEY_M, KEY_1, KEY_2, KEY_R, KEY_H, KEY_P, KEY_TAB, KEY_ESCAPE, KEY_O]
const MOVES := ["move_left", "move_right", "move_up", "move_down"]

var app: Node
var dice := RandomNumberGenerator.new()
var minutes := 12
var whole := false
var problems := {}
var ends := {}
var modes := {}
var setups := 0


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
	_play.call_deferred()


func _play() -> void:
	change_scene_to_file("res://core/main.tscn")
	var last := ""
	var stuck := 0
	var over := false
	var setup_in := "" # The mode in which the settings page is open.
	for tick in minutes * 3600:
		await physics_frame
		app = current_scene
		if app == null or not app.is_node_ready():
			continue
		if DisplayServer.get_name() != "headless": # Without a window nothing is heard, but the sounds still run.
			app.sfx.muted = true
		var mode: String = app.Mode.keys()[app.mode]
		modes[mode] = modes.get(mode, 0) + 1
		if app.mode != app.Mode.TITLE and app.mode != app.Mode.LEAVING:
			_check(mode)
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
	print("ticks ", modes, " settings ", setups, " ends ", ends)
	for text: String in problems:
		printerr("FAIL x%d %s" % [problems[text], text])
	print("PASS" if problems.is_empty() else "FAILED")
	quit(0 if problems.is_empty() else 1)


func _act() -> void:
	var siege: Node = app.siege
	if app.menu.setup.is_visible_in_tree():
		if dice.randf() < 0.1:
			_press(SETUP[dice.randi_range(0, SETUP.size() - 1)])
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
				_press([KEY_ENTER, KEY_ESCAPE, KEY_R, KEY_TAB, KEY_SPACE, KEY_1][dice.randi_range(0, 5)])
		_:
			if siege and dice.randf() < 0.05:
				app.forge.wallet += 300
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
	if dice.randf() < 0.004:
		var to: float = maxf(app.run.elapsed, app.run.Schedule.ends(app.run.held + 1) - dice.randf_range(0.0, 8.0))
		app.waves._elapsed += to - app.run.elapsed
		app.run.elapsed = to
	if dice.randf() < 0.01 and is_instance_valid(siege.giant):
		siege.giant.take_hit(dice.randi_range(20, 400))
	if dice.randf() < 0.002:
		siege.track.gain(dice.randi_range(10, 200))
	if dice.randf() < 0.0005:
		siege.keep.hurt(999)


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
	var siege: Node = app.siege
	if not siege:
		return
	mode += " " + siege.Step.keys()[siege.step]
	var pause: bool = app.mode == app.Mode.PREP
	_same(mode, "level page", siege.prep.visible, pause and siege.step == siege.Step.LEVEL)
	_same(mode, "shop", siege.bazaar.visible, app.mode == app.Mode.WORKSHOP or pause and siege.step == siege.Step.SHOP)
	if fights and siege.step != siege.Step.FIGHT:
		_problem(mode + ": the fight goes on")
	if siege.keep.hp > siege.keep.max_hp:
		_problem("core above the maximum")
	if absf(app.waves._elapsed - app.run.elapsed) > 0.2:
		_problem("the clocks of the waves and of the run differ")
	var shown := 0
	for mech: RefCounted in app.rack._mechs.values():
		shown += int(mech.unit.visible)
	if shown != 1:
		_problem("%d mechs visible" % shown)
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
