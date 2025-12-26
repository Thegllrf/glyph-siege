extends SceneTree
## The enemy side of the siege: who walks where, strikes on the core, the end of a round.

const Director := preload("res://wave/director.gd")
const Drone := preload("res://wave/drone.gd")
# Written by _trace on main before the core existed: spawns, sum of their positions, kills, hits.
const WITHOUT_CORE := "{ \"口\": 429, \"刀\": 40, \"甲\": 7 } -31.3 223.6 418 660"

class Core extends Node3D:
	const RADIUS := 1.7

var failures := 0
var host: Director
var player := Node3D.new()
var core := Core.new()
var hits := 0
var down := 0
var strikes: Array[int] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1

func _step(seconds: float) -> void:
	for i in roundi(seconds * 60):
		host._physics_process(1.0 / 60.0)

func _mobs() -> Array:
	return get_nodes_in_group("mobs")

# A moving player who clears what comes close. Every number in it depends on the order of the
# random draws, so a change to the mode without a core shows up here.
func _trace() -> String:
	var seen := {}
	var places := [0.0, 0.0]
	var log_spawn := func(body: Node3D, glyph: String) -> void:
		seen[glyph] = seen.get(glyph, 0) + 1
		places[0] += body.position.x
		places[1] += body.position.z
	host.spawned.connect(log_spawn)
	seed(77)
	host.start(player, 180)
	for i in 180 * 60:
		player.position = Vector3(sin(i * 0.004) * 9, 0, cos(i * 0.007) * 9)
		host._physics_process(1.0 / 60.0)
		if i % 20 == 0:
			for mob in _mobs():
				if mob.position.distance_to(player.position) < 3.0:
					mob.take_hit(1)
					break
	host.spawned.disconnect(log_spawn)
	return "%s %.1f %.1f %d %d" % [seen, places[0], places[1], down, hits]

func _run() -> void:
	host = preload("res://wave/director.tscn").instantiate()
	host.set_physics_process(false)
	root.add_child(host)
	root.add_child(player)
	root.add_child(core)
	host.enemy_down.connect(func(): down += 1)
	host.player_hit.connect(func(_amount): hits += 1)
	var trace := _trace()
	print("Without a core: ", trace)
	_check(trace == WITHOUT_CORE, "Without a core nothing changes")
	_check(_mobs().all(func(mob): return not mob is Drone or mob.quarry == player), "Without a core all hunt the player")
	host.keep_hit.connect(func(amount: int): strikes.append(amount))
	host.keep = core
	_roles()
	_crowd()
	_touch()
	_detour()
	await _halt()
	host.queue_free()
	player.queue_free()
	core.queue_free()
	await process_frame
	print("Siege test failures: ", failures)
	quit(1 if failures else 0)

func _roles() -> void:
	seed(5)
	player.position = Vector3(0, 0, 5)
	var marching := [0, 0, 0]
	var hunting := [0, 0, 0]
	var glyphs := [{}, {}, {}]
	var log_spawn := func(body: Node3D, glyph: String) -> void:
		var stage := mini(2, int(host._elapsed / 60.0))
		glyphs[stage][glyph] = true
		var marches: bool = body.quarry == core
		_check(marches or body.quarry == player, "Everyone has a quarry")
		_check(body.element == ("" if glyph in ["口", "刀"] else host.Wuxing.element_of(glyph)), "The element of the glyph")
		_check(marches if glyph in ["炎", "森"] else (glyph != "刀" or not marches), "刀 hunts the player, 死 the core")
		(marching if marches else hunting)[stage] += 1
		if marches:
			_check(is_equal_approx(maxf(absf(body.position.x), absf(body.position.z)), 14.0), "Enters at the edge")
			_check(body.position.length() >= 9.0 and body.position.distance_to(player.position) >= 7.0, "Time to intercept")
	host.spawned.connect(log_spawn)
	host.start(player, 180)
	var peak := 0
	for i in 180 * 60:
		player.position = Vector3(sin(i * 0.003) * 13, 0, cos(i * 0.005) * 13)
		host._physics_process(1.0 / 60.0)
		peak = maxi(peak, _mobs().size())
		if i % 20 == 0 and not _mobs().is_empty():
			_mobs().pick_random().take_hit(4)
	host.spawned.disconnect(log_spawn)
	_check(peak <= 60, "At most 60 alive")
	_check(not glyphs[0].has("刀") and glyphs[0].size() == 1, "Round 1 only has 口")
	for i in [1, 2]:
		_check(glyphs[i].has("口") and glyphs[i].has("刀"), "Rounds 2 and 3 keep 口 and 刀")
		_check(glyphs[i].has_all(host.Wuxing.ELEMENTS), "and add every one of the 五行: %s" % [glyphs[i].keys()])
		_check(not glyphs[i].has("甲") and (glyphs[i].has("炎") or glyphs[i].has("森")), "The elites have an element too")
	var share: Array = range(3).map(func(i): return marching[i] / float(marching[i] + hunting[i]))
	print("Share that walks to the core: ", share)
	_check(share[0] > 0.25 and share[0] < 0.45, "Few walk to the core in round 1")
	_check(share[1] > 0.5 and share[1] < 0.7 and share[2] > 0.5 and share[2] < 0.7, "About half later")

