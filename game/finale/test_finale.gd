extends SceneTree
## The arrivals and endings are only pictures: they change nothing in the game, hold up no button and
## leave nothing behind when the endless rounds follow.
## godot --headless --fixed-fps 60 --path game -s res://finale/test_finale.gd

const General := preload("res://boss/general.gd")

var app: Node
var checks := 0
var failures := 0


func _initialize() -> void:
	seed(3)
	_run.call_deferred()


func check(fine: bool, what: String) -> void:
	checks += 1
	if not fine:
		failures += 1
		push_error(what)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)


func _game(number: int, seconds := 480) -> void:
	if app:
		paused = false
		app.queue_free()
		await _wait(3)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.start(seconds)
	app.run.endless = number > 10
	if number:
		app.run.held = number - 1
		app.run.elapsed = app.run.Schedule.ends(number - 1)
		app.waves._elapsed = app.run.elapsed
		app.siege.begin()
		app.siege._guest_at = INF
		app.arena.mood(number, 0.0)
	await _wait(2)


func _run() -> void:
	await _arrivals()
	await _victory()
	await _defeats()
	await _quick()
	print("Finale checks: %d passed, %d failed" % [checks - failures, failures])
	paused = false
	app.queue_free()
	await _wait(3)
	quit(mini(failures, 1))


## In how many sizes the engine keeps letters.
func _sizes() -> int:
	var font: FontFile = load("res://fonts/serif.otf")
	var sum := 0
	for i in font.get_cache_count():
		sum += font.get_size_cache_list(i).size()
	return sum


func _arrivals() -> void:
	check(load("res://finale/arrival.gd").LANDING["將"] == General.ENTRY, "the ground shakes when the general lands")
	var arrival: GDScript = load("res://finale/arrival.gd")
	check(is_equal_approx(arrival.LANDING["龍"] + arrival.FLIGHT["龍"], load("res://dragon/dragon.gd").ENTRY), "and when the dragon does")
	for number: int in [5, 10, 15]:
		await _game(number)
		var glyph: String = {5: "死", 10: "將", 15: "龍"}[number]
		var card: Control = app.arrival.card
		check(not card.playing(), "no card before the arrival")
		var sizes := _sizes()
		var told: Array[String] = []
		app.arrival.entered.connect(func(who: String) -> void: told.append("in " + who))
		app.arrival.settled.connect(func(who: String) -> void: told.append("there " + who))
		app.arrival.left.connect(func(who: String, fell: bool) -> void: told.append(("fell " if fell else "out ") + who))
		app.siege._guest_at = app.run.elapsed
		await physics_frame
		await _wait(3)
		check(card.playing() and card.visible and card._glyph == glyph, "the card names " + glyph)
		check(card.mouse_filter == Control.MOUSE_FILTER_IGNORE and not paused, "and the fight goes on below it")
		check(app.arena.evening._omen < app.arena.evening.OMEN, "the sky answers")
		app._action("pause")
		var age: float = card._age
		await _wait(10)
		check(not card.visible and card._age == age, "a pause holds it")
		app._action("resume")
		await _wait(110)
		check(not card.playing() and not card.visible and app.siege.boss_bar.modulate.a == 1.0, "then it is gone and the health bar is there")
		check(_sizes() - sizes <= 8, "a moving seal does not fill the memory with letters of every size, %d new" % (_sizes() - sizes))
		check(app.arrival.beaten.is_empty(), "nobody has fallen")
		app.run.settled = true
		app.siege.giant.take_hit(99999)
		app.run.round_over.emit(number)
		check(app.arrival.beaten == {glyph: 1}, "a fall counts once")
		check(told == ["in " + glyph, "there " + glyph, "fell " + glyph], "the music hears of it: %s" % [told])
	await _game(5)
	var out := []
	app.arrival.left.connect(func(who: String, fell: bool) -> void: out.append([who, fell]))
	app.siege._guest_at = app.run.elapsed
	await physics_frame
	await _wait(3)
	app.run._physics_process(99)
	check(app.run.held == 4 and out.is_empty(), "a 死 that still stands holds the round")
	app.siege.keep.hurt(9999)
	check(app.run.finished and not app.run.won and app.arrival.beaten.is_empty(), "and a core that falls then is lost")
	# The pictures use no random number of the game.
	seed(11)
	var wanted := randi()
	seed(11)
	var guest := Node3D.new()
	guest.add_user_signal("destroyed")
	app.arena.add_child(guest)
	app.arrival._begin(guest, "死")
	app.arrival._draw_arrival()
	check(randi() == wanted, "an arrival takes a random number of the game")
	guest.queue_free()


