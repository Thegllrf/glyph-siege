extends Node

const RUN_SCENE := preload("res://round/run.tscn")

var _failures: Array[String] = []
var _passed: int = 0

var _evolved_count: int = 0
var _ended_events: Array[bool] = []
var _retry_count: int = 0
var _offer_count: int = 0
var _picked_events: Array[String] = []


class SameFrameAttacker extends Node:
	var target: Node
	var armed: bool = false

	func _process(_delta: float) -> void:
		if armed and target:
			armed = false
			target.hurt(1)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _run_all_tests()
	get_tree().paused = false
	if _failures.is_empty():
		print("PASS: B3 round test suite (%d checks passed, 0 failed)" % _passed)
		get_tree().quit(0)
	else:
		for msg in _failures:
			push_error("FAIL: " + msg)
		print("FAIL: B3 round test suite (%d passed, %d failed)" % [_passed, _failures.size()])
		get_tree().quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failures.append(label)
		printerr("  [FAIL] ", label)


func _reset_recorders() -> void:
	_evolved_count = 0
	_ended_events.clear()
	_retry_count = 0
	_offer_count = 0
	_picked_events.clear()


func _spawn_run() -> CanvasLayer:
	_reset_recorders()
	get_tree().paused = false
	var run := RUN_SCENE.instantiate() as CanvasLayer
	add_child(run)
	run.evolved.connect(func() -> void: _evolved_count += 1)
	run.ended.connect(func(won: bool) -> void: _ended_events.append(won))
	run.retry.connect(func() -> void: _retry_count += 1)
	run.offer.connect(func() -> void: _offer_count += 1)
	run.picked.connect(func(kind: String) -> void: _picked_events.append(kind))
	return run


func _run_all_tests() -> void:
	_test_contract_and_reset()
	_test_t06_win_and_loss_and_invuln()
	await _test_t06_same_frame_death_vs_timeout()
	_test_t06_retry_single_emission_while_paused()
	_test_t11_evolution_rules()
	await _test_t18_upgrade_offer_and_shield()
	_test_t18_speed_power_and_reset()


func _cleanup_run(run: Node) -> void:
	if is_instance_valid(run):
		if run.get_parent():
			run.get_parent().remove_child(run)
		run.free()


func _test_contract_and_reset() -> void:
	print("[TEST] Contract API & initial state")
	var run := _spawn_run()
	_check(run is CanvasLayer, "Run root is CanvasLayer")
	_check(run.process_mode == Node.PROCESS_MODE_ALWAYS, "Run process_mode is PROCESS_MODE_ALWAYS")
	for method_name in ["begin", "add_kill", "hurt", "pick", "choose"]:
		_check(run.has_method(method_name), "Has method %s" % method_name)
	for sig_name in ["evolved", "ended", "retry", "offer", "picked"]:
		_check(run.has_signal(sig_name), "Has signal %s" % sig_name)

	run.begin(60)
	_check(run.hp == 5 and run.max_hp == 5, "Initial HP is 5/5")
	_check(run.kills == 0, "Initial kills is 0")
	_check(is_zero_approx(run.elapsed), "Initial elapsed is 0")
	_check(is_equal_approx(run.get_remaining_time(), 60.0), "Initial remaining is 60s")
	_check(not run.shield_active, "Initial shield is false")
	_check(not run.has_evolved, "Initial evolved is false")
	_check(not run.has_ended, "Initial ended is false")
	_check(run.get_glyph_name() == "弓", "Initial glyph is 弓")
	var glyph_lbl := run.get_node("HudRoot/TopMargin/TopRow/StatusCard").find_child("GlyphLabel", true, false) as Label
	var timer_lbl := run.get_node("HudRoot/TopMargin/TopRow/TimerCard").find_child("TimerLabel", true, false) as Label
	var kills_lbl := run.get_node("HudRoot/TopMargin/TopRow/StatusCard").find_child("KillsLabel", true, false) as Label
	_check(glyph_lbl != null and glyph_lbl.text == "弓", "HUD GlyphLabel shows 弓")
	_check(timer_lbl != null and timer_lbl.text == "01:00", "HUD TimerLabel shows 01:00")
	_check(kills_lbl != null and kills_lbl.text == "KILLS  0", "HUD KillsLabel shows KILLS  0")
	_check(not run.get_node("HudRoot/UpgradeOverlay").visible, "Upgrade overlay hidden on begin")
	_check(not run.get_node("HudRoot/EndOverlay").visible, "End overlay hidden on begin")
	_cleanup_run(run)

	# Pre-_ready begin() support
	var early_run := RUN_SCENE.instantiate() as CanvasLayer
	early_run.begin(180)
	add_child(early_run)
	var early_timer := early_run.get_node("HudRoot/TopMargin/TopRow/TimerCard").find_child("TimerLabel", true, false) as Label
	_check(early_run.active and is_equal_approx(early_run.round_duration, 180.0), "begin() before add_child() preserves state")
	_check(early_timer != null and early_timer.text == "03:00", "HUD reflects pre-_ready begin(180) state")
	_cleanup_run(early_run)


