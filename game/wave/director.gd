extends Node3D

signal enemy_down
signal player_hit(amount: int)
signal spawned(body: Node3D, glyph: String)
signal rare_arrived(body: Node3D, glyph: String, number: int)
signal rare_left(glyph: String, killed: bool, location: Vector3)
signal drill_ended(cleared: bool)
signal keep_hit(amount: int)

const Drone := preload("res://wave/drone.gd")
const Encounters := preload("res://wave/encounters.gd")
const Rare := preload("res://specials/rare.gd")
const Tiers := preload("res://round/tiers.gd")
const Board := preload("res://wave/board.gd")
const BEATS := [0.92, 0.88, 0.80]
const GOLDEN_ANGLE := 2.39996323
const SIEGE_CAP := 120
## The siege, one line per round. Every enemy value of the ten rounds is here.
## news: what is new, for the announcement. crowd: how many alive at once the round aims for.
## beat: seconds between two groups at that number. group: 口 in one group.
## core: share of the groups that walks to the core, in as many files at once as there are lanes.
## raiders: how many of them there may be at once. A front comes on top.
## forms: shapes in which the others come for the player. crests: the peaks, each followed by a lull.
## knives: 刀 per group. kin: share of the groups with an element. elites: 炎 or 森 per group.
## speed: the slowest 口 in metres per second. health: of 口, 五行, 刀 and the elites.
const ROUNDS := [
	{"news": "尸群列队逼近，守住太极核心", "crowd": 14, "beat": 2.1, "group": 4, "core": 0.4, "raiders": 4, "lanes": 1, "forms": ["file"],
		"crests": [{"arc": 7}], "knives": 0.0, "kin": 0.25, "elites": 0.0, "speed": 1.3, "health": [1, 1, 2, 4]},
	{"news": "「刀」加入，看到红线就横移", "crowd": 20, "beat": 2.1, "group": 5, "core": 0.4, "raiders": 5, "lanes": 1, "forms": ["file", "arc"],
		"crests": [{"arc": 12}], "knives": 0.3, "kin": 0.35, "elites": 0.0, "speed": 1.25, "health": [1, 1, 2, 4]},
	{"news": "五行敌人来袭，打倒它们收集令牌", "crowd": 29, "beat": 2.0, "group": 6, "core": 0.4, "raiders": 6, "lanes": 1, "forms": ["arc", "file"],
		"crests": [{"front": 8}], "knives": 0.3, "kin": 0.5, "elites": 0.0, "speed": 1.25, "health": [1, 2, 2, 5]},
	{"news": "精英「炎」「森」压阵，两翼夹击", "crowd": 35, "beat": 2.0, "group": 7, "core": 0.4, "raiders": 6, "lanes": 1, "forms": ["file", "pincer"],
		"crests": [{"pincer": 16}, {"front": 8}], "knives": 0.3, "kin": 0.4, "elites": 0.1, "speed": 1.3, "health": [1, 2, 3, 6]},
	{"news": "尸群合围，从缺口冲出去", "crowd": 42, "beat": 2.0, "group": 7, "core": 0.3, "raiders": 5, "lanes": 1, "forms": ["arc", "file"],
		"crests": [{"ring": 18}, {"ring": 20}], "knives": 0.3, "kin": 0.4, "elites": 0.08, "speed": 1.35, "health": [2, 3, 3, 7]},
	{"news": "两路同时进攻核心", "crowd": 52, "beat": 1.9, "group": 8, "core": 0.5, "raiders": 6, "lanes": 2, "forms": ["file", "arc"],
		"crests": [{"pincer": 20}, {"front": 8}], "knives": 0.3, "kin": 0.5, "elites": 0.08, "speed": 1.4, "health": [2, 3, 4, 8]},
	{"news": "刀阵突袭，别停在原地", "crowd": 62, "beat": 1.8, "group": 8, "core": 0.35, "raiders": 5, "lanes": 2, "forms": ["arc", "pincer"],
		"crests": [{"knives": 3, "arc": 14}, {"ring": 22}], "knives": 0.5, "kin": 0.5, "elites": 0.08, "speed": 1.5, "health": [2, 4, 4, 10]},
	{"news": "五行大军压境", "crowd": 74, "beat": 1.8, "group": 9, "core": 0.4, "raiders": 5, "lanes": 2, "forms": ["file", "pincer", "arc"],
		"crests": [{"front": 8}, {"ring": 24}], "knives": 0.4, "kin": 0.75, "elites": 0.08, "speed": 1.55, "health": [2, 4, 5, 12]},
	{"news": "合围与正面强攻同时到来", "crowd": 82, "beat": 1.7, "group": 10, "core": 0.4, "raiders": 5, "lanes": 2, "forms": ["pincer", "arc", "file"],
		"crests": [{"ring": 20, "front": 8}, {"pincer": 28}], "knives": 0.4, "kin": 0.6, "elites": 0.08, "speed": 1.6, "health": [3, 5, 5, 14]},
	{"news": "最后一阵，「將」亲自出战", "crowd": 82, "beat": 1.7, "group": 10, "core": 0.3, "raiders": 4, "lanes": 2, "forms": ["file", "arc", "pincer"],
		"crests": [{"ring": 24}, {"knives": 3, "front": 8}], "knives": 0.4, "kin": 0.6, "elites": 0.06, "speed": 1.65, "health": [3, 6, 6, 16]},
]
const RARE_ROUNDS := [3, 6, 8]
const OPENING := 1.0
const DRIFT := 0.45  # From one group to the next. The open side moves slowly around the player.
const LULL := 4.0
const RUSH := 10.0  # The last seconds of every round but the first.
const MARCH_PACE := 1.4
const CALM := 4.0  # Before that a round has not begun properly, however empty the board is.
const EMPTY_PACE := 0.4  # The groups come so much faster while the board is empty,
const ROOMY := 0.6  # which is up to this share of the crowd.
const SKIP := 0.6   # The share of the wait that the round gets shorter by: time to shoot is income too.
const LANE_BEATS := 6
const PLAYER_GAP := 7.0
const REACH := 10.0  # From the player to the shapes around them.
const RING_GAP := 1.3
const SPARE := 8  # Places below the cap for single arrivals: the rare one and add_foe.
const Wuxing := preload("res://wuxing/wuxing.gd")
const ELITES := ["炎", "森"]