func _victory() -> void:
	await _game(10)
	app.siege.bag.add("whetstone")
	app.siege.bag.add("whetstone")
	app.siege.bag.add("reed")
	app.pilot.global_position = Vector3(9, 0, -7)
	app.siege._launch()
	await _wait(3)
	var wing: Node3D = app.siege.wings[0]
	var spot: Vector3 = app.pilot.global_position
	var before: Vector3 = wing.position
	var sky: Dictionary = app.arena.evening.now
	var eye: Camera3D = app.pilot.get_node("Camera")
	seed(11)
	var wanted := randi()
	seed(11)
	var kinds := []
	app.ending.begun.connect(func(kind: int) -> void: kinds.append(kind))
	app.run.settled = true
	app.run.win_siege()
	check(kinds == [app.ending.Kind.WON], "the music hears of the victory")
	check(randi() == wanted, "a victory takes a random number of the game")
	var hud: Control = app.run.get_node("HUD")
	var ending: Node3D = app.ending
	check(app.mode == app.Mode.RESULT and paused and not eye.current, "the victory has its own camera")
	check(hud._endless.visible and hud._replay.visible and hud._menu.visible, "with all buttons at once")
	check(hud.facts.items.size() == 2 and hud.facts.items[0].count == 2, "the report knows the items")
	await _wait(6)
	key(KEY_SPACE)
	check(ending._age < ending.READY, "a key of the last moment skips nothing")
	await _wait(32)
	check(ending._age <= .7 and hud.modulate.a == 1.0, "the report stands after 0.6 seconds")
	check(get_nodes_in_group(&"report").all(func(line: CanvasItem) -> bool: return line.modulate.a == 1.0), "with its line")
	key(KEY_SPACE)
	await _wait(2)
	check(ending._age >= ending.LENGTH and app.arena.evening.now == ending.Skies.DAWN, "a key shows the end of it")
	check(app.pilot.global_position.is_equal_approx(ending.HOME), "the mech stands before the core")
	check(get_nodes_in_group(&"mobs").is_empty() or get_nodes_in_group(&"mobs").all(func(mob: Node) -> bool: return not mob.alive), "alone")
	key(KEY_E)
	await _wait(3)
	check(app.mode == app.Mode.PREP and eye.current and ending._age < 0.0, "the endless rounds take the camera back")
	check(app.pilot.global_position == spot and wing.position == before, "and the mech stands where it was")
	check(app.arena.evening.now == sky and app.chassis.process_mode == Node.PROCESS_MODE_INHERIT, "below the old sky")
	check(app.rack.process_mode == Node.PROCESS_MODE_PAUSABLE and app.siege.keep.process_mode == Node.PROCESS_MODE_PAUSABLE, "a pause holds everything again")
	check(app.weapon.visible and app.siege.pops.visible and app.forge._drops.visible, "nothing stays hidden")
	check(ending.get_children().filter(func(node: Node) -> bool: return not node.is_queued_for_deletion()).is_empty(), "nothing stays behind")
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(0)
	app._close_shop()
	await _wait(20)
	check(app.mode == app.Mode.RUNNING and not paused, "and it goes on")
	app.run.invulnerable = 0.0
	app.run.hurt(9999)
	await _wait(5)
	check(ending.kind == ending.Kind.MECH and not app.chassis.is_visible_in_tree(), "a second ending follows")