func _test_t06_win_and_loss_and_invuln() -> void:
	print("[TEST] T06: 60s win, HP depletion loss, 0.5s invulnerability, paused timer gate")
	# 60s Win
	var run := _spawn_run()
	run.begin(60)
	for _i in 60:
		run._process(1.0)
	_check(_ended_events.size() == 1 and _ended_events[0] == true, "60s survival emits ended(true) once")
	_check(run.has_ended and run.won_round, "State marked won")
	_check(run.get_node("HudRoot/EndOverlay").visible, "End overlay visible on win")
	_check(_offer_count == 0, "60s round never triggers 90s offer")
	# Post-end mutations must be ignored
	run.hurt(5)
	run._process(10.0)
	_check(_ended_events.size() == 1, "No duplicate ended after win")
	_cleanup_run(run)

	# Invulnerability window + pause gating + HP depletion
	run = _spawn_run()
	run.begin(60)
	run.hurt(0)
	run.hurt(-3)
	_check(run.hp == 5 and is_zero_approx(run.invuln_timer), "Non-positive hurt ignored")

	run.hurt(1)
	_check(run.hp == 4, "First hurt(1) drops HP to 4")
	_check(is_equal_approx(run.invuln_timer, 0.5), "Invulnerability set to 0.5s")

	run.hurt(1)
	_check(run.hp == 4, "Immediate second hurt ignored during invuln")

	run._process(0.25)
	_check(is_equal_approx(run.elapsed, 0.25), "Elapsed advanced 0.25s")
	_check(is_equal_approx(run.invuln_timer, 0.25), "Invuln decayed to 0.25s")
	run.hurt(1)
	_check(run.hp == 4, "Hurt at 0.25s still ignored during invuln")

	# Pause tree: timers must NOT advance
	get_tree().paused = true
	run._process(1.5)
	_check(is_equal_approx(run.elapsed, 0.25), "Paused tree freezes elapsed countdown")
	_check(is_equal_approx(run.invuln_timer, 0.25), "Paused tree freezes invulnerability timer")
	get_tree().paused = false

	run._process(0.25)
	_check(is_zero_approx(run.invuln_timer), "Invuln expired at 0.5s unpaused")
	run.hurt(2)
	_check(run.hp == 2, "Hurt(2) after invuln drops HP to 2")

	run._process(0.5)
	run.hurt(5)
	_check(run.hp == 0, "Lethal hurt clamps HP to 0")
	_check(_ended_events.size() == 1 and _ended_events[0] == false, "HP depletion emits ended(false) once")
	_check(run.has_ended and not run.won_round, "State marked defeat")
	_check(run.get_node("HudRoot/EndOverlay").visible, "End overlay visible on defeat")

	run._process(100.0)
	run.hurt(1)
	_check(_ended_events.size() == 1, "No duplicate ended after defeat")
	_cleanup_run(run)


func _test_t06_same_frame_death_vs_timeout() -> void:
	print("[TEST] T06: Same-frame death + timeout resolves as defeat only")
	# Case 1: Direct same-frame hurt + timeout tick
	var run := _spawn_run()
	run.begin(60)
	run.hurt(4)
	run._process(0.5)
	run._process(59.4)
	_check(run.hp == 1 and not run.has_ended, "Prepared at hp=1, elapsed=59.9s")
	run.hurt(1)
	run._process(0.2)
	_check(_ended_events.size() == 1 and _ended_events[0] == false, "Direct same-frame death+timeout emits ended(false) only")
	_cleanup_run(run)

	# Case 2: Real engine frame where Run is BEFORE attacker in tree order
	run = _spawn_run()
	var attacker := SameFrameAttacker.new()
	attacker.target = run
	add_child(attacker)
	run.begin(60)
	run.hurt(4)
	run._process(0.5)
	run._process(59.499)
	_check(run.hp == 1 and not run.has_ended, "Prepared real-frame test at hp=1, elapsed=59.999s")
	attacker.armed = true
	await get_tree().process_frame
	await get_tree().process_frame
	_check(
		_ended_events.size() == 1 and _ended_events[0] == false,
		"Real-frame death+timeout (attacker after Run in tree) emits ended(false) only (got %s, hp=%d, elapsed=%f)" % [str(_ended_events), run.hp, run.elapsed]
	)
	_cleanup_run(attacker)
	_cleanup_run(run)


