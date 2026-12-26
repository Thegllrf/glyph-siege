extends SceneTree
## The enemy side of the siege: ten rounds, who comes where, strikes on the core, the end of a round.

const Director := preload("res://wave/director.gd")
const Drone := preload("res://wave/drone.gd")
# Written by _trace on main before the core existed: spawns, sum of their positions, kills, hits.
const WITHOUT_CORE := "{ \"口\": 429, \"刀\": 40, \"甲\": 7 } -31.3 223.6 418 660"

const SECONDS := [30, 35, 40, 45, 50, 50, 55, 55, 60, 60]
const CROWDS := [[7, 16], [12, 26], [20, 36], [24, 42], [28, 50], [35, 60], [42, 72], [50, 88], [55, 95], [55, 95]]

class Core extends Node3D:
	const RADIUS := 1.7

# The surface of the units in game/foes, nothing more.
class Foe extends Node3D:
	signal destroyed
	signal contact
	signal strike(amount: int)
	var alive := false
	var steering := Vector3.ZERO
	var quarry: Node3D
	var berth := Vector3.ZERO
	var element := ""
	var target := Vector3.INF
	var player := Vector3.INF
	var left := false
	func deploy(_speed: float, _health: int) -> void:
		alive = true
		add_to_group("mobs")
	func besiege(where: Node3D, ring: float, angle: float) -> void:
		quarry = where
		berth = Vector3(cos(angle), 0, sin(angle)) * ring
	func advance(_delta: float, to: Vector3, prey: Vector3) -> void:
		target = to
		player = prey
	func take_hit(_amount: int) -> void:
		retire()
		destroyed.emit()
		queue_free()
	func retire() -> void:
		alive = false
		remove_from_group("mobs")
	func withdraw() -> void:
		left = true
		retire()
		queue_free()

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
	_rounds()
	_full()
	_shapes()
	await _guests()
	_crowd()
	_touch()
	_detour()
	await _halt()
	_tiers()
	host.queue_free()
	player.queue_free()
	core.queue_free()
	await process_frame
	print("Siege test failures: ", failures)
	quit(1 if failures else 0)

func _tiers() -> void:
	const Tiers := preload("res://round/tiers.gd")
	for number in range(1, 11):
		_check(Tiers.plan(Director.ROUNDS, number, 0) == Director.ROUNDS[number - 1] and Tiers.giant(number, 0) == 1.0, "The first difficulty is the table")
		_check(Tiers.craft(number, 0) == number, "and the roster")
	var copy := str(Director.ROUNDS)
	for tier in 3:
		var before := {}
		for number in range(1, 41):
			var plan := Tiers.plan(Director.ROUNDS, number, tier)
			_check(plan.crowd <= Tiers.MOST and plan.beat > 0.8 and plan.speed < 3.0, "Round %d stays playable" % number)
			_check(plan.health.all(func(points: Variant) -> bool: return points is int and points > 0), "Whole points of health")
			if tier:
				var easier := Tiers.plan(Director.ROUNDS, number, tier - 1)
				_check(plan.crowd >= easier.crowd and plan.beat < easier.beat and plan.health[3] >= easier.health[3], "Harder than the difficulty before")
			if number > 10:
				_check(plan.crowd >= before.crowd and plan.health[0] >= before.health[0] and plan.health[3] > before.health[3], "Harder than the round before")
			before = plan
	_check(copy == str(Director.ROUNDS), "The table itself never changes")
	host.tier = 2
	host.start(player, 480)
	for number in [2, 9, 11, 13, 15, 26]:
		host.begin_round(number, 60.0)
		var elites := 0
		var rares := host.schedule.index
		for i in 3600:
			host._physics_process(1.0 / 60.0)
			elites += int(host._swarm.any(func(unit: Node3D) -> bool: return unit is Drone and unit.quarry == core))
			if _mobs().size() > 100:
				_nearest().take_hit(1000)
		_check(elites > 0 and _mobs().size() <= 120, "Round %d runs" % number)
		_check(host.schedule.index == rares + int(number in [13, 26]), "A rare one in round %d" % number)
		host.halt()
	host.tier = 0