func _glow() -> Array[float]:
	var glow: Array[float] = []
	for piece: MeshInstance3D in app.chassis.find_children("*", "MeshInstance3D", true, false):
		for i in piece.mesh.get_surface_count() if piece.mesh else 0:
			var skin := piece.get_active_material(i)
			if skin is BaseMaterial3D and skin.emission_enabled:
				glow.append(skin.emission_energy_multiplier)
			elif skin is ShaderMaterial and skin.get_shader_parameter(&"heat") != null:
				glow.append(skin.get_shader_parameter(&"heat"))
	return glow


func _defeats() -> void:
	for glyph: String in ["車", "馬", "炮", "象"]:
		load("res://core/main.gd").selected = glyph
		await _game(6)
		var glow := _glow()
		await _wait(200)
		app.pilot.global_position = Vector3(13.9, 0, 13.9)
		app.run.invulnerable = 0.0
		app.run.hurt(9999)
		var ending: Node3D = app.ending
		check(ending.kind == ending.Kind.MECH and not app.chassis.is_visible_in_tree(), glyph + " falls")
		var parts: Array = ending._wreck._parts
		check(parts.size() >= 8, "%s has only %d parts" % [glyph, parts.size()])
		await _wait(200)
		for part: RefCounted in parts:
			var box: AABB = part.node.global_transform * part.node.get_aabb()
			if absf(box.get_center().y - .8) > .8 or absf(box.get_center().x) > 14.2 or absf(box.get_center().z) > 14.2:
				check(false, "%s: %s lies at %s" % [glyph, part.node.name, box.get_center()])
		check(not app.run.get_node("HUD")._endless.visible and app.run.get_node("HUD").modulate.a == 1.0, "no endless rounds after a defeat")
		await _game(6)
		check(glow.size() > 0 and _glow() == glow, "the lights of the next %s" % glyph)
	load("res://core/main.gd").selected = "車"
	await _game(7)
	await _wait(300)
	get_nodes_in_group(&"mobs")[0].global_position = Vector3(1, 0, 1)
	app.siege.keep.hurt(9999)
	var ending: Node3D = app.ending
	check(ending.kind == ending.Kind.CORE and app.chassis.visible, "the core breaks, the mech stands")
	await _wait(100)
	check(app.siege.keep._wreck == 1.0, "the core breaks to the end while the game is paused")
	check(get_nodes_in_group(&"mobs").all(func(mob: Node3D) -> bool: return mob.global_position.length() > 3.0), "nobody hides the broken core")
	check(app.run.held == 6 and app.waves._elapsed <= app.run.elapsed + .1, "the clocks stand still")
	for number: int in [5, 10, 15]:
		await _game(number)
		app.siege._guest_at = app.run.elapsed
		await _wait(280)
		check(app.siege.giant.alive, "it is there")
		app.siege.keep.hurt(99999)
		await _wait(30)
		var giant: Node3D = app.siege.giant
		check(not (giant._mark.visible if number == 5 else giant._blows.any(func(blow: Node3D) -> bool: return blow.live)), "no mark is left on the ground in round %d" % number)


func _quick() -> void:
	await _game(0, 60)
	check(app.arrival == null, "no arrivals in the quick mode")
	app.run._physics_process(99)
	await _wait(60)
	check(app.run.won and app.run.get_node("HUD").facts.is_empty(), "a quick victory has a short report")
	var hud: Control = app.run.get_node("HUD")
	var Report: GDScript = load("res://finale/report.gd")
	for boxes: Array in [Report.BOXES, Report.WON_BOXES]:
		for box: Rect2 in boxes:
			check(Report.PANEL.encloses(box), "a button leaves the report")
	key(KEY_ENTER)
	await _wait(4)
	app = current_scene
	check(app.mode == app.Mode.RUNNING and not hud == app.run.get_node("HUD"), "ENTER starts again at once")