func _crowd() -> void:
	host.start(player, 180)
	host.halt()
	player.position = Vector3(13, 0, 13)
	strikes.clear()
	hits = 0
	var sectors := {}
	var log_strike := func(_amount: int) -> void:
		for mob in _mobs():
			if mob._phase == Drone.Phase.RECOIL and mob._remain == 0.32:
				var reach: float = mob.position.length()
				_check(reach < 1.7 and reach > 1.3, "Strikes from the ring")
				sectors[int(fposmod(atan2(mob.position.z, mob.position.x), TAU) / (TAU / 12))] = true
	host.keep_hit.connect(log_strike)
	var squad := []
	for i in 8:
		host._marched = i
		host._lane = 0.0
		host._spawn_marcher(1, i == 0)
		squad.append(_mobs().back())
	host._next_beat = INF
	_step(3.0)
	_check(strikes.is_empty(), "Three seconds to intercept, even in a dense pack")
	_step(17.0)
	host.keep_hit.disconnect(log_strike)
	_check(strikes.count(3) >= 3 and strikes.count(1) >= 7 * 5 and strikes.count(3) + strikes.count(1) == strikes.size(), "死 strikes for 3, 口 for 1")
	_check(squad.all(func(mob): return is_instance_valid(mob) and mob.alive), "Nobody dies from striking")
	_check(sectors.size() >= 4, "One lane spreads along the ring")
	var apart := 0
	for i in squad.size():
		for j in i:
			apart += int(squad[i].position.distance_to(squad[j].position) > 0.7)
	_check(apart >= 26, "No stack on one spot")
	_check(hits == 0, "The player is left alone")

func _touch() -> void:
	host.halt()
	hits = 0
	strikes.clear()
	host._lane = 0.0
	host._spawn_marcher(1, false)
	var mob: Drone = _mobs().back()
	host._next_beat = INF
	player.position = mob.position.normalized() * 6.0
	_step(5.0)
	_check(hits >= 1, "Touching the player hurts")
	player.position = Vector3(13, 0, 13)
	_step(8.0)
	_check(strikes.size() >= 1 and mob.quarry == core, "Then it goes on to the core")

func _detour() -> void:
	host.halt()
	player.position = Vector3(0, 0, 5)
	host._next_beat = INF
	host._deploy(Vector3(0, 0, -10), false, false)
	var mob: Drone = _mobs().back()
	var closest := INF
	hits = 0
	strikes.clear()
	for i in 14 * 60:
		host._physics_process(1.0 / 60.0)
		closest = minf(closest, mob.position.length())
	_check(closest > 1.7 and hits >= 1 and strikes.is_empty(), "A hunter walks around the core")

func _halt() -> void:
	player.position = Vector3(0, 0, 5)
	var left := []
	host.rare_left.connect(func(glyph, killed, _at): left.append([glyph, killed]))
	host.start(player, 180)
	_step(60.0)
	host.halt()
	_check(left.is_empty(), "No rare one yet")
	_step(7.0)
	_check(is_instance_valid(host.rare) and _mobs().size() > 5, "A round in full swing")
	down = 0
	paused = true
	host.halt()
	host.halt()
	_check(down == 0 and _mobs().is_empty() and host.rare == null, "All leave without a kill")
	_check(left.size() == 1 and left[0][1] == false, "The rare one escapes once")
	for i in 40:
		await process_frame
	_check(host.get_child_count() == 0, "Gone even while the game is paused")
	paused = false
	var spawns := [0]
	host.spawned.connect(func(_body, _glyph): spawns[0] += 1)
	_step(1.4)
	_check(spawns[0] == 0, "A breath after the pause")
	_step(0.2)
	_check(spawns[0] > 0, "Then the next beat")
	_step(30.0)
	host.halt()
	_step(9.0)
	_check(is_instance_valid(host.rare), "Later rare ones still come")