# Ten rounds against a mech that clears what comes close, and clears more in every round.
func _rounds() -> void:
	seed(5)
	var plan := {}
	var rares := {}
	var crowds := []
	var log_spawn := func(body: Node3D, glyph: String) -> void:
		plan[glyph] = plan.get(glyph, 0) + 1
		var marches: bool = body.quarry == core
		plan["core"] = plan.get("core", 0) + int(marches)
		_check(marches or body.quarry == player, "Everyone has a quarry")
		_check(body.element == ("" if glyph in ["口", "刀"] else host.Wuxing.element_of(glyph)), "The element of the glyph")
		_check(marches if glyph in ["炎", "森"] else (glyph != "刀" or not marches), "刀 hunts the player, the elites the core")
		_check(body.position.distance_to(player.position) >= 6.99, "Never next to the player")
		if marches:
			_check(is_equal_approx(maxf(absf(body.position.x), absf(body.position.z)), 14.0), "Enters at the edge")
	var log_rare := func(_body: Node3D, glyph: String, _number: int) -> void:
		rares[host._round] = glyph
		_check(absf((host._ends - host._elapsed) / SECONDS[host._round - 1] - 0.5) < 0.02, "The rare one comes halfway")
	host.spawned.connect(log_spawn)
	host.rare_arrived.connect(log_rare)
	host.start(player, 480)
	var clock := 0
	var due := 0.0
	var peak := 0
	for number in range(1, 11):
		plan.clear()
		host.begin_round(number, SECONDS[number - 1])
		var crowd := 0.0
		for i in SECONDS[number - 1] * 60:
			clock += 1
			player.position = Vector3(sin(clock * 0.003) * 13, 0, cos(clock * 0.005) * 13)
			host._physics_process(1.0 / 60.0)
			if i > 600:
				crowd += _mobs().size() / (SECONDS[number - 1] * 60.0 - 600)
			peak = maxi(peak, _mobs().size())
			due += (2.5 + 0.5 * number) / 60.0
			if due >= 1.0:
				due -= 1.0
				var nearest := _nearest()
				if nearest:
					nearest.take_hit(100)
		crowds.append(roundi(crowd))
		var total: int = plan.values().reduce(func(sum, n): return sum + n) - plan.core
		_check(crowd >= CROWDS[number - 1][0] and crowd <= CROWDS[number - 1][1], "Round %d: %d alive" % [number, crowd])
		_check(plan.core > 0 and plan.core < total * 0.45, "Round %d: %d of %d to the core" % [number, plan.core, total])
		_check(plan.has("口") and plan.has("刀") == (number > 1), "刀 from round 2")
		_check(host.Wuxing.ELEMENTS.any(func(kind): return plan.has(kind)), "五行 in every round, for their tokens")
		_check((plan.has("炎") or plan.has("森")) if number > 3 else not (plan.has("炎") or plan.has("森")), "Elites from round 4")
		host.halt()
		_check(_mobs().is_empty(), "Round %d leaves nobody" % number)
	host.spawned.disconnect(log_spawn)
	host.rare_arrived.disconnect(log_rare)
	print("Alive by round: ", crowds, ", peak ", peak, ", rare ones ", rares)
	_check(peak <= 120, "At most 120 alive")
	_check(rares.keys() == [3, 6, 8] and rares.values().all(func(glyph): return rares.values().count(glyph) == 1), "Each rare one once")

func _nearest() -> Node3D:
	return _mobs().reduce(func(best, mob): return mob if not best or mob.position.distance_to(player.position) < best.position.distance_to(player.position) else best, null)

# Nobody shoots: the cap holds and leaves room for single arrivals.
func _full() -> void:
	host.start(player, 480)
	host.begin_round(10, 60)
	player.position = Vector3(13, 0, 13)
	for i in 55 * 60:
		host._physics_process(1.0 / 60.0)
	_check(_mobs().size() <= 120 - host.SPARE and _mobs().size() > 80, "Full with %d" % _mobs().size())
	var raiders: int = _mobs().filter(func(mob): return mob.quarry == core).size()
	_check(raiders <= 25, "%d at an undefended core" % raiders)
	host.halt()

# Every shape, from the middle, a side and a corner of the board.
func _shapes() -> void:
	for place in [Vector3.ZERO, Vector3(13.5, 0, 2), Vector3(-14, 0, -14)]:
		player.position = place
		for form in ["file", "arc", "pincer", "ring", "front", "lanes", "knives"]:
			host.halt()
			host.begin_round(6, 50)
			host._next_beat = INF
			host._shape(form, 18, "口")
			_check(host._orders.size() >= (6 if form == "lanes" else 18), "%s from %s has %d" % [form, place, host._orders.size()])
			_step(6.0 if form in ["file", "lanes"] else 1.2)
			_check(host._orders.is_empty(), "All of them arrive")
			if form == "ring":
				_check(_gap() > 1.0, "A gap of %.2f in the ring around %s" % [_gap(), place])
	host.halt()