@export_range(1, 120) var max_alive := 60

var _pilot: Node3D
var _duration := 0.0
var _elapsed := 0.0
var _next_beat := 0.0
var _beat := 0
var _angle := 0.0
var _swarm: Array[Node3D] = []
var _separation_timer := 0.0
var tier := 0  # Difficulty, set before start.
## The short modes of trial/ bring rounds of their own, and one of them has no core. Set before start.
var rounds: Array = ROUNDS
var grouped := false  # In groups although there is no core.
var visits: Array = RARE_ROUNDS  # The rounds with a rare one.
var cast := func(kind: String) -> String: return kind  # Who really comes for an enemy of the plan.
var _plan: Dictionary = ROUNDS[0]
var _round := 0
var _began := 0.0
var _ends := 0.0
var _crests: Array[float] = []
var closing := false  # Called early after the last formation: when the board is empty the round is over.
var _late := 0  # Groups that an early call skipped. They follow as soon as there is room.
var _orders: Array[Dictionary] = []  # Units on their way: at, kind, point, marches.
var _owed := {}
var _lane := 0.0
var _marched := 0
var _kin := 0
var _guests := "" # An element that comes more often than the others, by this share.
var _pull := 0.0
var _breed := "金"
var schedule := Encounters.new()
var rare: Node3D
var keep: Node3D  # The core, set before start. Without one everything hunts the player.

func start(player: Node3D, duration: int) -> void:
	clear_rare()
	for unit in _swarm + get_children():
		if unit is Drone or unit in _swarm:
			unit.retire()
			unit.queue_free()
	_swarm.clear()
	_orders.clear()
	_pilot = player
	_duration = duration
	_elapsed = 0.0
	_beat = 0
	_next_beat = 1.15
	_separation_timer = 0.0
	_round = 0
	_ends = 0.0
	if is_instance_valid(keep) or grouped:
		schedule.begin_siege()
		_owed.clear()
		_angle = randf_range(0.0, TAU)
		_lane = randf_range(0.0, TAU)
		_kin = randi() % Wuxing.ELEMENTS.size()
		max_alive = SIEGE_CAP
		return
	schedule.begin(duration)
	_angle = randf_range(0.0, TAU)
	if schedule.drill:
		return
	for i in mini(max_alive, 8):
		_spawn(_angle + TAU * i / 8.0, 6.5 + (i % 3) * 1.65, false)

## From the next round on. "" for none.
func invite(element: String, share: float) -> void:
	_guests = element
	_pull = share if element else 0.0