func _test_t06_retry_single_emission_while_paused() -> void:
	print("[TEST] T06: Retry emits at most once and works while paused")
	var run := _spawn_run()
	run.begin(60)
	_check(not run.request_retry() and _retry_count == 0, "Retry blocked while round active")

	run.hurt(5)
	_check(run.has_ended, "Round ended on lethal hurt")
	get_tree().paused = true

	var retry_btn := run.get_node("HudRoot/EndOverlay").find_child("RetryButton", true, false) as Button
	_check(retry_btn != null, "RetryButton exists in scene")
	retry_btn.pressed.emit()
	retry_btn.pressed.emit()
	_check(not run.request_retry(), "Second request_retry returns false")

	var key_r := InputEventKey.new()
	key_r.keycode = KEY_R
	key_r.pressed = true
	run._unhandled_input(key_r)
	_check(_retry_count == 1, "Button + repeated retry + KEY_R emits retry exactly once while paused")
	get_tree().paused = false
	_cleanup_run(run)

	# Trigger via KEY_R while paused
	run = _spawn_run()
	run.begin(60)
	run._process(60.0)
	get_tree().paused = true
	run._unhandled_input(key_r)
	run._unhandled_input(key_r)
	retry_btn = run.get_node("HudRoot/EndOverlay").find_child("RetryButton", true, false) as Button
	retry_btn.pressed.emit()
	_check(_retry_count == 1, "KEY_R while paused emits retry exactly once")
	get_tree().paused = false
	_cleanup_run(run)


func _test_t11_evolution_rules() -> void:
	print("[TEST] T11: Evolution via 8 kills, 45s timer, same-frame dual trigger")
	# 8 kills first
	var run := _spawn_run()
	run.begin(60)
	for _i in 7:
		run.add_kill()
	_check(_evolved_count == 0 and not run.has_evolved and run.get_glyph_name() == "弓", "7 kills does not evolve")
	run.add_kill()
	_check(_evolved_count == 1 and run.has_evolved and run.get_glyph_name() == "引", "8th kill evolves once to 引")
	var glyph_lbl := run.get_node("HudRoot/TopMargin/TopRow/StatusCard").find_child("GlyphLabel", true, false) as Label
	_check(glyph_lbl != null and glyph_lbl.text == "引", "HUD GlyphLabel updates to 引 on evolution")
	run._process(46.0)
	run.add_kill()
	_check(_evolved_count == 1, "Passing 45s and extra kills does not re-emit evolved")
	_cleanup_run(run)

	# 45s timer first
	run = _spawn_run()
	run.begin(60)
	run._process(44.9)
	_check(_evolved_count == 0 and not run.has_evolved, "44.9s does not evolve")
	run._process(0.15)
	_check(_evolved_count == 1 and run.has_evolved and run.get_glyph_name() == "引", "45s evolves once to 引")
	for _i in 10:
		run.add_kill()
	_check(_evolved_count == 1, "Kills after 45s do not re-emit evolved")
	_cleanup_run(run)

	# Same-frame dual trigger: kill then timer
	run = _spawn_run()
	run.begin(60)
	run._process(44.95)
	for _i in 7:
		run.add_kill()
	run.add_kill()
	run._process(0.1)
	_check(_evolved_count == 1, "Same-frame 8th kill + 45s (kill first) emits evolved once")
	_cleanup_run(run)

	# Same-frame dual trigger: timer then kill
	run = _spawn_run()
	run.begin(60)
	run._process(44.95)
	for _i in 7:
		run.add_kill()
	run._process(0.1)
	run.add_kill()
	_check(_evolved_count == 1, "Same-frame 45s + 8th kill (timer first) emits evolved once")
	_cleanup_run(run)

	# Never emits after round ended
	run = _spawn_run()
	run.begin(60)
	for _i in 7:
		run.add_kill()
	run.hurt(5)
	run.add_kill()
	run._process(50.0)
	_check(_evolved_count == 0, "Evolution never emits after round ended")
	_cleanup_run(run)


