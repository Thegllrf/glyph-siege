extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://fx/tests/test_fx.gd

const IMPACT_SCENE := preload("res://fx/impact.tscn")
const RAIL_SCENE := preload("res://fx/rail_glow.tscn")
const FxDirector := preload("res://fx/fx_director.gd")
const Stage := preload("res://fx/stage.gd")
const Shatter := preload("res://fx/shatter.gd")
const Shake := preload("res://fx/shake.gd")
const Factory := preload("res://glyph/factory.gd")

var failures := 0
var checks := 0


class Spy extends Stage:
	var plates := []

	func stroke(_at: Vector3, spot: Vector3, size: Vector2, look: String, _life: float, _away := Vector3.FORWARD) -> void:
		plates.append([spot, size, look])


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
	await _test_stage()
	await _test_dye()
	await _test_shatter()
	await _test_dice()
	await _test_shake()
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


class Dummy extends Node3D:
	func take_hit(_amount: int) -> void:
		pass


func _test_stage() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	var foes: Array[Node3D] = []
	for i in 12:
		var foe := Dummy.new()
		arena.add_child(foe)
		foe.position = Vector3(2.0 + i, 0, 0.1 * (i % 3))
		foe.add_to_group(&"mobs")
		foes.append(foe)
	var weapons: Array[Node3D] = []
	for glyph in ["車", "馬", "炮"]:
		var weapon: Node3D = load("res://shot/weapon.tscn").instantiate()
		arena.add_child(weapon)
		weapon.configure(glyph)
		weapon.upgrade()
		weapon.pierce = 3
		weapons.append(weapon)
	for weapon in weapons:
		weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	var stage: Stage = get_first_node_in_group(Stage.GROUP)
	_check(stage != null and stage.get_parent() == arena, "first shot makes the stage beside the weapon")
	await _shoot(weapons, 300) # All pools go round several times.
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	await _shoot(weapons, 300)
	_check(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) == nodes, "300 shots leave no node behind")
	_check(int(Performance.get_monitor(Performance.OBJECT_COUNT)) <= objects + 5, "300 shots leave no objects behind") # The awaits hold a few.
	_check(get_nodes_in_group(Stage.GROUP).size() == 1, "all weapons share one stage")
	_check(stage.get_children().filter(func(child): return child is Light3D).size() == 2, "never more than two lights")
	_check(stage.visible_pools() > 0, "pools are drawn while effects live")

	_check(stage.room(&"test") == 1.0, "a rare effect has its full size")
	for i in 20:
		stage.now += 0.08
		stage.room(&"test")
	_check(stage.room(&"test") < 0.5 and stage.room(&"other") == 1.0, "in rapid fire it shrinks, others do not")
	stage.now += 2.0
	_check(stage.room(&"test") == 1.0, "and grows back after a pause in the fire")
	weapons[2].burst(Vector3(3, 0, 0)) # An explosion without a shot.
	var volley: Node = weapons[1].Volley.new("馬", false, false)
	weapons[1].add_child(volley)
	volley.critical(Vector3.RIGHT)
	volley.counter(Vector3.RIGHT, Color.AQUA)
	volley.fire(Vector3.UP, Vector3.RIGHT)

	paused = true
	var clock: float = stage.now
	await _step_frames(5)
	_check(stage.now == clock, "pause holds the effects")
	paused = false
	await _step_frames(100)
	_check(stage.now > clock and stage.visible_pools() == 0, "a quiet stage draws nothing")
	arena.free()
	await process_frame
	_check(get_nodes_in_group(Stage.GROUP).is_empty(), "the stage goes with the arena")


## Every shot takes the next colour of the weapon and leaves none behind on the stage.
func _test_dye() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	var foe := Dummy.new()
	arena.add_child(foe)
	foe.position = Vector3(3, 0, 0)
	foe.add_to_group(&"mobs")
	for glyph in ["車", "馬", "炮", "象"]:
		var weapon: Node3D = load("res://shot/weapon.tscn").instantiate()
		arena.add_child(weapon)
		weapon.configure(glyph)
		weapon.crit = 1.0
		_check(_dyes(weapon, 2) == [0, 0], glyph + " has its own colours")
		weapon.dyes = [3]
		_check(_dyes(weapon, 2) == [4, 4], glyph + " takes the colour of the element")
		weapon.dyes = range(5)
		var five := _dyes(weapon, 5)
		five.sort()
		_check(five == [1, 2, 3, 4, 5], glyph + " goes through all five")
		var stage: Stage = get_first_node_in_group(Stage.GROUP)
		_check(stage.dye == 0, glyph + " leaves the stage without a colour")
		weapon.dyes = [4]
		_dyes(weapon, 1)
		await _step_frames(100)
		_check(stage.visible_pools() == 0, "The colour does not make the effects of %s longer" % glyph)
		weapon.free()
	arena.free()
	await process_frame