func begin_round(number: int, seconds: float) -> void:
	_round = maxi(1, number)
	_plan = Tiers.plan(rounds, _round, tier)
	if _round > ROUNDS.size() and _round % ROUNDS.size() == 1:
		schedule.begin_siege() # The three rare ones again.
	_began = _elapsed
	_ends = _elapsed + seconds
	_next_beat = _elapsed + OPENING
	_beat = 0
	_orders.clear()
	_crests.clear()
	closing = false
	_late = 0
	var peaks: Array = _plan.crests
	for i in peaks.size():
		_crests.append(_elapsed + (seconds - RUSH) * (i + 1) / (peaks.size() + 0.5))
	schedule.book(_elapsed + seconds * 0.5 if _round % ROUNDS.size() in visits else INF)

## The next large formation: its shapes and the seconds until it comes. The last one is the closing rush.
func outlook() -> Dictionary:
	if _crests:
		return {"forms": _plan.crests[_plan.crests.size() - _crests.size()].keys(), "left": _crests[0] - _elapsed}
	return {"forms": [], "left": _ends - RUSH - _elapsed}

## Nobody is here and nobody is on the way.
func calm() -> bool:
	return _elapsed > _began + CALM and _elapsed < _ends and _late == 0 and _swarm.is_empty() and _orders.is_empty() and not is_instance_valid(rare)

## The next formation comes now. The groups that would have come before it follow, so that it costs no
## income. After the rush has begun these are the last ones. Gives the seconds that the round is shorter by.
func hasten() -> float:
	var left: float = outlook().left
	var last := left <= 0.0
	var gap := (_ends if last else _elapsed + left) - maxf(_next_beat, _elapsed)
	_late = maxi(int(last), roundi(gap / (_plan.beat * EMPTY_PACE * (0.5 if last and _round > 1 else 1.0))))
	closing = last
	_next_beat = INF if last else _elapsed
	if last:
		return 0.0
	var saved := left * SKIP
	_began -= saved
	_ends -= saved
	schedule.next_at -= saved
	for i in _crests.size():
		_crests[i] -= saved if i else left
	return saved

## Nobody new until the next round. Who is here fights on.
func dry_up() -> void:
	_crests.clear()
	_orders.clear()
	_late = 0
	_next_beat = INF

func _physics_process(delta: float) -> void:
	var siege := is_instance_valid(keep) or grouped
	if not is_instance_valid(_pilot) or (_elapsed >= _duration and not siege):
		return
	_elapsed += delta
	if _elapsed >= _duration and not siege:
		return
	if not schedule.ended:
		var next := schedule.poll(_elapsed, _swarm.size() < max_alive)
		if not next.is_empty():
			_spawn_rare(next)
		elif schedule.drill and schedule.ended:
			drill_ended.emit(schedule.defeated == Encounters.ROSTER.size())
	if schedule.drill:
		return
	if siege:
		_release()
	if _elapsed >= _next_beat:
		if not siege:
			_emit_wave()
		elif _elapsed < _ends:
			_emit_group()
		elif _duration == Encounters.SURVIVAL:
			begin_round(_round + 1, 60.0) # The main scene of 0.5.0 does not call the rounds.
	if _late > 0 and _swarm.size() + _orders.size() < _plan.crowd * ROOMY and _elapsed < _ends:
		var beat := _next_beat
		_emit_group()
		_next_beat = beat
		_late -= 1
	_separation_timer -= delta
	if _separation_timer <= 0:
		_separate()
		_separation_timer = 0.08
	# A signal receiver can kill, pause or remove a unit during this step.
	var tree := get_tree()
	var prey := _pilot.global_position
	var core := keep.global_position if is_instance_valid(keep) else Vector3.INF
	for unit in _swarm.duplicate():
		if is_instance_valid(unit) and unit.alive and not tree.paused:
			unit.advance(delta, _heading(unit, prey, core), prey)

# End of a round. The rare one leaves as if it had escaped, so its panel closes too.
func halt() -> void:
	for unit in _swarm.duplicate():
		unit.withdraw()
	_swarm.clear()
	_orders.clear()
	if is_instance_valid(rare):
		var unit := rare
		unit.retire()
		_depart(unit, false)
		unit.queue_free()
	_next_beat = _elapsed + 1.5
	_ends = _elapsed

