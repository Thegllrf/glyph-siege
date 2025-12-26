# godot --headless --path game -s res://round/tests/test_run.gd
extends SceneTree

const RunScene := preload("res://round/run.tscn")
var run
var failures := 0
var checks := 0
var events := []


func _initialize() -> void:
	_test.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAILED ", label)


func reset(seconds: int = 60) -> void:
	paused = false
	events.clear()
	run.begin(seconds)


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	run._input(event)


func _test() -> void:
	run = RunScene.instantiate()
	root.add_child(run)
	# Use a controlled timestep and exercise the deferred time-limit resolution.
	run.set_physics_process(false)
	run.evolved.connect(func(): events.append("evolve"))
	run.ended.connect(func(victory): events.append("won" if victory else "lost"))
	run.retry.connect(func(): events.append("retry"))
	run.round_over.connect(func(number): events.append("round %d" % number))
	run.menu_requested.connect(func(): events.append("menu"))
	check(not run.visible, "inactive before begin")
	reset()
	check(run.hp == 5 and run.visible and run.elapsed == 0, "initial state")
	run.hurt(0)
	run.hurt(-1)
	run.hurt(1)
	run.hurt(5)
	check(run.hp == 4 and not run.finished, "ignore invalid values / immediate double hit")
	run._physics_process(0.49)
	run.hurt(4)
	check(run.hp == 4, "damage cooldown")
	run._physics_process(0.01)
	run.hurt(10)
	check(run.hp == 0 and events == ["lost"], "damage accepted at exactly 500ms")
	run.add_kill()
	run.hurt(1)
	run._physics_process(180)
	check(events.size() == 1 and run.kills == 0, "finished state locked")
	paused = true
	key(KEY_ENTER)
	key(KEY_ENTER)
	run.request_exit(false)
	check(events == ["lost", "retry"], "restart once during pause")
	reset()
	for i in 7:
		run.add_kill()
	check(not run.upgraded, "no early evolution")
	run.add_kill()
	run._physics_process(45.0)
	run.add_kill()
	check(events == ["evolve"] and run.upgraded and run.kills == 9, "kill evolution once")
	run._physics_process(15.0)
	await process_frame
	check(events == ["evolve", "won"] and run.won, "short run won")
	check(run.current_glyph == "車" and run.chassis == "車", "retain chariot on upgrade")
	run.get_node("HUD/返回主菜单").pressed.emit()
	check(events.back() == "menu", "menu request")
	reset()
	run._physics_process(44.9)
	check(events.is_empty(), "timer evolution not early")
	run._physics_process(0.1)
	run.add_kill()
	check(events == ["evolve"] and run.kills == 1, "fallback evolution at 45s")
	run._physics_process(15)
	run.hurt(5)
	await process_frame
	check(events == ["evolve", "lost"] and not run.won, "fatal damage wins a tied tick")
	reset()
	run._physics_process(60)
	reset()
	await process_frame
	check(events.is_empty() and run.elapsed == 0 and not run.finished, "ignore stale timeout after restart")
	reset(run.SIEGE)
	run._physics_process(20)
	paused = true
	run._physics_process(60)
	run.hurt(1)
	run.add_kill()
	check(run.elapsed == 20 and run.hp == run.SIEGE_HP and run.kills == 0, "manual pause freezes run")
	paused = false
	run._physics_process(100)
	check(run.elapsed == 30 and run.held == 1 and events == ["round 1"], "the first round ends exactly at 30 s")
	run._physics_process(16)
	check(run.elapsed == 46 and events == ["round 1", "evolve"], "next round runs on")
	run._physics_process(100)
	check(run.elapsed == 65 and run.held == 2 and events.back() == "round 2", "second round")
	for i in 8:
		run._physics_process(100)
	await process_frame
	check(run.elapsed == run.SIEGE and run.held == 10 and run.won and events.size() == 11 and events.back() == "won", "won after ten rounds")
	run.lose_core()
	check(run.won and not run.core_lost and events.size() == 11, "late loss of the core ignored")
	reset(run.SIEGE)
	for i in 10:
		run._physics_process(100)
	run.lose_core()
	await process_frame
	check(events.back() == "lost" and run.core_lost and run.hp == run.SIEGE_HP and run.held == 9, "loss of the core wins a tied tick")
	reset(run.SIEGE)
	run.win_siege()
	check(run.won and run.held == 10 and events == ["won"], "the fall of the last boss ends the siege")
	reset()
	run.win_siege()
	check(not run.finished, "but not a quick game")
	reset(run.SIEGE)
	run.lives = 1
	run.max_hp = 7
	run.hurt(9)
	run.hurt(9)
	check(run.hp == 7 and run.lives == 0 and events.is_empty(), "spare mech with a short protection")
	run._physics_process(2)
	run.hurt(9)
	check(events == ["lost"] and not run.core_lost, "no second spare")
	for i in 5:
		reset()
		check(run.hp == 5 and run.kills == 0 and run.shields == 0 and run.max_hp == 5 and run.dodge == 0 and not run.upgraded and run.held == 0 and run.lives == 0, "clean restart")
		run.hurt(5)
		run.request_exit(true)
		check(events == ["lost", "retry"], "restart guard cleared")
	reset(run.SIEGE)
	run.shields = 2
	run.hurt(1)
	check(run.shields == 1 and run.hp == run.SIEGE_HP and run.blocked_hit, "consume first layer only")
	run._physics_process(.6)
	run.hurt(1)
	check(run.shields == 1, "longer protection in the siege")
	run._physics_process(.4)
	run.hurt(1)
	check(run.shields == 0 and run.hp == run.SIEGE_HP, "consume second layer")
	run.dodge = 1.0
	run._physics_process(1.)
	run.hurt(1)
	check(run.hp == run.SIEGE_HP and run.blocked_hit, "dodged")
	for chassis in ["馬", "炮"]:
		run.chassis = chassis
		reset()
		check(run.current_glyph == chassis and not run.upgraded, "initial " + chassis)
		for i in 8:
			run.add_kill()
		check(run.current_glyph == chassis and events == ["evolve"], "weapon upgrade " + chassis)
		run.hurt(5)
		check(run.current_glyph == chassis and run.finished, "defeat report " + chassis)
		reset()
		run._physics_process(45)
		run._physics_process(15)
		await process_frame
		check(run.current_glyph == chassis and events == ["evolve", "won"], "victory report " + chassis)
	reset()
	run.finish_drill(true)
	check(not run.finished, "drill completion ignored outside drill")
	var pilot := Node3D.new()
	root.add_child(pilot)
	for distance in [0.0, 10.0]:
		reset()
		check(run.coins == 0 and run.notice.is_empty(), "no rewards carry over")
		run.hurt(2)
		run.announce("医药费掉落")
		var slip := preload("res://loot/receipt.gd").new()
		root.add_child(slip)
		slip.global_position = Vector3.RIGHT * distance
		slip.setup(pilot)
		slip.set_physics_process(false)
		slip.collected.connect(func(): events.append("receipt"))
		slip.collected.connect(run.collect_fee)
		paused = true
		slip._physics_process(4.0)
		run.collect_fee()
		paused = false
		slip._physics_process(1.1)
		check(events.is_empty() and run.coins == 0 and run.notice == "医药费掉落", "visible before attraction")
		for tick in 240:
			slip._physics_process(1.0 / 60.0)
		run.collect_fee()
		check(events == ["receipt"] and slip.is_queued_for_deletion(), "magnet picks up once")
		check(run.coins == 88 and run.hp == 3 and run.notice == "医药费 +88", "single reward without healing")
		run._physics_process(2.3)
		check(run.notice.is_empty(), "toast expires")
	pilot.queue_free()
	reset(30)
	run._physics_process(30)
	await process_frame
	run.finish_drill(true)
	run.collect_fee()
	check(events == ["lost"] and run.coins == 0, "drill timeout and late reward ignored")
	reset(30)
	run.finish_drill(true)
	run.finish_drill(false)
	check(events == ["won"], "drill completion once")
	reset(30)
	run.hurt(5)
	run.finish_drill(true)
	check(events == ["lost"], "drill death final")
	reset(run.SIEGE)
	run.held = 9
	run.elapsed = 440.0
	run.go_on()
	check(not run.endless, "nothing to continue during the fight")
	run.settled = true
	run.win_siege()
	key(KEY_E)
	check(events == ["won", "round 10"] and run.endless and not run.finished, "goes on after the victory")
	check(run.elapsed == 480 and run.skipped == 40, "from the end of the tenth round")
	run.win_siege()
	check(not run.finished, "a late call for the victory changes nothing")
	run._physics_process(59.9)
	check(run.held == 10 and not run.finished, "round 11 has 60 seconds")
	run._physics_process(0.2)
	check(run.held == 11 and events[-1] == "round 11", "and ends")
	run.hurt(99)
	check(events[-1] == "lost" and not run.won, "a mech can fall again")
	run.go_on()
	check(run.finished, "which is the end")
	reset(run.SIEGE)
	check(not run.endless and run.skipped == 0, "a new game starts from the front")
	run.lose_core()
	run.go_on()
	check(run.finished, "nothing after a defeat")
	reset()
	run._physics_process(60)
	await process_frame
	run.go_on()
	check(run.finished and run.won, "nothing after the quick game")
	var hud = run.get_node("HUD")
	var font: Font = hud.get_theme_default_font()
	for weapon in hud.WEAPONS.values():
		for text in weapon.detail:
			check(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x <= 331, "weapon description fits")
		check(font.get_string_size(weapon.notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x <= 450, "upgrade notification fits")
	print("Round checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)