func _dyes(weapon: Node3D, shots: int) -> Array:
	return range(shots).map(func(_i: int) -> int:
		weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
		return weapon.get_child(-1).dye)


func _shoot(weapons: Array[Node3D], count: int) -> void:
	for i in count:
		weapons[i % 3].shoot(Vector3.ZERO, Vector3.RIGHT)
		if i % 10 == 9:
			await process_frame
	await _step_frames(3)


## The same seed has to play the same game, however many effects the picture needs.
func _test_dice() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	var shatter := Shatter.new()
	arena.add_child(shatter)
	var stage: Stage = Stage.of(arena)
	var weapon: Node3D = load("res://shot/weapon.tscn").instantiate()
	arena.add_child(weapon)
	seed(7)
	var next := randi()
	seed(7)
	stage.streak(Stage.WAVE, Vector3.ZERO, Vector3.RIGHT, 1.0, 1.0)
	stage.flare(Stage.STAR, Vector3.ZERO, 1.0, 1.0, Vector3.RIGHT)
	stage.decal(Stage.RING, Vector3.ZERO, 1.0, 1.0)
	stage.spray(Stage.GOLD, Vector3.ZERO, 1.0, 1.0, 9, Vector3.UP)
	stage.stroke(Vector3.ZERO, Vector3.ZERO, Vector2.ONE, "cinnabar", 1.0)
	stage.pulse(Vector3.ZERO, Color.WHITE, 1.0, 1.0, 1.0)
	shatter.burst(Vector3.ZERO, "回", 1.0)
	for glyph: String in ["車", "馬", "炮", "象"]:
		for strong: bool in [false, true]:
			var volley: Node = weapon.Volley.new(glyph, strong, strong)
			weapon.add_child(volley)
			volley.hit(Vector3.RIGHT)
			volley.critical(Vector3.RIGHT)
			volley.counter(Vector3.RIGHT, Color.AQUA)
			volley.detonate(Vector3.RIGHT, 2.0)
			if glyph == "象":
				volley.stamp(Vector3.ZERO, 3.0)
			else:
				volley.fire(Vector3.UP, Vector3.RIGHT)
	_check(randi() == next, "effects leave the dice of the game alone")
	arena.free()
	await process_frame


func _test_shatter() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	var shatter := Shatter.new()
	arena.add_child(shatter)
	_check(get_nodes_in_group(Stage.GROUP).size() == 1, "shatter prepares the stage")
	for glyph: String in Shatter.STROKES:
		var strokes: Array = Shatter.STROKES[glyph]
		_check(strokes.size() % 4 == 0 and strokes.max() <= 1.0 and strokes.min() >= -1.0, "strokes of " + glyph)
	for glyph: String in Factory.HEIGHT:
		if not glyph in Factory.PLAYERS and glyph not in ["奶奶", "熙"]:
			_check(Shatter.STROKES.has(glyph), "own strokes for " + glyph)
	var spy := Spy.new()
	arena.add_child(spy)
	var real: Stage = shatter._stage
	shatter._stage = spy
	shatter.burst(Vector3.ZERO, "木", 1.0)
	shatter._stage = real
	_check(spy.plates.size() == 8, "each long stroke snaps in two")
	_check(spy.plates.all(func(plate: Array) -> bool: return plate[2] == "wood"), "the plates have the lacquer of their enemy")
	for i in range(0, spy.plates.size(), 2):
		var half: Vector3 = spy.plates[i][0]
		_check(absf(angle_difference(half.z, spy.plates[i + 1][0].z)) > 3.1, "the broken ends face each other")
	spy.free()
	await _step_frames(3)
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var glyphs := Shatter.STROKES.keys()
	for i in 60: # Two seconds with 30 deaths each.
		shatter.burst(Vector3(i % 9, 0, 0), glyphs[i % glyphs.size()], 1.0)
		await _step_frames(2)
	shatter.burst(Vector3.ZERO, "無", 3.0)
	_check(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) == nodes, "deaths make no nodes")
	arena.free()
	await process_frame


func _test_shake() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	var shake := Shake.new()
	camera.add_child(shake)
	var place := camera.transform
	var widest := 0.0
	for i in 30:
		shake.kick(1.0)
		await process_frame
		widest = maxf(widest, maxf(absf(camera.h_offset), absf(camera.v_offset)))
	_check(widest > 0.02 and widest <= Shake.LIMIT, "many knocks stay within the limit")
	_check(camera.transform == place, "a knock moves only the lens")
	await _step_frames(60)
	_check(camera.h_offset == 0.0 and camera.v_offset == 0.0 and not shake.is_processing(), "a knock ends at rest")
	shake.kick(1.0)
	await process_frame
	shake.enabled = false
	_check(camera.v_offset == 0.0, "switching off centres the camera")
	shake.kick(1.0)
	await process_frame
	_check(camera.v_offset == 0.0, "no knocks while switched off")
	camera.free()