## Takes a unit with the surface of a drone into the swarm. One without a parent enters at the
## edge, any other stays where it is. It hunts the player unless its quarry is the core. The
## caller deploys it and shows its model.
func add_foe(foe: Node3D) -> void:
	if not foe.get_parent():
		add_child(foe)
		foe.global_position = _entry(_lane)
	if not is_instance_valid(foe.quarry):
		foe.quarry = _pilot
	elif foe.quarry == keep:
		foe.besiege(keep, keep.RADIUS, _lane)
	foe.destroyed.connect(_on_destroyed.bind(foe))
	foe.contact.connect(_on_contact)
	foe.strike.connect(keep_hit.emit)
	foe.tree_exiting.connect(_swarm.erase.bind(foe))
	_swarm.append(foe)

## Without a core everything runs straight to its prey.
func _heading(unit: Node3D, prey: Vector3, core: Vector3) -> Vector3:
	if not core.is_finite():
		return prey
	if unit.quarry == keep:
		return core + unit.berth
	# Hunters walk around the core. A 刀 needs its true line for the dash.
	var here := unit.global_position
	var path := prey - here
	var along := (core - here).dot(path) / maxf(path.length_squared(), 0.01)
	if along <= 0 or along >= 1:
		return prey
	var side := here + path * along - core
	var room: float = keep.RADIUS + 0.9
	if side.length() > room or (unit is Drone and unit.is_knife()):
		return prey
	return core + (side if side.length() > 0.01 else path.cross(Vector3.UP)).normalized() * room

func _emit_wave() -> void:
	var stage := mini(2, int(_elapsed / 60.0))
	var local_time := fmod(_elapsed, 60.0)
	# Brief volleys from the same direction reward lining up piercing shots.
	var count := 2 + int(_beat % 3 == 0) + int(local_time > 40.0 or stage > 1)
	if _beat % 9 == 8:
		count += 3
	_angle += GOLDEN_ANGLE
	for i in count:
		if _swarm.size() + int(is_instance_valid(rare)) >= max_alive:
			break
		var flank := PI if i >= 2 else 0.0
		var knife := stage > 0 and i == 0 and _beat % (5 - stage) == 0
		var elite := stage > 0 and i == 1 and _beat % 14 == 0
		_spawn(_angle + flank + randf_range(-0.28, 0.28), 8.0 + (i % 2) * 2.1, knife, elite)
	_next_beat = _elapsed + BEATS[stage]
	_beat += 1

# One group of the siege. The element and the lane hold for a few groups, so that tuning once
# answers all of them and the player can step into the way.
func _emit_group() -> void:
	var plan := _plan
	if _beat % LANE_BEATS == 0:
		_lane += GOLDEN_ANGLE
		_kin += 1
	if _beat % (LANE_BEATS / 2) == 0:
		_breed = _guests if randf() < _pull else Wuxing.ELEMENTS[_kin % Wuxing.ELEMENTS.size()]
	_beat += 1
	_angle += DRIFT
	var kind := _breed if _due("kin", maxf(plan.kin, 0.6 * _pull)) else "口"
	var raiders := mini(plan.group, plan.raiders - _raiders())
	var rest := 0.0
	if not _crests.is_empty() and _elapsed >= _crests[0]:
		var peak: Dictionary = plan.crests[plan.crests.size() - _crests.size()]
		_crests.pop_front()
		for form: String in peak:
			_shape(form, peak[form], kind)
		rest = LULL
	elif raiders > 1 and _due("core", plan.core):
		_shape("lanes", raiders, kind)
	else:
		_shape(plan.forms[_beat % plan.forms.size()], plan.group, kind)
	_shape("knives", _due("knives", plan.knives), "刀")
	for i in _due("elites", plan.elites):
		_order(0.0, ELITES[_beat % 2], _entry(_lane), true)
	# Faster while the board is empty and slower while it is full: the crowd stays near the plan
	# for weak and for strong mechs.
	var swell := minf(1.0, 0.4 + (_elapsed - _began) / 15.0)
	var pace := clampf(pow(_swarm.size() / (plan.crowd * swell), 2.0), EMPTY_PACE, 3.0)
	if _round > 1 and _elapsed > _ends - RUSH:
		pace *= 0.5
	_next_beat = _elapsed + plan.beat * pace + rest

func _raiders() -> int:
	return _swarm.reduce(func(sum: int, unit: Node3D) -> int: return sum + int(unit.quarry == keep), 0)

func _due(what: String, share: float) -> int:
	var total: float = _owed.get(what, 0.0) + share
	_owed[what] = total - floorf(total)
	return int(total)