func _test_t18_upgrade_offer_and_shield() -> void:
	print("[TEST] T18: 180s round 90s offer, pause freeze, shield pick & single hit negation")
	# Exact 90s duration must NOT trigger offer (duration > 90 only)
	var run := _spawn_run()
	run.begin(90)
	run._process(90.0)
	_check(_offer_count == 0 and _ended_events == [true], "90s round does not trigger 90s offer")
	_cleanup_run(run)

	# 180s round
	run = _spawn_run()
	run.begin(180)
	run._process(89.5)
	_check(_evolved_count == 1, "180s round evolved at 45s")
	_check(_offer_count == 0 and not get_tree().paused, "No offer before 90s")

	run._process(0.6)
	_check(_offer_count == 1, "Offer emitted once at >=90s")
	_check(run.offer_open, "offer_open is true")
	_check(get_tree().paused == true, "Tree paused when 90s offer opens")
	_check(run.get_node("HudRoot/UpgradeOverlay").visible, "UpgradeOverlay visible on offer")

	var frozen_elapsed: float = run.elapsed
	run._process(25.0)
	await get_tree().process_frame
	_check(is_equal_approx(run.elapsed, frozen_elapsed), "Paused time does not advance countdown")

	# Invalid pick rejected
	_check(not run.pick("invalid"), "Invalid upgrade kind rejected")
	_check(get_tree().paused and _picked_events.is_empty(), "Invalid pick keeps offer open")

	# Pick shield
	_check(run.pick("shield"), "pick('shield') returns true")
	_check(not get_tree().paused, "Picking upgrade unpauses tree")
	_check(not run.offer_open, "offer_open is false after pick")
	_check(not run.get_node("HudRoot/UpgradeOverlay").visible, "UpgradeOverlay hidden after pick")
	_check(run.shield_active, "Shield is active after picking 'shield'")
	_check(run.get_node("HudRoot/TopMargin/TopRow/HpCard").find_child("ShieldBadge", true, false).visible, "ShieldBadge visible")
	_check(_picked_events == ["shield"], "picked('shield') emitted once")

	# Duplicate picks ignored
	_check(not run.pick("power"), "Duplicate pick('power') ignored")
	_check(not run.choose("speed"), "Duplicate choose('speed') ignored")
	_check(_picked_events == ["shield"], "picked still contains only ['shield']")

	# Shield negates next hit completely without starting invuln
	run.hurt(1)
	_check(run.hp == 5, "Shield negated first hurt(1) with 0 HP lost")
	_check(not run.shield_active, "Shield consumed after negating hit")
	_check(not run.get_node("HudRoot/TopMargin/TopRow/HpCard").find_child("ShieldBadge", true, false).visible, "ShieldBadge hidden after consumption")

	# Subsequent hurt deals 1 damage
	run.hurt(1)
	_check(run.hp == 4, "Subsequent hurt(1) deals 1 damage")
	_check(is_equal_approx(run.invuln_timer, 0.5), "Subsequent HP damage starts 0.5s invuln")

	# Finish 180s round without second offer
	run._process(90.0)
	_check(_offer_count == 1, "Offer never triggers a second time")
	_check(
		_ended_events == [true],
		"180s round completes with ended(true) (got %s, elapsed=%f, hp=%d, paused=%s)" % [str(_ended_events), run.elapsed, run.hp, str(get_tree().paused)]
	)
	_cleanup_run(run)


func _test_t18_speed_power_and_reset() -> void:
	print("[TEST] T18: Speed & power picks, UI button handler, clean reset via begin()")
	# Speed via choose()
	var run := _spawn_run()
	run.begin(180)
	run._process(90.0)
	_check(_offer_count == 1 and get_tree().paused, "Offer opened for speed test")
	_check(run.choose("speed"), "choose('speed') succeeds")
	_check(not get_tree().paused, "Unpaused after speed pick")
	_check(_picked_events == ["speed"] and not run.shield_active, "picked('speed') emitted without shield")

	# Reset mid-round via begin(180) and test power via UI button
	_reset_recorders()
	run.begin(180)
	_check(run.picked_upgrade.is_empty() and not run.offer_emitted, "begin() resets upgrade state cleanly")
	run._process(90.0)
	_check(_offer_count == 1 and get_tree().paused, "Offer opened for power button test")
	var power_btn := run.get_node("HudRoot/UpgradeOverlay").find_child("PowerButton", true, false) as Button
	_check(power_btn != null, "PowerButton exists")
	power_btn.pressed.emit()
	_check(not get_tree().paused, "Unpaused after power button press")
	_check(_picked_events == ["power"] and not run.shield_active, "picked('power') emitted via UI button")

	# Keyboard shortcut KEY_1 while paused during 90s offer
	_reset_recorders()
	run.begin(180)
	run._process(90.0)
	var key_1 := InputEventKey.new()
	key_1.keycode = KEY_1
	key_1.pressed = true
	run._unhandled_input(key_1)
	_check(not get_tree().paused and _picked_events == ["speed"], "KEY_1 during paused offer selects speed once")

	# Reset while offer is open must unpause cleanly
	_reset_recorders()
	run.begin(180)
	run._process(90.0)
	_check(get_tree().paused, "Paused while offer open")
	run.begin(60)
	_check(not get_tree().paused, "begin() unpauses if previous offer was open")
	_check(not run.offer_open and not run.offer_emitted, "begin() clears offer flags")
	_cleanup_run(run)
