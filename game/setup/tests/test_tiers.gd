extends SceneTree
## Difficulties and the endless mode through the real game: the choice on the title, the victory,
## 继续无尽 and the rounds after it.
## godot --headless --fixed-fps 60 --path game -s res://setup/tests/test_tiers.gd
const Options := preload("res://setup/options.gd")
const Tiers := preload("res://round/tiers.gd")

var checks := 0
var failures := 0
var app: Node


func _initialize() -> void:
	_test.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAILED ", label)


func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## Ends the running round by its clock and leaves the shop.
func pass_round() -> void:
	app.run.elapsed = app.run.Schedule.ends(app.run.held + 1) - 0.01
	await wait(3)
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(0)
	check(app.siege.step == app.siege.Step.SHOP and paused, "The shop after round %d" % app.run.held)
	app._close_shop()
	check(app.siege.step == app.siege.Step.FIGHT and not paused, "Round %d begins" % (app.run.held + 1))


## The great enemy has to fall first.
func pass_round_with(lord: Node3D) -> void:
	lord.take_hit(999999)
	await wait(int(app.siege.FALL_SECONDS * 60) + 5)
	await pass_round()


func _test() -> void:
	seed(4)
	app = preload("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	check(Options.tier == 0 and app.menu.tiers.is_visible_in_tree(), "The first difficulty is chosen")
	key(KEY_DOWN)
	check(Options.tier == 0 and app.menu.tiers._asked == 1, "The second is closed")
	Options.best["馬"] = [10, 1]
	key(KEY_DOWN)
	key(KEY_DOWN)
	check(Options.tier == 1 and app.menu.tiers._asked == 2, "It opens with a win, the third does not")
	app.start(app.SIEGE)
	var run: Node = app.run
	var hud: Node = run.get_node("HUD")
	var siege: Node = app.siege
	check(siege.tier == 1 and app.waves.tier == 1 and app.forge.drop_every == Tiers.LEVELS[1].drop, "The rules follow the choice")
	check(hud.stage() == "困难  1 / 10", "and the display")
	run.base_hp = 500
	run.max_hp = 500
	run.hp = 500
	siege.keep.grow(100000)
	siege.keep.repair(100000)

	# The general falls a moment before the clock ends the tenth round.
	run.held = 8
	await pass_round()
	run.elapsed = run.Schedule.ends(10) - 1.0
	siege._guest_at = run.elapsed
	await wait(2)
	check(siege.giant != null and siege.giant.max_hp == roundi(siege.BOSS_HEALTH * Tiers.LEVELS[1].giant), "The general is tougher")
	siege.giant.take_hit(99999)
	await wait(int(siege.FALL_SECONDS * 60) + 10)
	check(run.finished and run.won and paused and hud._endless.visible, "The victory offers the endless rounds")
	check(Options.higher[app.selected + " 困难"] == [10, 1] and Options.is_open(2), "and counts")
	check(get_nodes_in_group("report").size() == 1, "with one line about the record")
	key(KEY_E)
	await process_frame
	check(run.endless and not run.finished and get_nodes_in_group("report").is_empty(), "It goes on")
	check(siege.step != siege.Step.FIGHT and app.mode == app.Mode.PREP, "with the shop")
	while siege.step == siege.Step.LEVEL:
		siege._learn(0)
	app._close_shop()
	check(app.waves._round == 11 and hud.stage() == "无尽  第 11 回合" and run.notice.contains("第 11 回合"), "Round 11")
	await wait(260)
	check(not run.finished and siege.barrage.is_physics_processing(), "The old victory does not come a second time")
	check(get_nodes_in_group("mobs").size() > 0, "Enemies come")

	while run.held < 14:
		await pass_round()
	siege._guest_at = run.elapsed
	await wait(2)
	check(siege.giant is Node3D and siege.giant.max_hp > siege.GIANT_HEALTH * 3, "A giant in round 15")
	await pass_round_with(siege.giant)
	while run.held < 19:
		await pass_round()
	siege._guest_at = run.elapsed
	await wait(2)
	check(siege.giant.has_signal("summon") and siege.giant.max_hp > siege.BOSS_HEALTH * 5, "The general in round 20")
	siege.giant.take_hit(999999)
	await wait(240)
	check(not run.finished and not run.settled, "His second fall ends nothing")
	run.lives = 0
	run.shields = 0
	run.invulnerable = 0.0
	run.hurt(100000)
	check(run.finished and not run.won and not hud._endless.visible, "Only a defeat does")
	check(Options.record(app.selected) == "无尽 20 回合" and Options.higher[app.selected + " 困难"] == [20, 1], "The furthest round is kept")
	run.request_exit(true)
	await wait(6)
	app = current_scene
	check(app.siege.tier == 1 and app.run.held == 0 and not app.run.endless and app.waves._round == 1, "Again from the first round on the same difficulty")
	print("Tier checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)