func _shape(form: String, count: int, kind: String) -> void:
	match form:
		"file":
			_file(_angle, count, kind, false)
		"arc":
			_arc(_angle, count, kind)
		"pincer":
			_arc(_angle, ceili(count / 2.0), kind)
			_arc(_angle + PI, count / 2, kind)
		"knives":
			_arc(_angle + PI / 2.0, count, "刀")
		"ring":
			# The gap points to the middle of the board, where there is room to break out.
			var out := (-_pilot.global_position).rotated(Vector3.UP, randf_range(-0.5, 0.5))
			for i in count:
				_around(atan2(out.z, out.x) + RING_GAP / 2.0 + (TAU - RING_GAP) * (i + 0.5) / count, i * 0.02, kind)
		"front":
			# A line along one side of the board, never the one where the player stands.
			var axis := Vector3.RIGHT.rotated(Vector3.UP, roundf(_angle / (PI / 2.0)) * PI / 2.0)
			if axis.dot(_pilot.global_position) > Board.edge - PLAYER_GAP - 1.0:
				axis = -axis
			for i in count:
				var place := (i - (count - 1) / 2.0) * minf(1.8, 2.0 * Board.edge / count)
				_order(absf(place) * 0.05, kind, axis * Board.edge + axis.cross(Vector3.UP) * place, true)
		"lanes":
			var lanes: int = _plan.lanes
			for i in lanes:
				_file(_lane + PI * 0.6 * i, ceili(count / float(lanes)), kind, true)

# Two abreast from one point at the edge.
func _file(angle: float, count: int, kind: String, marches: bool) -> void:
	var gate := _entry(angle)
	var side := (Vector3.BACK if absf(gate.x) >= absf(gate.z) else Vector3.RIGHT) * 0.85
	for i in count:
		_order((i / 2) * 0.55, kind, gate + (side if i % 2 else -side), marches)

func _arc(angle: float, count: int, kind: String) -> void:
	if _room(angle) < PLAYER_GAP + 1.0:
		angle += PI
	for i in count:
		var offset := i - (count - 1) / 2.0
		_around(angle + offset * 1.7 / REACH, absf(offset) * 0.05, kind)

func _around(angle: float, delay: float, kind: String) -> void:
	var reach := minf(REACH, _room(angle))
	var point := _pilot.global_position + Vector3(cos(angle), 0, sin(angle)) * reach
	# Where the edge is too close to the player they come from farther along it.
	_order(delay, kind, point if reach >= PLAYER_GAP else _entry(angle), false)

# From the player to the edge of the board.
func _room(angle: float) -> float:
	var axis := Vector3(cos(angle), 0, sin(angle))
	var here := _pilot.global_position
	return minf((Board.edge - here.x * signf(axis.x)) / maxf(absf(axis.x), 0.001), (Board.edge - here.z * signf(axis.z)) / maxf(absf(axis.z), 0.001))

# A point at the edge, on the other side if the player is close to this one.
func _entry(angle: float) -> Vector3:
	var point := _edge_point(angle)
	return point if point.distance_to(_pilot.global_position) >= PLAYER_GAP + 1.0 else -point

func _edge_point(angle: float) -> Vector3:
	var axis := Vector3(cos(angle), 0, sin(angle))
	return axis * Board.edge / maxf(absf(axis.x), absf(axis.z))

func _order(delay: float, kind: String, point: Vector3, marches: bool) -> void:
	point.x = clampf(point.x, -Board.edge, Board.edge)
	point.z = clampf(point.z, -Board.edge, Board.edge)
	_orders.append({"at": _elapsed + delay, "kind": kind, "point": point, "marches": marches})

# At most one unit per step, so that a large group costs no visible hitch.
func _release() -> void:
	for i in _orders.size():
		var order := _orders[i]
		if order.at <= _elapsed:
			_orders.remove_at(i)
			if _swarm.size() < max_alive - SPARE:
				_enlist(cast.call(order.kind), order.point, order.marches and is_instance_valid(keep))
			return

func _enlist(kind: String, point: Vector3, marches: bool) -> void:
	var plan := _plan
	if point.distance_to(_pilot.global_position) < PLAYER_GAP:
		point = _entry(atan2(point.z, point.x)) # The player ran towards it.
	var drone := Drone.new()
	add_child(drone)
	drone.global_position = point
	add_foe(drone)
	var speed: float = plan.speed * randf_range(1.0, 1.35)
	if marches:
		_marched += 1
		# Fan out over the near side of the ring instead of queueing on one spot.
		var fan := (fmod(_marched * 0.618, 1.0) - 0.5) * 2.4
		drone.besiege(keep, keep.RADIUS, atan2(point.z, point.x) + fan)
		speed *= MARCH_PACE
	drone.deploy(kind == "刀", speed, kind in ELITES)
	var tier := 3 if kind in ELITES else (2 if kind == "刀" else (1 if kind in Wuxing.ELEMENTS else 0))
	drone.attune(Wuxing.element_of(kind) if tier % 2 else "", plan.health[tier])
	spawned.emit(drone, kind)

