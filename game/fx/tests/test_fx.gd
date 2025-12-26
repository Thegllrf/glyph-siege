extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://fx/tests/test_fx.gd

const IMPACT_SCENE := preload("res://fx/impact.tscn")
const RAIL_SCENE := preload("res://fx/rail_glow.tscn")
const FxDirector := preload("res://fx/fx_director.gd")

var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_test")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _step_frames(count: int) -> void:
	for i in count:
		await process_frame


func _test() -> void:
	await _test_impact()
	await _test_rail_glow()
	await _test_fx_director()
	print("FX ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


func _test_impact() -> void:
	var host := Node3D.new()
	root.add_child(host)

	# Auto-play default "hit" when instantiated and added directly.
	var auto_fx := IMPACT_SCENE.instantiate() as Node3D
	host.add_child(auto_fx)
	_check(auto_fx.get_style() == "hit" and auto_fx.is_playing(), "impact auto-plays default hit")
	_check(auto_fx.get_child_count() > 0, "impact builds visual children on auto-play")

	# Shared static mesh/material check across two instances.
	var second_fx := IMPACT_SCENE.instantiate() as Node3D
	host.add_child(second_fx)
	var first_mi := auto_fx.get_child(0) as MeshInstance3D
	var second_mi := second_fx.get_child(0) as MeshInstance3D
	_check(first_mi.mesh == second_mi.mesh and first_mi.material_override == second_mi.material_override,
		"impact shares static meshes and materials")

	await _step_frames(18)
	_check(host.get_child_count() == 0, "auto-play impacts self-free with 0 leaked children")

	# Exercise all 6 styles plus unknown fallback and pre/post-add play().
	var styles := ["hit", "pierce", "laser", "blast", "evolve", "block"]
	for i in styles.size():
		var style: String = styles[i]
		var fx := IMPACT_SCENE.instantiate() as Node3D
		var pos := Vector3(float(i), 0.8, 0.0)
		var dir := Vector3(1.0, 0.0, 0.25)
		if i % 2 == 0:
			fx.play(pos, style, dir)
			host.add_child(fx)
		else:
			host.add_child(fx)
			fx.play(pos, style, dir)
		_check(fx.get_style() == style and fx.is_playing(), "impact plays style " + style)
		_check(fx.global_position.is_equal_approx(pos), "impact positioned for " + style)
		_check(fx.get_child_count() > 0, "impact spawns visuals for " + style)

	var fallback := IMPACT_SCENE.instantiate() as Node3D
	fallback.play(Vector3.ZERO, "unknown_style", Vector3.ZERO)
	host.add_child(fallback)
	_check(fallback.get_style() == "hit", "unknown style falls back to hit")

	# Max style duration is 0.34s (~21 frames at 60 fps); allow comfortable settle.
	await _step_frames(30)
	_check(host.get_child_count() == 0, "all impact styles self-free with 0 leaked children")

	host.queue_free()
	await _step_frames(2)


func _test_rail_glow() -> void:
	var chassis_host := Node3D.new()
	root.add_child(chassis_host)

	var rail := RAIL_SCENE.instantiate() as Node3D
	chassis_host.add_child(rail)
	_check(rail.is_enabled() and rail.visible, "rail starts enabled and visible")
	_check(rail.get_charge() == 0 and rail.get_chassis() == "弓", "rail default state")

	# Charge levels 0..3 and clamping.
	for lvl in [0, 1, 2, 3]:
		rail.set_charge(lvl)
		_check(rail.get_charge() == lvl, "rail charge level " + str(lvl))
	_check(rail.is_processing(), "rail pulses when charge is 3")
	rail.set_charge(99)
	_check(rail.get_charge() == 3, "rail charge clamps upper bound")
	rail.set_charge(-5)
	_check(rail.get_charge() == 0, "rail charge clamps lower bound")
	_check(not rail.is_processing(), "rail stops processing when idle at charge 0")

	# Chassis tint switching.
	for glyph in ["弓", "引", "光", "火"]:
		rail.set_chassis(glyph)
		_check(rail.get_chassis() == glyph, "rail switches chassis to " + glyph)
	rail.set_chassis("口")
	_check(rail.get_chassis() == "弓", "rail unknown chassis falls back to 弓")

	# Overload pulse and decay.
	rail.set_chassis("引")
	rail.pulse_overload()
	_check(rail.is_pulsing() and rail.is_processing(), "rail overload pulse starts")
	await _step_frames(20)
	_check(not rail.is_pulsing(), "rail overload pulse finishes cleanly")

	# Evolve burst and decay.
	rail.trigger_evolve()
	_check(rail.is_pulsing() and rail.is_processing(), "rail evolve pulse starts")
	await _step_frames(32)
	_check(not rail.is_pulsing(), "rail evolve pulse finishes cleanly")

	# Clean disable: hidden, zero processing, ignores pulses, does not disturb parent.
	rail.set_charge(3)
	rail.pulse_overload()
	rail.set_enabled(false)
	_check(not rail.is_enabled() and not rail.visible, "rail hides on disable")
	_check(not rail.is_processing() and not rail.is_pulsing(), "rail halts updates on disable")
	rail.pulse_overload()
	rail.trigger_evolve()
	_check(not rail.visible and not rail.is_processing() and not rail.is_pulsing(),
		"disabled rail ignores overload and evolve calls")
	_check(chassis_host.get_child_count() == 1, "disabled rail preserves parent integrity")

	# Clean re-enable.
	rail.set_enabled(true)
	_check(rail.is_enabled() and rail.visible and rail.is_processing(),
		"re-enabled rail restores visibility and charge-3 pulse")

	# Disabled before entering tree performs zero rig allocations.
	var cold_rail := RAIL_SCENE.instantiate() as Node3D
	cold_rail.set_enabled(false)
	cold_rail.set_chassis("火")
	cold_rail.set_charge(2)
	chassis_host.add_child(cold_rail)
	_check(not cold_rail.visible and not cold_rail.is_processing() and cold_rail.get_child_count() == 0,
		"disabled rail before add_child allocates zero child nodes")
	cold_rail.set_enabled(true)
	_check(cold_rail.visible and cold_rail.get_child_count() > 0 and cold_rail.get_chassis() == "火" and cold_rail.get_charge() == 2,
		"cold-disabled rail builds rig with preserved state when enabled")

	chassis_host.queue_free()
	await _step_frames(2)


func _test_fx_director() -> void:
	var arena := Node3D.new()
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(arena)

	var pilot := Node3D.new()
	arena.add_child(pilot)

	var fx := FxDirector.new()
	arena.add_child(fx)
	_check(fx.enabled and fx.max_active == 32, "director defaults enabled with cap 32")

	var rail := fx.attach_rail(pilot, "光")
	_check(rail != null and rail.get_parent() == pilot and rail.get_chassis() == "光",
		"director attaches rail to parent with chassis")

	# Cap enforcement (default 32).
	for i in 40:
		var spawned := fx.spawn_impact(Vector3(float(i) * 0.2, 0.8, 0.0), "hit", Vector3.FORWARD)
		_check(spawned != null, "director spawns impact when enabled")
	_check(fx.active_count() == 32 and fx.get_child_count() == 32, "director enforces default max_active 32")

	# Global disable via set_enabled(false) clears active impacts and disables rail.
	fx.set_enabled(false)
	_check(fx.active_count() == 0 and fx.get_child_count() == 0, "disable clears active impacts immediately")
	_check(not rail.is_enabled() and not rail.visible, "disable turns off attached rail")
	_check(fx.spawn_impact(Vector3.ZERO, "blast") == null, "disabled director suppresses spawning")

	# Re-enable via property setter restores rail and spawning.
	fx.enabled = true
	_check(rail.is_enabled() and rail.visible, "re-enabling via property restores rail")
	fx.max_active = 4
	for i in 7:
		fx.spawn_impact(Vector3(0.0, 0.8, float(i)), "pierce", Vector3.RIGHT)
	_check(fx.active_count() == 4 and fx.get_child_count() == 4, "director enforces custom max_active 4")

	# Pause/unpause survival under pausable arena.
	paused = true
	await _step_frames(20)
	_check(fx.active_count() == 4, "pausable FX hold cleanly while tree is paused")
	paused = false
	await _step_frames(20)
	_check(fx.active_count() == 0 and fx.get_child_count() == 0, "FX resume after unpause and self-free")

	# Reload / teardown cleanup.
	fx.spawn_impact(Vector3.ZERO, "evolve")
	fx.spawn_impact(Vector3.ONE, "block")
	_check(fx.active_count() == 2, "impacts active before reload cleanup")
	arena.queue_free()
	await _step_frames(3)
	_check(not is_instance_valid(fx) and not is_instance_valid(rail),
		"director and rail teardown cleanly on scene reload")