# The widest angle without an enemy around the player.
func _gap() -> float:
	var angles := _mobs().filter(func(mob): return mob.position.distance_to(player.position) < 10.5).map(func(mob): return atan2(mob.position.z - player.position.z, mob.position.x - player.position.x))
	angles.sort()
	var widest: float = angles[0] + TAU - angles.back()
	for i in range(1, angles.size()):
		widest = maxf(widest, angles[i] - angles[i - 1])
	return widest

func _guests() -> void:
	player.position = Vector3(0, 0, 9)
	host.start(player, 480)
	host.begin_round(4, 45)
	host._next_beat = INF
	var bow := Foe.new()
	host.add_foe(bow)
	_check(bow.get_parent() == host and bow.quarry == player and bow.position.distance_to(player.position) >= 7, "Enters far from the player")
	_step(0.1)
	_check(bow.target == Vector3.INF, "Waits until it is deployed")
	bow.position = Vector3(0, 0, -9)
	bow.deploy(3.0, 3)
	_step(0.1)
	_check(bow.player == player.position and bow.target.length() < 3 and bow.target.length() > 1.7, "Led around the core")
	var ram := Foe.new()
	root.add_child(ram)
	ram.position = Vector3(0, 0, -8.5)
	ram.quarry = core
	host.add_foe(ram)
	ram.deploy(1.5, 9)
	_step(0.1)
	_check(ram.get_parent() == root and is_equal_approx(ram.berth.length(), 1.7) and ram.target == ram.berth, "Goes to the core")
	_check(bow.steering.length() > 0.1, "Kept apart")
	hits = 0
	strikes.clear()
	bow.contact.emit()
	ram.strike.emit(5)
	_check(hits == 1 and strikes == [5], "Hits are passed on")
	down = 0
	bow.take_hit(1)
	_check(down == 1 and host._swarm.size() == 1, "Counts as a kill")
	host.halt()
	_check(ram.left and down == 1 and host._swarm.is_empty(), "Leaves with the round")
	await process_frame
	var lost := Foe.new()
	host.add_foe(lost)
	lost.free()
	_step(0.1)
	_check(host._swarm.is_empty(), "A freed one is forgotten")

func _crowd() -> void:
	host.start(player, 480)
	host.begin_round(4, 45)
	host._next_beat = INF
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
	for i in 8:
		host._enlist("炎" if i == 0 else "口", host._edge_point(randf_range(-0.16, 0.16)), true)
	var squad := _mobs()
	_step(3.0)
	_check(strikes.is_empty(), "Three seconds to intercept, even in a dense pack")
	_step(17.0)
	host.keep_hit.disconnect(log_strike)
	print("Strikes of eight in 20 s: ", strikes.size())
	_check(strikes.count(3) >= 3 and strikes.count(1) >= 7 * 3 and strikes.count(3) + strikes.count(1) == strikes.size(), "The elite strikes for 3, 口 for 1")
	_check(strikes.size() <= 8 * 8, "They rest between two strikes")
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
	host._enlist("口", Vector3(14, 0, 0), true)
	var mob: Drone = _mobs().back()
	host._next_beat = INF
	player.position = mob.position.normalized() * 6.0
	_step(5.0)
	_check(hits >= 1, "Touching the player hurts")
	player.position = Vector3(-13, 0, 13)
	_step(9.0)
	_check(strikes.size() >= 1 and mob.quarry == core, "Then it goes on to the core")

func _detour() -> void:
	host.halt()
	player.position = Vector3(0, 0, 5)
	host._next_beat = INF
	host._enlist("口", Vector3(0, 0, -10), false)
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
	host.start(player, 480)
	host.begin_round(3, 40)
	_step(19.0)
	host.halt()
	_check(left.is_empty(), "No rare one yet")
	host.begin_round(3, 40)
	_step(22.0)
	_check(is_instance_valid(host.rare) and _mobs().size() > 12, "A round in full swing")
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
	_step(5.0)
	_check(spawns[0] == 0, "Nobody comes between the rounds")
	host.begin_round(4, 45)
	_step(0.9)
	_check(spawns[0] == 0, "A breath after the pause")
	_step(0.3)
	_check(spawns[0] > 0, "Then the first group")
	_step(40.0)
	_check(host.rare == null, "No rare one in round 4")
	host.halt()
	host.begin_round(6, 50)
	_step(26.0)
	_check(is_instance_valid(host.rare), "Later rare ones still come")
	host.start(player, 480)
	_check(_mobs().is_empty() and host._orders.is_empty(), "A new run starts empty")