func _spawn(angle: float, distance: float, knife: bool, elite := false) -> void:
	var origin := _pilot.global_position
	origin.y = 0.0
	var point := origin + Vector3(cos(angle), 0, sin(angle)) * distance
	# At an edge, reflect the spawn direction instead of spawning on the player.
	if absf(point.x) > Board.edge:
		point.x = origin.x - (point.x - origin.x)
	if absf(point.z) > Board.edge:
		point.z = origin.z - (point.z - origin.z)
	_deploy(point, knife, elite)

func _deploy(point: Vector3, knife: bool, elite: bool) -> void:
	var drone := Drone.new()
	add_child(drone)
	drone.global_position = point
	add_foe(drone)
	drone.deploy(knife, randf_range(1.45, 2.15) + _elapsed * 0.006, elite)
	spawned.emit(drone, "甲" if elite else ("刀" if knife else "口"))

func _on_destroyed(unit: Node3D) -> void:
	if _swarm.has(unit):
		_swarm.erase(unit)
		enemy_down.emit()

func _on_contact() -> void:
	player_hit.emit(1)

func _spawn_rare(glyph: String) -> void:
	# Spawn toward the interior and away from the top HUD, even at corners.
	var here := _pilot.global_position
	var side := -1.0 if here.x > 0 else 1.0
	var depth := 1.0 if here.z < -4.5 else -1.0
	var delta := Vector3(side * 5.2, 0, depth * 2.9)
	if schedule.drill:
		delta *= 0.83
	rare = Rare.new()
	add_child(rare)
	rare.global_position = here + delta
	rare.destroyed.connect(_depart.bind(rare,true))
	rare.escaped.connect(_depart.bind(rare,false))
	rare.contact.connect(_on_contact)
	rare_arrived.emit(rare,glyph,schedule.index)
	rare.deploy(glyph,_pilot)


func _depart(unit: Node3D, killed: bool) -> void:
	if unit != rare or schedule.active.is_empty():
		return
	var original := schedule.active
	rare = null
	schedule.depart(_elapsed,killed)
	if killed:
		enemy_down.emit()
	rare_left.emit(original,killed,unit.global_position)
	# A final kill counts even when the debrief delay would extend past 30 s.
	if schedule.drill and schedule.index == Encounters.ROSTER.size() and schedule.next_at > _duration - 0.1:
		schedule.ended = true
		drill_ended.emit(schedule.defeated == Encounters.ROSTER.size())


func clear_rare() -> void:
	if is_instance_valid(rare):
		var unit := rare
		rare = null
		unit.retire()
		unit.queue_free()
	schedule.ended = true

# Only neighbours in a grid as wide as the reach of the push are compared. Lowest index first:
# the order of the sums is part of the result.
func _separate() -> void:
	var places := PackedVector2Array()
	var pushes := PackedVector2Array()
	pushes.resize(_swarm.size())
	var cells := {}
	for i in _swarm.size():
		var at := _swarm[i].position
		var place := Vector2(at.x, at.z)
		places.append(place)
		var cell := Vector2i((place * Vector2(1.0, 0.79) / 1.61).floor())
		var near := PackedInt32Array()
		for x in 3:
			for y in 3:
				var key := cell + Vector2i(x - 1, y - 1)
				if cells.has(key):
					near.append_array(cells[key])
		near.sort()
		for j in near:
			var diff := place - places[j]
			# Oblique projection compresses depth. Leave more space between rows.
			diff.y *= 0.79
			var dist_sq := diff.length_squared()
			if dist_sq > 1.60 * 1.60:
				continue
			var push := Vector2.RIGHT if dist_sq < 0.00001 else diff.normalized()
			push *= (1.60 - sqrt(dist_sq)) * 2.8
			pushes[i] += push
			pushes[j] -= push
		if cells.has(cell):
			cells[cell].append(i)
		else:
			cells[cell] = PackedInt32Array([i])
	for i in _swarm.size():
		_swarm[i].steering = Vector3(pushes[i].x, 0, pushes[i].y)
